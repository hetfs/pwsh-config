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

Missing eza behavior:
  - Directory-listing wrappers throw when eza cannot be resolved.
  - Get-EzaInfo returns structured availability information.
  - Test-Eza returns a Boolean result and writes failure details
    to the warning stream.

Test-Eza checks basic executable and directory-listing functionality.
It does not validate every option used by the configured wrappers.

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

Functions and aliases are registered in the caller's scope. For the
normal profile loading sequence, this is the interactive profile scope.

Wrapper functions are registered only when eza is available during
profile initialization. The executable itself is resolved again when
a wrapper is invoked.

Existing commands are preserved unless they are identified as
pwsh-config-owned wrappers from this module.

The standard PowerShell ls alias is replaced only when it can be
identified as the built-in Microsoft.PowerShell.Management alias.

Internal initialization variables are removed after registration.
Wrapper closures retain the state they need.

LS_COLORS and EZA_COLORS are intentionally preserved.

Theme installation and color configuration belong to setup scripts.

#>

---------------------------------------------------------------------------

Internal state

---------------------------------------------------------------------------

$PwshConfigEzaMarker = 'pwsh-config:10-eza'

$PwshConfigEzaRegisteredWrappers = [System.Collections.Generic.List[string]]::new()

$PwshConfigEzaSkippedWrappers = [System.Collections.Generic.List[string]]::new()

$PwshConfigEzaRegistrationErrors = [System.Collections.Generic.List[string]]::new()

---------------------------------------------------------------------------

Diagnostics integration

---------------------------------------------------------------------------

Prefer the shared diagnostics implementation from 00-core.ps1.

Use a private scriptblock as the fallback instead of temporarily

defining a public diagnostic function. This avoids replacing or

removing a function owned by the shared runtime or the user.

$PwshConfigEzaDiagnostic = {
[CmdletBinding()]
param(
[Parameter(Mandatory)]
[ValidateSet('Loaded', 'Skipped', 'Warning', 'Error', 'Info')]
[string]$Status,

    [Parameter(Mandatory)]
    [AllowEmptyString()]
    [string]$Message
)

$DiagnosticCommand = Get-Command `
    -Name 'Write-PwshConfigDiagnostic' `
    -CommandType Function `
    -ErrorAction SilentlyContinue

if ($DiagnosticCommand) {
    & $DiagnosticCommand `
        -Module '10-eza' `
        -Status $Status `
        -Message $Message

    return
}

$FullMessage = 'pwsh-config [10-eza] {0}: {1}' -f
    $Status,
    $Message

switch ($Status) {
    'Warning' {
        Write-Warning `
            -Message $FullMessage `
            -WarningAction Continue
    }

    'Error' {
        Write-Error `
            -Message $FullMessage `
            -ErrorAction Continue
    }

    default {
        Write-Verbose -Message $FullMessage
    }
}

}.GetNewClosure()

---------------------------------------------------------------------------

Environment configuration

---------------------------------------------------------------------------

Preserve an explicitly configured EZA_CONFIG_DIR.

Otherwise, establish the shared .config/eza convention.

This module does not create the directory or modify persistent settings.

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
            & $PwshConfigEzaDiagnostic `
                -Status 'Warning' `
                -Message 'XDG_CONFIG_HOME is not an absolute path. Using the default configuration location.'
        }
    }

    if ([string]::IsNullOrWhiteSpace($PwshConfigEzaConfigRoot)) {
        if ([string]::IsNullOrWhiteSpace($HOME)) {
            throw 'The HOME environment variable is unavailable.'
        }

        $PwshConfigEzaConfigRoot = Join-Path `
            -Path $HOME `
            -ChildPath '.config'
    }

    $PwshConfigEzaConfigDirectory = Join-Path `
        -Path $PwshConfigEzaConfigRoot `
        -ChildPath 'eza'

    $env:EZA_CONFIG_DIR = $PwshConfigEzaConfigDirectory

    & $PwshConfigEzaDiagnostic `
        -Status 'Info' `
        -Message "Set EZA_CONFIG_DIR to '$PwshConfigEzaConfigDirectory'."
}
catch {
    & $PwshConfigEzaDiagnostic `
        -Status 'Warning' `
        -Message "Unable to configure EZA_CONFIG_DIR: $($_.Exception.Message)"
}

}
else {
& $PwshConfigEzaDiagnostic "-Status 'Info'"
-Message "Preserved existing EZA_CONFIG_DIR '$env:EZA_CONFIG_DIR'."
}

