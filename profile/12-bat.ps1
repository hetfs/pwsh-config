#Requires -Version 7.0

<#
.SYNOPSIS
    Provides optional bat helpers for the PowerShell profile.

.DESCRIPTION
    Provides helpers for displaying PowerShell help, Git diffs, and bat
    installation diagnostics.

    Supports both bat and batcat, resolving the executable at invocation
    time so installations and PATH changes take effect without reloading
    the profile.

    Design principles:
      - Support Windows, Linux, and macOS.
      - Resolve bat or batcat dynamically.
      - Prefer bat over batcat when both are available.
      - Fail loudly when a required executable is unavailable.
      - Preserve native arguments passed to Git.
      - Preserve existing user commands, aliases, and cmdlets.
      - Replace this module's own functions when re-sourcing the profile.
      - Avoid installation, downloads, and persistent environment changes.
      - Keep bat integration independent from Git configuration.

    COMMANDS

      bathelp <name>       Display PowerShell help through bat.
      batdiff [git args]   Display Git diff output through bat.
      Invoke-PwshConfigBat Invoke bat with explicit arguments.
      Get-BatInfo          Return structured bat information.
      Test-Bat             Test bat availability and rendering.

    CONVENIENCE ALIASES

      bat-info             Get-BatInfo
      bat-test             Test-Bat

.NOTES
    Load order:
    Module 12 of the shared profile runtime.

    The shared diagnostics function from 00-core.ps1 is optional.

    This file must be dot-sourced from the top-level profile:

        . ./12-bat.ps1

    Functions are registered in the caller's scope.

    EXECUTABLE RESOLUTION

        Windows: bat.exe
        Linux:   bat, then batcat
        macOS:   bat

    Debian and Ubuntu may package bat as batcat to avoid a command-name
    collision.

    Git integration:
        Git must be installed separately.
        batdiff invokes the Git executable directly.

    User customizations loaded after this module can override its commands.
#>

# ---------------------------------------------------------------------------
# Diagnostics integration
#
# Use the shared diagnostics function when available.
# Do not create global diagnostic functions or temporary shims.
# ---------------------------------------------------------------------------

$PwshConfigBatDiagnosticCommand = Get-Command `
    -Name 'Write-PwshConfigDiagnostic' `
    -CommandType Function `
    -ErrorAction SilentlyContinue |
    Select-Object -First 1

$PwshConfigBatWriteDiagnostic = {
    param(
        [Parameter(Mandatory)]
        [string]$Status,

        [Parameter()]
        [AllowEmptyString()]
        [string]$Message
    )

    if ($null -ne $PwshConfigBatDiagnosticCommand) {
        Write-PwshConfigDiagnostic `
            -Module '12-bat' `
            -Status $Status `
            -Message $Message
    }
    else {
        $DiagnosticPrefix = "pwsh-config [12-bat] $Status"

        if ([string]::IsNullOrWhiteSpace($Message)) {
            Write-Verbose $DiagnosticPrefix
        }
        else {
            Write-Verbose "${DiagnosticPrefix}: $Message"
        }
    }
}.GetNewClosure()

# ---------------------------------------------------------------------------
# Internal executable resolver
#
# Resolve bat at invocation time.
# bat is preferred over batcat.
# Only native applications are accepted.
# User-defined aliases and functions cannot redirect execution.
# ---------------------------------------------------------------------------

$PwshConfigBatResolver = {
    foreach ($CommandName in @('bat', 'batcat')) {
        $Command = Get-Command `
            -Name $CommandName `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($null -eq $Command) {
            continue
        }

        $ExecutablePath = $Command.Source

        if ([string]::IsNullOrWhiteSpace($ExecutablePath)) {
            $ExecutablePath = $Command.Definition
        }

        if (-not [string]::IsNullOrWhiteSpace($ExecutablePath)) {
            return $ExecutablePath
        }
    }

    return $null
}.GetNewClosure()

# ---------------------------------------------------------------------------
# Registration support
#
# A function is replaceable only when it contains this module's marker.
#
# An alias is replaceable only when its description contains the module
# ownership marker. Matching the alias target alone is insufficient.
#
# Native applications do not block PowerShell function registration.
# ---------------------------------------------------------------------------

$PwshConfigBatMarker = 'pwsh-config:12-bat'

