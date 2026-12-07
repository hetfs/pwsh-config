
#Requires -Version 7.0

<#
.SYNOPSIS
    Provides help and discovery commands for the PowerShell profile.

.DESCRIPTION
    Defines commands for discovering profile functions, aliases,
    external tools, and PowerShell commands.

    Design principles:
      - Discover commands dynamically rather than maintaining stale lists.
      - Include only commands that currently exist.
      - Preserve built-in PowerShell command behavior.
      - Avoid network access and installation during profile startup.
      - Keep help output concise and useful.
#>

Set-StrictMode -Version Latest

function Get-ProfileHelp {
    <#
    .SYNOPSIS
        Displays an overview of the custom PowerShell profile.

    .DESCRIPTION
        Shows the available profile modules, common aliases,
        profile functions, and optional external tools.
    #>

    [CmdletBinding()]
    param()

    $ProfileModules = @(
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

    Write-Host ''
    Write-Host 'PowerShell Profile Help' -ForegroundColor Cyan
    Write-Host '=======================' -ForegroundColor Cyan

    Write-Host "`nProfile modules" -ForegroundColor Yellow

    foreach ($Module in $ProfileModules) {
        $ModulePath = Join-Path $script:PwshProfileDirectory $Module

        $Status = if (Test-Path -LiteralPath $ModulePath -PathType Leaf) {
            'Available'
        }
        else {
            'Missing'
        }

        $Color = if ($Status -eq 'Available') { 'Green' } else { 'Red' }

        Write-Host ('  {0,-28} {1}' -f $Module, $Status) -ForegroundColor $Color
    }

    Write-Host "`nCommon aliases" -ForegroundColor Yellow

    $AliasNames = @('g', 'lg', 'n', 'which')

    foreach ($AliasName in $AliasNames) {
        $AliasCommand = Get-Command -Name $AliasName -CommandType Alias -ErrorAction SilentlyContinue

        if ($AliasCommand) {
            Write-Host ('  {0,-12} {1}' -f $AliasName, $AliasCommand.Definition)
        }
    }

    Write-Host "`nProfile functions" -ForegroundColor Yellow

    $FunctionNames = @(
        'Get-ProfileEditor'
        'Edit-Profile'
        'touch'
        'Find-File'
        'Remove-ToRecycleBin'
        'Get-PublicIP'
        'Get-Uptime'
        'Get-SystemInfo'
        'Clear-DnsCache'
        'Start-AdminShell'
        'home'
        'desktop'
        'documents'
        'downloads'
        'temp'
        'up'
        'mkcd'
        'croot'
        'gst'
        'gbr'
        'glog'
        'gdiff'
        'gds'
        'groot'
        'Get-ProfileHelp'
        'Find-ProfileCommand'
    )

    foreach ($FunctionName in $FunctionNames) {
        $FunctionCommand = Get-Command -Name $FunctionName -CommandType Function -ErrorAction SilentlyContinue

        if ($FunctionCommand) {
            Write-Host "  $FunctionName"
        }
    }

    Write-Host "`nOptional external tools" -ForegroundColor Yellow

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

    foreach ($Tool in $ExternalTools) {
        if (Test-ProfileCommand -Name $Tool) {
            Write-Host "  $Tool" -ForegroundColor Green
        }
    }

    Write-Host ''
}

function Find-ProfileCommand {
    <#
    .SYNOPSIS
        Searches for commands available in the current session.

    .DESCRIPTION
        Searches command names and definitions, including functions,
        aliases, cmdlets, scripts, and external applications.

    .PARAMETER Name
        The command name or wildcard pattern to search for.

    .PARAMETER CommandType
        Restricts the search to one or more command types.

    .EXAMPLE
        Find-ProfileCommand -Name '*git*'

    .EXAMPLE
        Find-ProfileCommand -Name 'nvim' -CommandType Application
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0)]
        [ValidateNotNullOrEmpty()]
        [string]$Name,

        [Parameter()]
        [System.Management.Automation.CommandTypes[]]$CommandType
    )

    $SearchParameters = @{
        Name        = $Name
        All         = $true
        ErrorAction = 'SilentlyContinue'
    }

    if ($PSBoundParameters.ContainsKey('CommandType')) {
        $SearchParameters.CommandType = $CommandType
    }

    Get-Command @SearchParameters |
        Sort-Object -Property Name, CommandType |
        Select-Object Name, CommandType, Source, Definition
}
