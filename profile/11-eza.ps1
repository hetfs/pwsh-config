#Requires -Version 7.0

<#
.SYNOPSIS
Configures optional eza integration for the PowerShell profile.

.DESCRIPTION
Configures the eza environment, registers optional directory-listing
wrappers, and provides commands for inspecting and testing eza.

The module is cross-platform and does not install, update, or download
eza. It does not create configuration directories or modify existing
user configuration files.

When eza is available, the module can register these listing functions:

    ls
    ll
    la
    lt
    treeg
    llt
    lls
    lsd

Existing user-owned commands are preserved. The standard PowerShell
ls alias is temporarily replaced only when it is the standard
Microsoft.PowerShell.Management alias. If wrapper registration fails,
the original alias is restored.

Get-EzaInfo reports eza availability, configuration paths, wrappers
owned by this module, and commands preserved because their names are
already in use.

Test-Eza performs a version check and a basic listing of the current
directory.

.NOTES
Load order:
This module expects the core diagnostic function
Write-PwshConfigDiagnostic to be available when the core module
has loaded. A temporary severity-aware fallback is provided for
isolated execution.

Scope:
    Dot-source this file from the top-level profile:

        . ./10-eza.ps1

    Functions are defined in the caller's scope. Convenience aliases
    are registered in global scope.

    Sourcing this file from inside a function or temporary child scope
    can leave global aliases pointing to functions that are no longer
    available.

Ownership:
    The marker 'pwsh-config:10-eza' identifies functions owned by this
    module. Existing commands without this marker are preserved.

    Test-PwshConfigEzaAvailable and Invoke-PwshConfigEza are reserved
    internal helper names. They are redefined on each load.

    Keep the marker variable, marker comments in owned functions and
    scriptblocks, and the literal marker in Get-EzaInfo synchronized.

Environment:
    An explicitly configured EZA_CONFIG_DIR is preserved.

    Otherwise, the module uses an absolute XDG_CONFIG_HOME when
    available, or falls back to $HOME/.config/eza.

    The configuration directory is not created during profile startup.
    The configuration setup script
    scripts/config-tools/eza-config.ps1 owns directory creation.
    If the directory does not exist, eza can use its built-in defaults.

    Existing LS_COLORS and EZA_COLORS values are not modified.

Native commands:
    Listing wrappers preserve the caller's
    PSNativeCommandUseErrorActionPreference setting. Diagnostic
    functions temporarily disable native-command error preference
    handling in their own local scope when they need to inspect
    native exit codes.

Requirements:
    PowerShell 7.0 or later.
    eza is optional and must be installed separately.

Platform support:
    Windows, Linux, and macOS.

#>

---------------------------------------------------------------------------

Diagnostic support

---------------------------------------------------------------------------

$EzaCreatedDiagnosticShim = $false

