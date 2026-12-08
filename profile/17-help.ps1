#Requires -Version 7.0

<#
.SYNOPSIS
Provides profile help, command discovery, and local diagnostics.

.DESCRIPTION
Maintains a documented command catalog and reports commands currently
available in the session.

Get-ProfileStatus returns structured diagnostic data.
Show-ProfileStatus presents that data in a human-readable format.

Loader lifecycle state, module diagnostic history, filesystem
observations, and command availability are reported separately.

Missing or invalid loader state is never interpreted as successful
loading. Command availability is not proof of profile ownership.

This module is portable across Windows, Linux, and macOS.

.NOTES
Project:  https://github.com/hetfs/pwsh-config
Module:   profile/17-help.ps1
Requires: PowerShell 7.0+

This file must be dot-sourced by the profile loader.

Native executables do not satisfy profile command availability.
Public aliases are validated against their expected targets.

#>

---------------------------------------------------------------------------

Inventory

---------------------------------------------------------------------------

$script:PwshProfileHelpModules = @(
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
'10-docker.ps1'
'11-zoxide.ps1'
'12-fzf.ps1'
'13-eza.ps1'
'14-bat.ps1'
'15-ripgrep.ps1'
'16-delta.ps1'
'17-help.ps1'
)

$script:PwshProfileHelpCommands = [System.Collections.Generic.List[object]]::new()

$PwshHelpBaseCatalog = @(
# Core utilities
[pscustomobject]@{
Name = 'Edit-Profile'
Description = 'Edit the PowerShell profile.'
Group = 'CORE & UTILITIES'
Availability = 'Core'
}
[pscustomobject]@{
Name = 'touch'
Description = 'Create a file.'
Group = 'CORE & UTILITIES'
Availability = 'Core'
}
[pscustomobject]@{
Name = 'Find-File'
Description = 'Search for files.'
Group = 'CORE & UTILITIES'
Availability = 'Core'
}
[pscustomobject]@{
Name = 'Remove-ToRecycleBin'
Description = 'Move files to the Windows Recycle Bin.'
Group = 'CORE & UTILITIES'
Availability = 'Windows'
}
[pscustomobject]@{
Name = 'Remove-ToTrash'
Description = 'Move files to the desktop Trash.'
Group = 'CORE & UTILITIES'
Availability = 'Linux/macOS'
}
[pscustomobject]@{
Name = 'Get-PublicIP'
Description = 'Retrieve the public IP address.'
Group = 'CORE & UTILITIES'
Availability = 'Core'
}
[pscustomobject]@{
Name = 'Get-Uptime'
Description = 'Display system uptime.'
Group = 'CORE & UTILITIES'
Availability = 'Platform'
}
[pscustomobject]@{
Name = 'Get-SystemInfo'
Description = 'Display system information.'
Group = 'CORE & UTILITIES'
Availability = 'Core'
}
[pscustomobject]@{
Name = 'Clear-DnsCache'
Description = 'Clear the DNS cache.'
Group = 'CORE & UTILITIES'
Availability = 'Platform'
}
[pscustomobject]@{
Name = 'Start-AdminShell'
Description = 'Start an elevated shell.'
Group = 'CORE & UTILITIES'
Availability = 'Platform'
}

# Navigation functions
[pscustomobject]@{
    Name = 'home'
    Type = 'Function'
    Description = "Navigate to the user's home directory."
    Group = 'NAVIGATION'
    Availability = 'Core'
}
[pscustomobject]@{
    Name = 'desktop'
    Type = 'Function'
    Description = "Navigate to the user's Desktop directory."
    Group = 'NAVIGATION'
    Availability = 'Core'
}
[pscustomobject]@{
    Name = 'documents'
    Type = 'Function'
    Description = "Navigate to the user's Documents directory."
    Group = 'NAVIGATION'
    Availability = 'Core'
}
[pscustomobject]@{
    Name = 'downloads'
    Type = 'Function'
    Description = "Navigate to the user's Downloads directory."
    Group = 'NAVIGATION'
    Availability = 'Core'
}
[pscustomobject]@{
    Name = 'temp'
    Type = 'Function'
    Description = 'Navigate to the temporary directory.'
    Group = 'NAVIGATION'
    Availability = 'Core'
}
[pscustomobject]@{
    Name = 'up'
    Type = 'Function'
    Description = 'Move up one or more directory levels.'
    Group = 'NAVIGATION'
    Availability = 'Core'
}
[pscustomobject]@{
    Name = 'mkcd'
    Type = 'Function'
    Description = 'Create a directory and navigate into it.'
    Group = 'NAVIGATION'
    Availability = 'Core'
}
[pscustomobject]@{
    Name = 'proot'
    Type = 'Function'
    Description = 'Navigate to the pwsh-config profile runtime root.'
    Group = 'NAVIGATION'
    Availability = 'Core'
}

# Navigation aliases
[pscustomobject]@{
    Name = 'dtop'
    Type = 'Alias'
    Target = 'desktop'
    Description = 'Alias for desktop.'
    Group = 'NAVIGATION'
    Availability = 'Core'
}
[pscustomobject]@{
    Name = 'docs'
    Type = 'Alias'
    Target = 'documents'
    Description = 'Alias for documents.'
    Group = 'NAVIGATION'
    Availability = 'Core'
}
[pscustomobject]@{
    Name = 'dl'
    Type = 'Alias'
    Target = 'downloads'
    Description = 'Alias for downloads.'
    Group = 'NAVIGATION'
    Availability = 'Core'
}
[pscustomobject]@{
    Name = 'tmp'
    Type = 'Alias'
    Target = 'temp'
    Description = 'Alias for temp.'
    Group = 'NAVIGATION'
    Availability = 'Core'
}
[pscustomobject]@{
    Name = 'mcd'
    Type = 'Alias'
    Target = 'mkcd'
    Description = 'Alias for mkcd.'
    Group = 'NAVIGATION'
    Availability = 'Core'
}

# Git
[pscustomobject]@{
    Name = 'gst'
    Description = 'Show Git status.'
    Group = 'GIT'
    Availability = 'Optional'
}
[pscustomobject]@{
    Name = 'gbr'
    Description = 'List Git branches.'
    Group = 'GIT'
    Availability = 'Optional'
}
[pscustomobject]@{
    Name = 'glog'
    Description = 'Show Git log.'
    Group = 'GIT'
    Availability = 'Optional'
}
[pscustomobject]@{
    Name = 'gdiff'
    Description = 'Show Git diff.'
    Group = 'GIT'
    Availability = 'Optional'
}
[pscustomobject]@{
    Name = 'gds'
    Description = 'Show staged Git changes.'
    Group = 'GIT'
    Availability = 'Optional'
}
[pscustomobject]@{
    Name = 'groot'
    Description = 'Navigate to the Git root.'
    Group = 'GIT'
    Availability = 'Optional'
}

# Help and discovery
[pscustomobject]@{
    Name = 'Get-ProfileHelp'
    Description = 'Display this help.'
    Group = 'HELP & DISCOVERY'
    Availability = 'Core'
}
[pscustomobject]@{
    Name = 'Find-ProfileCommand'
    Description = 'Search available commands.'
    Group = 'HELP & DISCOVERY'
    Availability = 'Core'
}
[pscustomobject]@{
    Name = 'Get-ProfileStatus'
    Description = 'Return structured profile diagnostics.'
    Group = 'HELP & DISCOVERY'
    Availability = 'Core'
}
[pscustomobject]@{
    Name = 'Show-ProfileStatus'
    Description = 'Display profile diagnostics.'
    Group = 'HELP & DISCOVERY'
    Availability = 'Core'
}
[pscustomobject]@{
    Name = 'Get-ProfileEditor'
    Description = 'Show the configured editor.'
    Group = 'HELP & DISCOVERY'
    Availability = 'Core'
}

)

