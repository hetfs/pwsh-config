#Requires -Version 7.0

<#
.SYNOPSIS
Configures optional eza integration, environment, wrappers, and diagnostics.

.DESCRIPTION
Provides optional eza directory-listing wrappers, diagnostic commands,
and environment preparation for the shared pwsh-config profile runtime.

The module preserves existing user-defined commands, aliases, and
environment settings wherever possible.

It does not install eza, download themes, or modify persistent settings.

The module is shared across Windows, Linux, and macOS.

.NOTES
Installation and configuration ownership:

    scripts/install-tools/eza.ps1
    scripts/config-tools/eza-config.ps1

This module only configures the current PowerShell session.

EZA_CONFIG_DIR is standardized to:

    <XDG_CONFIG_HOME>/eza

or, when XDG_CONFIG_HOME is unavailable or invalid:

    <HOME>/.config/eza

This provides consistent configuration semantics across supported
operating systems.

Load order:
    Module 10 of the shared profile runtime.
    Requires 00-core.ps1 to be loaded first.

The file must be dot-sourced from the top-level profile:

    . ./10-eza.ps1

Functions and aliases are registered in the caller's scope.

Internal variables are removed after initialization.

#>

---------------------------------------------------------------------------

Internal state

---------------------------------------------------------------------------

$PwshConfigEzaDiagnosticShimCreated = $false

---------------------------------------------------------------------------

Diagnostics integration

---------------------------------------------------------------------------

The shared runtime provides Write-PwshConfigDiagnostic through 00-core.ps1.

A temporary fallback is provided for isolated module testing.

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

$PwshConfigEzaDiagnosticShimCreated = $true

}

---------------------------------------------------------------------------

Environment configuration

---------------------------------------------------------------------------

Preserve an explicitly configured EZA_CONFIG_DIR.

Otherwise, establish the shared .config/eza convention.