if (-not (Get-Command "-Name 'Write-PwshConfigDiagnostic'"
-CommandType Function `
-ErrorAction SilentlyContinue)) {

function Write-PwshConfigDiagnostic {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Loaded', 'Skipped', 'Warning', 'Error', 'Info')]
        [string]$Status,

        [Parameter(Mandatory)]
        [string]$Module,

        [AllowEmptyString()]
        [string]$Message
    )

    $Prefix = "pwsh-config [$Module] $Status"

    $DiagnosticMessage = if (
        [string]::IsNullOrWhiteSpace($Message)
    ) {
        $Prefix
    }
    else {
        "${Prefix}: $Message"
    }

    switch ($Status) {
        'Warning' {
            Write-Warning `
                -Message $DiagnosticMessage `
                -WarningAction Continue
        }

        'Error' {
            Write-Error `
                -Message $DiagnosticMessage `
                -ErrorAction Continue
        }

        default {
            Write-Verbose -Message $DiagnosticMessage
        }
    }
}

$EzaCreatedDiagnosticShim = $true

}

---------------------------------------------------------------------------

Internal state

---------------------------------------------------------------------------

$EzaMarker = 'pwsh-config:10-eza'

$EzaSkipped = [System.Collections.Generic.List[string]]::new()
$EzaFailed = [System.Collections.Generic.List[string]]::new()

$EzaRegistered = 0
$EzaLsRegistered = $false
$EzaSavedLsAlias = $null

---------------------------------------------------------------------------

Environment configuration

---------------------------------------------------------------------------

try {
if ([string]::IsNullOrWhiteSpace($env:EZA_CONFIG_DIR)) {
$EzaConfigRoot = $null

    if (-not [string]::IsNullOrWhiteSpace($env:XDG_CONFIG_HOME)) {
        if ([System.IO.Path]::IsPathFullyQualified(
            $env:XDG_CONFIG_HOME
        )) {
            $EzaConfigRoot = $env:XDG_CONFIG_HOME
        }
        else {
            Write-PwshConfigDiagnostic `
                -Module '10-eza' `
                -Status 'Warning' `
                -Message 'XDG_CONFIG_HOME is not an absolute path. Falling back to the user configuration directory.'
        }
    }

    if ([string]::IsNullOrWhiteSpace($EzaConfigRoot)) {
        if (-not [string]::IsNullOrWhiteSpace($HOME)) {
            $EzaConfigRoot = Join-Path `
                -Path $HOME `
                -ChildPath '.config'
        }
    }

    if ([string]::IsNullOrWhiteSpace($EzaConfigRoot)) {
        Write-PwshConfigDiagnostic `
            -Module '10-eza' `
            -Status 'Warning' `
            -Message 'Unable to determine a configuration root. EZA_CONFIG_DIR was not configured.'
    }
    else {
        $env:EZA_CONFIG_DIR = Join-Path `
            -Path $EzaConfigRoot `
            -ChildPath 'eza'
    }
}

}
catch {
Write-PwshConfigDiagnostic "-Module '10-eza'"
-Status 'Warning' `
-Message "Unable to configure EZA_CONFIG_DIR: $($_.Exception.Message)"
}

---------------------------------------------------------------------------

Internal command helpers

---------------------------------------------------------------------------