foreach ($PwshHelpEntry in $PwshHelpBaseCatalog) {
[void]$script:PwshProfileHelpCommands.Add($PwshHelpEntry)
}

Optional tool integrations, kept in module order.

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
Name = $PwshHelpName
Description = $PwshHelpToolCatalog[$PwshHelpGroup][$PwshHelpName]
Group = $PwshHelpGroup
Availability = 'Optional'
}
)
}
}

Common aliases displayed only when currently available.

$script:PwshProfileHelpAliases = @(
'g', 'lg', 'n', 'which', 'ph', 'pf', 'pss',
'dtop', 'docs', 'dl', 'tmp', 'mcd',
'z', 'zi', 'za', 'zr', 'zq', 'zl', 'zc',
'eza-info', 'eza-test', 'bat-info', 'bat-test'
)

External applications. Alternatives are separated by '|'.

The first alternative is the canonical display name.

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

Remove-Variable -Name @(
'PwshHelpBaseCatalog',
'PwshHelpToolCatalog',
'PwshHelpEntry',
'PwshHelpGroup',
'PwshHelpName'
) -ErrorAction SilentlyContinue

---------------------------------------------------------------------------

Internal helpers

---------------------------------------------------------------------------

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
        Value = $null
    }
}

return [pscustomobject]@{
    Available = $true
    Value = $Variable.Value
}

}

function Get-PwshProfilePathState {
<#
.SYNOPSIS
Inspects a filesystem path without changing it.

.DESCRIPTION
    Returns Exists, Valid, and InspectionError separately. A path that
    cannot be inspected is not silently reported as missing.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$Path,

    [Parameter(Mandatory)]
    [ValidateSet('File', 'Directory')]
    [string]$ExpectedType
)

try {
    $Item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop

    $IsDirectory = [bool]$Item.PSIsContainer
    $IsExpectedType = if ($ExpectedType -eq 'Directory') {
        $IsDirectory
    }
    else {
        -not $IsDirectory
    }

    $IsRegularEntry = -not (
        $Item.Attributes -band [System.IO.FileAttributes]::ReparsePoint
    )

    return [pscustomobject]@{
        Path = $Path
        Exists = $true
        Valid = ($IsExpectedType -and $IsRegularEntry)
        InspectionError = $null
    }
}
catch {
    $ItemNotFound = $_.CategoryInfo.Category -eq 'ObjectNotFound'

    return [pscustomobject]@{
        Path = $Path
        Exists = $false
        Valid = $false
        InspectionError = if ($ItemNotFound) {
            $null
        }
        else {
            $_.Exception.Message
        }
    }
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

function Get-PwshProfileHelpCommand {
<#
.SYNOPSIS
Finds an effective profile-style command by name.

.DESCRIPTION
    Only aliases, functions, and cmdlets count. Native applications
    do not satisfy profile command availability.

    When ExpectedTarget is supplied, an alias must point to that
    exact target to be considered available.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$Name,

    [AllowNull()]
    [string]$ExpectedTarget
)

$Command = Get-Command -Name $Name -CommandType Alias, Function, Cmdlet -ErrorAction SilentlyContinue |
    Select-Object -First 1

if ($null -eq $Command) {
    return $null
}

if (-not [string]::IsNullOrWhiteSpace($ExpectedTarget)) {
    if (
        $Command.CommandType -ne 'Alias' -or
        $Command.Definition -ne $ExpectedTarget
    ) {
        return $null
    }
}

return $Command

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

$Alternatives = @(
    $Entry -split '\|' |
        ForEach-Object { $_.Trim() } |
        Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
)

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
    Name = if ($Alternatives.Count -gt 0) { $Alternatives[0] } else { $Entry }
    Command = $Command
    Found = $Found
}

}

