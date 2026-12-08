#Requires -Version 7.0

<#
.SYNOPSIS
    Provides profile help, command discovery, and local diagnostics.

.DESCRIPTION
    Keeps a complete documented command inventory while reporting only
    commands currently available in the session. Module diagnostics use
    the profile loader's state when available and never install tools or
    access the network.

    This module is portable across Windows, Linux, and macOS.
#>

# ---------------------------------------------------------------------------
# Inventory
# ---------------------------------------------------------------------------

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
    '11-eza.ps1'
    '12-bat.ps1'
    '13-ripgrep.ps1'
    '14-delta.ps1'
    '15-fzf.ps1'
    '16-zoxide.ps1'
    '17-help.ps1'
)

# This catalog is intentionally complete. Do not delete entries merely
# because a command is optional, platform-specific, or not loaded now.
$script:PwshProfileHelpCommands = @(
    [pscustomobject]@{ Name = 'Edit-Profile';        Description = 'Edit the PowerShell profile'; Group = 'CORE & UTILITIES'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'touch';               Description = 'Create a file'; Group = 'CORE & UTILITIES'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'Find-File';           Description = 'Search for files'; Group = 'CORE & UTILITIES'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'Remove-ToRecycleBin'; Description = 'Move files to the Windows Recycle Bin'; Group = 'CORE & UTILITIES'; Availability = 'Windows' }
    [pscustomobject]@{ Name = 'Remove-ToTrash';       Description = 'Move files to the desktop Trash'; Group = 'CORE & UTILITIES'; Availability = 'Linux/macOS' }
    [pscustomobject]@{ Name = 'Get-PublicIP';        Description = 'Retrieve the public IP address'; Group = 'CORE & UTILITIES'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'Get-Uptime';          Description = 'Display system uptime'; Group = 'CORE & UTILITIES'; Availability = 'Platform' }
    [pscustomobject]@{ Name = 'Get-SystemInfo';      Description = 'Display system information'; Group = 'CORE & UTILITIES'; Availability = 'Platform' }
    [pscustomobject]@{ Name = 'Clear-DnsCache';      Description = 'Clear the DNS cache'; Group = 'CORE & UTILITIES'; Availability = 'Platform' }
    [pscustomobject]@{ Name = 'Start-AdminShell';    Description = 'Start an elevated shell'; Group = 'CORE & UTILITIES'; Availability = 'Platform' }

    [pscustomobject]@{ Name = 'home';                Description = 'Navigate to the home directory'; Group = 'NAVIGATION'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'desktop';             Description = 'Navigate to the Desktop'; Group = 'NAVIGATION'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'documents';           Description = 'Navigate to Documents'; Group = 'NAVIGATION'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'downloads';           Description = 'Navigate to Downloads'; Group = 'NAVIGATION'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'temp';                Description = 'Navigate to the temporary directory'; Group = 'NAVIGATION'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'up';                  Description = 'Navigate to a parent directory'; Group = 'NAVIGATION'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'mkcd';                Description = 'Create and enter a directory'; Group = 'NAVIGATION'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'croot';               Description = 'Navigate to the project or Git root'; Group = 'NAVIGATION'; Availability = 'Core' }

    [pscustomobject]@{ Name = 'gst';                 Description = 'Show Git status'; Group = 'GIT'; Availability = 'Optional' }
    [pscustomobject]@{ Name = 'gbr';                 Description = 'List Git branches'; Group = 'GIT'; Availability = 'Optional' }
    [pscustomobject]@{ Name = 'glog';                Description = 'Show Git log'; Group = 'GIT'; Availability = 'Optional' }
    [pscustomobject]@{ Name = 'gdiff';               Description = 'Show Git diff'; Group = 'GIT'; Availability = 'Optional' }
    [pscustomobject]@{ Name = 'gds';                 Description = 'Show staged Git changes'; Group = 'GIT'; Availability = 'Optional' }
    [pscustomobject]@{ Name = 'groot';               Description = 'Navigate to the Git root'; Group = 'GIT'; Availability = 'Optional' }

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

    [pscustomobject]@{ Name = 'Get-ProfileHelp';     Description = 'Display this help'; Group = 'HELP & DISCOVERY'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'Find-ProfileCommand'; Description = 'Search available commands'; Group = 'HELP & DISCOVERY'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'Get-ProfileStatus';   Description = 'Show profile status and diagnostics'; Group = 'HELP & DISCOVERY'; Availability = 'Core' }
    [pscustomobject]@{ Name = 'Get-ProfileEditor';   Description = 'Show the configured editor'; Group = 'HELP & DISCOVERY'; Availability = 'Core' }
)

