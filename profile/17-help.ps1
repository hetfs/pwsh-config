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
    diagnostic messages recorded by 00-core.ps1. Loader lifecycle state,
    module diagnostic history, filesystem observations, and command
    availability are reported separately. Missing loader state is never
    interpreted as successful loading.

    This module is portable across Windows, Linux, and macOS.

.NOTES
    Project: https://github.com/hetfs/pwsh-config
    Module:  profile/17-help.ps1
    Requires: PowerShell 7.0+

    Standard shared module order:
        00-core       01-environment   02-editor       03-aliases
        04-functions  05-navigation    06-git          07-psreadline
        08-completions 09-prompt       10-docker       11-zoxide
        12-fzf        13-eza           14-bat          15-ripgrep
        16-delta      17-help

    Keep the module inventory synchronized with
    Microsoft.PowerShell_profile.ps1 and the installer's managed inventory.

    The profile loader initializes:
        PwshProfileDirectory
        PwshProfileLoadedModules
        PwshProfileSkippedModules
        PwshProfileFailedModules
        PwshProfilePlatform
        PwshProfilePlatformStatus
        PwshProfileCustomizationStatus
        PwshProfileLoadErrors
        PwshProfileLoadWarnings

    The core module initializes:
        PwshConfigDiagnostics

    All state must be available in the script scope shared by the
    dot-sourced profile modules. This file must be dot-sourced by the
    profile loader.

    Command availability checks consider aliases, functions, and cmdlets
    only. Native executables do not satisfy profile command availability.

    Reserved commands and helpers defined here are owned by pwsh-config.
    Aliases ph, pf, and pss are registered only when their names are free
    or already point to their intended commands.
#>

# ---------------------------------------------------------------------------
# Module inventory
# ---------------------------------------------------------------------------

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
    '11-zoxide.ps1'
    '12-fzf.ps1'
    '13-eza.ps1'
    '14-bat.ps1'
    '15-ripgrep.ps1'
    '16-delta.ps1'

    # Help and diagnostics
    '17-help.ps1'
)

# ---------------------------------------------------------------------------
# Command catalog
#
# The catalog is intentionally complete. Optional and platform-specific
# commands remain listed even when unavailable in the current session.
#
# Core commands are expected on every supported platform. Their absence
# contributes to REVIEW.
#
# Windows and Linux/macOS commands are platform-specific. Their absence
# on another platform is informational.
# ---------------------------------------------------------------------------

$script:PwshProfileHelpCommands = [System.Collections.Generic.List[object]]::new()