function Get-PwshProfileDiagnosticState {
<#
.SYNOPSIS
Reads diagnostic history initialized by 00-core.ps1.
#>
[CmdletBinding()]
param()

$DiagnosticState = Get-PwshProfileLoaderState -Name 'PwshConfigDiagnostics'

if (-not $DiagnosticState.Available -or $null -eq $DiagnosticState.Value) {
    return [pscustomobject]@{
        Available = $false
        Items = @()
        Errors = @()
        Warnings = @()
        Invalid = $false
    }
}

try {
    $Items = @($DiagnosticState.Value)

    $InvalidItems = @(
        $Items | Where-Object {
            $null -eq $_ -or
            $null -eq $_.PSObject.Properties['Status'] -or
            [string]::IsNullOrWhiteSpace([string]$_.Status)
        }
    )

    $ValidItems = @(
        $Items | Where-Object {
            $null -ne $_ -and
            $null -ne $_.PSObject.Properties['Status'] -and
            -not [string]::IsNullOrWhiteSpace([string]$_.Status)
        }
    )

    return [pscustomobject]@{
        Available = $true
        Items = $Items
        Errors = @($ValidItems | Where-Object { $_.Status -eq 'Error' })
        Warnings = @($ValidItems | Where-Object { $_.Status -eq 'Warning' })
        Invalid = ($InvalidItems.Count -gt 0)
    }
}
catch {
    return [pscustomobject]@{
        Available = $false
        Items = @()
        Errors = @()
        Warnings = @()
        Invalid = $true
    }
}

}

function ConvertTo-PwshProfileStringArray {
<#
.SYNOPSIS
Normalizes a state value into a flat string array.
#>
[CmdletBinding()]
param(
[AllowNull()]
[object]$Value
)

if ($null -eq $Value) {
    return ,@()
}

$Result = [System.Collections.Generic.List[string]]::new()

$Items = if ($Value -is [string]) {
    @($Value)
}
else {
    @($Value)
}

foreach ($Item in $Items) {
    if ($null -eq $Item) {
        continue
    }

    $StringValue = [string]$Item

    if (-not [string]::IsNullOrWhiteSpace($StringValue)) {
        [void]$Result.Add($StringValue)
    }
}

return ,@($Result.ToArray())

}

function Test-PwshProfileCollectionState {
<#
.SYNOPSIS
Validates a loader state collection.
#>
[CmdletBinding()]
param(
[Parameter(Mandatory)]
[psobject]$State
)

if (-not $State.Available) {
    return $false
}

if ($null -eq $State.Value -or $State.Value -is [string]) {
    return $true
}

return $State.Value -is [System.Collections.IEnumerable]

}

---------------------------------------------------------------------------

Help

---------------------------------------------------------------------------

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
        Where-Object { $_.Group -eq 'HELP & DISCOVERY' }
)

foreach ($Item in $QuickCommands) {
    $AliasName = switch ($Item.Name) {
        'Get-ProfileHelp' { 'ph' }
        'Find-ProfileCommand' { 'pf' }
        'Show-ProfileStatus' { 'pss' }
        default { $null }
    }

    if ($AliasName) {
        Write-Host ('  {0,-8} {1}' -f $AliasName, $Item.Description)
    }
}

Write-Host '  pf <name> -All       Include duplicate or shadowed commands'
Write-Host '  pf nvim -CommandType Application'
Write-Host '                       Search for an external application'

Write-Host "`nProfile modules (expected load order)" -ForegroundColor Yellow

foreach ($Module in $script:PwshProfileHelpModules) {
    $ModulePath = Join-Path -Path $ProfileDirectory -ChildPath $Module
    $PathState = Get-PwshProfilePathState -Path $ModulePath -ExpectedType File

    $ModuleStatus = if ($PathState.Valid) {
        'Present'
    }
    elseif ($PathState.InspectionError) {
        'Inspection failed'
    }
    else {
        'Missing or invalid'
    }

    $Color = if ($PathState.Valid) {
        'Green'
    }
    elseif ($PathState.InspectionError) {
        'Yellow'
    }
    else {
        'Red'
    }

    Write-Host ('  {0,-24} {1}' -f $Module, $ModuleStatus) -ForegroundColor $Color
}

Write-Host "`nProfile command inventory" -ForegroundColor Yellow

