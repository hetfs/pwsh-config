
#Requires -Version 7.0

<#
.SYNOPSIS
    Provides profile help, command discovery, and local diagnostics.

.DESCRIPTION
    Maintains a documented command catalog and reports commands currently
    available in the session.

    Get-ProfileStatus returns structured diagnostic data. Show-ProfileStatus
    presents that data in a human-readable terminal format.

    Module diagnostics consume state reported by the profile loader and
    diagnostic messages recorded by 00-core.ps1.

    Loader lifecycle state, module diagnostic history, filesystem
    observations, and command availability are reported separately.

    Missing loader state is never interpreted as successful loading.

    This module is portable across Windows, Linux, and macOS.

.NOTES
    Project:  https://github.com/hetfs/pwsh-config
    Module:   profile/17-help.ps1
    Requires: PowerShell 7.0+

    The profile loader is responsible for initializing and maintaining:
      PwshProfileLoadedModules
      PwshProfileSkippedModules
      PwshProfileFailedModules
      PwshProfilePlatform
      PwshProfilePlatformStatus
      PwshProfileCustomizationStatus
      PwshProfileLoadErrors
      PwshProfileLoadWarnings

    The core module is responsible for initializing:
      PwshConfigDiagnostics

    All state must be available in the script scope shared by the
    dot-sourced profile modules.
#>

# ---------------------------------------------------------------------------
# Inventory
# ---------------------------------------------------------------------------

# Keep this inventory synchronized with the module list in
# Microsoft.PowerShell_profile.ps1.
#
# Loading order:
#   00-09  Core shell, environment, interaction, and prompt
#   10     Docker integration
#   11-16  External tool integrations
#   17     Help and diagnostics

$script:PwshProfileHelpModules = @(
    # Base shell
    '00-core.ps1'
    '01-environment.ps1'
    '02-editor.ps1'
    '03-aliases.ps1'
    '04-functions.ps1'
    '05-navigation.ps1'
    '06-git.ps1'
    '07-psreadline.ps1'
    '08-completions.ps1'
    '09-prompt.ps1'

    # External tool integrations
    '10-docker.ps1'
    '11-eza.ps1'
    '12-bat.ps1'
    '13-ripgrep.ps1'
    '14-delta.ps1'
    '15-fzf.ps1'
    '16-zoxide.ps1'

    # Help and diagnostics
    '17-help.ps1'
)