function Test-PwshConfigEzaAvailable {
<#
.SYNOPSIS
Checks whether the eza application is available.
#>

# pwsh-config:10-eza

[CmdletBinding()]
param()

return [bool](
    Get-Command `
        -Name 'eza' `
        -CommandType Application `
        -ErrorAction SilentlyContinue
)

}

function Invoke-PwshConfigEza {
<#
.SYNOPSIS
Invokes the eza application with the supplied arguments.
#>

# pwsh-config:10-eza

[CmdletBinding()]
param(
    [Parameter(
        Position = 0,
        ValueFromRemainingArguments
    )]
    [AllowEmptyCollection()]
    [object[]]$EzaArguments = @()
)

$EzaCommand = Get-Command `
    -Name 'eza' `
    -CommandType Application `
    -ErrorAction SilentlyContinue

if (-not $EzaCommand) {
    throw 'The eza executable is not available on PATH.'
}

& $EzaCommand.Source @EzaArguments

}

---------------------------------------------------------------------------

Command ownership

---------------------------------------------------------------------------

$EzaNameFree = {
param(
[Parameter(Mandatory)]
[string]$CommandName,

    [AllowEmptyString()]
    [string]$OwnAliasTarget
)

$ExistingCommand = Get-Command `
    -Name $CommandName `
    -CommandType Alias, Function, Cmdlet `
    -ErrorAction SilentlyContinue |
    Select-Object -First 1

if (-not $ExistingCommand) {
    return $true
}

if (
    $ExistingCommand.CommandType -eq 'Function' -and
    ([string]$ExistingCommand.Definition).Contains($EzaMarker)
) {
    return $true
}

if (
    -not [string]::IsNullOrWhiteSpace($OwnAliasTarget) -and
    $ExistingCommand.CommandType -eq 'Alias' -and
    $ExistingCommand.Definition -eq $OwnAliasTarget
) {
    return $true
}

return $false

}.GetNewClosure()

---------------------------------------------------------------------------

Listing wrappers

---------------------------------------------------------------------------

$EzaWrappers = [ordered]@{
ls    = @()
ll    = @('-l', '--icons=auto')
la    = @('-la', '--icons=auto')
lt    = @('--tree', '--level=2')
treeg = @('--tree', '--git-ignore', '--level=3')
llt   = @('-l', '--tree', '--level=2')
lls   = @('-l', '--sort=size')
lsd   = @('--only-dirs')
}

if (Test-PwshConfigEzaAvailable) {
# Preserve only the standard PowerShell ls alias. A user-defined
# alias or function must not be removed.
$EzaLsAlias = Get-Alias "-Name 'ls'"
-ErrorAction SilentlyContinue

if (
    $EzaLsAlias -and
    $EzaLsAlias.Definition -eq 'Get-ChildItem' -and
    $EzaLsAlias.ModuleName -eq 'Microsoft.PowerShell.Management'
) {
    $EzaSavedLsAlias = [PSCustomObject]@{
        Definition = $EzaLsAlias.Definition
        Options    = $EzaLsAlias.Options
    }

    try {
        Remove-Item `
            -Path 'Alias:\ls' `
            -Force `
            -ErrorAction Stop
    }
    catch {
        $EzaSavedLsAlias = $null

        Write-PwshConfigDiagnostic `
            -Module '10-eza' `
            -Status 'Warning' `
            -Message "Unable to remove the standard 'ls' alias. The eza ls wrapper will not replace it: $($_.Exception.Message)"
    }
}

foreach ($EzaWrapperName in $EzaWrappers.Keys) {
    if (-not (& $EzaNameFree $EzaWrapperName '')) {
        $EzaSkipped.Add($EzaWrapperName)
        continue
    }

    try {
        $EzaPrefix = @($EzaWrappers[$EzaWrapperName])

        $EzaWrapperBlock = {
            # pwsh-config:10-eza

            $EzaArguments = @($EzaPrefix) + @($args)

            Invoke-PwshConfigEza @EzaArguments
        }.GetNewClosure()

        Set-Item `
            -Path "Function:\$EzaWrapperName" `
            -Value $EzaWrapperBlock `
            -ErrorAction Stop

        $EzaRegistered++

        if ($EzaWrapperName -eq 'ls') {
            $EzaLsRegistered = $true
        }
    }
    catch {
        $EzaFailed.Add($EzaWrapperName)

        Write-PwshConfigDiagnostic `
            -Module '10-eza' `
            -Status 'Warning' `
            -Message "Unable to register wrapper '$EzaWrapperName': $($_.Exception.Message)"
    }
}

# Restore the standard alias if its replacement was unsuccessful.
if ($EzaSavedLsAlias -and -not $EzaLsRegistered) {
    try {
        Set-Alias `
            -Name 'ls' `
            -Value $EzaSavedLsAlias.Definition `
            -Option $EzaSavedLsAlias.Options `
            -Scope Global `
            -Force `
            -ErrorAction Stop

        Write-PwshConfigDiagnostic `
            -Module '10-eza' `
            -Status 'Info' `
            -Message "Restored the standard 'ls' alias because its eza wrapper was not registered."
    }
    catch {
        $EzaFailed.Add('ls-alias-restoration')

        Write-PwshConfigDiagnostic `
            -Module '10-eza' `
            -Status 'Error' `
            -Message "Unable to restore the standard 'ls' alias: $($_.Exception.Message)"
    }
}

Write-PwshConfigDiagnostic `
    -Module '10-eza' `
    -Status 'Loaded' `
    -Message "eza detected; $EzaRegistered of $($EzaWrappers.Count) listing wrappers registered ($($EzaSkipped.Count) skipped, $($EzaFailed.Count) failed)."

}
else {
Write-PwshConfigDiagnostic "-Module '10-eza'"
-Status 'Skipped' `
-Message 'eza was not found on PATH. Listing wrappers were not registered.'
}

---------------------------------------------------------------------------

Get-EzaInfo

---------------------------------------------------------------------------

if (& $EzaNameFree 'Get-EzaInfo' '') {
function Get-EzaInfo {
<#
.SYNOPSIS
Displays eza availability and configuration information.

    .DESCRIPTION
        Reports the eza executable, version, configuration directory,
        theme-file status, wrappers owned by pwsh-config, and existing
        commands preserved because their names are already in use.

    .EXAMPLE
        Get-EzaInfo

    .EXAMPLE
        Get-EzaInfo | Format-List *

    .EXAMPLE
        Get-EzaInfo | ConvertTo-Json -Depth 4

    .OUTPUTS
        PSCustomObject
    #>

    # pwsh-config:10-eza

    [CmdletBinding()]
    param()

    $EzaCommand = Get-Command `
        -Name 'eza' `
        -CommandType Application `
        -ErrorAction SilentlyContinue

    $ConfigDirectory = $env:EZA_CONFIG_DIR

    $ConfigDirectoryExists = (
        -not [string]::IsNullOrWhiteSpace($ConfigDirectory) -and
        (Test-Path -LiteralPath $ConfigDirectory -PathType Container)
    )

    # eza reads its optional theme configuration from theme.yml
    # in its configuration directory.
    $ThemeFile = if (
        -not [string]::IsNullOrWhiteSpace($ConfigDirectory)
    ) {
        Join-Path -Path $ConfigDirectory -ChildPath 'theme.yml'
    }
    else {
        $null
    }

    $ThemeFileExists = (
        -not [string]::IsNullOrWhiteSpace($ThemeFile) -and
        (Test-Path -LiteralPath $ThemeFile -PathType Leaf)
    )

    $Version = $null
    $VersionError = $null

    if ($EzaCommand) {
        try {
            # Inspect the native exit code without changing the
            # caller's preference outside this function.
            $PSNativeCommandUseErrorActionPreference = $false

            $VersionOutput = @(
                & $EzaCommand.Source --version 2>&1 |
                    ForEach-Object { "$_" }
            )

            $VersionExitCode = $LASTEXITCODE

            if ($VersionExitCode -eq 0) {
                $VersionLine = $VersionOutput |
                    Where-Object {
                        $_ -match '(?i)\beza\b'
                    } |
                    Select-Object -First 1

                if ($VersionLine) {
                    $Version = $VersionLine.Trim()
                }
                else {
                    $Version = $VersionOutput -join ' '
                }
            }
            else {
                $VersionError = "eza --version exited with code $VersionExitCode."
            }
        }
        catch {
            $VersionError = $_.Exception.Message
        }
    }

    $WrapperNames = @(
        'ls'
        'll'
        'la'
        'lt'
        'treeg'
        'llt'
        'lls'
        'lsd'
    )

    $OwnedWrappers = @(
        foreach ($WrapperName in $WrapperNames) {
            $WrapperCommand = Get-Command `
                -Name $WrapperName `
                -CommandType Function `
                -ErrorAction SilentlyContinue |
                Select-Object -First 1

            if (
                $WrapperCommand -and
                ([string]$WrapperCommand.Definition).Contains(
                    'pwsh-config:10-eza'
                )
            ) {
                $WrapperName
            }
        }
    )

    $PreservedCommands = @(
        foreach ($WrapperName in $WrapperNames) {
            $ExistingCommand = Get-Command `
                -Name $WrapperName `
                -CommandType Alias, Function, Cmdlet `
                -ErrorAction SilentlyContinue |
                Select-Object -First 1

            if (-not $ExistingCommand) {
                continue
            }

            $IsOwnedFunction = (
                $ExistingCommand.CommandType -eq 'Function' -and
                ([string]$ExistingCommand.Definition).Contains(
                    'pwsh-config:10-eza'
                )
            )

            if (-not $IsOwnedFunction) {
                [PSCustomObject]@{
                    Name        = $WrapperName
                    CommandType = [string]$ExistingCommand.CommandType
                    Definition  = [string]$ExistingCommand.Definition
                }
            }
        }
    )

    [PSCustomObject]@{
        Available            = [bool]$EzaCommand
        Executable           = if ($EzaCommand) {
            $EzaCommand.Source
        }
        else {
            $null
        }
        Version              = $Version
        VersionError         = $VersionError
        ConfigDirectory      = $ConfigDirectory
        ConfigDirectoryExists = $ConfigDirectoryExists
        ThemeFile            = $ThemeFile
        ThemeFileExists      = $ThemeFileExists
        Wrappers             = $OwnedWrappers
        PreservedCommands    = $PreservedCommands
    }
}

}
else {
$EzaSkipped.Add('Get-EzaInfo')

Write-PwshConfigDiagnostic `
    -Module '10-eza' `
    -Status 'Skipped' `
    -Message "Get-EzaInfo was not registered because its name is already in use."

}

---------------------------------------------------------------------------

Test-Eza

---------------------------------------------------------------------------

if (& $EzaNameFree 'Test-Eza' '') {
function Test-Eza {
<#
.SYNOPSIS
Runs a basic eza availability and execution test.

    .DESCRIPTION
        Checks whether eza is available, runs its version command,
        and performs a minimal directory listing of the current
        directory (.). The function returns true only when both
        commands complete successfully.

        This smoke test does not validate every wrapper option,
        theme setting, configuration file, or terminal rendering
        feature.

    .EXAMPLE
        Test-Eza

    .EXAMPLE
        if (Test-Eza) {
            'eza is available and working.'
        }

    .OUTPUTS
        System.Boolean
    #>

    # pwsh-config:10-eza

    [CmdletBinding()]
    param()

    $EzaCommand = Get-Command `
        -Name 'eza' `
        -CommandType Application `
        -ErrorAction SilentlyContinue

    if (-not $EzaCommand) {
        Write-Warning 'eza is not available on PATH.'
        return $false
    }

    try {
        # Native exit codes are checked explicitly below.
        # This assignment is local to this function.
        $PSNativeCommandUseErrorActionPreference = $false

        Write-Verbose 'Checking eza version...'

        $null = & $EzaCommand.Source --version 2>&1

        if ($LASTEXITCODE -ne 0) {
            Write-Warning "eza --version failed with exit code $LASTEXITCODE."
            return $false
        }

        Write-Verbose 'Checking eza directory listing...'

        $null = & $EzaCommand.Source `
            --color=never `
            --icons=never `
            . 2>&1

        if ($LASTEXITCODE -ne 0) {
            Write-Warning "eza directory listing failed with exit code $LASTEXITCODE."
            return $false
        }

        Write-Verbose 'eza smoke test passed.'
        return $true
    }
    catch {
        Write-Warning "eza smoke test failed: $($_.Exception.Message)"
        return $false
    }
}

}
else {
$EzaSkipped.Add('Test-Eza')

Write-PwshConfigDiagnostic `
    -Module '10-eza' `
    -Status 'Skipped' `
    -Message "Test-Eza was not registered because its name is already in use."

}

---------------------------------------------------------------------------

Convenience aliases

---------------------------------------------------------------------------

if (& $EzaNameFree 'eza-info' 'Get-EzaInfo') {
try {
Set-Alias "-Name 'eza-info'"
-Value 'Get-EzaInfo' "-Scope Global"
-Force `
-ErrorAction Stop
}
catch {
$EzaFailed.Add('eza-info')

    Write-PwshConfigDiagnostic `
        -Module '10-eza' `
        -Status 'Warning' `
        -Message "Unable to register alias 'eza-info': $($_.Exception.Message)"
}

}
else {
$EzaSkipped.Add('eza-info')

Write-PwshConfigDiagnostic `
    -Module '10-eza' `
    -Status 'Skipped' `
    -Message "Alias 'eza-info' was not registered because its name is already in use."

}

if (& $EzaNameFree 'eza-test' 'Test-Eza') {
try {
Set-Alias "-Name 'eza-test'"
-Value 'Test-Eza' "-Scope Global"
-Force `
-ErrorAction Stop
}
catch {
$EzaFailed.Add('eza-test')

    Write-PwshConfigDiagnostic `
        -Module '10-eza' `
        -Status 'Warning' `
        -Message "Unable to register alias 'eza-test': $($_.Exception.Message)"
}

}
else {
$EzaSkipped.Add('eza-test')

Write-PwshConfigDiagnostic `
    -Module '10-eza' `
    -Status 'Skipped' `
    -Message "Alias 'eza-test' was not registered because its name is already in use."

}

---------------------------------------------------------------------------

Final diagnostics

---------------------------------------------------------------------------

if ($EzaSkipped.Count -gt 0 -or $EzaFailed.Count -gt 0) {
Write-PwshConfigDiagnostic "-Module '10-eza'"
-Status 'Info' `
-Message "Skipped: $($EzaSkipped -join ', '). Failed: $($EzaFailed -join ', ')."
}

---------------------------------------------------------------------------

Cleanup

---------------------------------------------------------------------------

Remove-Variable "-Name @( 'EzaMarker' 'EzaSkipped' 'EzaFailed' 'EzaRegistered' 'EzaLsRegistered' 'EzaSavedLsAlias' 'EzaConfigRoot' 'EzaLsAlias' 'EzaWrappers' 'EzaWrapperName' 'EzaPrefix' 'EzaWrapperBlock' 'EzaArguments' 'EzaNameFree' 'EzaCreatedDiagnosticShim' )"
-ErrorAction SilentlyContinue

if ($EzaCreatedDiagnosticShim) {
Remove-Item "-Path 'Function:\Write-PwshConfigDiagnostic'"
-ErrorAction SilentlyContinue
}