$Groups = @(
    $script:PwshProfileHelpCommands.Group |
        Select-Object -Unique
)

foreach ($GroupName in $Groups) {
    Write-Host ('  {0}' -f $GroupName) -ForegroundColor Cyan

    $GroupItems = @(
        $script:PwshProfileHelpCommands |
            Where-Object { $_.Group -eq $GroupName }
    )

    foreach ($Item in $GroupItems) {
        $ExpectedTarget = if ($Item.Type -eq 'Alias') {
            $Item.Target
        }
        else {
            $null
        }

        $CommandAvailable = $null -ne (
            Get-PwshProfileHelpCommand -Name $Item.Name -ExpectedTarget $ExpectedTarget
        )

        $DisplayStatus = if ($CommandAvailable) {
            if ($Item.Type -eq 'Alias') {
                'Available -> {0}' -f $Item.Target
            }
            else {
                'Available'
            }
        }
        elseif ($Item.Type -eq 'Alias') {
            'Missing or incorrect target'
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
            '    {0,-24} {1,-34} {2}' -f
            $Item.Name,
            $DisplayStatus,
            $Item.Description
        ) -ForegroundColor $Color
    }
}

Write-Host "`nCommon aliases" -ForegroundColor Yellow

foreach ($AliasName in $script:PwshProfileHelpAliases) {
    $AliasCommand = Get-Command -Name $AliasName -CommandType Alias -ErrorAction SilentlyContinue |
        Select-Object -First 1

    if ($null -ne $AliasCommand) {
        Write-Host ('  {0,-12} {1}' -f $AliasName, $AliasCommand.Definition)
    }
}

Write-Host "`nAvailable optional external tools" -ForegroundColor Yellow

foreach ($ToolEntry in $script:PwshProfileHelpTools) {
    $Tool = Get-PwshProfileHelpTool -Entry $ToolEntry

    if ($null -ne $Tool.Command) {
        Write-Host ('  {0}' -f $Tool.Name) -ForegroundColor Green
    }
}

Write-Host ''

}

---------------------------------------------------------------------------

Structured diagnostics

---------------------------------------------------------------------------