---------------------------------------------------------------------------

Internal executable helpers

---------------------------------------------------------------------------

Resolve eza dynamically rather than caching an ApplicationInfo object.

This allows changes to PATH to take effect without reloading the profile.

$PwshConfigEzaAvailabilityCheck = {
$null -ne (
Get-Command "-Name 'eza'"
-CommandType Application `
-ErrorAction SilentlyContinue |
Select-Object -First 1
)
}.GetNewClosure()

$PwshConfigEzaInvoker = {
param(
[Parameter()]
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

# Native non-zero exit codes must remain available through
# LASTEXITCODE without becoming terminating PowerShell errors.

$PSNativeCommandUseErrorActionPreference = $false

& $PwshConfigEzaCommand.Path @EzaArguments

}.GetNewClosure()

---------------------------------------------------------------------------

Directory-listing wrappers

---------------------------------------------------------------------------

$PwshConfigEzaAvailable = & $PwshConfigEzaAvailabilityCheck

if ($PwshConfigEzaAvailable) {
# A name is available when no Alias, Function, or Cmdlet owns it.
# Native applications are intentionally ignored.
#
# Existing functions are replaceable only when they carry this
# module's ownership marker.

$PwshConfigEzaNameFree = {
    param(
        [Parameter(Mandatory)]
        [string]$CommandName
    )

    $ExistingCommand = Get-Command `
        -Name $CommandName `
        -CommandType Alias, Function, Cmdlet `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    if (-not $ExistingCommand) {
        return $true
    }

    if ($ExistingCommand.CommandType -eq 'Function') {
        $ExistingDefinition = $ExistingCommand.ScriptBlock.ToString()

        if ($ExistingDefinition.Contains($PwshConfigEzaMarker)) {
            return $true
        }
    }

    return $false
}.GetNewClosure()

# Replace only the standard PowerShell ls alias.
#
# A user-defined alias pointing to Get-ChildItem is preserved unless
# it can be identified as the built-in Microsoft.PowerShell.Management
# alias.

$PwshConfigEzaLsAlias = Get-Alias `
    -Name 'ls' `
    -ErrorAction SilentlyContinue

$PwshConfigEzaLsAliasRemoved = $false

if (
    $PwshConfigEzaLsAlias -and
    $PwshConfigEzaLsAlias.Definition -eq 'Get-ChildItem' -and
    $PwshConfigEzaLsAlias.ModuleName -eq 'Microsoft.PowerShell.Management'
) {
    try {
        Remove-Item `
            -Path 'Alias:\ls' `
            -Force `
            -ErrorAction Stop

        $PwshConfigEzaLsAliasRemoved = $true
    }
    catch {
        & $PwshConfigEzaDiagnostic `
            -Status 'Warning' `
            -Message "Unable to replace the built-in 'ls' alias: $($_.Exception.Message)"
    }
}
elseif ($PwshConfigEzaLsAlias) {
    & $PwshConfigEzaDiagnostic `
        -Status 'Info' `
        -Message (
            "Preserved the existing 'ls' alias because it is not the built-in PowerShell alias. Definition: '{0}'." -f
            $PwshConfigEzaLsAlias.Definition
        )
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
    if (-not (& $PwshConfigEzaNameFree $PwshConfigEzaWrapperName)) {
        $PwshConfigEzaSkippedWrappers.Add($PwshConfigEzaWrapperName)
        continue
    }

    $PwshConfigEzaWrapperPrefix = [string[]]$PwshConfigEzaWrappers[$PwshConfigEzaWrapperName]

    try {
        # Capture the fixed arguments and executable resolver.
        # No PowerShell source-code interpolation is required.

        $PwshConfigEzaWrapper = {
            # pwsh-config:10-eza

            $PwshConfigEzaArguments = @($PwshConfigEzaWrapperPrefix) + @($args)

            & $PwshConfigEzaInvoker -EzaArguments $PwshConfigEzaArguments
        }.GetNewClosure()

        if ($null -eq $PwshConfigEzaWrapper) {
            throw 'Unable to create the eza wrapper closure.'
        }

        Set-Item `
            -Path "Function:\$PwshConfigEzaWrapperName" `
            -Value $PwshConfigEzaWrapper `
            -Force `
            -ErrorAction Stop

        $PwshConfigEzaRegisteredWrappers.Add($PwshConfigEzaWrapperName)
    }
    catch {
        $PwshConfigEzaRegistrationErrors.Add($PwshConfigEzaWrapperName)

        & $PwshConfigEzaDiagnostic `
            -Status 'Warning' `
            -Message (
                "Unable to register eza wrapper '{0}': {1}" -f
                $PwshConfigEzaWrapperName,
                $_.Exception.Message
            )

        # Restore the built-in alias if it was removed but its
        # replacement wrapper could not be registered.

        if (
            $PwshConfigEzaWrapperName -eq 'ls' -and
            $PwshConfigEzaLsAliasRemoved
        ) {
            Set-Alias `
                -Name 'ls' `
                -Value 'Get-ChildItem' `
                -Scope Local `
                -ErrorAction SilentlyContinue
        }
    }
}

if ($PwshConfigEzaRegisteredWrappers.Count -gt 0) {
    & $PwshConfigEzaDiagnostic `
        -Status 'Loaded' `
        -Message (
            'eza detected; registered {0} directory-listing wrappers: {1}.' -f
            $PwshConfigEzaRegisteredWrappers.Count,
            ($PwshConfigEzaRegisteredWrappers -join ', ')
        )
}
else {
    & $PwshConfigEzaDiagnostic `
        -Status 'Skipped' `
        -Message 'eza was detected, but no directory-listing wrappers could be registered.'
}

if ($PwshConfigEzaSkippedWrappers.Count -gt 0) {
    & $PwshConfigEzaDiagnostic `
        -Status 'Info' `
        -Message (
            'Preserved existing commands instead of registering wrappers: {0}.' -f
            ($PwshConfigEzaSkippedWrappers -join ', ')
        )
}

if ($PwshConfigEzaRegistrationErrors.Count -gt 0) {
    & $PwshConfigEzaDiagnostic `
        -Status 'Warning' `
        -Message (
            'Wrapper registration failed for: {0}.' -f
            ($PwshConfigEzaRegistrationErrors -join ', ')
        )
}

}
else {
& $PwshConfigEzaDiagnostic "-Status 'Skipped'"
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
        theme configuration state, and registered pwsh-config wrappers.

        The version is queried from the executable when available.
        A failed version check is reported separately from availability.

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
                & $PwshConfigEzaCommand.Path --version 2>&1 |
                    ForEach-Object { "$_" }
            )

            $PwshConfigEzaExitCode = $LASTEXITCODE

            if ($PwshConfigEzaExitCode -eq 0) {
                $PwshConfigEzaVersion = $PwshConfigEzaVersionOutput |
                    Where-Object {
                        $_ -match '(?i)\bv?\d+\.\d+(?:\.\d+)?\b'
                    } |
                    Select-Object -First 1
            }
        }
        catch {
            $PwshConfigEzaVersionCheckError = $_.Exception.Message
        }
    }

    # Identify module-owned wrappers. The legacy check supports
    # wrappers created by the previous version of this module, which
    # did not include an ownership marker.

    $PwshConfigEzaWrapperNames = @(
        'ls',
        'll',
        'la',
        'lt',
        'treeg',
        'llt',
        'lls',
        'lsd'
    )

    $PwshConfigEzaActiveWrappers = @(
        foreach ($WrapperName in $PwshConfigEzaWrapperNames) {
            $WrapperCommand = Get-Command `
                -Name $WrapperName `
                -CommandType Function `
                -ErrorAction SilentlyContinue

            if (-not $WrapperCommand) {
                continue
            }

            $WrapperDefinition = $WrapperCommand.ScriptBlock.ToString()

            if (
                $WrapperDefinition.Contains('pwsh-config:10-eza') -or
                (
                    $WrapperDefinition.Contains('Invoke-PwshConfigEza') -and
                    $WrapperDefinition.Contains('PwshConfigEzaWrapperPrefix')
                )
            ) {
                $WrapperName
            }
        }
    )

    [PSCustomObject]@{
        Available             = [bool]$PwshConfigEzaCommand
        Executable            = if ($PwshConfigEzaCommand) { $PwshConfigEzaCommand.Path } else { $null }
        Version               = $PwshConfigEzaVersion
        ExitCode              = $PwshConfigEzaExitCode
        VersionCheckError     = $PwshConfigEzaVersionCheckError
        ConfigDirectory       = $PwshConfigEzaConfigDirectory
        ConfigDirectoryExists = $PwshConfigEzaConfigExists
        ThemeFile             = $PwshConfigEzaThemeFile
        ThemeFileExists       = $PwshConfigEzaThemeExists
        Wrappers              = $PwshConfigEzaActiveWrappers
    }
}

}