$PwshHelpBaseCatalog = @(
    # Core utilities
    [pscustomobject]@{ Name = 'Edit-Profile';        Description = 'Edit the PowerShell profile.';              Group = 'CORE & UTILITIES'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'touch';               Description = 'Create a file.';                            Group = 'CORE & UTILITIES'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'Find-File';           Description = 'Search for files.';                         Group = 'CORE & UTILITIES'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'Remove-ToRecycleBin'; Description = 'Move files to the Windows Recycle Bin.';    Group = 'CORE & UTILITIES'; Availability = 'Windows' }
    [pscustomobject]@{ Name = 'Remove-ToTrash';      Description = 'Move files to the desktop Trash.';          Group = 'CORE & UTILITIES'; Availability = 'Linux/macOS' }
    [pscustomobject]@{ Name = 'Get-PublicIP';        Description = 'Retrieve the public IP address.';           Group = 'CORE & UTILITIES'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'Get-Uptime';          Description = 'Display system uptime.';                    Group = 'CORE & UTILITIES'; Availability = 'Platform' }
    [pscustomobject]@{ Name = 'Get-SystemInfo';      Description = 'Display system information.';               Group = 'CORE & UTILITIES'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'Clear-DnsCache';      Description = 'Clear the DNS cache.';                      Group = 'CORE & UTILITIES'; Availability = 'Platform' }
    [pscustomobject]@{ Name = 'Start-AdminShell';    Description = 'Start an elevated shell.';                  Group = 'CORE & UTILITIES'; Availability = 'Platform' }

    # Navigation functions
    [pscustomobject]@{ Name = 'home';                Description = 'Navigate to the home directory.';           Group = 'NAVIGATION'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'desktop';             Description = 'Navigate to the Desktop directory.';        Group = 'NAVIGATION'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'documents';           Description = 'Navigate to the Documents directory.';      Group = 'NAVIGATION'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'downloads';           Description = 'Navigate to the Downloads directory.';      Group = 'NAVIGATION'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'temp';                Description = 'Navigate to the temporary directory.';      Group = 'NAVIGATION'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'up';                  Description = 'Navigate to a parent directory.';           Group = 'NAVIGATION'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'mkcd';                Description = 'Create a directory and navigate into it.';  Group = 'NAVIGATION'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'proot';               Description = 'Navigate to the pwsh-config runtime root.'; Group = 'NAVIGATION'; Availability = 'Core' }

    # Navigation aliases
    [pscustomobject]@{ Name = 'dtop';                Description = 'Alias for desktop.';                        Group = 'NAVIGATION'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'docs';                Description = 'Alias for documents.';                      Group = 'NAVIGATION'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'dl';                  Description = 'Alias for downloads.';                      Group = 'NAVIGATION'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'tmp';                 Description = 'Alias for temp.';                           Group = 'NAVIGATION'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'mcd';                 Description = 'Alias for mkcd.';                           Group = 'NAVIGATION'; Availability = 'Core' }

    # Git
    [pscustomobject]@{ Name = 'gst';                 Description = 'Show Git status.';                          Group = 'GIT'; Availability = 'Optional' }
    [pscustomobject]@{ Name = 'gbr';                 Description = 'List Git branches.';                        Group = 'GIT'; Availability = 'Optional' }
    [pscustomobject]@{ Name = 'glog';                Description = 'Show Git log.';                             Group = 'GIT'; Availability = 'Optional' }
    [pscustomobject]@{ Name = 'gdiff';               Description = 'Show Git diff.';                            Group = 'GIT'; Availability = 'Optional' }
    [pscustomobject]@{ Name = 'gds';                 Description = 'Show staged Git changes.';                  Group = 'GIT'; Availability = 'Optional' }
    [pscustomobject]@{ Name = 'groot';               Description = 'Navigate to the Git root.';                 Group = 'GIT'; Availability = 'Optional' }
    [pscustomobject]@{ Name = 'lg';                  Description = 'Launch Lazygit in the current repository.'; Group = 'GIT'; Availability = 'Optional' }

    # Help and discovery
    [pscustomobject]@{ Name = 'Get-ProfileHelp';     Description = 'Display this help.';                         Group = 'HELP & DISCOVERY'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'Find-ProfileCommand'; Description = 'Search available commands.';                 Group = 'HELP & DISCOVERY'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'Get-ProfileStatus';   Description = 'Return structured profile diagnostics.';     Group = 'HELP & DISCOVERY'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'Show-ProfileStatus';  Description = 'Display profile diagnostics.';               Group = 'HELP & DISCOVERY'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'Get-ProfileEditor';   Description = 'Show the configured editor.';               Group = 'HELP & DISCOVERY'; Availability = 'Core' }
)

foreach ($PwshHelpEntry in $PwshHelpBaseCatalog) {
    [void]$script:PwshProfileHelpCommands.Add($PwshHelpEntry)
}

# ---------------------------------------------------------------------------
# External tool command catalog
#
# Optional tool integrations are listed in shared module order.
# ---------------------------------------------------------------------------