$script:PwshProfileHelpAliases = @('g', 'lg', 'n', 'which', 'ph', 'pc', 'pss', 'd')
$script:PwshProfileHelpTools = @(
    'git', 'lazygit', 'nvim', 'eza', 'fzf', 'bat', 'fd', 'rg', 'delta',
    'zoxide', 'starship', 'gsudo', 'curl', 'wget2', 'node', 'npm',
    'python', 'py', 'docker'
)

function Get-ProfileHelp {
    <#
    .SYNOPSIS
        Displays profile help and the complete command inventory.
    #>
    [CmdletBinding()]
    param()

    $ProfileDirectory = if ($script:PwshProfileDirectory) {
        $script:PwshProfileDirectory
    }
    else {
        Join-Path -Path $PSScriptRoot -ChildPath '.'
    }

    Write-Host ''
    Write-Host 'PowerShell Profile Help' -ForegroundColor Cyan
    Write-Host '=======================' -ForegroundColor Cyan

    Write-Host "`nQuick commands" -ForegroundColor Yellow
    Write-Host '  ph                 Display profile help'
    Write-Host '  pc <name>           Search for a command'
    Write-Host '  pc <name> -All      Include duplicate commands'
    Write-Host '  pc <name> -CommandType Application'
    Write-Host '                     Search for an application'
    Write-Host '  pss                Display profile status'

    Write-Host "`nProfile modules (expected load order)" -ForegroundColor Yellow
    foreach ($Module in $script:PwshProfileHelpModules) {
        $ModulePath = Join-Path -Path $ProfileDirectory -ChildPath $Module
        $Exists = Test-Path -LiteralPath $ModulePath -PathType Leaf
        $Color = if ($Exists) { 'Green' } else { 'Red' }
        $Status = if ($Exists) { 'Present' } else { 'Missing' }
        Write-Host ('  {0,-24} {1}' -f $Module, $Status) -ForegroundColor $Color
    }

    Write-Host "`nProfile command inventory" -ForegroundColor Yellow
    foreach ($GroupName in ($script:PwshProfileHelpCommands.Group | Select-Object -Unique)) {
        Write-Host ('  {0}' -f $GroupName) -ForegroundColor Cyan
        foreach ($Item in ($script:PwshProfileHelpCommands | Where-Object Group -eq $GroupName)) {
            $Command = Get-Command -Name $Item.Name -ErrorAction SilentlyContinue | Select-Object -First 1
            $Status = if ($Command) { 'Available' } else { "Not loaded ($($Item.Availability))" }
            $Color = if ($Command) { 'Green' } elseif ($Item.Availability -eq 'Core') { 'Yellow' } else { 'DarkGray' }
            Write-Host ('    {0,-24} {1,-24} {2}' -f $Item.Name, $Status, $Item.Description) -ForegroundColor $Color
        }
    }

    Write-Host "`nCommon aliases" -ForegroundColor Yellow
    foreach ($AliasName in $script:PwshProfileHelpAliases) {
        $AliasCommand = Get-Command -Name $AliasName -CommandType Alias -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($AliasCommand) {
            Write-Host ('  {0,-12} {1}' -f $AliasName, $AliasCommand.Definition)
        }
    }

    Write-Host "`nAvailable optional external tools" -ForegroundColor Yellow
    foreach ($Tool in $script:PwshProfileHelpTools) {
        $ToolCommand = Get-Command -Name $Tool -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($ToolCommand) {
            Write-Host ('  {0}' -f $Tool) -ForegroundColor Green
        }
    }
    Write-Host ''
}

