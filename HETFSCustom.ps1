#Requires -Version 7.0

<#
.SYNOPSIS
    Personal customizations for the hetfs/pwsh-config PowerShell profile.

.DESCRIPTION
    Contains user-owned environment settings, aliases, functions,
    optional module imports, and machine-specific customizations.

    This file is stored outside the managed pwsh-config runtime and
    is preserved during profile updates and reinstallation.

    The managed profile loads this file last.

.NOTES
    Project: https://github.com/hetfs/pwsh-config
    Requires: PowerShell 7.0 or later

    This file performs no downloads, installations, or updates.
#>

Set-StrictMode -Version Latest

# ============================================================
# Personal Override Variables
# ============================================================

# Enable additional profile debugging when supported by the
# managed profile modules.
$debug_Override = $false

# Preferred editor used by the managed editor configuration.
$EDITOR_Override = 'nvim'

# ============================================================
# Personal Environment
# ============================================================

# Preferred editor.
$env:EDITOR = $EDITOR_Override
$env:VISUAL = $EDITOR_Override

# Default pager.
# Set this only when the command is available.
if (Get-Command -Name 'delta' -ErrorAction SilentlyContinue) {
    $env:PAGER = 'delta'
}

# Go workspace.
if ([string]::IsNullOrWhiteSpace($env:GOPATH)) {
    $env:GOPATH = Join-Path -Path $HOME -ChildPath 'go'
}

# Rust package and tool installation directory.
if ([string]::IsNullOrWhiteSpace($env:CARGO_HOME)) {
    $env:CARGO_HOME = Join-Path -Path $HOME -ChildPath '.cargo'
}

# Bat theme.
if (Get-Command -Name 'bat' -ErrorAction SilentlyContinue) {
    $env:BAT_THEME = 'TwoDark'
}

# ============================================================
# Personal PATH Entries
# ============================================================

$PersonalPathEntries = @(
    (Join-Path -Path $HOME -ChildPath 'bin')
    (Join-Path -Path $env:GOPATH -ChildPath 'bin')
    (Join-Path -Path $env:CARGO_HOME -ChildPath 'bin')
)

