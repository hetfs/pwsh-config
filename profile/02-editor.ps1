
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

.NOTES
    Load this module after 00-core.ps1 when core diagnostics are available.

    The module does not install, download, or modify editor applications.

    Public helper:
        Get-ProfileEditor

    Internal helpers:
        Get-ProfileEditorCommand
        Write-ProfileEditorDiagnostic
#>

# ============================================================
# Diagnostics
# ============================================================

function Write-ProfileEditorDiagnostic {
    <#
    .SYNOPSIS
        Writes an editor diagnostic through the core diagnostic system.

    .DESCRIPTION
        Uses Write-PwshConfigDiagnostic when available. Falls back to
        standard PowerShell diagnostic streams when the core function
        is unavailable.
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Loaded', 'Skipped', 'Warning', 'Error', 'Info')]
        [string]$Status,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Message
    )

    if (Get-Command -Name Write-PwshConfigDiagnostic `
        -CommandType Function `
        -ErrorAction SilentlyContinue) {

        try {
            $null = Write-PwshConfigDiagnostic `
                -Module '02-editor' `
                -Status $Status `
                -Message $Message

            return
        }
        catch {
            Write-Verbose (
                'The core diagnostic function could not record an ' +
                "editor diagnostic: $($_.Exception.Message)"
            )
        }
    }

    switch ($Status) {
        { $_ -in 'Warning', 'Error' } {
            Write-Warning -Message $Message -WarningAction Continue
        }

        default {
            Write-Verbose -Message $Message
        }
    }
}

# ============================================================
# Editor Detection
# ============================================================

function Get-ProfileEditorCommand {
    <#
    .SYNOPSIS
        Resolves an available editor application.

    .DESCRIPTION
        Resolves an executable name or an existing executable path.

        Paths containing spaces are accepted when they identify an
        existing file.

        Matching surrounding single or double quotes are removed.

        Command strings containing arguments are rejected. For example,
        "code --wait" is not accepted as an executable name.

    .PARAMETER Name
        Executable name or path.

    .OUTPUTS
        System.Management.Automation.ApplicationInfo

    .EXAMPLE
        Get-ProfileEditorCommand -Name 'nvim'

    .EXAMPLE
        Get-ProfileEditorCommand -Name '"C:\Program Files\Neovim\bin\nvim.exe"'
    #>

    [CmdletBinding()]
    [OutputType([System.Management.Automation.ApplicationInfo])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name
    )

    $CommandName = $Name.Trim()

    if ([string]::IsNullOrWhiteSpace($CommandName)) {
        return
    }

    # Remove matching surrounding quotes.
    if ($CommandName.Length -ge 2) {
        $StartsWithDoubleQuote = $CommandName.StartsWith('"')
        $EndsWithDoubleQuote = $CommandName.EndsWith('"')

        $StartsWithSingleQuote = $CommandName.StartsWith("'")
        $EndsWithSingleQuote = $CommandName.EndsWith("'")

        if (
            ($StartsWithDoubleQuote -and $EndsWithDoubleQuote) -or
            ($StartsWithSingleQuote -and $EndsWithSingleQuote)
        ) {
            $CommandName = $CommandName.Substring(
                1,
                $CommandName.Length - 2
            ).Trim()
        }
        elseif (
            $StartsWithDoubleQuote -or
            $EndsWithDoubleQuote -or
            $StartsWithSingleQuote -or
            $EndsWithSingleQuote
        ) {
            Write-Verbose (
                "Editor setting contains unmatched quotes: $Name"
            )

            return
        }
    }

    if ([string]::IsNullOrWhiteSpace($CommandName)) {
        return
    }

    # Reject command strings containing arguments.
    #
    # An executable path containing whitespace is accepted only when
    # it identifies an existing file.
    if ($CommandName -match '\s') {
        $PathExists = Test-Path `
            -LiteralPath $CommandName `
            -PathType Leaf `
            -ErrorAction SilentlyContinue

        if (-not $PathExists) {
            Write-Verbose (
                'Editor setting contains arguments or does not identify ' +
                "an existing executable path: $Name"
            )

            return
        }
    }

    # Resolve applications only. Functions, aliases, cmdlets, and
    # scripts are not accepted as editor executables.
    $ResolvedCommand = Get-Command `
        -Name $CommandName `
        -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    if ($null -eq $ResolvedCommand) {
        return
    }

    return $ResolvedCommand
}