# This catalog is intentionally complete. Optional and platform-specific
# commands remain listed even when unavailable in the current session.
$script:PwshProfileHelpCommands = @(
    # Core utilities
    [pscustomobject]@{ Name = 'Edit-Profile';        Description = 'Edit the PowerShell profile'; Group = 'CORE & UTILITIES'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'touch';               Description = 'Create a file'; Group = 'CORE & UTILITIES'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'Find-File';           Description = 'Search for files'; Group = 'CORE & UTILITIES'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'Remove-ToRecycleBin'; Description = 'Move files to the Windows Recycle Bin'; Group = 'CORE & UTILITIES'; Availability = 'Windows' }
    [pscustomobject]@{ Name = 'Remove-ToTrash';      Description = 'Move files to the desktop Trash'; Group = 'CORE & UTILITIES'; Availability = 'Linux/macOS' }
    [pscustomobject]@{ Name = 'Get-PublicIP';        Description = 'Retrieve the public IP address'; Group = 'CORE & UTILITIES'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'Get-Uptime';          Description = 'Display system uptime'; Group = 'CORE & UTILITIES'; Availability = 'Platform' }
    [pscustomobject]@{ Name = 'Get-SystemInfo';      Description = 'Display system information'; Group = 'CORE & UTILITIES'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'Clear-DnsCache';      Description = 'Clear the DNS cache'; Group = 'CORE & UTILITIES'; Availability = 'Platform' }
    [pscustomobject]@{ Name = 'Start-AdminShell';    Description = 'Start an elevated shell'; Group = 'CORE & UTILITIES'; Availability = 'Platform' }

    # Navigation
    [pscustomobject]@{ Name = 'home';                Description = 'Navigate to the home directory'; Group = 'NAVIGATION'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'desktop';             Description = 'Navigate to the Desktop'; Group = 'NAVIGATION'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'documents';           Description = 'Navigate to Documents'; Group = 'NAVIGATION'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'downloads';            Description = 'Navigate to Downloads'; Group = 'NAVIGATION'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'temp';                Description = 'Navigate to the temporary directory'; Group = 'NAVIGATION'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'up';                  Description = 'Navigate to a parent directory'; Group = 'NAVIGATION'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'mkcd';                Description = 'Create and enter a directory'; Group = 'NAVIGATION'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'croot';               Description = 'Navigate to the pwsh-config runtime root'; Group = 'NAVIGATION'; Availability = 'Core' }

    # Git
    [pscustomobject]@{ Name = 'gst';                 Description = 'Show Git status'; Group = 'GIT'; Availability = 'Optional' }
    [pscustomobject]@{ Name = 'gbr';                 Description = 'List Git branches'; Group = 'GIT'; Availability = 'Optional' }
    [pscustomobject]@{ Name = 'glog';                Description = 'Show Git log'; Group = 'GIT'; Availability = 'Optional' }
    [pscustomobject]@{ Name = 'gdiff';               Description = 'Show Git diff'; Group = 'GIT'; Availability = 'Optional' }
    [pscustomobject]@{ Name = 'gds';                 Description = 'Show staged Git changes'; Group = 'GIT'; Availability = 'Optional' }
    [pscustomobject]@{ Name = 'groot';               Description = 'Navigate to the Git root'; Group = 'GIT'; Availability = 'Optional' }

    # Docker
    [pscustomobject]@{ Name = 'd';                   Description = 'Run Docker commands'; Group = 'DOCKER'; Availability = 'Optional' }
    [pscustomobject]@{ Name = 'dc';                  Description = 'Run Docker Compose'; Group = 'DOCKER'; Availability = 'Optional' }
    [pscustomobject]@{ Name = 'dps';                 Description = 'List Docker containers'; Group = 'DOCKER'; Availability = 'Optional' }
    [pscustomobject]@{ Name = 'dpsa';                Description = 'List all Docker containers'; Group = 'DOCKER'; Availability = 'Optional' }
    [pscustomobject]@{ Name = 'dlog';                Description = 'Show Docker container logs'; Group = 'DOCKER'; Availability = 'Optional' }
    [pscustomobject]@{ Name = 'dexec';               Description = 'Execute a command in a container'; Group = 'DOCKER'; Availability = 'Optional' }
    [pscustomobject]@{ Name = 'dstart';              Description = 'Start a Docker container'; Group = 'DOCKER'; Availability = 'Optional' }
    [pscustomobject]@{ Name = 'dstop';               Description = 'Stop a Docker container'; Group = 'DOCKER'; Availability = 'Optional' }
    [pscustomobject]@{ Name = 'drestart';            Description = 'Restart a Docker container'; Group = 'DOCKER'; Availability = 'Optional' }
    [pscustomobject]@{ Name = 'di';                  Description = 'List Docker images'; Group = 'DOCKER'; Availability = 'Optional' }
    [pscustomobject]@{ Name = 'dclean';              Description = 'Clean unused Docker resources'; Group = 'DOCKER'; Availability = 'Optional' }

    # Help and discovery
    [pscustomobject]@{ Name = 'Get-ProfileHelp';     Description = 'Display this help'; Group = 'HELP & DISCOVERY'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'Find-ProfileCommand'; Description = 'Search available commands'; Group = 'HELP & DISCOVERY'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'Get-ProfileStatus';   Description = 'Return structured profile diagnostics'; Group = 'HELP & DISCOVERY'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'Show-ProfileStatus';  Description = 'Display profile diagnostics'; Group = 'HELP & DISCOVERY'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'Get-ProfileEditor';   Description = 'Show the configured editor'; Group = 'HELP & DISCOVERY'; Availability = 'Core' }
)

$script:PwshProfileHelpAliases = @(
    'g', 'lg', 'n', 'which', 'ph', 'pf', 'pss', 'd'
)

$script:PwshProfileHelpTools = @(
    'git'
    'lazygit'
    'nvim'
    'eza'
    'fzf'
    'bat'
    'fd'
    'rg'
    'delta'
    'zoxide'
    'starship'
    'gsudo'
    'curl'
    'wget2'
    'node'
    'npm'
    'python'
    'py'
    'docker'
)

# ---------------------------------------------------------------------------
# Internal helpers
# ---------------------------------------------------------------------------

function Get-PwshProfileHelpDirectory {
    <#
    .SYNOPSIS
        Resolves the profile runtime directory.

    .OUTPUTS
        System.String
    #>

    [CmdletBinding()]
    param()

    if (
        $script:PwshProfileDirectory -is [string] -and
        -not [string]::IsNullOrWhiteSpace($script:PwshProfileDirectory)
    ) {
        return $script:PwshProfileDirectory
    }

    return $PSScriptRoot
}