$PwshConfigBatSkipped = [System.Collections.Generic.List[string]]::new()

$PwshConfigBatCanRegisterFunction = {
    param(
        [Parameter(Mandatory)]
        [string]$CommandName
    )

    $ExistingCommands = @(
        Get-Command `
            -Name $CommandName `
            -All `
            -ErrorAction SilentlyContinue |
            Where-Object {
                $_.CommandType.ToString() -in @(
                    'Alias',
                    'Function',
                    'Cmdlet',
                    'ExternalScript',
                    'Filter',
                    'Configuration'
                )
            }
    )

    if ($ExistingCommands.Count -eq 0) {
        return $true
    }

    foreach ($ExistingCommand in $ExistingCommands) {
        if ($ExistingCommand.CommandType -ne 'Function') {
            return $false
        }

        $Definition = $ExistingCommand.ScriptBlock.ToString()

        if (-not $Definition.Contains($PwshConfigBatMarker)) {
            return $false
        }
    }

    return $true
}.GetNewClosure()

$PwshConfigBatCanRegisterAlias = {
    param(
        [Parameter(Mandatory)]
        [string]$AliasName
    )

    $ExistingCommands = @(
        Get-Command `
            -Name $AliasName `
            -All `
            -ErrorAction SilentlyContinue |
            Where-Object {
                $_.CommandType.ToString() -in @(
                    'Alias',
                    'Function',
                    'Cmdlet',
                    'ExternalScript',
                    'Filter',
                    'Configuration'
                )
            }
    )

    if ($ExistingCommands.Count -eq 0) {
        return $true
    }

    foreach ($ExistingCommand in $ExistingCommands) {
        if ($ExistingCommand.CommandType -ne 'Alias') {
            return $false
        }

        if ($ExistingCommand.Description -ne $PwshConfigBatMarker) {
            return $false
        }
    }

    return $true
}.GetNewClosure()

# ---------------------------------------------------------------------------
# Invoke-PwshConfigBat
#
# Public helper for scripts that need direct access to bat.
#
# Usage:
#   Invoke-PwshConfigBat -BatArguments @('--help')
#   Invoke-PwshConfigBat -BatArguments @('--list-themes')
#
# Arguments are supplied explicitly to avoid PowerShell interpreting
# native flags as parameters of this helper.
# ---------------------------------------------------------------------------