$PwshHelpToolCatalog = [ordered]@{
    'DOCKER' = [ordered]@{
        'd'        = 'Run Docker commands.'
        'dc'       = 'Run Docker Compose.'
        'dps'      = 'List running containers.'
        'dpsa'     = 'List all containers.'
        'dlog'     = 'Show container logs.'
        'dexec'    = 'Run a command in a container.'
        'dstart'   = 'Start containers.'
        'dstop'    = 'Stop containers.'
        'drestart' = 'Restart containers.'
        'di'       = 'List images.'
        'dclean'   = 'Remove unused Docker data (asks first).'
    }
    'ZOXIDE' = [ordered]@{
        'z'  = 'Jump to a directory.'
        'zi' = 'Jump interactively.'
        'za' = 'Add a directory to the database.'
        'zr' = 'Remove a directory from the database.'
        'zq' = 'Query the database.'
        'zl' = 'List the database.'
        'zc' = 'Clear the database (asks first).'
    }
    'FZF' = [ordered]@{
        'Select-Fuzzy'        = 'Pick from piped strings.'
        'Find-FileFuzzy'      = 'Pick a file.'
        'Find-DirectoryFuzzy' = 'Pick a directory.'
        'Search-ContentFuzzy' = 'Pick from ripgrep matches.'
        'Find-HistoryFuzzy'   = 'Pick from command history.'
    }
    'EZA' = [ordered]@{
        'ls'          = 'List files with eza.'
        'll'          = 'Long listing.'
        'la'          = 'Long listing including hidden files.'
        'lt'          = 'Tree, two levels.'
        'treeg'       = 'Tree honoring .gitignore.'
        'llt'         = 'Long tree.'
        'lls'         = 'Long listing sorted by size.'
        'lsd'         = 'Directories only.'
        'Get-EzaInfo' = 'eza installation information.'
        'Test-Eza'    = 'eza smoke test.'
    }
    'BAT' = [ordered]@{
        'bathelp'     = 'PowerShell help through bat.'
        'batdiff'     = 'Git diff through bat.'
        'Get-BatInfo' = 'bat installation information.'
        'Test-Bat'    = 'bat smoke test.'
    }
    'RIPGREP' = [ordered]@{
        'Search-Text'      = 'Search file contents.'
        'Search-TextFiles' = 'List files containing matches.'
    }
    'DELTA' = [ordered]@{
        'Enable-DeltaGitPager'  = 'Use delta as the Git pager.'
        'Disable-DeltaGitPager' = 'Restore the previous Git pager.'
        'Get-DeltaStatus'       = 'Delta integration status.'
    }
}

foreach ($PwshHelpGroup in $PwshHelpToolCatalog.Keys) {
    foreach ($PwshHelpName in $PwshHelpToolCatalog[$PwshHelpGroup].Keys) {
        [void]$script:PwshProfileHelpCommands.Add(
            [pscustomobject]@{
                Name         = $PwshHelpName
                Description  = $PwshHelpToolCatalog[$PwshHelpGroup][$PwshHelpName]
                Group        = $PwshHelpGroup
                Availability = 'Optional'
            }
        )
    }
}

# ---------------------------------------------------------------------------
# Common aliases and external applications
# ---------------------------------------------------------------------------

$script:PwshProfileHelpAliases = @(
    'g' 'lg' 'n' 'which'
    'dtop' 'docs' 'dl' 'tmp' 'mcd'
    'ph' 'pf' 'pss'
    'z' 'zi' 'za' 'zr' 'zq' 'zl' 'zc'
    'eza-info' 'eza-test'
    'bat-info' 'bat-test'
)

# An entry can contain alternatives separated by '|'. The first available
# application satisfies the entry. Debian and Ubuntu may expose bat as
# batcat and fd as fdfind.
$script:PwshProfileHelpTools = @(
    'git'
    'lazygit'
    'nvim'
    'eza'
    'fzf'
    'bat|batcat'
    'fd|fdfind'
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
#
# These functions are redefined on every profile load.
# ---------------------------------------------------------------------------

function Get-PwshProfileHelpDirectory {
    <#
    .SYNOPSIS
        Resolves the profile module directory.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param()

    $State = Get-Variable -Name 'PwshProfileDirectory' -Scope Script -ErrorAction SilentlyContinue

    if (
        $null -ne $State -and
        $State.Value -is [string] -and
        -not [string]::IsNullOrWhiteSpace($State.Value)
    ) {
        return $State.Value
    }

    return $PSScriptRoot
}

function Get-PwshProfileLoaderState {
    <#
    .SYNOPSIS
        Reads a script-scope state variable without assuming it exists.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name
    )

    $Variable = Get-Variable -Name $Name -Scope Script -ErrorAction SilentlyContinue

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
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param()

    if ($IsWindows) { return 'Windows' }
    if ($IsLinux)   { return 'Linux' }
    if ($IsMacOS)   { return 'macOS' }
    return 'Unknown'
}