foreach ($PathEntry in $PersonalPathEntries) {
    if (-not (Test-Path -LiteralPath $PathEntry -PathType Container)) {
        continue
    }

    $PathAlreadyExists = $false

    foreach ($ExistingPath in ($env:PATH -split ';')) {
        if ([string]::Equals(
            $ExistingPath.TrimEnd('\'),
            $PathEntry.TrimEnd('\'),
            [System.StringComparison]::OrdinalIgnoreCase
        )) {
            $PathAlreadyExists = $true
            break
        }
    }

    if (-not $PathAlreadyExists) {
        $env:PATH = '{0};{1}' -f $PathEntry, $env:PATH
    }
}

# ============================================================
# Optional Personal Modules
# ============================================================

# Terminal-Icons was part of the previous profile installation.
# It is user-owned and remains outside the managed runtime.

if (Get-Module -ListAvailable -Name 'Terminal-Icons') {
    try {
        Import-Module -Name 'Terminal-Icons' -ErrorAction Stop
    }
    catch {
        Write-Warning (
            "Unable to import Terminal-Icons: {0}" -f
            $_.Exception.Message
        )
    }
}

# PSReadLine is managed by profile\07-psreadline.ps1.
# Do not import or configure it again here.

# ============================================================
# Personal Aliases
# ============================================================

# Home directory.
function home {
    [CmdletBinding()]
    param()

    Set-Location -Path $HOME
}

# Documents directory.
function docs {
    [CmdletBinding()]
    param()

    $DocumentsPath = [Environment]::GetFolderPath('MyDocuments')

    if (Test-Path -LiteralPath $DocumentsPath -PathType Container) {
        Set-Location -Path $DocumentsPath
    }
    else {
        Write-Warning "Documents directory not found: $DocumentsPath"
    }
}

# Neovim.
if (Get-Command -Name 'nvim' -ErrorAction SilentlyContinue) {
    Set-Alias -Name 'nv' -Value 'nvim' -Scope Global -Force
}

# Clear terminal.
Set-Alias -Name 'cls' -Value 'Clear-Host' -Scope Global -Force

# ============================================================
# Personal Git Functions
# ============================================================

function gco {
    [CmdletBinding()]
    param(
        [Parameter(ValueFromRemainingArguments)]
        [string[]]$ArgumentList
    )

    git checkout @ArgumentList
}

function git-commit-amend {
    <#
    .SYNOPSIS
        Stages current changes and amends the previous commit.

    .DESCRIPTION
        This function changes Git history. It only runs when called
        explicitly; it is never executed during profile startup.
    #>

    [CmdletBinding()]
    param()

    git add .

    if ($LASTEXITCODE -ne 0) {
        Write-Error 'Git staging failed.'
        return
    }

    git commit --amend --no-edit
}

function git-branch-cleanup {
    <#
    .SYNOPSIS
        Deletes local branches already merged into main.

    .DESCRIPTION
        Fetches remote updates and prunes deleted remote references,
        then deletes local branches merged into main.

        The current branch and main/master are excluded.
    #>

    [CmdletBinding()]
    param()

    if (-not (Get-Command -Name 'git' -ErrorAction SilentlyContinue)) {
        Write-Error 'Git is not available.'
        return
    }

    git rev-parse --is-inside-work-tree *> $null

    if ($LASTEXITCODE -ne 0) {
        Write-Error 'The current directory is not a Git repository.'
        return
    }

    git fetch --prune

    if ($LASTEXITCODE -ne 0) {
        Write-Error 'Git fetch failed. Branch cleanup was cancelled.'
        return
    }

    $CurrentBranch = git branch --show-current

    if ($LASTEXITCODE -ne 0) {
        Write-Error 'Unable to determine the current Git branch.'
        return
    }

    $DefaultBranch = if (
        git show-ref --verify --quiet refs/heads/main
    ) {
        'main'
    }
    elseif (
        git show-ref --verify --quiet refs/heads/master
    ) {
        'master'
    }
    else {
        Write-Error 'Neither main nor master exists locally.'
        return
    }

    $MergedBranches = git branch --merged $DefaultBranch

    if ($LASTEXITCODE -ne 0) {
        Write-Error "Unable to list branches merged into $DefaultBranch."
        return
    }

    foreach ($BranchLine in $MergedBranches) {
        $BranchName = $BranchLine.Trim().TrimStart('*').Trim()

        if ([string]::IsNullOrWhiteSpace($BranchName)) {
            continue
        }

        if ($BranchName -in @('main', 'master', $CurrentBranch)) {
            continue
        }

        git branch -d $BranchName

        if ($LASTEXITCODE -eq 0) {
            Write-Host "Deleted merged branch: $BranchName"
        }
    }
}

# ============================================================
# Personal Project Function
# ============================================================

function proj {
    <#
    .SYNOPSIS
        Opens, lists, or creates a project directory.

    .EXAMPLE
        proj
        Opens the Projects directory.

    .EXAMPLE
        proj -List
        Lists project directories.

    .EXAMPLE
        proj nvim-config
        Opens the nvim-config project.

    .EXAMPLE
        proj nvim-config -Create
        Creates and opens the nvim-config project.
    #>

    [CmdletBinding()]
    param(
        [Parameter(Position = 0)]
        [string]$ProjectName,

        [switch]$List,

        [switch]$Create
    )

    $ProjectsRoot = Join-Path -Path $HOME -ChildPath 'Projects'

    if (-not (Test-Path -LiteralPath $ProjectsRoot -PathType Container)) {
        New-Item `
            -Path $ProjectsRoot `
            -ItemType Directory `
            -Force |
            Out-Null
    }

    if ($List) {
        Get-ChildItem -LiteralPath $ProjectsRoot -Directory |
            Select-Object -ExpandProperty Name

        return
    }

    if ([string]::IsNullOrWhiteSpace($ProjectName)) {
        Set-Location -Path $ProjectsRoot
        return
    }

    # Reject rooted paths and path traversal.
    if (
        [System.IO.Path]::IsPathRooted($ProjectName) -or
        $ProjectName.Contains('..') -or
        $ProjectName.Contains('/') -or
        $ProjectName.Contains('\')
    ) {
        Write-Error 'ProjectName must be a single directory name.'
        return
    }

    $ProjectPath = Join-Path `
        -Path $ProjectsRoot `
        -ChildPath $ProjectName

    if ($Create) {
        if (Test-Path -LiteralPath $ProjectPath) {
            Write-Warning "Project already exists: $ProjectName"
        }
        else {
            New-Item `
                -Path $ProjectPath `
                -ItemType Directory |
                Out-Null

            Write-Host "Created project: $ProjectName"
        }
    }

    if (Test-Path -LiteralPath $ProjectPath -PathType Container) {
        Set-Location -Path $ProjectPath
    }
    else {
        Write-Warning "Project not found: $ProjectName"
    }
}

# ============================================================
# Personal System Diagnostics
# ============================================================

function system-health {
    [CmdletBinding()]
    param()

    # CPU
    try {
        $CpuUsage = Get-CimInstance -ClassName Win32_Processor |
            Measure-Object -Property LoadPercentage -Average |
            Select-Object -ExpandProperty Average

        Write-Host "CPU Usage: $CpuUsage%"
    }
    catch {
        Write-Warning 'Unable to retrieve CPU usage.'
    }

    # Memory
    try {
        $OperatingSystem = Get-CimInstance `
            -ClassName Win32_OperatingSystem

        $TotalMemoryGB = [math]::Round(
            $OperatingSystem.TotalVisibleMemorySize / 1MB,
            2
        )

        $FreeMemoryGB = [math]::Round(
            $OperatingSystem.FreePhysicalMemory / 1MB,
            2
        )

        $UsedMemoryGB = [math]::Round(
            $TotalMemoryGB - $FreeMemoryGB,
            2
        )

        Write-Host (
            "Memory: {0} GB / {1} GB" -f
            $UsedMemoryGB,
            $TotalMemoryGB
        )
    }
    catch {
        Write-Warning 'Unable to retrieve memory usage.'
    }

    # Filesystem drives
    Get-PSDrive -PSProvider FileSystem |
        ForEach-Object {
            $UsedGB = [math]::Round($_.Used / 1GB, 2)
            $FreeGB = [math]::Round($_.Free / 1GB, 2)
            $TotalGB = [math]::Round($UsedGB + $FreeGB, 2)

            Write-Host (
                '{0}: {1} GB used / {2} GB total' -f
                $_.Name,
                $UsedGB,
                $TotalGB
            )
        }
}

# ============================================================
# Personal Git Commit Helper
# ============================================================

function gcom {
    <#
    .SYNOPSIS
        Stages all changes and creates a Git commit.
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0)]
        [string]$Message
    )

    git add .

    if ($LASTEXITCODE -ne 0) {
        Write-Error 'Git staging failed.'
        return
    }

    git commit -m $Message
}