if (& $PwshConfigBatCanRegisterFunction -CommandName 'Invoke-PwshConfigBat') {
    $PwshConfigBatInvoker = $PwshConfigBatResolver

    $PwshConfigBatInvokerBody = {
        <#
        .SYNOPSIS
            Invokes bat with explicitly supplied arguments.

        .DESCRIPTION
            Resolves bat or batcat at invocation time.
            Throws when neither executable is available.
        #>

        # pwsh-config:12-bat

        [CmdletBinding()]
        param(
            [Parameter()]
            [AllowEmptyCollection()]
            [string[]]$BatArguments = @()
        )

        $Executable = & $PwshConfigBatInvoker

        if (-not $Executable) {
            throw 'bat was not found. Install bat (or batcat on Debian/Ubuntu) and ensure it is available in PATH.'
        }

        $PSNativeCommandUseErrorActionPreference = $false

        & $Executable @BatArguments
    }.GetNewClosure()

    Set-Item `
        -Path 'Function:\Invoke-PwshConfigBat' `
        -Value $PwshConfigBatInvokerBody `
        -Force
}
else {
    $PwshConfigBatSkipped.Add('Invoke-PwshConfigBat')
}

# ---------------------------------------------------------------------------
# bathelp
#
# Display PowerShell help through bat.
#
# Help is formatted as plain text.
# No syntax language is forced because PowerShell help is documentation,
# not PowerShell source code.
# ---------------------------------------------------------------------------

if (& $PwshConfigBatCanRegisterFunction -CommandName 'bathelp') {
    $PwshConfigBatHelpResolver = $PwshConfigBatResolver

    $PwshConfigBatHelpBody = {
        <#
        .SYNOPSIS
            Displays PowerShell help through bat.

        .EXAMPLE
            bathelp Get-Process

        .EXAMPLE
            bathelp Get-ChildItem
        #>

        # pwsh-config:12-bat

        [CmdletBinding()]
        param(
            [Parameter(Mandatory, Position = 0)]
            [ValidateNotNullOrEmpty()]
            [string]$Name
        )

        $Executable = & $PwshConfigBatHelpResolver

        if (-not $Executable) {
            throw 'bat was not found. Install bat (or batcat on Debian/Ubuntu) and ensure it is available in PATH.'
        }

        try {
            $HelpText = Get-Help `
                -Name $Name `
                -Full `
                -ErrorAction Stop |
                Out-String -Width 240
        }
        catch {
            throw "Unable to retrieve PowerShell help for '$Name': $($_.Exception.Message)"
        }

        if ([string]::IsNullOrWhiteSpace($HelpText)) {
            throw "No PowerShell help was found for '$Name'."
        }

        $PSNativeCommandUseErrorActionPreference = $false

        $HelpText | & $Executable `
            --style=plain `
            --paging=never

        $ExitCode = $LASTEXITCODE

        if ($ExitCode -ne 0) {
            throw "bat failed while displaying PowerShell help (exit code $ExitCode)."
        }
    }.GetNewClosure()

    Set-Item `
        -Path 'Function:\bathelp' `
        -Value $PwshConfigBatHelpBody `
        -Force
}
else {
    $PwshConfigBatSkipped.Add('bathelp')
}

# ---------------------------------------------------------------------------
# batdiff
#
# Plain function intentionally.
# Do not add CmdletBinding.
#
# Every caller-supplied argument is forwarded to git diff.
#
# Examples:
#   batdiff
#   batdiff --cached
#   batdiff -w
#   batdiff HEAD~2
#   batdiff --no-index file1 file2
#
# Git stdout is captured before being passed to bat. This permits explicit
# handling of Git exit codes while leaving Git stderr on its original stream.
#
# Git exit code 1 is accepted because --exit-code and --no-index can use
# it to indicate differences.
# ---------------------------------------------------------------------------

if (& $PwshConfigBatCanRegisterFunction -CommandName 'batdiff') {
    $PwshConfigBatDiffResolver = $PwshConfigBatResolver

    $PwshConfigBatDiffBody = {
        <#
        .SYNOPSIS
            Displays Git diff output through bat.

        .DESCRIPTION
            Forwards all supplied arguments to git diff.
            bat supplies diff syntax highlighting.

        .EXAMPLE
            batdiff --cached

        .EXAMPLE
            batdiff -w HEAD~2

        .EXAMPLE
            batdiff --no-index file1 file2
        #>

        # pwsh-config:12-bat

        $Executable = & $PwshConfigBatDiffResolver

        if (-not $Executable) {
            throw 'bat was not found. Install bat (or batcat on Debian/Ubuntu) and ensure it is available in PATH.'
        }

        $GitCommand = Get-Command `
            -Name 'git' `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($null -eq $GitCommand) {
            throw 'Git was not found. Install Git and ensure it is available in PATH.'
        }

        $GitExecutable = $GitCommand.Source

        if ([string]::IsNullOrWhiteSpace($GitExecutable)) {
            $GitExecutable = $GitCommand.Definition
        }

        if ([string]::IsNullOrWhiteSpace($GitExecutable)) {
            throw 'Git was found, but its executable path could not be resolved.'
        }

        # This is a plain function, so $args contains the original
        # positional arguments without advanced-function binding.

        $PSNativeCommandUseErrorActionPreference = $false

        $GitDiffOutput = @(
            & $GitExecutable diff --no-color @args
        )

        $GitExitCode = $LASTEXITCODE

        if ($GitExitCode -gt 1) {
            throw "git diff failed (exit code $GitExitCode)."
        }

        if ($GitDiffOutput.Count -eq 0) {
            return
        }

        $GitDiffOutput | & $Executable `
            --language=diff `
            --paging=never

        $BatExitCode = $LASTEXITCODE

        if ($BatExitCode -ne 0) {
            throw "bat failed while displaying Git diff (exit code $BatExitCode)."
        }
    }.GetNewClosure()

    Set-Item `
        -Path 'Function:\batdiff' `
        -Value $PwshConfigBatDiffBody `
        -Force
}
else {
    $PwshConfigBatSkipped.Add('batdiff')
}

