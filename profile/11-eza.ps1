#Requires -Version 7.0

<#
.SYNOPSIS
    Configures optional eza integration for the PowerShell profile.

.DESCRIPTION
    Configures the eza environment, registers optional directory-listing
    wrappers, and provides commands for inspecting and testing eza.

    Supports Windows, Linux, and macOS.

    The module does not install, update, or download eza. It does not
    create configuration directories or modify existing user files.

    Existing user-owned commands are preserved. The standard PowerShell
    ls alias is replaced only when it is the standard
    Microsoft.PowerShell.Management alias.

    If wrapper registration fails, the original ls alias is restored.

    Get-EzaInfo reports eza availability, configuration paths, wrappers
    owned by this module, and commands preserved because their names
    are already in use.

    Test-Eza performs a version check and a basic directory listing.

.NOTES
    Load order:
    Uses Write-PwshConfigDiagnostic when available. Otherwise,
    diagnostics fall back to Write-Verbose and Write-Warning.

    Ownership:
    The marker 'pwsh-config:11-eza' identifies functions owned by
    this module.

    Environment:
    An explicitly configured EZA_CONFIG_DIR is preserved.

    Otherwise, an absolute XDG_CONFIG_HOME is used when available.
    The fallback is $HOME/.config/eza.

    Configuration directories are not created during profile startup.

    Existing LS_COLORS and EZA_COLORS values are not modified.

    Requirements:
    PowerShell 7.0 or later.
    eza is optional and must be installed separately.
#>

# ---------------------------------------------------------------------------
# Module identity
# ---------------------------------------------------------------------------

$EzaMarker = 'pwsh-config:11-eza'
$EzaModuleName = '11-eza'

# ---------------------------------------------------------------------------
# Diagnostics integration
# ---------------------------------------------------------------------------