# ============================================================
# Optional Machine-Specific Customization
# ============================================================

# Example:
# HETFSCustom-DESKTOP-ABC123.ps1
#
# This file is optional and is also stored outside the managed
# pwsh-config runtime.

$MachineCustomProfile = Join-Path `
    -Path $PersonalProfileDirectory `
    -ChildPath (
        'HETFSCustom-{0}.ps1' -f $env:COMPUTERNAME
    )

if (Test-Path -LiteralPath $MachineCustomProfile -PathType Leaf) {
    try {
        . $MachineCustomProfile
    }
    catch {
        $Message = (
            "Machine-specific customization failed: {0}" -f
            $_.Exception.Message
        )

        if (
            Get-Command `
                -Name 'Add-PwshProfileLoadError' `
                -ErrorAction SilentlyContinue
        ) {
            Add-PwshProfileLoadError -Message $Message
        }
        else {
            Write-Warning $Message
        }
    }
}

# ============================================================
# Personal Customization Complete
# ============================================================

# >>> Yazi Terminal Integration >>>

# ============================================================
# Yazi Terminal Integration
# Windows-first | PowerShell 7+
# ============================================================
#
# Configuration variants:
#
#   Default:
#     %USERPROFILE%\.config\yazi
#
#   Alternate:
#     %USERPROFILE%\.config\yazi-alt
#
# Environment:
#   YAZI_CONFIG_HOME
#
# Select the configuration variant using:
#   $YaziConfigVariant = 'default'
#   $YaziConfigVariant = 'alternate'
#
# ============================================================
# 00. Configuration
# ============================================================