# ---------------------------------------------------------------------------
# Get-BatInfo
# ---------------------------------------------------------------------------

if (& $PwshConfigBatCanRegisterFunction -CommandName 'Get-BatInfo') {
    $PwshConfigBatInfoResolver = $PwshConfigBatResolver

    $PwshConfigBatInfoBody = {
        <#
        .SYNOPSIS
            Returns structured bat installation information.

        .DESCRIPTION
            Reports executable availability, executable path, version,
            version command exit code, installed themes, and theme
            enumeration status.

        .OUTPUTS
            PSCustomObject

        .EXAMPLE
            Get-BatInfo

        .EXAMPLE
            Get-BatInfo | Format-List
        #>

        # pwsh-config:12-bat

        [CmdletBinding()]
        [OutputType([PSCustomObject])]
        param()

        $Executable = & $PwshConfigBatInfoResolver

        if (-not $Executable) {
            return [PSCustomObject]@{
                Available       = $false
                Executable      = $null
                Version         = $null
                VersionExitCode = $null
                Themes          = @()
                ThemeExitCode   = $null
                Errors          = @()
            }
        }

        $PSNativeCommandUseErrorActionPreference = $false

        $Errors = [System.Collections.Generic.List[string]]::new()

        $Version = $null
        $VersionExitCode = $null
        $ThemeExitCode = $null
        $Themes = @()

        # Version detection.

        try {
            $VersionOutput = @(
                & $Executable --version 2>&1 |
                    ForEach-Object { "$_" }
            )

            $VersionExitCode = $LASTEXITCODE

            if ($VersionExitCode -eq 0) {
                $Version = $VersionOutput |
                    Select-Object -First 1
            }
            else {
                $Errors.Add(
                    "Version check failed with exit code $VersionExitCode."
                )
            }
        }
        catch {
            $Errors.Add(
                "Version check failed: $($_.Exception.Message)"
            )
        }

        # Theme enumeration.
        #
        # Theme enumeration is diagnostic only. Older bat versions may not
        # support this option, so failure does not invalidate availability.

        try {
            $ThemeOutput = @(
                & $Executable --list-themes 2>&1 |
                    ForEach-Object { "$_" }
            )

            $ThemeExitCode = $LASTEXITCODE

            if ($ThemeExitCode -eq 0) {
                $Themes = @($ThemeOutput)
            }
            else {
                $Errors.Add(
                    "Theme enumeration failed with exit code $ThemeExitCode."
                )
            }
        }
        catch {
            $Errors.Add(
                "Theme enumeration failed: $($_.Exception.Message)"
            )
        }

        [PSCustomObject]@{
            Available       = $true
            Executable      = $Executable
            Version         = $Version
            VersionExitCode = $VersionExitCode
            Themes          = $Themes
            ThemeExitCode   = $ThemeExitCode
            Errors          = @($Errors)
        }
    }.GetNewClosure()

    Set-Item `
        -Path 'Function:\Get-BatInfo' `
        -Value $PwshConfigBatInfoBody `
        -Force
}
else {
    $PwshConfigBatSkipped.Add('Get-BatInfo')
}

# ---------------------------------------------------------------------------
# bat-info alias
#
# Register only when Get-BatInfo is owned by this module.
# Existing user aliases and other commands are preserved.
# ---------------------------------------------------------------------------

$PwshConfigBatInfoFunction = Get-Command `
    -Name 'Get-BatInfo' `
    -CommandType Function `
    -ErrorAction SilentlyContinue |
    Select-Object -First 1

if (
    $null -ne $PwshConfigBatInfoFunction -and
    $PwshConfigBatInfoFunction.ScriptBlock.ToString().Contains($PwshConfigBatMarker)
) {
    if (& $PwshConfigBatCanRegisterAlias -AliasName 'bat-info') {
        Set-Alias `
            -Name 'bat-info' `
            -Value 'Get-BatInfo' `
            -Scope Local `
            -Description $PwshConfigBatMarker `
            -Force
    }
    else {
        $PwshConfigBatSkipped.Add('bat-info')
    }
}

# ---------------------------------------------------------------------------
# Test-Bat
# ---------------------------------------------------------------------------

if (& $PwshConfigBatCanRegisterFunction -CommandName 'Test-Bat') {
    $PwshConfigBatTestResolver = $PwshConfigBatResolver

    $PwshConfigBatTestBody = {
        <#
        .SYNOPSIS
            Tests bat availability and basic rendering.

        .DESCRIPTION
            Checks the executable version and performs a minimal rendering
            test using standard input.

            Returns $true when both operations succeed.
            Returns $false when bat is unavailable or a test fails.

            Diagnostic messages are written through Write-Verbose and
            Write-Warning.

        .OUTPUTS
            System.Boolean

        .EXAMPLE
            Test-Bat

        .EXAMPLE
            Test-Bat -Verbose
        #>

        # pwsh-config:12-bat

        [CmdletBinding()]
        [OutputType([bool])]
        param()

        $Executable = & $PwshConfigBatTestResolver

        if (-not $Executable) {
            Write-Warning 'bat test skipped: bat or batcat is not available on PATH.'
            return $false
        }

        $PSNativeCommandUseErrorActionPreference = $false

        try {
            # Version check.

            Write-Verbose 'Checking bat version...'

            $null = & $Executable --version 2>&1

            $VersionExitCode = $LASTEXITCODE

            if ($VersionExitCode -ne 0) {
                Write-Warning "bat version check failed (exit code $VersionExitCode)."
                return $false
            }

            # Rendering check.
            #
            # Use stdin instead of a temporary file.
            # Disable paging and styling to keep the test deterministic.

            Write-Verbose 'Testing bat rendering...'

            $SmokeText = 'pwsh-config bat smoke test'

            $null = $SmokeText | & $Executable `
                --style=plain `
                --paging=never

            $RenderExitCode = $LASTEXITCODE

            if ($RenderExitCode -ne 0) {
                Write-Warning "bat rendering test failed (exit code $RenderExitCode)."
                return $false
            }

            Write-Verbose 'bat test: PASS'

            return $true
        }
        catch {
            Write-Warning "bat test failed: $($_.Exception.Message)"
            return $false
        }
    }.GetNewClosure()

    Set-Item `
        -Path 'Function:\Test-Bat' `
        -Value $PwshConfigBatTestBody `
        -Force
}
else {
    $PwshConfigBatSkipped.Add('Test-Bat')
}

# ---------------------------------------------------------------------------
# bat-test alias
#
# Register only when Test-Bat is owned by this module.
# ---------------------------------------------------------------------------

$PwshConfigBatTestFunction = Get-Command `
    -Name 'Test-Bat' `
    -CommandType Function `
    -ErrorAction SilentlyContinue |
    Select-Object -First 1

if (
    $null -ne $PwshConfigBatTestFunction -and
    $PwshConfigBatTestFunction.ScriptBlock.ToString().Contains($PwshConfigBatMarker)
) {
    if (& $PwshConfigBatCanRegisterAlias -AliasName 'bat-test') {
        Set-Alias `
            -Name 'bat-test' `
            -Value 'Test-Bat' `
            -Scope Local `
            -Description $PwshConfigBatMarker `
            -Force
    }
    else {
        $PwshConfigBatSkipped.Add('bat-test')
    }
}

# ---------------------------------------------------------------------------
# Load-time diagnostics
# ---------------------------------------------------------------------------

if ($PwshConfigBatSkipped.Count -gt 0) {
    & $PwshConfigBatWriteDiagnostic `
        -Status 'Info' `
        -Message (
            'Commands preserved because their names are already in use: ' +
            ($PwshConfigBatSkipped -join ', ')
        )
}

& $PwshConfigBatWriteDiagnostic `
    -Status 'Loaded' `
    -Message 'bat integration initialized. Executable availability is checked at invocation time.'

# ---------------------------------------------------------------------------
# Cleanup
#
# Registered commands retain their resolver closures.
# Remove temporary initialization state.
# ---------------------------------------------------------------------------

Remove-Variable -Name @(
    'PwshConfigBatDiagnosticCommand',
    'PwshConfigBatWriteDiagnostic',
    'PwshConfigBatResolver',
    'PwshConfigBatMarker',
    'PwshConfigBatSkipped',
    'PwshConfigBatCanRegisterFunction',
    'PwshConfigBatCanRegisterAlias',
    'PwshConfigBatInfoFunction',
    'PwshConfigBatTestFunction'
) -ErrorAction SilentlyContinue