function Get-PwshProfileLoaderState {
    <#
    .SYNOPSIS
        Reads a loader-state variable without assuming it exists.

    .OUTPUTS
        System.Management.Automation.PSCustomObject
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name
    )

    $Variable = Get-Variable `
        -Name $Name `
        -Scope Script `
        -ErrorAction SilentlyContinue

    if ($null -eq $Variable) {
        return [pscustomobject]@{
            Available = $false
            Value     = $null
        }
    }

    return [pscustomobject]@{
        Available = $true
        Value     = $Variable.Value
    }
}

function Get-PwshProfilePlatformName {
    <#
    .SYNOPSIS
        Identifies the current PowerShell platform.

    .OUTPUTS
        System.String
    #>

    [CmdletBinding()]
    param()

    if ($IsWindows) {
        return 'Windows'
    }

    if ($IsLinux) {
        return 'Linux'
    }

    if ($IsMacOS) {
        return 'macOS'
    }

    return 'Unknown'
}

function Get-PwshProfileDiagnosticState {
    <#
    .SYNOPSIS
        Reads accumulated module diagnostics.

    .DESCRIPTION
        Reads the diagnostic collection initialized by 00-core.ps1.
        It returns an explicit unavailable state when the core diagnostic
        collection has not been initialized.

    .OUTPUTS
        System.Management.Automation.PSCustomObject
    #>

    [CmdletBinding()]
    param()

    $DiagnosticState = Get-PwshProfileLoaderState `
        -Name 'PwshConfigDiagnostics'

    if (-not $DiagnosticState.Available) {
        return [pscustomobject]@{
            Available = $false
            Items     = @()
            Errors    = @()
            Warnings  = @()
        }
    }

    $Items = @()

    if ($null -ne $DiagnosticState.Value) {
        $Items = @($DiagnosticState.Value)
    }

    $Errors = @(
        $Items | Where-Object {
            $_.Status -eq 'Error'
        }
    )

    $Warnings = @(
        $Items | Where-Object {
            $_.Status -eq 'Warning'
        }
    )

    return [pscustomobject]@{
        Available = $true
        Items     = $Items
        Errors    = $Errors
        Warnings  = $Warnings
    }
}

# ---------------------------------------------------------------------------
# Help
# ---------------------------------------------------------------------------