function Get-ProfileStatus {
<#
.SYNOPSIS
Returns structured profile status and diagnostic information.

.DESCRIPTION
    Performs local-only diagnostics and returns a structured object
    suitable for formatting, filtering, serialization, or automation.

    Loader-reported state, module diagnostic history, filesystem
    observations, and command availability are reported separately.

    Summary status:
      REVIEW   A required problem was found.
      UNKNOWN  No confirmed problem was found, but loader state is
               unavailable or incomplete.
      OK       All required checks passed.

    Optional tools and platform-specific commands are informational.
    Their absence alone does not make the status REVIEW.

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
$DirectoryState = Get-PwshProfilePathState -Path $ProfileDirectory -ExpectedType Directory

# Loader lifecycle state.
$LoadedState = Get-PwshProfileLoaderState -Name 'PwshProfileLoadedModules'
$SkippedState = Get-PwshProfileLoaderState -Name 'PwshProfileSkippedModules'
$FailedState = Get-PwshProfileLoaderState -Name 'PwshProfileFailedModules'
$PlatformState = Get-PwshProfileLoaderState -Name 'PwshProfilePlatform'
$PlatformStatusState = Get-PwshProfileLoaderState -Name 'PwshProfilePlatformStatus'
$CustomizationState = Get-PwshProfileLoaderState -Name 'PwshProfileCustomizationStatus'
$LoadErrorsState = Get-PwshProfileLoaderState -Name 'PwshProfileLoadErrors'
$LoadWarningsState = Get-PwshProfileLoaderState -Name 'PwshProfileLoadWarnings'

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

$LoaderPropertiesPresent = @(
    $LoaderStates | Where-Object { -not $_.Available }
).Count -eq 0

$LoadedCollectionValid = Test-PwshProfileCollectionState -State $LoadedState
$SkippedCollectionValid = Test-PwshProfileCollectionState -State $SkippedState
$FailedCollectionValid = Test-PwshProfileCollectionState -State $FailedState
$LoadErrorsCollectionValid = Test-PwshProfileCollectionState -State $LoadErrorsState
$LoadWarningsCollectionValid = Test-PwshProfileCollectionState -State $LoadWarningsState

$LoaderCollectionsValid = (
    $LoadedCollectionValid -and
    $SkippedCollectionValid -and
    $FailedCollectionValid -and
    $LoadErrorsCollectionValid -and
    $LoadWarningsCollectionValid
)

$LoaderStateAvailable = (
    $LoaderPropertiesPresent -and
    $LoaderCollectionsValid
)

# Normalize loader collections for display and comparison.
$LoadedModules = if ($LoadedCollectionValid) {
    ConvertTo-PwshProfileStringArray -Value $LoadedState.Value
}
else {
    @()
}

$SkippedModules = if ($SkippedCollectionValid) {
    ConvertTo-PwshProfileStringArray -Value $SkippedState.Value
}
else {
    @()
}

$FailedModules = if ($FailedCollectionValid) {
    ConvertTo-PwshProfileStringArray -Value $FailedState.Value
}
else {
    @()
}

$LoadErrors = if ($LoadErrorsCollectionValid) {
    ConvertTo-PwshProfileStringArray -Value $LoadErrorsState.Value
}
else {
    @()
}

$LoadWarnings = if ($LoadWarningsCollectionValid) {
    ConvertTo-PwshProfileStringArray -Value $LoadWarningsState.Value
}
else {
    @()
}

$LoaderStateProperties = [pscustomobject]@{
    LoadedModules = $LoadedState.Available
    SkippedModules = $SkippedState.Available
    FailedModules = $FailedState.Available
    Platform = $PlatformState.Available
    PlatformStatus = $PlatformStatusState.Available
    CustomizationStatus = $CustomizationState.Available
    LoadErrors = $LoadErrorsState.Available
    LoadWarnings = $LoadWarningsState.Available
    CollectionsValid = $LoaderCollectionsValid
}

# Core module diagnostics are independent of loader lifecycle state.
$DiagnosticState = Get-PwshProfileDiagnosticState

# Module inventory: filesystem state and loader state are separate facts.
$ModuleResults = @(
    foreach ($Module in $script:PwshProfileHelpModules) {
        $ModulePath = Join-Path -Path $ProfileDirectory -ChildPath $Module
        $PathState = Get-PwshProfilePathState -Path $ModulePath -ExpectedType File

        $Loaded = $Module -in $LoadedModules
        $Skipped = $Module -in $SkippedModules
        $Failed = $Module -in $FailedModules

        $ConflictingState = (
            ($Loaded -and $Skipped) -or
            ($Loaded -and $Failed) -or
            ($Skipped -and $Failed)
        )

        $ModuleStatus = if ($ConflictingState) {
            'Inconsistent loader state'
        }
        elseif ($Failed) {
            'Failed'
        }
        elseif ($Skipped) {
            'Skipped'
        }
        elseif ($Loaded) {
            'Loaded'
        }
        elseif (-not $PathState.Valid) {
            if ($PathState.InspectionError) {
                'Inspection failed'
            }
            else {
                'Missing or invalid'
            }
        }
        elseif (-not $LoaderStateAvailable) {
            'Present; loader state unavailable'
        }
        else {
            'Present; not reported loaded'
        }

        [pscustomobject]@{
            Name = $Module
            Path = $ModulePath
            Exists = $PathState.Exists
            Valid = $PathState.Valid
            InspectionError = $PathState.InspectionError
            Loaded = $Loaded
            Skipped = $Skipped
            Failed = $Failed
            Inconsistent = $ConflictingState
            Status = $ModuleStatus
        }
    }
)

$MissingModules = @(
    $ModuleResults | Where-Object { -not $_.Valid -and -not $_.InspectionError }
)

$ModuleInspectionErrors = @(
    $ModuleResults | Where-Object { $_.InspectionError }
)

$UnreportedModules = @(
    $ModuleResults | Where-Object {
        $_.Valid -and
        -not $_.Loaded -and
        -not $_.Skipped -and
        -not $_.Failed
    }
)

$InconsistentModules = @(
    $ModuleResults | Where-Object Inconsistent
)

# Command availability is a session observation, not proof of ownership.
# Alias catalog entries must also match their declared targets.
$CommandResults = @(
    foreach ($Item in $script:PwshProfileHelpCommands) {
        $ExpectedTarget = if ($Item.Type -eq 'Alias') {
            $Item.Target
        }
        else {
            $null
        }

        $Command = Get-PwshProfileHelpCommand -Name $Item.Name -ExpectedTarget $ExpectedTarget

        [pscustomobject]@{
            Name = $Item.Name
            Description = $Item.Description
            Group = $Item.Group
            Type = $Item.Type
            Target = $Item.Target
            Availability = $Item.Availability
            Available = ($null -ne $Command)
            CommandType = if ($Command) { [string]$Command.CommandType } else { $null }
            Source = if ($Command) { $Command.Source } else { $null }
            ActualDefinition = if ($Command -and $Command.CommandType -eq 'Alias') {
                $Command.Definition
            }
            else {
                $null
            }
        }
    }
)

$MissingCoreCommands = @(
    $CommandResults | Where-Object {
        -not $_.Available -and $_.Availability -eq 'Core'
    }
)

$CommandGroups = @(
    $CommandResults.Group | Select-Object -Unique
)

$CommandGroupResults = @(
    foreach ($GroupName in $CommandGroups) {
        $GroupItems = @(
            $CommandResults | Where-Object { $_.Group -eq $GroupName }
        )

        [pscustomobject]@{
            Name = $GroupName
            Total = $GroupItems.Count
            Available = @($GroupItems | Where-Object Available).Count
            Missing = @($GroupItems | Where-Object { -not $_.Available }).Count
            MissingCore = @(
                $GroupItems |
                    Where-Object {
                        -not $_.Available -and $_.Availability -eq 'Core'
                    }
            )
        }
    }
)

# Resolve external applications without executing them.
$ToolResults = @(
    foreach ($ToolEntry in $script:PwshProfileHelpTools) {
        $Tool = Get-PwshProfileHelpTool -Entry $ToolEntry

        [pscustomobject]@{
            Name = $Tool.Name
            Available = ($null -ne $Tool.Command)
            Path = if ($Tool.Command) { $Tool.Command.Source } else { $null }
            FoundAs = $Tool.Found
        }
    }
)

$AvailableToolCount = @(
    $ToolResults | Where-Object Available
).Count

# Platform fallback is an OS observation, not loader confirmation.
$DetectedPlatform = if (
    $PlatformState.Available -and
    $PlatformState.Value -is [string] -and
    -not [string]::IsNullOrWhiteSpace($PlatformState.Value)
) {
    $PlatformState.Value
}
else {
    Get-PwshProfilePlatformName
}

$ReportedPlatformStatus = if (
    $PlatformStatusState.Available -and
    $PlatformStatusState.Value -is [string] -and
    -not [string]::IsNullOrWhiteSpace($PlatformStatusState.Value)
) {
    $PlatformStatusState.Value
}
else {
    'Not reported by loader'
}

$ReportedCustomizationStatus = if (
    $CustomizationState.Available -and
    $CustomizationState.Value -is [string] -and
    -not [string]::IsNullOrWhiteSpace($CustomizationState.Value)
) {
    $CustomizationState.Value
}
else {
    'Not reported by loader'
}

$PlatformStatusValid = (
    $ReportedPlatformStatus -in @(
        'NotLoaded', 'Loaded', 'Failed', 'NotFound', 'Skipped', 'Unsupported'
    )
)

$CustomizationStatusValid = (
    $ReportedCustomizationStatus -in @(
        'NotFound', 'Loaded', 'Failed', 'Unavailable'
    )
)

$PlatformNeedsReview = (
    $PlatformStatusState.Available -and
    (
        -not $PlatformStatusValid -or
        $ReportedPlatformStatus -in @(
            'Failed', 'NotFound', 'Skipped', 'Unsupported', 'NotLoaded'
        )
    )
)

$CustomizationNeedsReview = (
    $CustomizationState.Available -and
    (
        -not $CustomizationStatusValid -or
        $ReportedCustomizationStatus -eq 'Failed'
    )
)

$HasLoaderFailures = (
    $FailedModules.Count -gt 0 -or
    $LoadErrors.Count -gt 0
)

$HasModuleDiagnosticErrors = (
    $DiagnosticState.Errors.Count -gt 0 -or
    $DiagnosticState.Invalid
)

$HasRequiredFailures = (
    -not $DirectoryState.Valid -or
    $MissingModules.Count -gt 0 -or
    $ModuleInspectionErrors.Count -gt 0 -or
    $HasLoaderFailures -or
    $SkippedModules.Count -gt 0 -or
    $InconsistentModules.Count -gt 0 -or
    $PlatformNeedsReview -or
    $CustomizationNeedsReview -or
    $HasModuleDiagnosticErrors -or
    $MissingCoreCommands.Count -gt 0 -or
    ($LoaderStateAvailable -and $UnreportedModules.Count -gt 0)
)

$SummaryStatus = if ($HasRequiredFailures) {
    'REVIEW'
}
elseif (-not $LoaderStateAvailable) {
    'UNKNOWN'
}
else {
    'OK'
}

[pscustomobject]@{
    PSTypeName = 'PwshConfig.ProfileStatus'

    Timestamp = [DateTimeOffset]::Now

    Profile = [pscustomobject]@{
        Directory = $ProfileDirectory
        DirectoryExists = $DirectoryState.Valid
        InspectionError = $DirectoryState.InspectionError
    }

    Loader = [pscustomobject]@{
        StateAvailable = $LoaderStateAvailable
        StateProperties = $LoaderStateProperties
        LoadedModules = $LoadedModules
        SkippedModules = $SkippedModules
        FailedModules = $FailedModules
        LoadErrors = $LoadErrors
        LoadWarnings = $LoadWarnings
    }

    Diagnostics = [pscustomobject]@{
        Available = $DiagnosticState.Available
        Invalid = $DiagnosticState.Invalid
        Items = $DiagnosticState.Items
        Errors = $DiagnosticState.Errors
        Warnings = $DiagnosticState.Warnings
        Total = $DiagnosticState.Items.Count
    }

    Platform = [pscustomobject]@{
        Name = $DetectedPlatform
        NameReported = $PlatformState.Available
        Status = $ReportedPlatformStatus
        ExtensionStatus = $ReportedPlatformStatus
        StatusReported = $PlatformStatusState.Available
        StatusValid = $PlatformStatusValid
    }

    Customization = [pscustomobject]@{
        FileName = 'HETFSCustom.ps1'
        Status = $ReportedCustomizationStatus
        StatusReported = $CustomizationState.Available
        StatusValid = $CustomizationStatusValid
    }

    Modules = $ModuleResults

    Commands = [pscustomobject]@{
        Items = $CommandResults
        Groups = $CommandGroupResults
        MissingCoreCommands = $MissingCoreCommands
    }

    Tools = [pscustomobject]@{
        Items = $ToolResults
        Available = $AvailableToolCount
        Total = $ToolResults.Count
        Missing = @($ToolResults | Where-Object { -not $_.Available })
    }

    Summary = [pscustomobject]@{
        Status = $SummaryStatus
        MissingModuleFiles = $MissingModules.Count
        ModuleInspectionErrors = $ModuleInspectionErrors.Count
        UnreportedModules = $UnreportedModules.Count
        InconsistentModules = $InconsistentModules.Count
        SkippedModules = $SkippedModules.Count
        FailedModules = $FailedModules.Count
        RecordedLoadErrors = $LoadErrors.Count
        RecordedLoadWarnings = $LoadWarnings.Count
        ModuleDiagnosticErrors = $DiagnosticState.Errors.Count
        ModuleDiagnosticWarnings = $DiagnosticState.Warnings.Count
        MissingCoreCommands = $MissingCoreCommands.Count
        AvailableTools = $AvailableToolCount
        TotalTools = $ToolResults.Count
    }
}

}