function Get-PwshProfileHelpCommand {
    <#
    .SYNOPSIS
        Finds a profile command while ignoring native executables.

    .DESCRIPTION
        Only aliases, functions, and cmdlets count as profile commands.
        Native applications cannot mask missing profile commands.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name
    )

    Get-Command -Name $Name -CommandType Alias, Function, Cmdlet -ErrorAction SilentlyContinue |
        Select-Object -First 1
}

function Get-PwshProfileHelpTool {
    <#
    .SYNOPSIS
        Resolves an external application from an alternatives entry.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Entry
    )

    $Alternatives = @($Entry -split '\|')

    $Found = $null
    $Command = $null

    foreach ($Alternative in $Alternatives) {
        $Command = Get-Command -Name $Alternative -CommandType Application -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($null -ne $Command) {
            $Found = $Alternative
            break
        }
    }

    [pscustomobject]@{
        Name    = $Alternatives[0]
        Command = $Command
        Found   = $Found
    }
}

function Get-PwshProfileDiagnosticState {
    <#
    .SYNOPSIS
        Reads accumulated diagnostics recorded by 00-core.ps1.
    #>
    [CmdletBinding()]
    param()

    $State = Get-PwshProfileLoaderState -Name 'PwshConfigDiagnostics'

    if (-not $State.Available) {
        return [pscustomobject]@{
            Available = $false
            Items     = @()
            Errors    = @()
            Warnings  = @()
            Invalid   = @()
        }
    }

    $Items = @(
        if ($null -ne $State.Value) { $State.Value }
    )

    $ValidItems = @(
        $Items | Where-Object { $null -ne $_ -and $null -ne $_.PSObject.Properties['Status'] }
    )

    $InvalidItems = @(
        $Items | Where-Object { $null -eq $_ -or $null -eq $_.PSObject.Properties['Status'] }
    )

    [pscustomobject]@{
        Available = $true
        Items     = $ValidItems
        Errors    = @($ValidItems | Where-Object Status -EQ 'Error')
        Warnings  = @($ValidItems | Where-Object Status -EQ 'Warning')
        Invalid   = $InvalidItems
    }
}

function ConvertTo-PwshProfileStateArray {
    <#
    .SYNOPSIS
        Normalizes a nullable loader value to an array.
    #>
    [CmdletBinding()]
    param(
        [AllowNull()]
        [object]$Value
    )

    if ($null -eq $Value) { return @() }
    return @($Value)
}

function Get-PwshProfileRecordMessage {
    <#
    .SYNOPSIS
        Reads a diagnostic message safely.
    #>
    [CmdletBinding()]
    param(
        [AllowNull()]
        [object]$Record
    )

    if ($null -eq $Record) {
        return 'No diagnostic details were supplied.'
    }

    if ($Record -is [string]) {
        return $Record
    }

    if (
        $null -ne $Record.PSObject.Properties['Message'] -and
        -not [string]::IsNullOrWhiteSpace([string]$Record.Message)
    ) {
        return [string]$Record.Message
    }

    return 'No diagnostic message was supplied.'
}

function Get-PwshProfileRecordProperty {
    <#
    .SYNOPSIS
        Reads an optional diagnostic property safely.
    #>
    [CmdletBinding()]
    param(
        [AllowNull()]
        [object]$Record,

        [Parameter(Mandatory)]
        [string]$Name,

        [string]$Default = 'Not reported'
    )

    if (
        $null -ne $Record -and
        $null -ne $Record.PSObject.Properties[$Name] -and
        -not [string]::IsNullOrWhiteSpace([string]$Record.$Name)
    ) {
        return [string]$Record.$Name
    }

    return $Default
}