function Get-ProfileHelp {
    <#
    .SYNOPSIS
        Displays profile help and the command inventory.

    .DESCRIPTION
        Displays quick commands, expected profile modules, the documented
        command catalog, available aliases, and detected optional tools.

        Availability describes the current session. It does not independently
        verify whether a command was loaded by this profile.

    .EXAMPLE
        Get-ProfileHelp
    #>

    [CmdletBinding()]
    param()

    $ProfileDirectory = Get-PwshProfileHelpDirectory

    Write-Host ''
    Write-Host 'PowerShell Profile Help' -ForegroundColor Cyan
    Write-Host '=======================' -ForegroundColor Cyan

    Write-Host "`nQuick commands" -ForegroundColor Yellow

    $QuickCommands = @(
        $script:PwshProfileHelpCommands |
            Where-Object Group -eq 'HELP & DISCOVERY'
    )

    foreach ($Item in $QuickCommands) {
        $AliasName = switch ($Item.Name) {
            'Get-ProfileHelp'     { 'ph' }
            'Find-ProfileCommand' { 'pf' }
            'Show-ProfileStatus'  { 'pss' }
            default               { $null }
        }

        if ($AliasName) {
            Write-Host (
                '  {0,-8} {1}' -f
                $AliasName,
                $Item.Description
            )
        }
    }

    Write-Host '  pf <name> -All       Include duplicate or shadowed commands'
    Write-Host '  pf nvim -CommandType Application'
    Write-Host '                       Search for an external application'

    Write-Host "`nProfile modules (expected load order)" -ForegroundColor Yellow

    foreach ($Module in $script:PwshProfileHelpModules) {
        $ModulePath = Join-Path `
            -Path $ProfileDirectory `
            -ChildPath $Module

        $Exists = Test-Path `
            -LiteralPath $ModulePath `
            -PathType Leaf

        $ModuleStatus = if ($Exists) {
            'Present'
        }
        else {
            'Missing'
        }

        $Color = if ($Exists) {
            'Green'
        }
        else {
            'Red'
        }

        Write-Host (
            '  {0,-24} {1}' -f
            $Module,
            $ModuleStatus
        ) -ForegroundColor $Color
    }

    Write-Host "`nProfile command inventory" -ForegroundColor Yellow

    $Groups = $script:PwshProfileHelpCommands.Group |
        Select-Object -Unique

    foreach ($GroupName in $Groups) {
        Write-Host ('  {0}' -f $GroupName) -ForegroundColor Cyan

        $GroupItems = $script:PwshProfileHelpCommands |
            Where-Object Group -eq $GroupName

        foreach ($Item in $GroupItems) {
            $Command = Get-Command `
                -Name $Item.Name `
                -ErrorAction SilentlyContinue |
                Select-Object -First 1

            $CommandAvailable = $null -ne $Command

            $DisplayStatus = if ($CommandAvailable) {
                'Available'
            }
            else {
                'Not currently available'
            }

            $Color = if ($CommandAvailable) {
                'Green'
            }
            elseif ($Item.Availability -eq 'Core') {
                'Yellow'
            }
            else {
                'DarkGray'
            }

            Write-Host (
                '    {0,-24} {1,-24} {2}' -f
                $Item.Name,
                $DisplayStatus,
                $Item.Description
            ) -ForegroundColor $Color
        }
    }

    Write-Host "`nCommon aliases" -ForegroundColor Yellow

    foreach ($AliasName in $script:PwshProfileHelpAliases) {
        $AliasCommand = Get-Command `
            -Name $AliasName `
            -CommandType Alias `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($AliasCommand) {
            Write-Host (
                '  {0,-12} {1}' -f
                $AliasName,
                $AliasCommand.Definition
            )
        }
    }

    Write-Host "`nAvailable optional external tools" -ForegroundColor Yellow

    foreach ($Tool in $script:PwshProfileHelpTools) {
        $ToolCommand = Get-Command `
            -Name $Tool `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($ToolCommand) {
            Write-Host ('  {0}' -f $Tool) -ForegroundColor Green
        }
    }

    Write-Host ''
}

# ---------------------------------------------------------------------------
# Structured diagnostics
# ---------------------------------------------------------------------------

function Get-ProfileStatus {
    <#
    .SYNOPSIS
        Returns structured profile status and diagnostic information.

    .DESCRIPTION
        Performs local-only diagnostics and returns a structured object
        suitable for formatting, filtering, serialization, or automation.

        Loader-reported state, module diagnostic history, filesystem
        observations, and command availability are reported separately.

        Missing loader state is represented explicitly and never interpreted
        as successful loading.

        Optional tools and platform-specific commands are informational.
        Their absence does not alone make the profile status REVIEW.

    .OUTPUTS
        System.Management.Automation.PSCustomObject

    .EXAMPLE
        Get-ProfileStatus

    .EXAMPLE
        Get-ProfileStatus | ConvertTo-Json -Depth 8
    #>

    [CmdletBinding()]
    param()

    $ProfileDirectory = Get-PwshProfileHelpDirectory

    $DirectoryExists = Test-Path `
        -LiteralPath $ProfileDirectory `
        -PathType Container

    # Read loader lifecycle state.
    $LoadedState = Get-PwshProfileLoaderState -Name 'PwshProfileLoadedModules'
    $SkippedState = Get-PwshProfileLoaderState -Name 'PwshProfileSkippedModules'
    $FailedState = Get-PwshProfileLoaderState -Name 'PwshProfileFailedModules'
    $PlatformState = Get-PwshProfileLoaderState -Name 'PwshProfilePlatform'
    $PlatformStatusState = Get-PwshProfileLoaderState -Name 'PwshProfilePlatformStatus'
    $CustomizationState = Get-PwshProfileLoaderState -Name 'PwshProfileCustomizationStatus'
    $LoadErrorsState = Get-PwshProfileLoaderState -Name 'PwshProfileLoadErrors'
    $LoadWarningsState = Get-PwshProfileLoaderState -Name 'PwshProfileLoadWarnings'

    # Read module diagnostic history independently of loader state.
    $DiagnosticState = Get-PwshProfileDiagnosticState

    # All eight loader properties are required before reporting complete state.
    $LoaderStates = @(
        $LoadedState
        $SkippedState
        $FailedState
        $PlatformState
        $PlatformStatusState
        $CustomizationState
        $LoadErrorsState
        $LoadWarningsState
    )

    $LoaderStateAvailable = @(
        $LoaderStates | Where-Object {
            -not $_.Available
        }
    ).Count -eq 0

    # Normalize loader collections.
    $LoadedModules = @(
        if ($LoadedState.Available -and $null -ne $LoadedState.Value) {
            $LoadedState.Value
        }
    )

    $SkippedModules = @(
        if ($SkippedState.Available -and $null -ne $SkippedState.Value) {
            $SkippedState.Value
        }
    )

    $FailedModules = @(
        if ($FailedState.Available -and $null -ne $FailedState.Value) {
            $FailedState.Value
        }
    )

    $LoadErrors = @(
        if ($LoadErrorsState.Available -and $null -ne $LoadErrorsState.Value) {
            $LoadErrorsState.Value |
                Where-Object {
                    $null -ne $_ -and
                    -not [string]::IsNullOrWhiteSpace([string]$_)
                }
        }
    )

    $LoadWarnings = @(
        if ($LoadWarningsState.Available -and $null -ne $LoadWarningsState.Value) {
            $LoadWarningsState.Value |
                Where-Object {
                    $null -ne $_ -and
                    -not [string]::IsNullOrWhiteSpace([string]$_)
                }
        }
    )

    $LoaderStatePropertiesAvailable = [pscustomobject]@{
        LoadedModules       = $LoadedState.Available
        SkippedModules      = $SkippedState.Available
        FailedModules       = $FailedState.Available
        Platform            = $PlatformState.Available
        PlatformStatus      = $PlatformStatusState.Available
        CustomizationStatus = $CustomizationState.Available
        LoadErrors          = $LoadErrorsState.Available
        LoadWarnings        = $LoadWarningsState.Available
    }

    # Module inventory combines filesystem observations with loader reports.
    $ModuleResults = foreach ($Module in $script:PwshProfileHelpModules) {
        $ModulePath = Join-Path `
            -Path $ProfileDirectory `
            -ChildPath $Module

        $Exists = Test-Path `
            -LiteralPath $ModulePath `
            -PathType Leaf

        $Loaded = $Module -in $LoadedModules
        $Skipped = $Module -in $SkippedModules
        $Failed = $Module -in $FailedModules

        $ModuleStatus = if ($Failed) {
            'Failed'
        }
        elseif ($Loaded) {
            'Loaded'
        }
        elseif ($Skipped) {
            'Skipped'
        }
        elseif (-not $Exists) {
            'Missing'
        }
        elseif (-not $LoaderStateAvailable) {
            'Present; loader state unavailable'
        }
        else {
            'Present; not reported loaded'
        }

        [pscustomobject]@{
            Name    = $Module
            Path    = $ModulePath
            Exists  = $Exists
            Loaded  = $Loaded
            Skipped = $Skipped
            Failed  = $Failed
            Status  = $ModuleStatus
        }
    }

    $MissingModules = @(
        $ModuleResults | Where-Object {
            -not $_.Exists
        }
    )

    # Command availability is a session observation, not proof of ownership.
    $CommandResults = foreach ($Item in $script:PwshProfileHelpCommands) {
        $Command = Get-Command `
            -Name $Item.Name `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        [pscustomobject]@{
            Name         = $Item.Name
            Description  = $Item.Description
            Group        = $Item.Group
            Availability = $Item.Availability
            Available    = ($null -ne $Command)
            CommandType  = if ($Command) {
                [string]$Command.CommandType
            }
            else {
                $null
            }
            Source       = if ($Command) {
                $Command.Source
            }
            else {
                $null
            }
        }
    }

    $MissingCoreCommands = @(
        $CommandResults |
            Where-Object {
                -not $_.Available -and
                $_.Availability -eq 'Core'
            }
    )

    $CommandGroups = $CommandResults.Group |
        Select-Object -Unique

    $CommandGroupResults = foreach ($GroupName in $CommandGroups) {
        $GroupItems = @(
            $CommandResults |
                Where-Object Group -eq $GroupName
        )

        [pscustomobject]@{
            Name        = $GroupName
            Total       = $GroupItems.Count
            Available   = @(
                $GroupItems | Where-Object Available
            ).Count
            Missing     = @(
                $GroupItems | Where-Object {
                    -not $_.Available
                }
            ).Count
            MissingCore = @(
                $GroupItems |
                    Where-Object {
                        -not $_.Available -and
                        $_.Availability -eq 'Core'
                    }
            )
        }
    }

    # Detect external applications without executing them.
    $ToolResults = foreach ($Tool in $script:PwshProfileHelpTools) {
        $ToolCommand = Get-Command `
            -Name $Tool `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        [pscustomobject]@{
            Name      = $Tool
            Available = ($null -ne $ToolCommand)
            Path      = if ($ToolCommand) {
                $ToolCommand.Source
            }
            else {
                $null
            }
        }
    }

    $AvailableToolCount = @(
        $ToolResults | Where-Object Available
    ).Count

    # Platform fallback is an OS observation, not loader confirmation.
    $DetectedPlatform = if (
        $PlatformState.Available -and
        -not [string]::IsNullOrWhiteSpace([string]$PlatformState.Value)
    ) {
        [string]$PlatformState.Value
    }
    else {
        Get-PwshProfilePlatformName
    }

    $ReportedPlatformStatus = if ($PlatformStatusState.Available) {
        $PlatformStatusState.Value
    }
    else {
        'Not reported by loader'
    }

    $ReportedCustomizationStatus = if ($CustomizationState.Available) {
        $CustomizationState.Value
    }
    else {
        'Not reported by loader'
    }

    # Evaluate summary status without double-counting loader and module
    # diagnostic errors. Each source remains separately visible.
    $HasLoaderFailures = (
        $FailedModules.Count -gt 0 -or
        $LoadErrors.Count -gt 0
    )

    $HasModuleDiagnosticErrors = $DiagnosticState.Errors.Count -gt 0

    $HasRequiredFailures = (
        -not $DirectoryExists -or
        $MissingModules.Count -gt 0 -or
        $HasLoaderFailures -or
        $HasModuleDiagnosticErrors -or
        $MissingCoreCommands.Count -gt 0
    )

    $SummaryStatus = if (-not $LoaderStateAvailable) {
        'UNKNOWN'
    }
    elseif ($HasRequiredFailures) {
        'REVIEW'
    }
    else {
        'OK'
    }

    [pscustomobject]@{
        PSTypeName = 'PwshConfig.ProfileStatus'

        Timestamp = [DateTimeOffset]::Now

        Profile = [pscustomobject]@{
            Directory       = $ProfileDirectory
            DirectoryExists = $DirectoryExists
        }

        Loader = [pscustomobject]@{
            StateAvailable  = $LoaderStateAvailable
            StateProperties = $LoaderStatePropertiesAvailable
            LoadedModules   = $LoadedModules
            SkippedModules  = $SkippedModules
            FailedModules   = $FailedModules
            LoadErrors      = $LoadErrors
            LoadWarnings    = $LoadWarnings
        }

        Diagnostics = [pscustomobject]@{
            Available = $DiagnosticState.Available
            Items     = $DiagnosticState.Items
            Errors    = $DiagnosticState.Errors
            Warnings  = $DiagnosticState.Warnings
            Total     = $DiagnosticState.Items.Count
        }

        Platform = [pscustomobject]@{
            Name           = $DetectedPlatform
            NameReported   = $PlatformState.Available
            ExtensionStatus = $ReportedPlatformStatus
            StatusReported = $PlatformStatusState.Available
        }

        Customization = [pscustomobject]@{
            FileName       = 'HETFSCustom.ps1'
            Status         = $ReportedCustomizationStatus
            StatusReported = $CustomizationState.Available
        }

        Modules = $ModuleResults

        Commands = [pscustomobject]@{
            Items               = $CommandResults
            Groups              = $CommandGroupResults
            MissingCoreCommands = $MissingCoreCommands
        }

        Tools = [pscustomobject]@{
            Items     = $ToolResults
            Available = $AvailableToolCount
            Total     = $ToolResults.Count
            Missing   = @(
                $ToolResults | Where-Object {
                    -not $_.Available
                }
            )
        }

        Summary = [pscustomobject]@{
            Status                  = $SummaryStatus
            MissingModuleFiles      = $MissingModules.Count
            FailedModules           = $FailedModules.Count
            RecordedLoadErrors      = $LoadErrors.Count
            RecordedLoadWarnings    = $LoadWarnings.Count
            ModuleDiagnosticErrors  = $DiagnosticState.Errors.Count
            ModuleDiagnosticWarnings = $DiagnosticState.Warnings.Count
            MissingCoreCommands     = $MissingCoreCommands.Count
            AvailableTools          = $AvailableToolCount
            TotalTools              = $ToolResults.Count
        }
    }
}

# ---------------------------------------------------------------------------
# Formatted diagnostics
# ---------------------------------------------------------------------------

function Show-ProfileStatus {
    <#
    .SYNOPSIS
        Displays profile diagnostics in the terminal.

    .DESCRIPTION
        Formats the structured data returned by Get-ProfileStatus.

    .EXAMPLE
        Show-ProfileStatus

    .EXAMPLE
        Get-ProfileStatus | ConvertTo-Json -Depth 8
    #>

    [CmdletBinding()]
    param()

    $Status = Get-ProfileStatus

    Write-Host ''
    Write-Host 'PowerShell Profile Status' -ForegroundColor Cyan
    Write-Host '=========================' -ForegroundColor Cyan

    # Profile
    Write-Host "`nPROFILE" -ForegroundColor Yellow

    Write-Host (
        '  Profile module directory: {0}' -f
        $Status.Profile.Directory
    )

    $DirectoryColor = if ($Status.Profile.DirectoryExists) {
        'Green'
    }
    else {
        'Red'
    }

    $DirectoryLabel = if ($Status.Profile.DirectoryExists) {
        'Available'
    }
    else {
        'Missing'
    }

    Write-Host (
        '  Directory: {0}' -f $DirectoryLabel
    ) -ForegroundColor $DirectoryColor

    # Loader
    Write-Host "`nLOADER" -ForegroundColor Yellow

    if ($Status.Loader.StateAvailable) {
        Write-Host '  Loader state: Available' -ForegroundColor Green
    }
    else {
        Write-Host '  Loader state: Unavailable' -ForegroundColor Yellow
        Write-Host '  Module loading outcomes cannot be verified.' -ForegroundColor DarkYellow
    }

    # Modules
    Write-Host "`nMODULES" -ForegroundColor Yellow

    foreach ($Module in $Status.Modules) {
        $Color = switch ($Module.Status) {
            'Loaded' { 'Green' }
            'Skipped' { 'Yellow' }
            'Failed' { 'Red' }
            'Missing' { 'Red' }
            'Present; loader state unavailable' { 'DarkYellow' }
            default { 'DarkYellow' }
        }

        Write-Host (
            '  {0,-24} {1}' -f
            $Module.Name,
            $Module.Status.ToUpperInvariant()
        ) -ForegroundColor $Color
    }

    # Platform and customization
    Write-Host "`nPLATFORM & PERSONAL CUSTOMIZATION" -ForegroundColor Yellow

    $PlatformColor = if ($Status.Platform.StatusReported) {
        'Green'
    }
    else {
        'DarkYellow'
    }

    Write-Host (
        '  Platform: {0} ({1})' -f
        $Status.Platform.Name,
        $Status.Platform.ExtensionStatus
    ) -ForegroundColor $PlatformColor

    $CustomizationColor = if ($Status.Customization.StatusReported) {
        'Green'
    }
    else {
        'DarkYellow'
    }

    Write-Host (
        '  HETFSCustom.ps1: {0}' -f
        $Status.Customization.Status
    ) -ForegroundColor $CustomizationColor

    # Loader errors and warnings
    Write-Host "`nLOADER ERRORS" -ForegroundColor Yellow

    if (-not $Status.Loader.StateProperties.LoadErrors) {
        Write-Host '  Loader error state is unavailable.' -ForegroundColor DarkYellow
    }
    elseif ($Status.Loader.LoadErrors.Count -eq 0) {
        Write-Host '  No recorded profile load errors.' -ForegroundColor Green
    }
    else {
        foreach ($LoadError in $Status.Loader.LoadErrors) {
            Write-Host (
                '  - {0}' -f $LoadError
            ) -ForegroundColor Red
        }
    }

    Write-Host "`nLOADER WARNINGS" -ForegroundColor Yellow

    if (-not $Status.Loader.StateProperties.LoadWarnings) {
        Write-Host '  Loader warning state is unavailable.' -ForegroundColor DarkYellow
    }
    elseif ($Status.Loader.LoadWarnings.Count -eq 0) {
        Write-Host '  No recorded profile load warnings.' -ForegroundColor Green
    }
    else {
        foreach ($LoadWarning in $Status.Loader.LoadWarnings) {
            Write-Host (
                '  - {0}' -f $LoadWarning
            ) -ForegroundColor DarkYellow
        }
    }

    # Module diagnostics
    Write-Host "`nMODULE DIAGNOSTICS" -ForegroundColor Yellow

    if (-not $Status.Diagnostics.Available) {
        Write-Host '  Core diagnostic collection is unavailable.' -ForegroundColor DarkYellow
    }
    elseif ($Status.Diagnostics.Total -eq 0) {
        Write-Host '  No module diagnostics have been recorded.' -ForegroundColor Green
    }
    else {
        foreach ($Diagnostic in $Status.Diagnostics.Items) {
            $DiagnosticColor = switch ($Diagnostic.Status) {
                'Error'   { 'Red' }
                'Warning' { 'Yellow' }
                default   { 'DarkGray' }
            }

            $DiagnosticMessage = if (
                [string]::IsNullOrWhiteSpace([string]$Diagnostic.Message)
            ) {
                ''
            }
            else {
                ': {0}' -f $Diagnostic.Message
            }

            Write-Host (
                '  [{0}] {1}{2}' -f
                $Diagnostic.Status.ToUpperInvariant(),
                $Diagnostic.Module,
                $DiagnosticMessage
            ) -ForegroundColor $DiagnosticColor
        }
    }

    # Command groups
    Write-Host "`nCOMMAND GROUPS" -ForegroundColor Yellow

    foreach ($Group in $Status.Commands.Groups) {
        $Color = if ($Group.MissingCore.Count -gt 0) {
            'Yellow'
        }
        elseif ($Group.Missing -eq 0) {
            'Green'
        }
        else {
            'DarkYellow'
        }

        Write-Host (
            '  {0,-22} {1}/{2} available' -f
            $Group.Name,
            $Group.Available,
            $Group.Total
        ) -ForegroundColor $Color

        if ($Group.Missing -gt 0) {
            $MissingNames = @(
                $Status.Commands.Items |
                    Where-Object {
                        $_.Group -eq $Group.Name -and
                        -not $_.Available
                    } |
                    ForEach-Object {
                        '{0} [{1}]' -f
                        $_.Name,
                        $_.Availability
                    }
            )

            Write-Host (
                '    Not currently available: {0}' -f
                ($MissingNames -join ', ')
            ) -ForegroundColor DarkYellow
        }
    }

    # Optional tools
    Write-Host "`nOPTIONAL EXTERNAL TOOLS" -ForegroundColor Yellow

    foreach ($Tool in $Status.Tools.Items) {
        if ($Tool.Available) {
            Write-Host (
                '  [OK]       {0}' -f $Tool.Name
            ) -ForegroundColor Green
        }
        else {
            Write-Host (
                '  [OPTIONAL] {0} not found' -f $Tool.Name
            ) -ForegroundColor DarkYellow
        }
    }

    # Summary
    Write-Host "`nSUMMARY" -ForegroundColor Yellow

    $SummaryColor = switch ($Status.Summary.Status) {
        'OK'      { 'Green' }
        'REVIEW'  { 'Yellow' }
        'UNKNOWN' { 'DarkYellow' }
        default   { 'Yellow' }
    }

    Write-Host (
        '  Status: {0}' -f $Status.Summary.Status
    ) -ForegroundColor $SummaryColor

    Write-Host (
        '  Missing module files: {0}' -f
        $Status.Summary.MissingModuleFiles
    )

    Write-Host (
        '  Failed modules: {0}' -f
        $Status.Summary.FailedModules
    )

    Write-Host (
        '  Recorded loader errors: {0}' -f
        $Status.Summary.RecordedLoadErrors
    )

    Write-Host (
        '  Recorded loader warnings: {0}' -f
        $Status.Summary.RecordedLoadWarnings
    )

    Write-Host (
        '  Module diagnostic errors: {0}' -f
        $Status.Summary.ModuleDiagnosticErrors
    )

    Write-Host (
        '  Module diagnostic warnings: {0}' -f
        $Status.Summary.ModuleDiagnosticWarnings
    )

    Write-Host (
        '  Missing core commands: {0}' -f
        $Status.Summary.MissingCoreCommands
    )

    Write-Host (
        '  Optional tools available: {0}/{1}' -f
        $Status.Summary.AvailableTools,
        $Status.Summary.TotalTools
    )

    Write-Host '  File presence does not confirm successful module loading.'
    Write-Host ''
}

# ---------------------------------------------------------------------------
# Command discovery
# ---------------------------------------------------------------------------

function Find-ProfileCommand {
    <#
    .SYNOPSIS
        Searches commands available in the current session.

    .DESCRIPTION
        Searches command names and definitions across functions, aliases,
        cmdlets, scripts, and external applications.

        By default, returns the effective command PowerShell would execute.
        Use -All to include duplicate and shadowed command definitions.

    .PARAMETER Name
        Command name or wildcard pattern.

    .PARAMETER CommandType
        Restricts results to one or more PowerShell command types.

    .PARAMETER All
        Includes duplicate or shadowed commands.

    .OUTPUTS
        System.Management.Automation.PSCustomObject

        Returns Name, CommandType, Source, and Definition properties.
        Definition has command-type-dependent semantics inherited from
        Get-Command.

    .EXAMPLE
        pf '*git*'

    .EXAMPLE
        pf nvim -CommandType Application

    .EXAMPLE
        pf git -All

    .EXAMPLE
        pf '*docker*' | Format-Table -AutoSize
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0)]
        [ValidateNotNullOrEmpty()]
        [string]$Name,

        [Parameter()]
        [System.Management.Automation.CommandTypes[]]$CommandType,

        [Parameter()]
        [switch]$All
    )

    $SearchParameters = @{
        Name        = $Name
        ErrorAction = 'SilentlyContinue'
    }

    if ($PSBoundParameters.ContainsKey('CommandType')) {
        $SearchParameters.CommandType = $CommandType
    }

    if ($All) {
        $SearchParameters.All = $true
    }

    Get-Command @SearchParameters |
        Sort-Object -Property Name, {
            [string]$_.CommandType
        } |
        Select-Object Name, CommandType, Source, Definition
}

# ---------------------------------------------------------------------------
# Alias registration
# ---------------------------------------------------------------------------

# Register aliases only when their names are not already defined.
# Existing user and platform aliases are never overwritten.

foreach ($AliasDefinition in @(
    @{ Name = 'ph';  Target = 'Get-ProfileHelp' }
    @{ Name = 'pf';  Target = 'Find-ProfileCommand' }
    @{ Name = 'pss'; Target = 'Show-ProfileStatus' }
)) {
    $ExistingCommand = Get-Command `
        -Name $AliasDefinition.Name `
        -ErrorAction SilentlyContinue

    if ($null -eq $ExistingCommand) {
        Set-Alias `
            -Name $AliasDefinition.Name `
            -Value $AliasDefinition.Target `
            -Scope Global
    }
}