# ============================================================
# Editor Selection
# ============================================================

$script:PwshProfileEditorCommand = $null
$script:PwshProfileEditorSetting = $null
$script:PwshProfileEditorSettingSource = $null
$script:PwshDefaultEditor = $null

$EditorIsValid = $false
$VisualIsValid = $false

# ------------------------------------------------------------
# 1. Resolve EDITOR
# ------------------------------------------------------------

if (-not [string]::IsNullOrWhiteSpace($env:EDITOR)) {
    $ResolvedEditor = Get-ProfileEditorCommand -Name $env:EDITOR

    if ($null -ne $ResolvedEditor) {
        $EditorIsValid = $true

        $script:PwshProfileEditorCommand = $ResolvedEditor
        $script:PwshProfileEditorSetting = $env:EDITOR
        $script:PwshProfileEditorSettingSource = 'EDITOR'
    }
    else {
        Write-ProfileEditorDiagnostic `
            -Status Warning `
            -Message (
                "EDITOR does not resolve to an available application: " +
                $env:EDITOR
            )
    }
}

# ------------------------------------------------------------
# 2. Resolve VISUAL
# ------------------------------------------------------------

if (-not [string]::IsNullOrWhiteSpace($env:VISUAL)) {
    $ResolvedVisual = Get-ProfileEditorCommand -Name $env:VISUAL

    if ($null -ne $ResolvedVisual) {
        $VisualIsValid = $true

        # EDITOR takes precedence when both settings are valid.
        if ($null -eq $script:PwshProfileEditorCommand) {
            $script:PwshProfileEditorCommand = $ResolvedVisual
            $script:PwshProfileEditorSetting = $env:VISUAL
            $script:PwshProfileEditorSettingSource = 'VISUAL'
        }
    }
    else {
        Write-ProfileEditorDiagnostic `
            -Status Warning `
            -Message (
                "VISUAL does not resolve to an available application: " +
                $env:VISUAL
            )
    }
}

# ------------------------------------------------------------
# 3. Detect an available fallback editor
# ------------------------------------------------------------

if ($null -eq $script:PwshProfileEditorCommand) {
    $EditorCandidates = @(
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
        $EditorCandidates += @(
            'notepad++.exe'
            'notepad.exe'
        )
    }

    foreach ($Candidate in $EditorCandidates) {
        $ResolvedEditor = Get-ProfileEditorCommand -Name $Candidate

        if ($null -ne $ResolvedEditor) {
            $script:PwshProfileEditorCommand = $ResolvedEditor
            $script:PwshProfileEditorSetting = $Candidate
            $script:PwshProfileEditorSettingSource = 'Fallback'

            break
        }
    }
}

# ============================================================
# Environment Configuration
# ============================================================

if ($null -ne $script:PwshProfileEditorCommand) {
    $SelectedEditor = $script:PwshProfileEditorSetting

    # Set EDITOR only when its existing value is unavailable.
    if (-not $EditorIsValid) {
        $env:EDITOR = $SelectedEditor
    }

    # Set VISUAL only when its existing value is unavailable.
    if (-not $VisualIsValid) {
        $env:VISUAL = $SelectedEditor
    }

    $script:PwshDefaultEditor = $SelectedEditor

    Write-ProfileEditorDiagnostic `
        -Status Loaded `
        -Message (
            'Default editor resolved to {0} using {1}.' -f
            $SelectedEditor,
            $script:PwshProfileEditorSettingSource
        )
}
else {
    Write-ProfileEditorDiagnostic `
        -Status Skipped `
        -Message (
            'No supported editor application was found. ' +
            'EDITOR and VISUAL were left unchanged.'
        )
}

# ============================================================
# Public Helper
# ============================================================

function Get-ProfileEditor {
    <#
    .SYNOPSIS
        Returns the configured profile editor application.

    .DESCRIPTION
        Resolves the current EDITOR environment variable and returns
        its application command information.

        Returns nothing when EDITOR is empty or unavailable.

    .OUTPUTS
        System.Management.Automation.ApplicationInfo

    .EXAMPLE
        Get-ProfileEditor

    .EXAMPLE
        (Get-ProfileEditor).Source
    #>

    [CmdletBinding()]
    [OutputType([System.Management.Automation.ApplicationInfo])]
    param()

    if ([string]::IsNullOrWhiteSpace($env:EDITOR)) {
        return
    }

    return Get-ProfileEditorCommand -Name $env:EDITOR
}
