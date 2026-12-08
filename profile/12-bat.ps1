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

Does not require 00-core.ps1. A temporary diagnostics shim is provided
when the shared diagnostics helper is unavailable.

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

---------------------------------------------------------------------------

Diagnostics integration

---------------------------------------------------------------------------

$PwshConfigBatDiagnosticShimCreated = $false

Prefer the shared diagnostics implementation from 00-core.ps1.

Provide a temporary fallback for isolated loading and testing.

if (-not (Get-Command -Name 'Write-PwshConfigDiagnostic' -ErrorAction SilentlyContinue)) {

function Write-PwshConfigDiagnostic {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Module,

        [Parameter(Mandatory)]
        [ValidateSet('Loaded', 'Skipped', 'Warning', 'Error', 'Info')]
        [string]$Status,

        [Parameter()]
        [AllowEmptyString()]
        [string]$Message
    )

    $DiagnosticPrefix = "pwsh-config [$Module] $Status"

    if ([string]::IsNullOrWhiteSpace($Message)) {
        Write-Verbose $DiagnosticPrefix
    }
    else {
        Write-Verbose "${DiagnosticPrefix}: $Message"
    }
}

$PwshConfigBatDiagnosticShimCreated = $true

}

---------------------------------------------------------------------------

Internal executable resolver

---------------------------------------------------------------------------

Resolve bat at invocation time.

bat is preferred over batcat.

Only native applications are accepted.

User-defined aliases and functions cannot redirect execution.

$PwshConfigBatResolver = {

foreach ($PwshConfigBatCommandName in @('bat', 'batcat')) {

    $PwshConfigBatCommand = Get-Command `
        -Name $PwshConfigBatCommandName `
        -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    if (
        $PwshConfigBatCommand -and
        -not [string]::IsNullOrWhiteSpace($PwshConfigBatCommand.Source)
    ) {
        return $PwshConfigBatCommand.Source
    }
}

return $null

}.GetNewClosure()

---------------------------------------------------------------------------

Registration support

---------------------------------------------------------------------------

$PwshConfigBatMarker = 'pwsh-config:12-bat'

$PwshConfigBatSkipped = [System.Collections.Generic.List[string]]::new()

A function is replaceable only when it contains this module's marker.

An alias is replaceable only when its description contains the module

ownership marker. Matching the alias target alone is insufficient because

a user may independently define an alias with the same target.

$PwshConfigBatNameFree = {

param(
    [Parameter(Mandatory)]
    [string]$CommandName
)

$PwshConfigBatExistingCommand = Get-Command `
    -Name $CommandName `
    -CommandType Alias, Function, Cmdlet `
    -ErrorAction SilentlyContinue |
    Select-Object -First 1

if (-not $PwshConfigBatExistingCommand) {
    return $true
}

if ($PwshConfigBatExistingCommand.CommandType -eq 'Function') {

    $PwshConfigBatExistingDefinition = $PwshConfigBatExistingCommand.ScriptBlock.ToString()

    if ($PwshConfigBatExistingDefinition.Contains($PwshConfigBatMarker)) {
        return $true
    }
}

if ($PwshConfigBatExistingCommand.CommandType -eq 'Alias') {

    if ($PwshConfigBatExistingCommand.Description -eq $PwshConfigBatMarker) {
        return $true
    }
}

return $false

}.GetNewClosure()

---------------------------------------------------------------------------

Invoke-PwshConfigBat

---------------------------------------------------------------------------

Public helper for scripts that need direct access to bat.

Usage:

Invoke-PwshConfigBat -BatArguments @('--help')

Invoke-PwshConfigBat -BatArguments @('--list-themes')

Arguments are supplied explicitly to avoid PowerShell interpreting

native flags as parameters of this helper.

if (& $PwshConfigBatNameFree 'Invoke-PwshConfigBat') {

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

    $PwshConfigBatExecutable = & $PwshConfigBatInvoker

    if (-not $PwshConfigBatExecutable) {
        throw 'bat was not found. Install bat (or batcat on Debian/Ubuntu) and ensure it is available in PATH.'
    }

    & $PwshConfigBatExecutable @BatArguments

}.GetNewClosure()

Set-Item `
    -Path 'Function:\Invoke-PwshConfigBat' `
    -Value $PwshConfigBatInvokerBody `
    -Force

}
else {

$PwshConfigBatSkipped.Add('Invoke-PwshConfigBat')

}