# Select the Yazi configuration variant.
# Valid values: 'default', 'alternate'

$YaziConfigVariant = 'default'

if ([string]::IsNullOrWhiteSpace($env:USERPROFILE)) {
    throw 'USERPROFILE is not defined. Cannot configure Yazi.'
}

$YaziConfigHome = switch ($YaziConfigVariant.ToLowerInvariant()) {
    'default' {
        Join-Path $env:USERPROFILE '.config\yazi'
    }

    'alternate' {
        Join-Path $env:USERPROFILE '.config\yazi-alt'
    }

    default {
        throw "Invalid Yazi configuration variant: '$YaziConfigVariant'. Use 'default' or 'alternate'."
    }
}


# ============================================================
# 01. Environment
# ============================================================

# Apply to the current PowerShell session.
$env:YAZI_CONFIG_HOME = $YaziConfigHome

# Persist the selected configuration for future sessions.
$PersistedYaziConfigHome = [Environment]::GetEnvironmentVariable(
    'YAZI_CONFIG_HOME',
    [EnvironmentVariableTarget]::User
)

if ($PersistedYaziConfigHome -ne $YaziConfigHome) {
    [Environment]::SetEnvironmentVariable(
        'YAZI_CONFIG_HOME',
        $YaziConfigHome,
        [EnvironmentVariableTarget]::User
    )
}


# ============================================================
# 02. Shell Integration
# ============================================================

function y {
    [CmdletBinding()]
    param(
        [Parameter(ValueFromRemainingArguments)]
        [string[]]$Arguments
    )

    $YaziCommand = Get-Command yazi.exe `
        -CommandType Application `
        -ErrorAction SilentlyContinue

    if (-not $YaziCommand) {
        Write-Error 'Yazi executable was not found. Install Yazi or check PATH.'
        return
    }

    $TemporaryFile = New-TemporaryFile

    try {
        & $YaziCommand.Source @Arguments "--cwd-file=$($TemporaryFile.FullName)"

        if ($LASTEXITCODE -ne 0) {
            Write-Warning "Yazi exited with code $LASTEXITCODE."
        }

        if ([IO.File]::Exists($TemporaryFile.FullName)) {
            $SelectedDirectory = [IO.File]::ReadAllText(
                $TemporaryFile.FullName,
                [Text.Encoding]::UTF8
            ).Trim()

            if (
                -not [string]::IsNullOrWhiteSpace($SelectedDirectory) -and
                $SelectedDirectory -ne $PWD.Path -and
                (Test-Path -LiteralPath $SelectedDirectory -PathType Container)
            ) {
                Set-Location -LiteralPath $SelectedDirectory
            }
        }
    }
    finally {
        Remove-Item -LiteralPath $TemporaryFile.FullName `
            -Force `
            -ErrorAction SilentlyContinue
    }
}

# <<< Yazi Terminal Integration <<<