if ([string]::IsNullOrWhiteSpace($env:EZA_CONFIG_DIR)) {

$PwshConfigEzaConfigRoot = $null
$PwshConfigEzaConfigDirectory = $null

try {

    $PwshConfigEzaXdgRoot = $env:XDG_CONFIG_HOME

    if (-not [string]::IsNullOrWhiteSpace($PwshConfigEzaXdgRoot)) {

        # XDG_CONFIG_HOME must be an absolute path.
        if ([System.IO.Path]::IsPathFullyQualified($PwshConfigEzaXdgRoot)) {
            $PwshConfigEzaConfigRoot = $PwshConfigEzaXdgRoot
        }
        else {
            Write-PwshConfigDiagnostic -Module '10-eza' -Status 'Warning' `
                -Message 'XDG_CONFIG_HOME is not an absolute path. Using the default configuration location.'
        }
    }

    if ([string]::IsNullOrWhiteSpace($PwshConfigEzaConfigRoot)) {

        if ([string]::IsNullOrWhiteSpace($HOME)) {
            throw 'The HOME environment variable is unavailable.'
        }

        $PwshConfigEzaConfigRoot = Join-Path -Path $HOME -ChildPath '.config'
    }

    $PwshConfigEzaConfigDirectory = Join-Path `
        -Path $PwshConfigEzaConfigRoot `
        -ChildPath 'eza'

    $env:EZA_CONFIG_DIR = $PwshConfigEzaConfigDirectory

    Write-PwshConfigDiagnostic -Module '10-eza' -Status 'Info' `
        -Message "Set EZA_CONFIG_DIR to '$PwshConfigEzaConfigDirectory'."
}
catch {

    Write-PwshConfigDiagnostic -Module '10-eza' -Status 'Warning' `
        -Message "Unable to configure EZA_CONFIG_DIR: $($_.Exception.Message)"
}

}
else {

Write-PwshConfigDiagnostic -Module '10-eza' -Status 'Info' `
    -Message "Preserved existing EZA_CONFIG_DIR '$env:EZA_CONFIG_DIR'."

}

LS_COLORS and EZA_COLORS are intentionally preserved.

Theme installation and color configuration belong to setup scripts.

---------------------------------------------------------------------------

Internal helpers

---------------------------------------------------------------------------

function Test-PwshConfigEzaAvailable {
<#
.SYNOPSIS
Checks whether eza is available on PATH.
#>

[CmdletBinding()]
[OutputType([bool])]
param()

$null -ne (
    Get-Command -Name 'eza' -CommandType Application -ErrorAction SilentlyContinue |
        Select-Object -First 1
)

}

function Invoke-PwshConfigEza {
<#
.SYNOPSIS
Invokes the eza executable with the supplied arguments.

.DESCRIPTION
    Resolves eza at invocation time.

    Native output is passed directly to the caller. Native exit codes
    are preserved in LASTEXITCODE.

    This function does not consume pipeline input.
#>

[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [AllowEmptyCollection()]
    [string[]]$EzaArguments = @()
)

$PwshConfigEzaCommand = Get-Command `
    -Name 'eza' `
    -CommandType Application `
    -ErrorAction SilentlyContinue |
    Select-Object -First 1

if (-not $PwshConfigEzaCommand) {
    throw 'eza is not installed or is not available on PATH.'
}

& $PwshConfigEzaCommand.Source @EzaArguments

}

---------------------------------------------------------------------------

Directory listing wrappers

---------------------------------------------------------------------------

$PwshConfigEzaAvailable = Test-PwshConfigEzaAvailable

if ($PwshConfigEzaAvailable) {

# A name is available only when no Alias, Function, or Cmdlet
# already owns it. Native applications are intentionally ignored.

$PwshConfigEzaNameFree = {
    param(
        [Parameter(Mandatory)]
        [string]$CommandName
    )

    -not (
        Get-Command `
            -Name $CommandName `
            -CommandType Alias, Function, Cmdlet `
            -ErrorAction SilentlyContinue
    )
}

# Replace only the standard PowerShell ls alias.
#
# A user-defined alias pointing to Get-ChildItem is preserved unless
# it can be identified as the built-in Microsoft.PowerShell.Management
# alias.

$PwshConfigEzaLsAlias = Get-Alias -Name 'ls' -ErrorAction SilentlyContinue

if (
    $PwshConfigEzaLsAlias -and
    $PwshConfigEzaLsAlias.Definition -eq 'Get-ChildItem' -and
    $PwshConfigEzaLsAlias.ModuleName -eq 'Microsoft.PowerShell.Management'
) {

    Remove-Item -Path 'Alias:\ls' -Force -ErrorAction SilentlyContinue
}

# Wrapper definitions.
#
# Name = arguments prepended to caller-supplied arguments.

$PwshConfigEzaWrappers = [ordered]@{
    ls    = @()
    ll    = @('-l', '--icons=auto')
    la    = @('-la', '--icons=auto')
    lt    = @('--tree', '--level=2')
    treeg = @('--tree', '--git-ignore', '--level=3')
    llt   = @('-l', '--tree', '--level=2')
    lls   = @('-l', '--sort=size')
    lsd   = @('--only-dirs')
}

foreach ($PwshConfigEzaWrapperName in $PwshConfigEzaWrappers.Keys) {

    if (& $PwshConfigEzaNameFree $PwshConfigEzaWrapperName) {

        $PwshConfigEzaWrapperPrefix = [string[]]$PwshConfigEzaWrappers[$PwshConfigEzaWrapperName]

        $PwshConfigEzaWrapper = {
            Invoke-PwshConfigEza -EzaArguments ($PwshConfigEzaWrapperPrefix + $args)
        }.GetNewClosure()

        Set-Item `
            -Path "Function:\$PwshConfigEzaWrapperName" `
            -Value $PwshConfigEzaWrapper
    }
}

Write-PwshConfigDiagnostic -Module '10-eza' -Status 'Loaded' `
    -Message 'eza detected; available directory-listing wrappers registered.'

}
else {

Write-PwshConfigDiagnostic -Module '10-eza' -Status 'Skipped' `
    -Message 'eza not found on PATH; directory-listing wrappers were not registered.'

}

---------------------------------------------------------------------------

Get-EzaInfo

---------------------------------------------------------------------------

if (-not (Get-Command -Name 'Get-EzaInfo' -ErrorAction SilentlyContinue)) {

function Get-EzaInfo {
    <#
    .SYNOPSIS
        Displays eza installation and configuration information.

    .DESCRIPTION
        Returns a structured object describing eza availability,
        executable location, version, configuration directory,
        and theme configuration state.

    .OUTPUTS
        PSCustomObject
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param()

    $PwshConfigEzaCommand = Get-Command `
        -Name 'eza' `
        -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    $PwshConfigEzaConfigDirectory = $env:EZA_CONFIG_DIR
    $PwshConfigEzaThemeFile = $null
    $PwshConfigEzaThemeExists = $false
    $PwshConfigEzaConfigExists = $false

    if (-not [string]::IsNullOrWhiteSpace($PwshConfigEzaConfigDirectory)) {

        $PwshConfigEzaConfigExists = Test-Path `
            -LiteralPath $PwshConfigEzaConfigDirectory `
            -PathType Container

        $PwshConfigEzaThemeFile = Join-Path `
            -Path $PwshConfigEzaConfigDirectory `
            -ChildPath 'theme.yml'

        $PwshConfigEzaThemeExists = Test-Path `
            -LiteralPath $PwshConfigEzaThemeFile `
            -PathType Leaf
    }

    $PwshConfigEzaVersion = $null
    $PwshConfigEzaExitCode = $null
    $PwshConfigEzaVersionCheckError = $null

    if ($PwshConfigEzaCommand) {

        try {

            # Prevent native non-zero exit codes from becoming
            # terminating PowerShell errors in this diagnostic command.

            $PSNativeCommandUseErrorActionPreference = $false

            $PwshConfigEzaVersionOutput = @(
                & $PwshConfigEzaCommand.Source --version 2>&1 |
                    ForEach-Object { "$_" }
            )

            $PwshConfigEzaExitCode = $LASTEXITCODE

            if ($PwshConfigEzaExitCode -eq 0) {

                $PwshConfigEzaVersion = $PwshConfigEzaVersionOutput |
                    Where-Object { $_ -match '(?i)\bv?\d+\.\d+(?:\.\d+)?\b' } |
                    Select-Object -First 1
            }
        }
        catch {

            $PwshConfigEzaVersionCheckError = $_.Exception.Message
        }
    }

    [PSCustomObject]@{
        Available             = [bool]$PwshConfigEzaCommand
        Executable            = if ($PwshConfigEzaCommand) { $PwshConfigEzaCommand.Source } else { $null }
        Version               = $PwshConfigEzaVersion
        ExitCode              = $PwshConfigEzaExitCode
        VersionCheckError     = $PwshConfigEzaVersionCheckError
        ConfigDirectory       = $PwshConfigEzaConfigDirectory
        ConfigDirectoryExists = $PwshConfigEzaConfigExists
        ThemeFile             = $PwshConfigEzaThemeFile
        ThemeFileExists       = $PwshConfigEzaThemeExists
    }
}

}

Register the convenience alias only when the canonical command exists

and the alias name is not already occupied.

if (
(Get-Command -Name 'Get-EzaInfo' -CommandType Function -ErrorAction SilentlyContinue) -and
-not (Get-Command -Name 'eza-info' -ErrorAction SilentlyContinue)
) {

Set-Alias -Name 'eza-info' -Value 'Get-EzaInfo' -Scope Local

}

---------------------------------------------------------------------------

Test-Eza

---------------------------------------------------------------------------

if (-not (Get-Command -Name 'Test-Eza' -ErrorAction SilentlyContinue)) {

function Test-Eza {
    <#
    .SYNOPSIS
        Tests eza availability and basic directory listing.

    .DESCRIPTION
        Runs an executable version check followed by a minimal
        directory-listing test.

        Returns $true when both checks succeed and $false otherwise.

        Diagnostic messages are written to the warning stream.
    #>

    [CmdletBinding()]
    [OutputType([bool])]
    param()

    $PwshConfigEzaCommand = Get-Command `
        -Name 'eza' `
        -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    if (-not $PwshConfigEzaCommand) {

        Write-Warning 'eza test skipped: eza is not available on PATH.'
        return $false
    }

    try {

        $PSNativeCommandUseErrorActionPreference = $false

        Write-Verbose 'Checking eza version...'

        $null = & $PwshConfigEzaCommand.Source --version 2>&1

        if ($LASTEXITCODE -ne 0) {

            Write-Warning 'eza version check failed.'
            return $false
        }

        Write-Verbose 'Testing directory listing...'

        $null = & $PwshConfigEzaCommand.Source `
            --color=never `
            --icons=never `
            . 2>&1

        if ($LASTEXITCODE -ne 0) {

            Write-Warning 'eza directory listing test failed.'
            return $false
        }

        Write-Verbose 'eza test: PASS'

        return $true
    }
    catch {

        Write-Warning "eza test failed: $($_.Exception.Message)"
        return $false
    }
}

}

Register the convenience alias without replacing user commands.

if (
(Get-Command -Name 'Test-Eza' -CommandType Function -ErrorAction SilentlyContinue) -and
-not (Get-Command -Name 'eza-test' -ErrorAction SilentlyContinue)
) {

Set-Alias -Name 'eza-test' -Value 'Test-Eza' -Scope Local

}

---------------------------------------------------------------------------

Initialization summary

---------------------------------------------------------------------------

Write-PwshConfigDiagnostic -Module '10-eza' -Status 'Info' `
-Message 'eza integration initialization completed.'

---------------------------------------------------------------------------

Cleanup

Public commands and aliases remain available.

Temporary initialization variables are removed.

---------------------------------------------------------------------------

Remove-Variable -Name @(
'PwshConfigEzaConfigRoot',
'PwshConfigEzaConfigDirectory',
'PwshConfigEzaXdgRoot',
'PwshConfigEzaAvailable',
'PwshConfigEzaNameFree',
'PwshConfigEzaLsAlias',
'PwshConfigEzaWrappers',
'PwshConfigEzaWrapperName',
'PwshConfigEzaWrapperPrefix',
'PwshConfigEzaWrapper',
'PwshConfigEzaDiagnosticShimCreated'
) -ErrorAction SilentlyContinue

if ($PwshConfigEzaDiagnosticShimCreated) {

Remove-Item `
    -Path 'Function:\Write-PwshConfigDiagnostic' `
    -ErrorAction SilentlyContinue

Remove-Variable `
    -Name 'PwshConfigEzaDiagnosticShimCreated' `
    -ErrorAction SilentlyContinue

}