---------------------------------------------------------------------------

bathelp

---------------------------------------------------------------------------

Display PowerShell help through bat.

Help is formatted as plain text.

No syntax language is forced because PowerShell help is documentation,

not PowerShell source code.

if (& $PwshConfigBatNameFree 'bathelp') {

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

    $PwshConfigBatExecutable = & $PwshConfigBatHelpResolver

    if (-not $PwshConfigBatExecutable) {
        throw 'bat was not found. Install bat (or batcat on Debian/Ubuntu) and ensure it is available in PATH.'
    }

    try {

        $PwshConfigBatHelpText = Get-Help `
            -Name $Name `
            -Full `
            -ErrorAction Stop |
            Out-String -Width 240

    }
    catch {

        throw "Unable to retrieve PowerShell help for '$Name': $($_.Exception.Message)"
    }

    if ([string]::IsNullOrWhiteSpace($PwshConfigBatHelpText)) {
        throw "No PowerShell help was found for '$Name'."
    }

    # Prevent native non-zero exit codes from becoming terminating
    # PowerShell errors when the user enables native error preferences.

    $PSNativeCommandUseErrorActionPreference = $false

    $PwshConfigBatHelpText | & $PwshConfigBatExecutable `
        --style=plain `
        --paging=never

    $PwshConfigBatExitCode = $LASTEXITCODE

    if ($PwshConfigBatExitCode -ne 0) {
        throw "bat failed while displaying PowerShell help (exit code $PwshConfigBatExitCode)."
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

---------------------------------------------------------------------------

batdiff

---------------------------------------------------------------------------

Plain function intentionally.

Do not add CmdletBinding.

Every caller-supplied argument must reach git unchanged.

Examples:

batdiff

batdiff --cached

batdiff -w

batdiff HEAD~2

batdiff --no-index file1 file2

Git stdout is captured before being passed to bat. This permits explicit

handling of Git exit codes while leaving Git stderr on its original stream.

Git exit code 1 is accepted because --exit-code and --no-index can use

it to indicate differences.

Exit codes greater than 1 indicate a Git failure.

if (& $PwshConfigBatNameFree 'batdiff') {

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

    $PwshConfigBatExecutable = & $PwshConfigBatDiffResolver

    if (-not $PwshConfigBatExecutable) {
        throw 'bat was not found. Install bat (or batcat on Debian/Ubuntu) and ensure it is available in PATH.'
    }

    $PwshConfigGitCommand = Get-Command `
        -Name 'git' `
        -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    if (
        -not $PwshConfigGitCommand -or
        [string]::IsNullOrWhiteSpace($PwshConfigGitCommand.Source)
    ) {
        throw 'Git was not found. Install Git and ensure it is available in PATH.'
    }

    # This is a plain function, so $args contains the original
    # positional arguments without advanced-function binding.

    $PSNativeCommandUseErrorActionPreference = $false

    $PwshConfigGitDiffOutput = @(
        & $PwshConfigGitCommand.Source diff --no-color @args
    )

    $PwshConfigGitExitCode = $LASTEXITCODE

    if ($PwshConfigGitExitCode -gt 1) {
        throw "git diff failed (exit code $PwshConfigGitExitCode)."
    }

    if ($PwshConfigGitDiffOutput.Count -eq 0) {
        return
    }

    $PwshConfigGitDiffOutput | & $PwshConfigBatExecutable `
        --language=diff `
        --paging=never

    $PwshConfigBatExitCode = $LASTEXITCODE

    if ($PwshConfigBatExitCode -ne 0) {
        throw "bat failed while displaying Git diff (exit code $PwshConfigBatExitCode)."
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

---------------------------------------------------------------------------

Get-BatInfo

---------------------------------------------------------------------------

if (& $PwshConfigBatNameFree 'Get-BatInfo') {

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

        Properties:
            Available
            Executable
            Version
            VersionExitCode
            Themes
            ThemeExitCode
            Errors
    #>

    # pwsh-config:12-bat

    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param()

    $PwshConfigBatExecutable = & $PwshConfigBatInfoResolver

    if (-not $PwshConfigBatExecutable) {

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

    $PwshConfigBatErrors = [System.Collections.Generic.List[string]]::new()

    $PwshConfigBatVersion = $null
    $PwshConfigBatVersionExitCode = $null
    $PwshConfigBatThemeExitCode = $null
    $PwshConfigBatThemes = @()

    # Version detection.

    try {

        $PwshConfigBatVersionOutput = @(
            & $PwshConfigBatExecutable --version 2>&1 |
                ForEach-Object { "$_" }
        )

        $PwshConfigBatVersionExitCode = $LASTEXITCODE

        if ($PwshConfigBatVersionExitCode -eq 0) {

            $PwshConfigBatVersion = $PwshConfigBatVersionOutput |
                Select-Object -First 1
        }
        else {

            $PwshConfigBatErrors.Add(
                "Version check failed with exit code $PwshConfigBatVersionExitCode."
            )
        }
    }
    catch {

        $PwshConfigBatErrors.Add(
            "Version check failed: $($_.Exception.Message)"
        )
    }

    # Theme enumeration.
    #
    # Theme enumeration is diagnostic only. Older bat versions may not
    # support this option, so failure does not invalidate availability.

    try {

        $PwshConfigBatThemeOutput = @(
            & $PwshConfigBatExecutable --list-themes 2>&1 |
                ForEach-Object { "$_" }
        )

        $PwshConfigBatThemeExitCode = $LASTEXITCODE

        if ($PwshConfigBatThemeExitCode -eq 0) {

            $PwshConfigBatThemes = @($PwshConfigBatThemeOutput)
        }
        else {

            $PwshConfigBatErrors.Add(
                "Theme enumeration failed with exit code $PwshConfigBatThemeExitCode."
            )
        }
    }
    catch {

        $PwshConfigBatErrors.Add(
            "Theme enumeration failed: $($_.Exception.Message)"
        )
    }

    [PSCustomObject]@{
        Available       = $true
        Executable      = $PwshConfigBatExecutable
        Version         = $PwshConfigBatVersion
        VersionExitCode = $PwshConfigBatVersionExitCode
        Themes          = $PwshConfigBatThemes
        ThemeExitCode   = $PwshConfigBatThemeExitCode
        Errors          = @($PwshConfigBatErrors)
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

---------------------------------------------------------------------------

bat-info alias

---------------------------------------------------------------------------

Register only when Get-BatInfo is owned by this module.

Existing user aliases are preserved.

Alias Description records ownership so subsequent profile loads can

replace this module's alias without replacing unrelated user aliases.

$PwshConfigBatInfoFunction = Get-Command "-Name 'Get-BatInfo'"
-CommandType Function `
-ErrorAction SilentlyContinue

if (
$PwshConfigBatInfoFunction -and
$PwshConfigBatInfoFunction.ScriptBlock.ToString().Contains($PwshConfigBatMarker)
) {

$PwshConfigBatInfoAliasAvailable = $true

$PwshConfigBatExistingInfoAlias = Get-Command `
    -Name 'bat-info' `
    -CommandType Alias `
    -ErrorAction SilentlyContinue

if (
    $PwshConfigBatExistingInfoAlias -and
    $PwshConfigBatExistingInfoAlias.Description -ne $PwshConfigBatMarker
) {
    $PwshConfigBatInfoAliasAvailable = $false
}

if ($PwshConfigBatInfoAliasAvailable) {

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

---------------------------------------------------------------------------

Test-Bat

---------------------------------------------------------------------------

if (& $PwshConfigBatNameFree 'Test-Bat') {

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
    #>

    # pwsh-config:12-bat

    [CmdletBinding()]
    [OutputType([bool])]
    param()

    $PwshConfigBatExecutable = & $PwshConfigBatTestResolver

    if (-not $PwshConfigBatExecutable) {

        Write-Warning 'bat test skipped: bat or batcat is not available on PATH.'

        return $false
    }

    $PSNativeCommandUseErrorActionPreference = $false

    try {

        # Version check.

        Write-Verbose 'Checking bat version...'

        $null = & $PwshConfigBatExecutable --version 2>&1

        $PwshConfigBatVersionExitCode = $LASTEXITCODE

        if ($PwshConfigBatVersionExitCode -ne 0) {

            Write-Warning "bat version check failed (exit code $PwshConfigBatVersionExitCode)."

            return $false
        }

        # Rendering check.
        #
        # Use stdin instead of a temporary file.
        # Disable paging and styling to keep the test deterministic.

        Write-Verbose 'Testing bat rendering...'

        $null = @('pwsh-config bat smoke test') |
            & $PwshConfigBatExecutable `
                --style=plain `
                --paging=never

        $PwshConfigBatRenderExitCode = $LASTEXITCODE

        if ($PwshConfigBatRenderExitCode -ne 0) {

            Write-Warning "bat rendering test failed (exit code $PwshConfigBatRenderExitCode)."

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

---------------------------------------------------------------------------

bat-test alias

---------------------------------------------------------------------------

$PwshConfigBatTestFunction = Get-Command "-Name 'Test-Bat'"
-CommandType Function `
-ErrorAction SilentlyContinue

if (
$PwshConfigBatTestFunction -and
$PwshConfigBatTestFunction.ScriptBlock.ToString().Contains($PwshConfigBatMarker)
) {

$PwshConfigBatTestAliasAvailable = $true

$PwshConfigBatExistingTestAlias = Get-Command `
    -Name 'bat-test' `
    -CommandType Alias `
    -ErrorAction SilentlyContinue

if (
    $PwshConfigBatExistingTestAlias -and
    $PwshConfigBatExistingTestAlias.Description -ne $PwshConfigBatMarker
) {
    $PwshConfigBatTestAliasAvailable = $false
}

if ($PwshConfigBatTestAliasAvailable) {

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

---------------------------------------------------------------------------

Diagnostics

---------------------------------------------------------------------------

if ($PwshConfigBatSkipped.Count -gt 0) {

Write-PwshConfigDiagnostic -Module '12-bat' -Status 'Info' `
    -Message "Commands preserved because their names are already in use: $($PwshConfigBatSkipped -join ', ')."

}

Write-PwshConfigDiagnostic -Module '12-bat' -Status 'Loaded' `
-Message 'bat integration initialized. Executable availability is checked at invocation time.'

---------------------------------------------------------------------------

Cleanup

---------------------------------------------------------------------------

Registered commands retain their required resolver closures.

Remove temporary initialization state.

Remove-Variable -Name @(
'PwshConfigBatMarker',
'PwshConfigBatSkipped',
'PwshConfigBatNameFree',
'PwshConfigBatInfoFunction',
'PwshConfigBatTestFunction',
'PwshConfigBatInfoAliasAvailable',
'PwshConfigBatTestAliasAvailable',
'PwshConfigBatExistingInfoAlias',
'PwshConfigBatExistingTestAlias'
) -ErrorAction SilentlyContinue

if ($PwshConfigBatDiagnosticShimCreated) {

Remove-Item `
    -Path 'Function:\Write-PwshConfigDiagnostic' `
    -ErrorAction SilentlyContinue

}

Remove-Variable "-Name 'PwshConfigBatDiagnosticShimCreated'"
-ErrorAction SilentlyContinue