function Get-ProfileStatus {
    <#
    .SYNOPSIS
        Displays profile loader, module, command, and optional-tool status.

    .DESCRIPTION
        Performs local-only diagnostics. Missing optional tools and
        platform-specific commands are informational and do not alone
        change the overall profile status to REVIEW.
    #>
    [CmdletBinding()]
    param()

    $ProfileDirectory = if ($script:PwshProfileDirectory) {
        $script:PwshProfileDirectory
    }
    else {
        Join-Path -Path $PSScriptRoot -ChildPath '.'
    }

    Write-Host ''
    Write-Host 'PowerShell Profile Status' -ForegroundColor Cyan
    Write-Host '=========================' -ForegroundColor Cyan

    Write-Host "`nPROFILE" -ForegroundColor Yellow
    Write-Host ('  Profile module directory: {0}' -f $ProfileDirectory)
    $DirectoryExists = Test-Path -LiteralPath $ProfileDirectory -PathType Container
    Write-Host ('  Directory: {0}' -f $(if ($DirectoryExists) { 'Available' } else { 'Missing' })) -ForegroundColor $(if ($DirectoryExists) { 'Green' } else { 'Red' })

    $LoadedModules = @()
    $SkippedModules = @()
    $FailedModules = @()
    foreach ($StateName in @('PwshProfileLoadedModules', 'PwshProfileSkippedModules', 'PwshProfileFailedModules')) {
        $StateVariable = Get-Variable -Name $StateName -Scope Script -ErrorAction SilentlyContinue
        if ($StateVariable) {
            switch ($StateName) {
                'PwshProfileLoadedModules'  { $LoadedModules = @($StateVariable.Value) }
                'PwshProfileSkippedModules' { $SkippedModules = @($StateVariable.Value) }
                'PwshProfileFailedModules' { $FailedModules = @($StateVariable.Value) }
            }
        }
    }

    Write-Host "`nMODULES" -ForegroundColor Yellow
    $MissingModules = @()
    foreach ($Module in $script:PwshProfileHelpModules) {
        $ModulePath = Join-Path -Path $ProfileDirectory -ChildPath $Module
        $Exists = Test-Path -LiteralPath $ModulePath -PathType Leaf
        $Loaded = $Module -in $LoadedModules
        $Failed = $Module -in $FailedModules
        $Skipped = $Module -in $SkippedModules
        if (-not $Exists) { $MissingModules += $Module }

        if ($Failed) {
            $Status = 'FAILED'; $Color = 'Red'
        }
        elseif ($Loaded) {
            $Status = 'LOADED'; $Color = 'Green'
        }
        elseif ($Skipped) {
            $Status = 'SKIPPED'; $Color = 'Yellow'
        }
        elseif ($Exists) {
            $Status = 'PRESENT / NOT REPORTED LOADED'; $Color = 'DarkYellow'
        }
        else {
            $Status = 'MISSING'; $Color = 'Red'
        }
        Write-Host ('  {0,-24} {1}' -f $Module, $Status) -ForegroundColor $Color
    }

    Write-Host "`nPLATFORM & PERSONAL CUSTOMIZATION" -ForegroundColor Yellow
    $PlatformNameVariable = Get-Variable -Name PwshProfilePlatform -Scope Script -ErrorAction SilentlyContinue
    $PlatformStatusVariable = Get-Variable -Name PwshProfilePlatformStatus -Scope Script -ErrorAction SilentlyContinue
    $CustomizationStatusVariable = Get-Variable -Name PwshProfileCustomizationStatus -Scope Script -ErrorAction SilentlyContinue
    $PlatformName = if ($PlatformNameVariable) { $PlatformNameVariable.Value } else { 'Unknown (loader state unavailable)' }
    $PlatformStatus = if ($PlatformStatusVariable) { $PlatformStatusVariable.Value } else { 'Not reported' }
    $CustomizationStatus = if ($CustomizationStatusVariable) { $CustomizationStatusVariable.Value } else { 'Not reported' }
    Write-Host ('  Platform: {0} ({1})' -f $PlatformName, $PlatformStatus)
    Write-Host ('  HETFSCustom.ps1: {0}' -f $CustomizationStatus)

    Write-Host "`nLOAD ERRORS" -ForegroundColor Yellow
    $LoadErrorsVariable = Get-Variable -Name PwshProfileLoadErrors -Scope Script -ErrorAction SilentlyContinue
    $LoadErrors = if ($LoadErrorsVariable) { @($LoadErrorsVariable.Value | Where-Object { $null -ne $_ }) } else { @() }
    if ($LoadErrors.Count -eq 0) {
        Write-Host '  No recorded profile load errors.' -ForegroundColor Green
    }
    else {
        foreach ($LoadError in $LoadErrors) {
            Write-Host ('  - {0}' -f $LoadError) -ForegroundColor Red
        }
    }

    $LoadWarningsVariable = Get-Variable -Name PwshProfileLoadWarnings -Scope Script -ErrorAction SilentlyContinue
    $LoadWarnings = if ($LoadWarningsVariable) { @($LoadWarningsVariable.Value | Where-Object { $null -ne $_ }) } else { @() }
    if ($LoadWarnings.Count -gt 0) {
        Write-Host ('  Recorded loader warnings: {0}' -f $LoadWarnings.Count) -ForegroundColor Yellow
        foreach ($LoadWarning in $LoadWarnings) {
            Write-Host ('  - {0}' -f $LoadWarning) -ForegroundColor DarkYellow
        }
    }

    Write-Host "`nCOMMAND GROUPS" -ForegroundColor Yellow
    $MissingCoreCommands = @()
    foreach ($GroupName in ($script:PwshProfileHelpCommands.Group | Select-Object -Unique)) {
        $GroupItems = @($script:PwshProfileHelpCommands | Where-Object Group -eq $GroupName)
        $AvailableItems = @($GroupItems | Where-Object { Get-Command -Name $_.Name -ErrorAction SilentlyContinue })
        $MissingItems = @($GroupItems | Where-Object { -not (Get-Command -Name $_.Name -ErrorAction SilentlyContinue) })
        $CoreMissing = @($MissingItems | Where-Object Availability -eq 'Core')
        $MissingCoreCommands += $CoreMissing.Name
        $Color = if ($MissingItems.Count -eq 0) { 'Green' } elseif ($CoreMissing.Count -gt 0) { 'Yellow' } else { 'DarkYellow' }
        Write-Host ('  {0,-22} {1}/{2} available' -f $GroupName, $AvailableItems.Count, $GroupItems.Count) -ForegroundColor $Color
        if ($MissingItems.Count -gt 0) {
            $Details = @($MissingItems | ForEach-Object { '{0} [{1}]' -f $_.Name, $_.Availability })
            Write-Host ('    Not currently available: {0}' -f ($Details -join ', ')) -ForegroundColor DarkYellow
        }
    }

    Write-Host "`nOPTIONAL EXTERNAL TOOLS" -ForegroundColor Yellow
    $AvailableToolCount = 0
    foreach ($Tool in $script:PwshProfileHelpTools) {
        $ToolCommand = Get-Command -Name $Tool -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($ToolCommand) {
            $AvailableToolCount++
            Write-Host ('  [OK]      {0}' -f $Tool) -ForegroundColor Green
        }
        else {
            Write-Host ('  [OPTIONAL] {0} not found' -f $Tool) -ForegroundColor DarkYellow
        }
    }

    Write-Host "`nSUMMARY" -ForegroundColor Yellow
    $SummaryStatus = if (
        -not $DirectoryExists -or
        $MissingModules.Count -gt 0 -or
        $FailedModules.Count -gt 0 -or
        $LoadErrors.Count -gt 0 -or
        $MissingCoreCommands.Count -gt 0
    ) { 'REVIEW' } else { 'OK' }
    $SummaryColor = if ($SummaryStatus -eq 'OK') { 'Green' } else { 'Yellow' }
    Write-Host ('  Status: {0}' -f $SummaryStatus) -ForegroundColor $SummaryColor
    Write-Host ('  Missing module files: {0}' -f $MissingModules.Count)
    Write-Host ('  Failed modules: {0}' -f $FailedModules.Count)
    Write-Host ('  Recorded load errors: {0}' -f $LoadErrors.Count)
    Write-Host ('  Missing core commands: {0}' -f $MissingCoreCommands.Count)
    Write-Host ('  Optional tools available: {0}/{1}' -f $AvailableToolCount, $script:PwshProfileHelpTools.Count)
    Write-Host '  Module file presence alone does not confirm successful loading.'
    Write-Host ''
}