Register the convenience alias only when the canonical command exists

and the alias name is not already occupied.

Local scope is intentional: the module is dot-sourced into the

interactive profile scope.

if (
(Get-Command -Name 'Get-EzaInfo' -CommandType Function -ErrorAction SilentlyContinue) -and
-not (Get-Command -Name 'eza-info' -ErrorAction SilentlyContinue)
) {
Set-Alias "-Name 'eza-info'"
-Value 'Get-EzaInfo' `
-Scope Local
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

        This test verifies basic executable functionality. It does
        not test every option used by the configured directory-listing
        wrappers.

    .OUTPUTS
        System.Boolean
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

        $null = & $PwshConfigEzaCommand.Path --version 2>&1

        if ($LASTEXITCODE -ne 0) {
            Write-Warning 'eza version check failed.'
            return $false
        }

        Write-Verbose 'Testing directory listing...'

        $null = & $PwshConfigEzaCommand.Path `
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

Local scope is intentional and matches Get-EzaInfo alias registration.

if (
(Get-Command -Name 'Test-Eza' -CommandType Function -ErrorAction SilentlyContinue) -and
-not (Get-Command -Name 'eza-test' -ErrorAction SilentlyContinue)
) {
Set-Alias "-Name 'eza-test'"
-Value 'Test-Eza' `
-Scope Local
}

---------------------------------------------------------------------------

Initialization summary

---------------------------------------------------------------------------

& $PwshConfigEzaDiagnostic "-Status 'Info'"
-Message 'eza integration initialization completed.'

---------------------------------------------------------------------------

Cleanup

---------------------------------------------------------------------------

Registered wrapper functions retain their own closure state.

Remove temporary initialization variables without touching the

registered functions, aliases, or the user's environment.

Remove-Variable -Name @(
'PwshConfigEzaMarker',
'PwshConfigEzaRegisteredWrappers',
'PwshConfigEzaSkippedWrappers',
'PwshConfigEzaRegistrationErrors',
'PwshConfigEzaDiagnostic',
'PwshConfigEzaConfigRoot',
'PwshConfigEzaConfigDirectory',
'PwshConfigEzaXdgRoot',
'PwshConfigEzaAvailabilityCheck',
'PwshConfigEzaInvoker',
'PwshConfigEzaAvailable',
'PwshConfigEzaNameFree',
'PwshConfigEzaLsAlias',
'PwshConfigEzaLsAliasRemoved',
'PwshConfigEzaWrappers',
'PwshConfigEzaWrapperName',
'PwshConfigEzaWrapperPrefix',
'PwshConfigEzaWrapper'
) -ErrorAction SilentlyContinue
