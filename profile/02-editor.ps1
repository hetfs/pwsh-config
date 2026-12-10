#Requires -Version 7.0

<#
.SYNOPSIS
    Detects and configures the preferred command-line editor.

.DESCRIPTION
    Preserves valid EDITOR and VISUAL environment settings.

    If either setting is unavailable, resolves the other setting or
    detects an available editor using the configured fallback order.

    Supports executable names and existing executable paths, including
    paths containing spaces.

    Command strings containing arguments are not supported.

    Environment changes apply only to the current PowerShell process.
    No tools are installed, downloaded, or persistently configured.

    Get-ProfileEditor is the public function consumed by other profile
    modules, including Module 04.

    Internal functions use module-specific names to reduce collisions.
    Existing user-defined functions and commands are preserved.

.NOTES
    Module:       02-editor
    Version:      1.0
    Requires:     PowerShell 7.0+

    Ownership marker:
        pwsh-config:02-editor:v1

    Public function:
        Get-ProfileEditor

    Internal functions:
        __PwshConfig02_WriteEditorDiagnostic
        __PwshConfig02_GetEditorCommand
#>

& {
    $OwnershipMarker = 'pwsh-config:02-editor:v1'

    # ------------------------------------------------------------------
    # Function definitions
    # ------------------------------------------------------------------

    $FunctionDefinitions = @{
        '__PwshConfig02_WriteEditorDiagnostic' = {
            param(
                [Parameter(Mandatory)]
                [ValidateSet('Loaded', 'Skipped', 'Warning', 'Error', 'Info')]
                [string]$Status,

                [Parameter(Mandatory)]
                [ValidateNotNullOrEmpty()]
                [string]$Message
            )

            if ($false) {
                'pwsh-config:02-editor:v1'
            }

            if (Get-Command -Name Write-PwshConfigDiagnostic `
                    -CommandType Function -ErrorAction SilentlyContinue) {
                try {
                    Write-PwshConfigDiagnostic `
                        -Module '02-editor' `
                        -Status $Status `
                        -Message $Message

                    return
                }
                catch {
                    # Use the local fallback if the core diagnostic
                    # function is unavailable or rejects the arguments.
                }
            }

            switch ($Status) {
                'Warning' {
                    Write-Warning -Message $Message
                }

                'Error' {
                    Write-Error -Message $Message -ErrorAction Continue
                }

                default {
                    Write-Verbose -Message "[$Status] $Message"
                }
            }
        }

        '__PwshConfig02_GetEditorCommand' = {
            param(
                [Parameter(Mandatory)]
                [ValidateNotNullOrEmpty()]
                [string]$Name
            )

            if ($false) {
                'pwsh-config:02-editor:v1'
            }

            $CommandName = $Name.Trim()

            if ([string]::IsNullOrWhiteSpace($CommandName)) {
                return
            }

            # Remove matching surrounding quotes.
            if ($CommandName.Length -ge 2) {
                $FirstCharacter = $CommandName[0]
                $LastCharacter = $CommandName[$CommandName.Length - 1]

                if (
                    ($FirstCharacter -eq '"' -and $LastCharacter -eq '"') -or
                    ($FirstCharacter -eq "'" -and $LastCharacter -eq "'")
                ) {
                    $CommandName = $CommandName.Substring(
                        1,
                        $CommandName.Length - 2
                    ).Trim()
                }
                elseif (
                    $FirstCharacter -eq '"' -or
                    $FirstCharacter -eq "'" -or
                    $LastCharacter -eq '"' -or
                    $LastCharacter -eq "'"
                ) {
                    return
                }
            }

            if ([string]::IsNullOrWhiteSpace($CommandName)) {
                return
            }

            # A value containing whitespace must be an existing file.
            # This prevents command strings containing arguments from
            # being interpreted as executable names.
            if ($CommandName -match '\s') {
                if (-not (
                    Test-Path -LiteralPath $CommandName -PathType Leaf `
                        -ErrorAction SilentlyContinue
                )) {
                    return
                }
            }

            Get-Command -Name $CommandName `
                -CommandType Application `
                -ErrorAction SilentlyContinue |
                Select-Object -First 1
        }

        'Get-ProfileEditor' = {
            if ($false) {
                'pwsh-config:02-editor:v1'
            }

            if ([string]::IsNullOrWhiteSpace($env:EDITOR)) {
                return
            }

            __PwshConfig02_GetEditorCommand -Name $env:EDITOR
        }
    }

    # ------------------------------------------------------------------
    # Register module functions safely
    # ------------------------------------------------------------------

    $RegistrationResults = @{}

    foreach ($Entry in $FunctionDefinitions.GetEnumerator()) {
        $FunctionName = $Entry.Key
        $FunctionBody = $Entry.Value

        $ExistingCommand = Get-Command -Name $FunctionName `
            -ErrorAction SilentlyContinue

        $CanRegister = $false

        if (-not $ExistingCommand) {
            $CanRegister = $true
        }
        elseif ($ExistingCommand.CommandType -eq 'Function') {
            $ExistingDefinition = $ExistingCommand.ScriptBlock.ToString()

            if ($ExistingDefinition.Contains($OwnershipMarker)) {
                $CanRegister = $true
            }
        }

        if (-not $CanRegister) {
            $RegistrationResults[$FunctionName] = $false

            if ($FunctionName -eq 'Get-ProfileEditor') {
                __PwshConfig02_WriteEditorDiagnostic `
                    -Status Warning `
                    -Message (
                        "The existing '$FunctionName' command is not " +
                        'owned by pwsh-config. It was preserved.'
                    )
            }
            else {
                Write-Warning (
                    "The internal editor function '$FunctionName' " +
                    'is already defined by another command. It was preserved.'
                )
            }

            continue
        }

        try {
            Set-Item -Path "Function:\global:$FunctionName" `
                -Value $FunctionBody `
                -Force `
                -ErrorAction Stop

            $RegistrationResults[$FunctionName] = $true
        }
        catch {
            $RegistrationResults[$FunctionName] = $false

            Write-Warning (
                "Could not register '$FunctionName': $($_.Exception.Message)"
            )
        }
    }

    # ------------------------------------------------------------------
    # Verify required internal functions
    # ------------------------------------------------------------------

    $RequiredInternalFunctions = @(
        '__PwshConfig02_WriteEditorDiagnostic'
        '__PwshConfig02_GetEditorCommand'
    )

    foreach ($FunctionName in $RequiredInternalFunctions) {
        if (-not $RegistrationResults[$FunctionName]) {
            Write-Warning (
                "Editor configuration was skipped because the internal " +
                "function '$FunctionName' could not be registered."
            )

            return
        }
    }

    # ------------------------------------------------------------------
    # Editor detection
    # ------------------------------------------------------------------

    $EditorValue = [string]$env:EDITOR
    $VisualValue = [string]$env:VISUAL

    $EditorCommand = $null
    $VisualCommand = $null

    if (-not [string]::IsNullOrWhiteSpace($EditorValue)) {
        $EditorCommand = __PwshConfig02_GetEditorCommand `
            -Name $EditorValue

        if (-not $EditorCommand) {
            __PwshConfig02_WriteEditorDiagnostic `
                -Status Warning `
                -Message "EDITOR does not resolve to an available application: $EditorValue"
        }
    }

    if (-not [string]::IsNullOrWhiteSpace($VisualValue)) {
        $VisualCommand = __PwshConfig02_GetEditorCommand `
            -Name $VisualValue

        if (-not $VisualCommand) {
            __PwshConfig02_WriteEditorDiagnostic `
                -Status Warning `
                -Message "VISUAL does not resolve to an available application: $VisualValue"
        }
    }

    $SelectedEditor = $null
    $SelectedSetting = $null
    $SelectionSource = $null

    # A valid EDITOR takes precedence over a valid VISUAL.
    if ($EditorCommand) {
        $SelectedEditor = $EditorCommand
        $SelectedSetting = $EditorValue
        $SelectionSource = 'EDITOR'

        # Preserve the valid EDITOR setting. Repair VISUAL only when
        # its current value is unavailable.
        if (-not $VisualCommand) {
            $env:VISUAL = $EditorValue
        }
    }
    elseif ($VisualCommand) {
        # A valid VISUAL is used when EDITOR is unavailable.
        $SelectedEditor = $VisualCommand
        $SelectedSetting = $VisualValue
        $SelectionSource = 'VISUAL'

        $env:EDITOR = $VisualValue
    }
    else {
        # Neither setting resolves. Detect an available fallback.
        $FallbackEditors = @(
            'nvim'
            'vim'
            'hx'
            'micro'
            'nano'
            'vi'
            'emacs'
            'code'
            'code-insiders'
            'codium'
            'subl'
        )

        if ($IsWindows) {
            $FallbackEditors += @(
                'notepad++.exe'
                'notepad.exe'
            )
        }

        foreach ($Candidate in $FallbackEditors) {
            $ResolvedEditor = __PwshConfig02_GetEditorCommand `
                -Name $Candidate

            if ($ResolvedEditor) {
                $SelectedEditor = $ResolvedEditor
                $SelectedSetting = $Candidate
                $SelectionSource = 'Fallback'
                break
            }
        }

        if ($SelectedEditor) {
            $env:EDITOR = $SelectedSetting
            $env:VISUAL = $SelectedSetting
        }
    }

    # ------------------------------------------------------------------
    # Report the result
    # ------------------------------------------------------------------

    if ($SelectedEditor) {
        $EditorPath = $SelectedEditor.Source

        __PwshConfig02_WriteEditorDiagnostic `
            -Status Loaded `
            -Message (
                "Editor resolved to '$EditorPath' using $SelectionSource."
            )
    }
    else {
        __PwshConfig02_WriteEditorDiagnostic `
            -Status Skipped `
            -Message (
                'No supported editor was found. Existing EDITOR and ' +
                'VISUAL environment settings were left unchanged.'
            )
    }

    if (-not $RegistrationResults['Get-ProfileEditor']) {
        __PwshConfig02_WriteEditorDiagnostic `
            -Status Warning `
            -Message (
                'Get-ProfileEditor was not registered because an existing ' +
                'command owns that name.'
            )
    }
}