function Find-ProfileCommand {
    <#
    .SYNOPSIS
        Searches commands available in the current session.

    .DESCRIPTION
        Searches command names and definitions across functions, aliases,
        cmdlets, scripts, and external applications. By default, returns
        the effective command; -All includes duplicate or shadowed names.

    .PARAMETER Name
        Command name or wildcard pattern.

    .PARAMETER CommandType
        Restricts results to one or more command types.

    .PARAMETER All
        Includes duplicate or shadowed commands.

    .EXAMPLE
        pc '*git*'

    .EXAMPLE
        pc nvim -CommandType Application

    .EXAMPLE
        pc git -All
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
        Sort-Object -Property Name, CommandType |
        Select-Object Name, CommandType, Source, Definition
}

# Register help aliases only when their names are not already in use.
foreach ($AliasDefinition in @(
    @{ Name = 'ph'; Target = 'Get-ProfileHelp' }
    @{ Name = 'pc'; Target = 'Find-ProfileCommand' }
    @{ Name = 'pss'; Target = 'Get-ProfileStatus' }
)) {
    if (-not (Get-Command -Name $AliasDefinition.Name -ErrorAction SilentlyContinue)) {
        Set-Alias -Name $AliasDefinition.Name -Value $AliasDefinition.Target -Scope Global
    }
}