function ConvertTo-PwshProfileModuleName {
    <#
    .SYNOPSIS
        Normalizes a loader module entry to its file name.
    #>
    [CmdletBinding()]
    param(
        [AllowNull()]
        [object]$Value
    )

    if ($Value -isnot [string] -or [string]::IsNullOrWhiteSpace($Value)) {
        return $null
    }

    return [System.IO.Path]::GetFileName($Value)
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

        Availability describes the current session. It does not
        independently verify whether a command was loaded by this profile.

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
        $script:PwshProfileHelpCommands | Where-Object Group -EQ 'HELP & DISCOVERY'
    )
    foreach ($Item in $QuickCommands) {
        $AliasName = switch ($Item.Name) {
            'Get-ProfileHelp'     { 'ph' }
            'Find-ProfileCommand' { 'pf' }
            'Show-ProfileStatus'  { 'pss' }
            default               { $null }
        }
        if ($AliasName) {
            Write-Host ('  {0,-8} {1}' -f $AliasName, $Item.Description)
        }
    }
    Write-Host '  pf <name> -All                  Include duplicate or shadowed commands'
    Write-Host '  pf nvim -CommandType Application Search for an external application'

    Write-Host "`nProfile modules (expected load order)" -ForegroundColor Yellow
    foreach ($Module in $script:PwshProfileHelpModules) {
        $ModulePath = Join-Path -Path $ProfileDirectory -ChildPath $Module
        $Exists = Test-Path -LiteralPath $ModulePath -PathType Leaf
        $ModuleStatus = if ($Exists) { 'Present' } else { 'Missing' }
        $Color = if ($Exists) { 'Green' } else { 'Red' }
        Write-Host ('  {0,-24} {1}' -f $Module, $ModuleStatus) -ForegroundColor $Color
    }

    Write-Host "`nProfile command inventory" -ForegroundColor Yellow
    $Groups = @(
        $script:PwshProfileHelpCommands.Group | Select-Object -Unique
    )
    foreach ($GroupName in $Groups) {
        Write-Host ('  {0}' -f $GroupName) -ForegroundColor Cyan
        $GroupItems = @(
            $script:PwshProfileHelpCommands | Where-Object Group -EQ $GroupName
        )
        foreach ($Item in $GroupItems) {
            $CommandAvailable = $null -ne (Get-PwshProfileHelpCommand -Name $Item.Name)
            $DisplayStatus = if ($CommandAvailable) { 'Available' } else { 'Not currently available' }
            $Color = if ($CommandAvailable) { 'Green' } elseif ($Item.Availability -eq 'Core') { 'Yellow' } else { 'DarkGray' }
            Write-Host ('    {0,-24} {1,-24} {2}' -f $Item.Name, $DisplayStatus, $Item.Description) -ForegroundColor $Color
        }
    }

    Write-Host "`nCommon aliases" -ForegroundColor Yellow
    foreach ($AliasName in $script:PwshProfileHelpAliases) {
        $AliasCommand = Get-Command -Name $AliasName -CommandType Alias -ErrorAction SilentlyContinue |
            Select-Object -First 1
        if ($AliasCommand) {
            Write-Host ('  {0,-12} {1}' -f $AliasName, $AliasCommand.Definition)
        }
    }

    Write-Host "`nAvailable optional external tools" -ForegroundColor Yellow
    foreach ($ToolEntry in $script:PwshProfileHelpTools) {
        $Tool = Get-PwshProfileHelpTool -Entry $ToolEntry
        if ($Tool.Command) {
            $FoundNote = if ($Tool.Found -and $Tool.Found -ne $Tool.Name) {
                ' (as {0})' -f $Tool.Found
            } else {
                ''
            }
            Write-Host ('  {0}{1}' -f $Tool.Name, $FoundNote) -ForegroundColor Green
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
        Performs local-only diagnostics and returns a structured object.

        Loader-reported state, module diagnostic history, filesystem
        observations, and command availability are reported separately.
        Missing loader state is represented explicitly and never
        interpreted as successful loading.

        Summary status:
            REVIEW  A confirmed required problem was found.
            UNKNOWN No confirmed problem was found, but loader state is
                    incomplete or unavailable.
            OK      All required state is available and healthy.

        Optional tools and platform-specific commands are informational.
        Their absence does not alone make the status REVIEW.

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
    $DirectoryExists = Test-Path -LiteralPath $ProfileDirectory -PathType Container

    # Resolve runtime root from the profile module directory.
    $RuntimeRoot = if ($ProfileDirectory) {
        Split-Path -Path $ProfileDirectory -Parent
    } else {
        $null
    }

    # Read loader lifecycle state.
    $LoadedState          = Get-PwshProfileLoaderState -Name 'PwshProfileLoadedModules'
    $SkippedState         = Get-PwshProfileLoaderState -Name 'PwshProfileSkippedModules'
    $FailedState          = Get-PwshProfileLoaderState -Name 'PwshProfileFailedModules'
    $PlatformState        = Get-PwshProfileLoaderState -Name 'PwshProfilePlatform'
    $PlatformStatusState  = Get-PwshProfileLoaderState -Name 'PwshProfilePlatformStatus'
    $CustomizationState   = Get-PwshProfileLoaderState -Name 'PwshProfileCustomizationStatus'
    $LoadErrorsState      = Get-PwshProfileLoaderState -Name 'PwshProfileLoadErrors'
    $LoadWarningsState    = Get-PwshProfileLoaderState -Name 'PwshProfileLoadWarnings'

    # Diagnostic history is independent of loader lifecycle state.
    $DiagnosticState = Get-PwshProfileDiagnosticState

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

    $LoaderStateAvailable = @($LoaderStates | Where-Object { -not $_.Available }).Count -eq 0

    $LoaderStateProperties = [pscustomobject]@{
        LoadedModules       = $LoadedState.Available
        SkippedModules      = $SkippedState.Available
        FailedModules       = $FailedState.Available
        Platform            = $PlatformState.Available
        PlatformStatus      = $PlatformStatusState.Available
        CustomizationStatus = $CustomizationState.Available
        LoadErrors          = $LoadErrorsState.Available
        LoadWarnings        = $LoadWarningsState.Available
    }

    # Normalize loader collections.
    $LoadedModules = ConvertTo-PwshProfileStateArray -Value $LoadedState.Value
    $SkippedModules = ConvertTo-PwshProfileStateArray -Value $SkippedState.Value
    $FailedModules = ConvertTo-PwshProfileStateArray -Value $FailedState.Value

    $LoadErrors = @(
        ConvertTo-PwshProfileStateArray -Value $LoadErrorsState.Value |
            Where-Object { $null -ne $_ -and -not [string]::IsNullOrWhiteSpace([string]$_) }
    )
    $LoadWarnings = @(
        ConvertTo-PwshProfileStateArray -Value $LoadWarningsState.Value |
            Where-Object { $null -ne $_ -and -not [string]::IsNullOrWhiteSpace([string]$_) }
    )

    # Normalize module entries so loader paths and file names can be compared.
    $LoadedModuleNames  = @($LoadedModules  | ForEach-Object { ConvertTo-PwshProfileModuleName -Value $_ } | Where-Object { $null -ne $_ })
    $SkippedModuleNames = @($SkippedModules | ForEach-Object { ConvertTo-PwshProfileModuleName -Value $_ } | Where-Object { $null -ne $_ })
    $FailedModuleNames  = @($FailedModules  | ForEach-Object { ConvertTo-PwshProfileModuleName -Value $_ } | Where-Object { $null -ne $_ })

    # Detect module reports that contradict one another.
    $LoadedFailedConflicts  = @($LoadedModuleNames  | Where-Object { $_ -in $FailedModuleNames  } | Select-Object -Unique)
    $LoadedSkippedConflicts = @($LoadedModuleNames  | Where-Object { $_ -in $SkippedModuleNames } | Select-Object -Unique)
    $FailedSkippedConflicts = @($FailedModuleNames  | Where-Object { $_ -in $SkippedModuleNames } | Select-Object -Unique)

    $KnownModuleNames = @($script:PwshProfileHelpModules)
    $UnknownLoadedModules  = @($LoadedModuleNames  | Where-Object { $_ -notin $KnownModuleNames } | Select-Object -Unique)
    $UnknownSkippedModules = @($SkippedModuleNames | Where-Object { $_ -notin $KnownModuleNames } | Select-Object -Unique)
    $UnknownFailedModules  = @($FailedModuleNames  | Where-Object { $_ -notin $KnownModuleNames } | Select-Object -Unique)

    # Filesystem observations and loader reports remain separate.
    $ModuleResults = @(
        foreach ($Module in $script:PwshProfileHelpModules) {
            $ModulePath = Join-Path -Path $ProfileDirectory -ChildPath $Module
            $Exists = Test-Path -LiteralPath $ModulePath -PathType Leaf
            $Loaded = $Module -in $LoadedModuleNames
            $Skipped = $Module -in $SkippedModuleNames
            $Failed = $Module -in $FailedModuleNames

            $ModuleStatus = if ($Failed) {
                'Failed'
            } elseif ($Loaded) {
                'Loaded'
            } elseif ($Skipped) {
                'Skipped'
            } elseif (-not $Exists) {
                'Missing'
            } elseif (-not $LoaderStateAvailable) {
                'Present; loader state unavailable'
            } else {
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
    )

    $MissingModules = @($ModuleResults | Where-Object { -not $_.Exists })
    $UnreportedModules = @(
        $ModuleResults | Where-Object {
            $_.Exists -and -not $_.Loaded -and -not $_.Skipped -and -not $_.Failed
        }
    )

    # Platform information.
    $DetectedPlatform = if (
        $PlatformState.Available -and -not [string]::IsNullOrWhiteSpace([string]$PlatformState.Value)
    ) {
        [string]$PlatformState.Value
    } else {
        Get-PwshProfilePlatformName
    }

    $PlatformStatus = if ($PlatformStatusState.Available) {
        [string]$PlatformStatusState.Value
    } else {
        'Not reported by loader'
    }

    $PlatformFileName = switch ($DetectedPlatform.ToLowerInvariant()) {
        'windows' { 'windows.ps1' }
        'linux'   { 'linux.ps1' }
        'macos'   { 'macos.ps1' }
        default   { $null }
    }

    $PlatformDirectory = if ($RuntimeRoot) {
        Join-Path -Path $RuntimeRoot -ChildPath 'profile.d'
    } else {
        $null
    }

    $PlatformFilePath = if ($PlatformDirectory -and $PlatformFileName) {
        Join-Path -Path $PlatformDirectory -ChildPath $PlatformFileName
    } else {
        $null
    }

    $PlatformFileExists = if ($PlatformFilePath) {
        Test-Path -LiteralPath $PlatformFilePath -PathType Leaf
    } else {
        $false
    }

    # Customization is user-owned and is not required to exist.
    $CustomizationStatus = if ($CustomizationState.Available) {
        [string]$CustomizationState.Value
    } else {
        'Not reported by loader'
    }

    $CustomizationPath = if ($RuntimeRoot) {
        Join-Path -Path $RuntimeRoot -ChildPath 'HETFSCustom.ps1'
    } else {
        $null
    }

    $CustomizationFileExists = if ($CustomizationPath) {
        Test-Path -LiteralPath $CustomizationPath -PathType Leaf
    } else {
        $false
    }

    # Command availability is a session observation, not proof of ownership.
    $CommandResults = @(
        foreach ($Item in $script:PwshProfileHelpCommands) {
            $Command = Get-PwshProfileHelpCommand -Name $Item.Name

            [pscustomobject]@{
                Name         = $Item.Name
                Description  = $Item.Description
                Group        = $Item.Group
                Availability = $Item.Availability
                Available    = ($null -ne $Command)
                CommandType  = if ($Command) { [string]$Command.CommandType } else { $null }
                Source       = if ($Command) { $Command.Source } else { $null }
            }
        }
    )

    $MissingCoreCommands = @(
        $CommandResults | Where-Object { -not $
