#Requires -Version 7.0

<#
.SYNOPSIS
    Provides help, command discovery, and status diagnostics for the profile.

.DESCRIPTION
    Defines commands for displaying profile help, discovering commands,
    and checking profile modules, recorded load errors, command groups,
    and optional external tools.

    Design principles:
      - Discover commands dynamically rather than maintaining stale lists.
      - Display only commands that currently exist.
      - Preserve existing commands and aliases.
      - Avoid network access and installation during profile startup.
      - Keep help and status output categorized and concise.
      - Distinguish module-file presence from successful module loading.
      - Treat optional tools as diagnostics, not profile failures.
#>

function Get-ProfileHelp {
    <#
    .SYNOPSIS
        Displays an overview of the custom PowerShell profile.
    #>

    [CmdletBinding()]
    param()

    $ProfileDirectory = if ($script:PwshProfileDirectory) {
        $script:PwshProfileDirectory
    }
    else {
        $PSScriptRoot
    }

    $ProfileModules = @(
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
        '13-docker.ps1'
        '14-help.ps1'
    )

    $ProfileCommands = @(
        [pscustomobject]@{ Name = 'Edit-Profile';        Description = 'Edit the PowerShell profile' }
        [pscustomobject]@{ Name = 'touch';               Description = 'Create a file' }
        [pscustomobject]@{ Name = 'Find-File';           Description = 'Search for files' }
        [pscustomobject]@{ Name = 'Remove-ToRecycleBin'; Description = 'Move files to the Recycle Bin' }
        [pscustomobject]@{ Name = 'Get-PublicIP';        Description = 'Retrieve the public IP address' }
        [pscustomobject]@{ Name = 'Get-Uptime';          Description = 'Display system uptime' }
        [pscustomobject]@{ Name = 'Get-SystemInfo';      Description = 'Display system information' }
        [pscustomobject]@{ Name = 'Clear-DnsCache';      Description = 'Clear the DNS cache' }
        [pscustomobject]@{ Name = 'Start-AdminShell';    Description = 'Start an elevated shell' }

        [pscustomobject]@{ Name = 'home';                Description = 'Navigate to the home directory' }
        [pscustomobject]@{ Name = 'desktop';             Description = 'Navigate to the Desktop' }
        [pscustomobject]@{ Name = 'documents';           Description = 'Navigate to Documents' }
        [pscustomobject]@{ Name = 'downloads';           Description = 'Navigate to Downloads' }
        [pscustomobject]@{ Name = 'temp';                Description = 'Navigate to the temporary directory' }
        [pscustomobject]@{ Name = 'up';                  Description = 'Navigate to a parent directory' }
        [pscustomobject]@{ Name = 'mkcd';                Description = 'Create and enter a directory' }
        [pscustomobject]@{ Name = 'croot';               Description = 'Navigate to the project or Git root' }

        [pscustomobject]@{ Name = 'gst';                 Description = 'Show Git status' }
        [pscustomobject]@{ Name = 'gbr';                 Description = 'List Git branches' }
        [pscustomobject]@{ Name = 'glog';                Description = 'Show Git log' }
        [pscustomobject]@{ Name = 'gdiff';               Description = 'Show Git diff' }
        [pscustomobject]@{ Name = 'gds';                 Description = 'Show staged Git changes' }
        [pscustomobject]@{ Name = 'groot';               Description = 'Navigate to the Git root' }

        [pscustomobject]@{ Name = 'dc';                  Description = 'Run Docker Compose' }
        [pscustomobject]@{ Name = 'dps';                 Description = 'List Docker containers' }
        [pscustomobject]@{ Name = 'dpsa';                Description = 'List all Docker containers' }
        [pscustomobject]@{ Name = 'dlog';                Description = 'Show Docker container logs' }
        [pscustomobject]@{ Name = 'dexec';               Description = 'Execute a command in a container' }
        [pscustomobject]@{ Name = 'dstart';              Description = 'Start a Docker container' }
        [pscustomobject]@{ Name = 'dstop';               Description = 'Stop a Docker container' }
        [pscustomobject]@{ Name = 'drestart';            Description = 'Restart a Docker container' }
        [pscustomobject]@{ Name = 'di';                  Description = 'List Docker images' }
        [pscustomobject]@{ Name = 'dclean';              Description = 'Clean unused Docker resources' }

        [pscustomobject]@{ Name = 'Get-ProfileHelp';     Description = 'Display this help' }
        [pscustomobject]@{ Name = 'Find-ProfileCommand'; Description = 'Search available commands' }
        [pscustomobject]@{ Name = 'Get-ProfileStatus';   Description = 'Show profile status and diagnostics' }
        [pscustomobject]@{ Name = 'Get-ProfileEditor';   Description = 'Show the configured editor' }
    )

    $CommonAliases = @(
        'g'
        'lg'
        'n'
        'which'
        'ph'
        'pc'
        'pss'
        'd'
    )

    $ExternalTools = @(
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
    )

    Write-Host ''
    Write-Host 'PowerShell Profile Help' -ForegroundColor Cyan
    Write-Host '=======================' -ForegroundColor Cyan

    # QUICK COMMANDS
    Write-Host "`nQuick commands" -ForegroundColor Yellow
    Write-Host '  ph                 Display profile help'
    Write-Host '  pc <name>           Search for a command'
    Write-Host '  pc <name> -All      Include duplicate commands'
    Write-Host '  pc <name> -CommandType Application'
    Write-Host '                     Search for an application'
    Write-Host '  pss                Display profile status'

    # MODULES
    Write-Host "`nProfile modules" -ForegroundColor Yellow

    foreach ($Module in $ProfileModules) {
        $ModulePath = Join-Path -Path $ProfileDirectory -ChildPath $Module

        $Status = if (Test-Path -LiteralPath $ModulePath -PathType Leaf) {
            'Available'
        }
        else {
            'Missing'
        }

        $Color = if ($Status -eq 'Available') {
            'Green'
        }
        else {
            'Red'
        }

        Write-Host ('  {0,-28} {1}' -f $Module, $Status) -ForegroundColor $Color
    }

    # ALIASES
    Write-Host "`nCommon aliases" -ForegroundColor Yellow

    foreach ($AliasName in $CommonAliases) {
        $AliasCommand = Get-Command -Name $AliasName -CommandType Alias -ErrorAction SilentlyContinue

        if ($AliasCommand) {
            Write-Host ('  {0,-12} {1}' -f $AliasName, $AliasCommand.Definition)
        }
    }

    # PROFILE FUNCTIONS
    Write-Host "`nProfile functions" -ForegroundColor Yellow

    foreach ($ProfileCommand in $ProfileCommands) {
        $FunctionCommand = Get-Command -Name $ProfileCommand.Name -CommandType Function -ErrorAction SilentlyContinue

        if ($FunctionCommand) {
            Write-Host ('  {0,-24} {1}' -f $ProfileCommand.Name, $ProfileCommand.Description)
        }
    }

    # OPTIONAL TOOLS
    Write-Host "`nOptional external tools" -ForegroundColor Yellow

    foreach ($Tool in $ExternalTools) {
        if (Get-Command -Name $Tool -ErrorAction SilentlyContinue) {
            Write-Host ('  {0}' -f $Tool) -ForegroundColor Green
        }
    }

    Write-Host ''
}