---------------------------------------------------------------------------

Formatted diagnostics

---------------------------------------------------------------------------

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
Write-Host ('  Profile module directory: {0}' -f $Status.Profile.Directory)

$DirectoryColor = if ($Status.Profile.DirectoryExists) { 'Green' } else { 'Red' }
$DirectoryLabel = if ($Status.Profile.DirectoryExists) { 'Available' } else { 'Missing or invalid' }

Write-Host ('  Directory: {0}' -f $DirectoryLabel) -ForegroundColor $DirectoryColor

if ($Status.Profile.InspectionError) {
    Write-Host ('  Inspection error: {0}' -f $Status.Profile.InspectionError) -ForegroundColor Red
}

# Loader
Write-Host "`nLOADER" -ForegroundColor Yellow

if ($Status.Loader.StateAvailable) {
    Write-Host '  Loader state: Available' -ForegroundColor Green
}
else {
    Write-Host '  Loader state: Unavailable or invalid' -ForegroundColor Yellow
    Write-Host '  Module loading outcomes cannot be fully verified.' -ForegroundColor DarkYellow
}

# Modules
Write-Host "`nMODULES" -ForegroundColor Yellow

foreach ($Module in $Status.Modules) {
    $Color = switch ($Module.Status) {
        'Loaded' { 'Green' }
        'Skipped' { 'Yellow' }
        'Failed' { 'Red' }
        'Missing or invalid' { 'Red' }
        'Inconsistent loader state' { 'Red' }
        'Inspection failed' { 'Red' }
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

$PlatformColor = switch ($Status.Platform.Status) {
    'Loaded' { 'Green' }
    { $_ -in @('Failed', 'NotFound', 'Unsupported', 'Skipped', 'NotLoaded') } { 'Red' }
    default { 'DarkYellow' }
}

Write-Host (
    '  Platform: {0} ({1})' -f
    $Status.Platform.Name,
    $Status.Platform.Status
) -ForegroundColor $PlatformColor

$CustomizationColor = switch ($Status.Customization.Status) {
    'Loaded' { 'Green' }
    'Failed' { 'Red' }
    default { 'DarkYellow' }
}

Write-Host (
    '  HETFSCustom.ps1: {0}' -f $Status.Customization.Status
) -ForegroundColor $CustomizationColor

# Loader errors
Write-Host "`nLOADER ERRORS" -ForegroundColor Yellow

if (-not $Status.Loader.StateProperties.LoadErrors) {
    Write-Host '  Loader error state is unavailable.' -ForegroundColor DarkYellow
}
elseif ($Status.Loader.LoadErrors.Count -eq 0) {
    Write-Host '  No recorded profile load errors.' -ForegroundColor Green
}
else {
    foreach ($LoadError in $Status.Loader.LoadErrors) {
        Write-Host ('  - {0}' -f $LoadError) -ForegroundColor Red
    }
}

# Loader warnings
Write-Host "`nLOADER WARNINGS" -ForegroundColor Yellow

if (-not $Status.Loader.StateProperties.LoadWarnings) {
    Write-Host '  Loader warning state is unavailable.' -ForegroundColor DarkYellow
}
elseif ($Status.Loader.LoadWarnings.Count -eq 0) {
    Write-Host '  No recorded profile load warnings.' -ForegroundColor Green
}
else {
    foreach ($LoadWarning in $Status.Loader.LoadWarnings) {
        Write-Host ('  - {0}' -f $LoadWarning) -ForegroundColor DarkYellow
    }
}

# Core module diagnostics
Write-Host "`nMODULE DIAGNOSTICS" -ForegroundColor Yellow

if (-not $Status.Diagnostics.Available) {
    Write-Host '  Core diagnostic collection is unavailable.' -ForegroundColor DarkYellow
}
elseif ($Status.Diagnostics.Total -eq 0) {
    Write-Host '  No module diagnostics have been recorded.' -ForegroundColor Green
}
else {
    foreach ($Diagnostic in $Status.Diagnostics.Items) {
        if ($null -eq $Diagnostic) {
            Write-Host '  [INVALID] Null diagnostic record.' -ForegroundColor Red
            continue
        }

        $DiagnosticStatus = [string]$Diagnostic.Status

        $DiagnosticColor = switch ($DiagnosticStatus) {
            'Error' { 'Red' }
            'Warning' { 'Yellow' }
            default { 'DarkGray' }
        }

        $DiagnosticMessage = if (
            [string]::IsNullOrWhiteSpace([string]$Diagnostic.Message)
        ) {
            ''
        }
        else {
            ': {0}' -f $Diagnostic.Message
        }

        $DiagnosticModule = if (
            [string]::IsNullOrWhiteSpace([string]$Diagnostic.Module)
        ) {
            'Unknown module'
        }
        else {
            [string]$Diagnostic.Module
        }

        Write-Host (
            '  [{0}] {1}{2}' -f
            $DiagnosticStatus.ToUpperInvariant(),
            $DiagnosticModule,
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
                    $_.Group -eq $Group.Name -and -not $_.Available
                } |
                ForEach-Object {
                    if ($_.Type -eq 'Alias') {
                        '{0} [{1} -> {2}]' -f $_.Name, $_.Availability, $_.Target
                    }
                    else {
                        '{0} [{1}]' -f $_.Name, $_.Availability
                    }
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
        $FoundNote = if (
            $Tool.FoundAs -and $Tool.FoundAs -ne $Tool.Name
        ) {
            ' (as {0})' -f $Tool.FoundAs
        }
        else {
            ''
        }

        Write-Host (
            '  [OK]       {0}{1}' -f $Tool.Name, $FoundNote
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
    'OK' { 'Green' }
    'REVIEW' { 'Yellow' }
    'UNKNOWN' { 'DarkYellow' }
    default { 'Red' }
}

Write-Host (
    '  Status: {0}' -f $Status.Summary.Status
) -ForegroundColor $SummaryColor

Write-Host ('  Missing module files: {0}' -f $Status.Summary.MissingModuleFiles)
Write-Host ('  Module inspection errors: {0}' -f $Status.Summary.ModuleInspectionErrors)
Write-Host ('  Modules not reported by loader: {0}' -f $Status.Summary.UnreportedModules)
Write-Host ('  Inconsistent module states: {0}' -f $Status.Summary.InconsistentModules)
Write-Host ('  Skipped modules: {0}' -f $Status.Summary.SkippedModules)
Write-Host ('  Failed modules: {0}' -f $Status.Summary.FailedModules)
Write-Host ('  Recorded loader errors: {0}' -f $Status.Summary.RecordedLoadErrors)
Write-Host ('  Recorded loader warnings: {0}' -f $Status.Summary.RecordedLoadWarnings)
Write-Host ('  Module diagnostic errors: {0}' -f $Status.Summary.ModuleDiagnosticErrors)
Write-Host ('  Module diagnostic warnings: {0}' -f $Status.Summary.ModuleDiagnosticWarnings)
Write-Host ('  Missing core commands: {0}' -f $Status.Summary.MissingCoreCommands)

Write-Host (
    '  Optional tools available: {0}/{1}' -f
    $Status.Summary.AvailableTools,
    $Status.Summary.TotalTools
)

Write-Host '  File presence does not confirm successful module loading.'
Write-Host ''

}

---------------------------------------------------------------------------

Command discovery

---------------------------------------------------------------------------

function Find-ProfileCommand {
<#
.SYNOPSIS
Searches commands available in the current session by name.

.DESCRIPTION
    Searches command names. Wildcards are supported.

    By default, returns the effective command PowerShell resolves.
    Use -All to include duplicate and shadowed command definitions.

    This command searches names, not function bodies or source text.

.PARAMETER Name
    Command name or wildcard pattern.

.PARAMETER CommandType
    Restricts results to one or more PowerShell command types.

.PARAMETER All
    Includes duplicate or shadowed command definitions.

.OUTPUTS
    PSCustomObject containing Name, CommandType, Source, and Definition.

    Definition is the alias target for aliases and the path for
    applications and scripts. Function bodies are intentionally omitted.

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
    Name = $Name
    ErrorAction = 'SilentlyContinue'
}

if ($PSBoundParameters.ContainsKey('CommandType')) {
    $SearchParameters.CommandType = $CommandType
}

if ($All) {
    $SearchParameters.All = $true
}

Get-Command @SearchParameters |
    Sort-Object -Property Name, { [string]$_.CommandType } |
    Select-Object -Property Name, CommandType, Source, @{
        Name = 'Definition'
        Expression = {
            if ($_.CommandType -eq 'Function') {
                $null
            }
            else {
                $_.Definition
            }
        }
    }

}

---------------------------------------------------------------------------

Alias registration

---------------------------------------------------------------------------

Create an alias only when its name is free or already points to this

module's command. Never overwrite a user function, cmdlet, or alias.

$PwshHelpAliasDefinitions = @(
[pscustomobject]@{
Name = 'ph'
Target = 'Get-ProfileHelp'
}
[pscustomobject]@{
Name = 'pf'
Target = 'Find-ProfileCommand'
}
[pscustomobject]@{
Name = 'pss'
Target = 'Show-ProfileStatus'
}
)

foreach ($PwshHelpAlias in $PwshHelpAliasDefinitions) {
$PwshHelpExisting = Get-Command "-Name $PwshHelpAlias.Name"
-CommandType Alias, Function, Cmdlet `
-ErrorAction SilentlyContinue |
Select-Object -First 1

$PwshHelpOwnAlias = (
    $null -ne $PwshHelpExisting -and
    $PwshHelpExisting.CommandType -eq 'Alias' -and
    $PwshHelpExisting.Definition -eq $PwshHelpAlias.Target
)

if ($null -eq $PwshHelpExisting -or $PwshHelpOwnAlias) {
    Set-Alias `
        -Name $PwshHelpAlias.Name `
        -Value $PwshHelpAlias.Target `
        -Scope Global `
        -Force
}

}

Remove-Variable -Name @(
'PwshHelpAliasDefinitions',
'PwshHelpAlias',
'PwshHelpExisting',
'PwshHelpOwnAlias'
) -ErrorAction SilentlyContinue

---------------------------------------------------------------------------

End of profile help module

---------------------------------------------------------------------------