$EzaDiagnosticCommand = Get-Command `
    -Name 'Write-PwshConfigDiagnostic' `
    -CommandType Function `
    -ErrorAction SilentlyContinue |
    Select-Object -First 1

$EzaDiagnosticAvailable = $null -ne $EzaDiagnosticCommand

$EzaWriteDiagnostic = {
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Loaded', 'Skipped', 'Warning', 'Error', 'Info')]
        [string]$Status,

        [Parameter(Mandatory)]
        [string]$Message
    )

    if ($EzaDiagnosticAvailable) {
        Write-PwshConfigDiagnostic `
            -Module $EzaModuleName `
            -Status $Status `
            -Message $Message

        return
    }

    $DiagnosticMessage = "pwsh-config [$EzaModuleName] ${Status}: $Message"

    switch ($Status) {
        'Warning' {
            Write-Warning -Message $DiagnosticMessage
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
}.GetNewClosure()

# ---------------------------------------------------------------------------
# Internal state
# ---------------------------------------------------------------------------

$EzaSkipped = [System.Collections.Generic.List[string]]::new()
$EzaFailed = [System.Collections.Generic.List[string]]::new()

$EzaRegistered = 0
$EzaLsRegistered = $false
$EzaSavedLsAlias = $null

# ---------------------------------------------------------------------------
# Environment configuration
# ---------------------------------------------------------------------------

try {
    if ([string]::IsNullOrWhiteSpace($env:EZA_CONFIG_DIR)) {
        $EzaConfigRoot = $null

        if (-not [string]::IsNullOrWhiteSpace($env:XDG_CONFIG_HOME)) {
            if (
                [System.IO.Path]::IsPathFullyQualified(
                    $env:XDG_CONFIG_HOME
                )
            ) {
                $EzaConfigRoot = $env:XDG_CONFIG_HOME
            }
            else {
                & $EzaWriteDiagnostic `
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
            & $EzaWriteDiagnostic `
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
    & $EzaWriteDiagnostic `
        -Status 'Warning' `
        -Message "Unable to configure EZA_CONFIG_DIR: $($_.Exception.Message)"
}

# ---------------------------------------------------------------------------
# Internal executable invocation
# ---------------------------------------------------------------------------

$EzaInvoker = {
    param(
        [Parameter(Position = 0)]
        [AllowEmptyCollection()]
        [object[]]$Arguments = @()
    )

    $EzaCommand = Get-Command `
        -Name 'eza' `
        -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    if (-not $EzaCommand) {
        throw 'The eza executable is not available on PATH.'
    }

    & $EzaCommand.Path @Arguments
}.GetNewClosure()

# ---------------------------------------------------------------------------
# Command ownership
# ---------------------------------------------------------------------------

$EzaNameFree = {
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
                $_.CommandType -in @(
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
        if (
            $ExistingCommand.CommandType -ne 'Function' -or
            -not ([string]$ExistingCommand.Definition).Contains($EzaMarker)
        ) {
            return $false
        }
    }

    return $true
}.GetNewClosure()

$EzaAliasFree = {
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
                $_.CommandType -in @(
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
        if (
            $ExistingCommand.CommandType -ne 'Alias' -or
            $ExistingCommand.Description -ne $EzaMarker
        ) {
            return $false
        }
    }

    return $true
}.GetNewClosure()

# ---------------------------------------------------------------------------
# Listing wrappers
# ---------------------------------------------------------------------------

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

$EzaCommand = Get-Command `
    -Name 'eza' `
    -CommandType Application `
    -ErrorAction SilentlyContinue |
    Select-Object -First 1

if ($EzaCommand) {
    # Replace only the standard PowerShell ls alias.
    # Do not remove user-defined aliases or other commands.

    $EzaLsCommands = @(
        Get-Command `
            -Name 'ls' `
            -All `
            -ErrorAction SilentlyContinue
    )

    $EzaStandardLsAliases = @(
        $EzaLsCommands |
            Where-Object {
                $_.CommandType -eq 'Alias' -and
                $_.Definition -eq 'Get-ChildItem' -and
                $_.ModuleName -eq 'Microsoft.PowerShell.Management'
            }
    )

    if (
        $EzaStandardLsAliases.Count -eq 1 -and
        $EzaLsCommands.Count -eq 1
    ) {
        $EzaLsAlias = $EzaStandardLsAliases[0]

        $EzaSavedLsAlias = [PSCustomObject]@{
            Definition  = $EzaLsAlias.Definition
            Options     = $EzaLsAlias.Options
            Description = $EzaLsAlias.Description
        }

        try {
            Remove-Item `
                -Path 'Alias:\ls' `
                -Force `
                -ErrorAction Stop
        }
        catch {
            $EzaSavedLsAlias = $null

            & $EzaWriteDiagnostic `
                -Status 'Warning' `
                -Message "Unable to remove the standard 'ls' alias. The eza ls wrapper will not replace it: $($_.Exception.Message)"
        }
    }

    foreach ($EzaWrapperName in $EzaWrappers.Keys) {
        if (-not (& $EzaNameFree $EzaWrapperName)) {
            $EzaSkipped.Add($EzaWrapperName)
            continue
        }

        try {
            $EzaPrefix = @($EzaWrappers[$EzaWrapperName])

            $EzaWrapperBlock = {
                # pwsh-config:11-eza

                $EzaArguments = @($EzaPrefix) + @($args)

                & $EzaInvoker -Arguments $EzaArguments
            }.GetNewClosure()

            Set-Item `
                -Path "Function:\$EzaWrapperName" `
                -Value $EzaWrapperBlock `
                -Force `
                -ErrorAction Stop

            $EzaRegistered++

            if ($EzaWrapperName -eq 'ls') {
                $EzaLsRegistered = $true
            }
        }
        catch {
            $EzaFailed.Add($EzaWrapperName)

            & $EzaWriteDiagnostic `
                -Status 'Warning' `
                -Message "Unable to register wrapper '$EzaWrapperName': $($_.Exception.Message)"
        }
    }

    # Restore the standard alias if its replacement failed.

    if ($EzaSavedLsAlias -and -not $EzaLsRegistered) {
        try {
            Set-Alias `
                -Name 'ls' `
                -Value $EzaSavedLsAlias.Definition `
                -Option $EzaSavedLsAlias.Options `
                -Description $EzaSavedLsAlias.Description `
                -Scope Local `
                -Force `
                -ErrorAction Stop

            & $EzaWriteDiagnostic `
                -Status 'Info' `
                -Message "Restored the standard 'ls' alias because its eza wrapper was not registered."
        }
        catch {
            $EzaFailed.Add('ls-alias-restoration')

            & $EzaWriteDiagnostic `
                -Status 'Error' `
                -Message "Unable to restore the standard 'ls' alias: $($_.Exception.Message)"
        }
    }

    & $EzaWriteDiagnostic `
        -Status 'Loaded' `
        -Message "eza detected; $EzaRegistered of $($EzaWrappers.Count) listing wrappers registered ($($EzaSkipped.Count) skipped, $($EzaFailed.Count) failed)."
}
else {
    & $EzaWriteDiagnostic `
        -Status 'Skipped' `
        -Message 'eza was not found on PATH. Listing wrappers were not registered.'
}

# ---------------------------------------------------------------------------
# Get-EzaInfo
# ---------------------------------------------------------------------------

if (& $EzaNameFree 'Get-EzaInfo') {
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

        # pwsh-config:11-eza

        [CmdletBinding()]
        [OutputType([PSCustomObject])]
        param()

        $EzaCommand = Get-Command `
            -Name 'eza' `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        $ConfigDirectory = $env:EZA_CONFIG_DIR

        $ConfigDirectoryExists = (
            -not [string]::IsNullOrWhiteSpace($ConfigDirectory) -and
            (Test-Path -LiteralPath $ConfigDirectory -PathType Container)
        )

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
        $VersionExitCode = $null

        if ($EzaCommand) {
            try {
                $PSNativeCommandUseErrorActionPreference = $false

                $VersionOutput = @(
                    & $EzaCommand.Path --version 2>&1 |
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
                        'pwsh-config:11-eza'
                    )
                ) {
                    $WrapperName
                }
            }
        )

        $PreservedCommands = @(
            foreach ($WrapperName in $WrapperNames) {
                $ExistingCommands = @(
                    Get-Command `
                        -Name $WrapperName `
                        -All `
                        -ErrorAction SilentlyContinue |
                        Where-Object {
                            $_.CommandType -in @(
                                'Alias',
                                'Function',
                                'Cmdlet',
                                'ExternalScript',
                                'Filter',
                                'Configuration'
                            )
                        }
                )

                foreach ($ExistingCommand in $ExistingCommands) {
                    $IsOwnedFunction = (
                        $ExistingCommand.CommandType -eq 'Function' -and
                        ([string]$ExistingCommand.Definition).Contains(
                            'pwsh-config:11-eza'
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
            }
        )

        [PSCustomObject]@{
            Available             = [bool]$EzaCommand
            Executable            = if ($EzaCommand) {
                $EzaCommand.Path
            }
            else {
                $null
            }
            Version               = $Version
            VersionExitCode       = $VersionExitCode
            VersionError          = $VersionError
            ConfigDirectory       = $ConfigDirectory
            ConfigDirectoryExists = $ConfigDirectoryExists
            ThemeFile             = $ThemeFile
            ThemeFileExists       = $ThemeFileExists
            Wrappers              = $OwnedWrappers
            PreservedCommands     = $PreservedCommands
        }
    }
}
else {
    $EzaSkipped.Add('Get-EzaInfo')

    & $EzaWriteDiagnostic `
        -Status 'Skipped' `
        -Message 'Get-EzaInfo was not registered because its name is already in use.'
}

# ---------------------------------------------------------------------------
# Test-Eza
# ---------------------------------------------------------------------------

if (& $EzaNameFree 'Test-Eza') {
    function Test-Eza {
        <#
        .SYNOPSIS
            Runs a basic eza availability and execution test.

        .DESCRIPTION
            Checks whether eza is available, runs its version command,
            and performs a minimal directory listing of the current
            directory.

            Returns true only when both commands succeed.

            This smoke test does not validate every wrapper option,
            theme setting, configuration file, or terminal feature.

        .EXAMPLE
            Test-Eza

        .EXAMPLE
            if (Test-Eza) {
                'eza is available and working.'
            }

        .OUTPUTS
            System.Boolean
        #>

        # pwsh-config:11-eza

        [CmdletBinding()]
        [OutputType([bool])]
        param()

        $EzaCommand = Get-Command `
            -Name 'eza' `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if (-not $EzaCommand) {
            Write-Warning 'eza is not available on PATH.'
            return $false
        }

        try {
            $PSNativeCommandUseErrorActionPreference = $false

            Write-Verbose 'Checking eza version...'

            $null = & $EzaCommand.Path --version 2>&1
            $EzaVersionExitCode = $LASTEXITCODE

            if ($EzaVersionExitCode -ne 0) {
                Write-Warning "eza --version failed with exit code $EzaVersionExitCode."
                return $false
            }

            Write-Verbose 'Checking eza directory listing...'

            $null = & $EzaCommand.Path `
                --color=never `
                --icons=never `
                . 2>&1

            $EzaListingExitCode = $LASTEXITCODE

            if ($EzaListingExitCode -ne 0) {
                Write-Warning "eza directory listing failed with exit code $EzaListingExitCode."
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

    & $EzaWriteDiagnostic `
        -Status 'Skipped' `
        -Message 'Test-Eza was not registered because its name is already in use.'
}

# ---------------------------------------------------------------------------
# Convenience aliases
# ---------------------------------------------------------------------------

if (
    (& $EzaNameFree 'Get-EzaInfo') -and
    (Get-Command -Name 'Get-EzaInfo' -CommandType Function -ErrorAction SilentlyContinue)
) {
    if (& $EzaAliasFree 'eza-info') {
        try {
            Set-Alias `
                -Name 'eza-info' `
                -Value 'Get-EzaInfo' `
                -Scope Global `
                -Description $EzaMarker `
                -Force `
                -ErrorAction Stop
        }
        catch {
            $EzaFailed.Add('eza-info')

            & $EzaWriteDiagnostic `
                -Status 'Warning' `
                -Message "Unable to register alias 'eza-info': $($_.Exception.Message)"
        }
    }
    else {
        $EzaSkipped.Add('eza-info')

        & $EzaWriteDiagnostic `
            -Status 'Skipped' `
            -Message "Alias 'eza-info' was not registered because its name is already in use."
    }
}
else {
    $EzaSkipped.Add('eza-info')

    & $EzaWriteDiagnostic `
        -Status 'Skipped' `
        -Message "Alias 'eza-info' was not registered because Get-EzaInfo is unavailable or not owned by this module."
}

if (
    (& $EzaNameFree 'Test-Eza') -and
    (Get-Command -Name 'Test-Eza' -CommandType Function -ErrorAction SilentlyContinue)
) {
    if (& $EzaAliasFree 'eza-test') {
        try {
            Set-Alias `
                -Name 'eza-test' `
                -Value 'Test-Eza' `
                -Scope Global `
                -Description $EzaMarker `
                -Force `
                -ErrorAction Stop
        }
        catch {
            $EzaFailed.Add('eza-test')

            & $EzaWriteDiagnostic `
                -Status 'Warning' `
                -Message "Unable to register alias 'eza-test': $($_.Exception.Message)"
        }
    }
    else {
        $EzaSkipped.Add('eza-test')

        & $EzaWriteDiagnostic `
            -Status 'Skipped' `
            -Message "Alias 'eza-test' was not registered because its name is already in use."
    }
}
else {
    $EzaSkipped.Add('eza-test')

    & $EzaWriteDiagnostic `
        -Status 'Skipped' `
        -Message "Alias 'eza-test' was not registered because Test-Eza is unavailable or not owned by this module."
}

# ---------------------------------------------------------------------------
# Final diagnostics
# ---------------------------------------------------------------------------

if ($EzaSkipped.Count -gt 0 -or $EzaFailed.Count -gt 0) {
    & $EzaWriteDiagnostic `
        -Status 'Info' `
        -Message "Skipped: $($EzaSkipped -join ', '). Failed: $($EzaFailed -join ', ')."
}

# ---------------------------------------------------------------------------
# Cleanup
# ---------------------------------------------------------------------------

Remove-Variable -Name @(
    'EzaMarker',
    'EzaModuleName',
    'EzaDiagnosticCommand',
    'EzaDiagnosticAvailable',
    'EzaWriteDiagnostic',
    'EzaSkipped',
    'EzaFailed',
    'EzaRegistered',
    'EzaLsRegistered',
    'EzaSavedLsAlias',
    'EzaConfigRoot',
    'EzaInvoker',
    'EzaNameFree',
    'EzaAliasFree',
    'EzaWrappers',
    'EzaCommand',
    'EzaLsCommands',
    'EzaStandardLsAliases',
    'EzaLsAlias',
    'EzaWrapperName',
    'EzaPrefix',
    'EzaWrapperBlock',
    'EzaArguments'
) -ErrorAction SilentlyContinue