function Get-ProfileStatus {
    <#
    .SYNOPSIS
        Displays categorized PowerShell profile status.

    .DESCRIPTION
        Reports profile directory, module files, recorded load errors,
        profile command groups, and optional external tools.

        Performs local checks only. It does not install tools,
        modify configuration, or access the network.
    #>

    [CmdletBinding()]
    param()

    $ProfileDirectory = if ($script:PwshProfileDirectory) {
        $script:PwshProfileDirectory
    }
    else {
        $PSScriptRoot
    }

    $ProfileModules = @(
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
        '11-help.ps1'
    )

    $CommandGroups = @(
        @{
            Name     = 'CORE & UTILITIES'
            Commands = @(
                'Edit-Profile'
                'touch'
                'Find-File'
                'Remove-ToRecycleBin'
                'Get-PublicIP'
                'Get-Uptime'
                'Get-SystemInfo'
                'Clear-DnsCache'
                'Start-AdminShell'
            )
        }
        @{
            Name     = 'NAVIGATION'
            Commands = @(
                'home'
                'desktop'
                'documents'
                'downloads'
                'temp'
                'up'
                'mkcd'
                'croot'
            )
        }
        @{
            Name     = 'GIT'
            Commands = @(
                'gst'
                'gbr'
                'glog'
                'gdiff'
                'gds'
                'groot'
            )
        }
        @{
            Name     = 'DOCKER'
            Commands = @(
                'd'
                'dc'
                'dps'
                'dpsa'
                'dlog'
                'dexec'
                'dstart'
                'dstop'
                'drestart'
                'di'
                'dclean'
            )
        }
        @{
            Name     = 'HELP & DISCOVERY'
            Commands = @(
                'Get-ProfileHelp'
                'Find-ProfileCommand'
                'Get-ProfileStatus'
                'ph'
                'pc'
                'pss'
            )
        }
    )

    $ToolGroups = @(
        @{
            Name  = 'DEVELOPMENT'
            Tools = @('git', 'lazygit', 'nvim', 'node', 'npm', 'python', 'py')
        }
        @{
            Name  = 'SEARCH & FILES'
            Tools = @('eza', 'fzf', 'bat', 'fd', 'rg', 'delta')
        }
        @{
            Name  = 'SHELL & PROMPT'
            Tools = @('zoxide', 'starship', 'gsudo')
        }
        @{
            Name  = 'NETWORK'
            Tools = @('curl', 'wget2')
        }
        @{
            Name  = 'CONTAINERS'
            Tools = @('docker')
        }
    )

    Write-Host ''
    Write-Host 'PowerShell Profile Status' -ForegroundColor Cyan
    Write-Host '=========================' -ForegroundColor Cyan

    # PROFILE
    Write-Host "`nPROFILE" -ForegroundColor Yellow
    Write-Host ('  Path: {0}' -f $ProfileDirectory)

    if (Test-Path -LiteralPath $ProfileDirectory -PathType Container) {
        Write-Host '  Directory: Available' -ForegroundColor Green
    }
    else {
        Write-Host '  Directory: Missing' -ForegroundColor Red
    }

    # MODULE FILES
    Write-Host "`nMODULES" -ForegroundColor Yellow

    $MissingModules = @()

    foreach ($Module in $ProfileModules) {
        $ModulePath = Join-Path -Path $ProfileDirectory -ChildPath $Module

        if (Test-Path -LiteralPath $ModulePath -PathType Leaf) {
            Write-Host ('  [OK]      {0}' -f $Module) -ForegroundColor Green
        }
        else {
            Write-Host ('  [MISSING] {0}' -f $Module) -ForegroundColor Red
            $MissingModules += $Module
        }
    }

    $PresentModuleCount = $ProfileModules.Count - $MissingModules.Count

    Write-Host ('  Files present: {0}/{1}' -f $PresentModuleCount, $ProfileModules.Count)

    # LOAD ERRORS
    Write-Host "`nLOAD ERRORS" -ForegroundColor Yellow

    $LoadErrors = @()
    $LoadErrorVariable = Get-Variable -Name PwshProfileLoadErrors -Scope Script -ErrorAction SilentlyContinue

    if ($LoadErrorVariable) {
        $LoadErrors = @($LoadErrorVariable.Value)
    }

    $LoadErrors = @(
        $LoadErrors | Where-Object { $null -ne $_ }
    )

    if ($LoadErrors.Count -eq 0) {
        Write-Host '  No recorded profile load errors.' -ForegroundColor Green
    }
    else {
        Write-Host ('  {0} error(s) recorded:' -f $LoadErrors.Count) -ForegroundColor Red

        foreach ($LoadError in $LoadErrors) {
            Write-Host ('  - {0}' -f $LoadError) -ForegroundColor Red
        }
    }

    # PROFILE COMMAND GROUPS
    Write-Host "`nCOMMAND GROUPS" -ForegroundColor Yellow

    $MissingCommandCount = 0

    foreach ($Group in $CommandGroups) {
        $AvailableCommands = @()

        foreach ($CommandName in $Group.Commands) {
            if (Get-Command -Name $CommandName -ErrorAction SilentlyContinue) {
                $AvailableCommands += $CommandName
            }
        }

        $MissingCommands = @(
            $Group.Commands | Where-Object {
                $_ -notin $AvailableCommands
            }
        )

        $MissingCommandCount += $MissingCommands.Count

        $Color = if ($MissingCommands.Count -eq 0) {
            'Green'
        }
        else {
            'Yellow'
        }

        Write-Host ('  {0,-22} {1}/{2}' -f $Group.Name, $AvailableCommands.Count, $Group.Commands.Count) -ForegroundColor $Color

        if ($MissingCommands.Count -gt 0) {
            Write-Host ('    Missing: {0}' -f ($MissingCommands -join ', ')) -ForegroundColor DarkYellow
        }
    }

    # OPTIONAL TOOLS
    Write-Host "`nOPTIONAL TOOLS" -ForegroundColor Yellow

    $MissingTools = @()
    $AvailableToolCount = 0
    $TotalToolCount = 0

    foreach ($Group in $ToolGroups) {
        Write-Host ('  {0}' -f $Group.Name) -ForegroundColor Cyan

        foreach ($Tool in $Group.Tools) {
            $TotalToolCount++

            $ToolCommand = Get-Command -Name $Tool -ErrorAction SilentlyContinue

            if ($ToolCommand) {
                $AvailableToolCount++
                Write-Host ('    [OK]      {0}' -f $Tool) -ForegroundColor Green
            }
            else {
                $MissingTools += $Tool
                Write-Host ('    [MISSING] {0}' -f $Tool) -ForegroundColor DarkYellow
            }
        }
    }

    # SUMMARY
    Write-Host "`nSUMMARY" -ForegroundColor Yellow

    $SummaryStatus = if (
        $MissingModules.Count -eq 0 -and
        $LoadErrors.Count -eq 0 -and
        $MissingCommandCount -eq 0
    ) {
        'OK'
    }
    else {
        'REVIEW'
    }

    $SummaryColor = if ($SummaryStatus -eq 'OK') {
        'Green'
    }
    else {
        'Yellow'
    }

    Write-Host ('  Status: {0}' -f $SummaryStatus) -ForegroundColor $SummaryColor
    Write-Host ('  Missing module files: {0}' -f $MissingModules.Count)
    Write-Host ('  Recorded load errors: {0}' -f $LoadErrors.Count)
    Write-Host ('  Missing profile commands: {0}' -f $MissingCommandCount)
    Write-Host ('  Optional tools available: {0}/{1}' -f $AvailableToolCount, $TotalToolCount)
    Write-Host ('  Optional tools missing: {0}' -f $MissingTools.Count)
    Write-Host '  Note: module file presence does not confirm successful loading.'
    Write-Host ''
}

function Find-ProfileCommand {
    <#
    .SYNOPSIS
        Searches for commands available in the current session.

    .DESCRIPTION
        Searches command names and definitions, including functions,
        aliases, cmdlets, scripts, and external applications.

        By default, returns the effective command. Use -All to include
        duplicate or shadowed commands with the same name.

    .PARAMETER Name
        The command name or wildcard pattern to search for.

    .PARAMETER CommandType
        Restricts the search to one or more command types.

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

# Register short interactive aliases without replacing existing commands.
$ProfileHelpAliases = @(
    @{
        Name   = 'ph'
        Target = 'Get-ProfileHelp'
    }
    @{
        Name   = 'pc'
        Target = 'Find-ProfileCommand'
    }
    @{
        Name   = 'pss'
        Target = 'Get-ProfileStatus'
    }
)

foreach ($ProfileHelpAlias in $ProfileHelpAliases) {
    $ExistingCommand = Get-Command -Name $ProfileHelpAlias.Name -ErrorAction SilentlyContinue

    if (-not $ExistingCommand) {
        Set-Alias -Name $ProfileHelpAlias.Name -Value $ProfileHelpAlias.Target -Scope Global
    }
}
