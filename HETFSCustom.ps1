#Requires -Version 7.0

<#
.SYNOPSIS
    Loads personal PowerShell customizations.

.DESCRIPTION
    This file is loaded after the managed pwsh-config profile.

    Keep personal environment settings, aliases, functions, and overrides
    in this file so they remain separate from managed profile modules.

    Startup is offline and does not install tools or create directories.
#>

Set-StrictMode -Version Latest

# ---------------------------------------------------------------------------
# Personal overrides
# ---------------------------------------------------------------------------

$debug_Override = $false
$EDITOR_Override = 'nvim'

if (-not [string]::IsNullOrWhiteSpace($EDITOR_Override)) {
    $env:EDITOR = $EDITOR_Override
    $env:VISUAL = $EDITOR_Override
}

# ---------------------------------------------------------------------------
# Personal environment
# ---------------------------------------------------------------------------

if (Get-Command -Name delta -CommandType Application -ErrorAction SilentlyContinue) {
    $env:PAGER = 'delta'
}

if ([string]::IsNullOrWhiteSpace($env:GOPATH)) {
    $env:GOPATH = Join-Path -Path $HOME -ChildPath 'go'
}

if ([string]::IsNullOrWhiteSpace($env:CARGO_HOME)) {
    $env:CARGO_HOME = Join-Path -Path $HOME -ChildPath '.cargo'
}

if (Get-Command -Name bat -CommandType Application -ErrorAction SilentlyContinue) {
    $env:BAT_THEME = 'TwoDark'
}

# ---------------------------------------------------------------------------
# Personal PATH entries
# ---------------------------------------------------------------------------

function Add-PersonalPathEntries {
    [CmdletBinding()]
    param()

    $candidateDirectories = @(
        (Join-Path -Path $HOME -ChildPath 'bin')
        (Join-Path -Path $env:GOPATH -ChildPath 'bin')
        (Join-Path -Path $env:CARGO_HOME -ChildPath 'bin')
    )

    $pathSeparator = [IO.Path]::PathSeparator

    if ([string]::IsNullOrWhiteSpace($env:PATH)) {
        $existingEntries = [System.Collections.Generic.List[string]]::new()
    }
    else {
        $existingEntries = [System.Collections.Generic.List[string]]::new()

        foreach ($entry in $env:PATH.Split(
                $pathSeparator,
                [StringSplitOptions]::RemoveEmptyEntries
            )) {
            $existingEntries.Add($entry)
        }
    }

    if ($IsWindows) {
        $comparison = [StringComparison]::OrdinalIgnoreCase
    }
    else {
        $comparison = [StringComparison]::Ordinal
    }

    $knownPaths = [System.Collections.Generic.HashSet[string]]::new(
        $comparison
    )

    foreach ($entry in $existingEntries) {
        if ([string]::IsNullOrWhiteSpace($entry)) {
            continue
        }

        try {
            $normalizedEntry = [IO.Path]::GetFullPath($entry)
            $pathRoot = [IO.Path]::GetPathRoot($normalizedEntry)

            if (
                $normalizedEntry.Length -gt $pathRoot.Length
            ) {
                $normalizedEntry = $normalizedEntry.TrimEnd(
                    [IO.Path]::DirectorySeparatorChar,
                    [IO.Path]::AltDirectorySeparatorChar
                )
            }

            [void]$knownPaths.Add($normalizedEntry)
        }
        catch {
            # Preserve existing PATH entries even if they cannot be normalized.
        }
    }

    $newEntries = [System.Collections.Generic.List[string]]::new()

    foreach ($directory in $candidateDirectories) {
        if ([string]::IsNullOrWhiteSpace($directory)) {
            continue
        }

        if (-not (Test-Path -LiteralPath $directory -PathType Container)) {
            continue
        }

        try {
            $normalizedDirectory = [IO.Path]::GetFullPath($directory)
            $pathRoot = [IO.Path]::GetPathRoot($normalizedDirectory)

            if (
                $normalizedDirectory.Length -gt $pathRoot.Length
            ) {
                $normalizedDirectory = $normalizedDirectory.TrimEnd(
                    [IO.Path]::DirectorySeparatorChar,
                    [IO.Path]::AltDirectorySeparatorChar
                )
            }
        }
        catch {
            continue
        }

        if ($knownPaths.Add($normalizedDirectory)) {
            $newEntries.Add($normalizedDirectory)
        }
    }

    if ($newEntries.Count -gt 0) {
        $allEntries = @($newEntries.ToArray()) + @($existingEntries.ToArray())
        $env:PATH = $allEntries -join $pathSeparator
    }
}

Add-PersonalPathEntries

# ---------------------------------------------------------------------------
# Optional modules
# ---------------------------------------------------------------------------

if (Get-Module -ListAvailable -Name Terminal-Icons) {
    try {
        Import-Module -Name Terminal-Icons -ErrorAction Stop
    }
    catch {
        Write-Warning "Could not import Terminal-Icons: $($_.Exception.Message)"
    }
}

# PSReadLine configuration is managed by profile/07-psreadline.ps1.

# ---------------------------------------------------------------------------
# Personal navigation functions
# ---------------------------------------------------------------------------

function home {
    [CmdletBinding()]
    param()

    Set-Location -LiteralPath $HOME
}

function docs {
    [CmdletBinding()]
    param()

    $documentsPath = [Environment]::GetFolderPath(
        [Environment+SpecialFolder]::MyDocuments
    )

    if (
        [string]::IsNullOrWhiteSpace($documentsPath) -or
        -not (Test-Path -LiteralPath $documentsPath -PathType Container)
    ) {
        Write-Warning 'The Documents directory could not be found.'
        return
    }

    Set-Location -LiteralPath $documentsPath
}

# ---------------------------------------------------------------------------
# Personal aliases
# ---------------------------------------------------------------------------

if (Get-Command -Name nvim -CommandType Application -ErrorAction SilentlyContinue) {
    Set-Alias -Name nv -Value nvim -Scope Global -Force
}

Set-Alias -Name cls -Value Clear-Host -Scope Global -Force

# ---------------------------------------------------------------------------
# Git helpers
# ---------------------------------------------------------------------------

function gco {
    [CmdletBinding()]
    param(
        [Parameter(ValueFromRemainingArguments)]
        [string[]]$Arguments
    )

    if (-not (Get-Command -Name git -CommandType Application -ErrorAction SilentlyContinue)) {
        Write-Warning 'Git is not installed or is not available on PATH.'
        return
    }

    & git checkout @Arguments
}

function git-commit-amend {
    [CmdletBinding(SupportsShouldProcess)]
    param()

    if (-not (Get-Command -Name git -CommandType Application -ErrorAction SilentlyContinue)) {
        Write-Warning 'Git is not installed or is not available on PATH.'
        return
    }

    if (-not $PSCmdlet.ShouldProcess((Get-Location).Path, 'Stage all changes and amend the previous commit')) {
        return
    }

    & git add .

    if ($LASTEXITCODE -ne 0) {
        Write-Warning 'git add failed. The commit was not amended.'
        return
    }

    & git commit --amend --no-edit

    if ($LASTEXITCODE -ne 0) {
        Write-Warning 'git commit --amend failed.'
    }
}

function git-branch-cleanup {
    [CmdletBinding(SupportsShouldProcess)]
    param()

    if (-not (Get-Command -Name git -CommandType Application -ErrorAction SilentlyContinue)) {
        Write-Warning 'Git is not installed or is not available on PATH.'
        return
    }

    & git rev-parse --is-inside-work-tree *> $null

    if ($LASTEXITCODE -ne 0) {
        Write-Warning 'The current directory is not inside a Git repository.'
        return
    }

    & git fetch --prune

    if ($LASTEXITCODE -ne 0) {
        Write-Warning 'git fetch --prune failed. Branch cleanup was cancelled.'
        return
    }

    $currentBranch = (& git branch --show-current).Trim()

    if ($LASTEXITCODE -ne 0) {
        Write-Warning 'Could not determine the current Git branch.'
        return
    }

    $baseBranch = $null

    foreach ($candidate in @('main', 'master')) {
        & git show-ref --verify --quiet "refs/heads/$candidate"

        if ($LASTEXITCODE -eq 0) {
            $baseBranch = $candidate
            break
        }
    }

    if ([string]::IsNullOrWhiteSpace($baseBranch)) {
        Write-Warning 'Neither main nor master exists as a local branch.'
        return
    }

    $mergedBranches = & git branch --merged $baseBranch

    if ($LASTEXITCODE -ne 0) {
        Write-Warning "Could not list branches merged into '$baseBranch'."
        return
    }

    foreach ($line in $mergedBranches) {
        $branch = ($line -replace '^\s*\*\s*', '').Trim()

        if ([string]::IsNullOrWhiteSpace($branch)) {
            continue
        }

        if ($branch -in @('main', 'master', $currentBranch)) {
            continue
        }

        if ($PSCmdlet.ShouldProcess($branch, 'Delete merged local branch')) {
            & git branch -d -- $branch

            if ($LASTEXITCODE -ne 0) {
                Write-Warning "Could not delete branch '$branch'."
            }
        }
    }
}

# ---------------------------------------------------------------------------
# Projects
# ---------------------------------------------------------------------------

function proj {
    [CmdletBinding()]
    param(
        [Parameter(Position = 0)]
        [string]$ProjectName,

        [switch]$List,

        [switch]$Create
    )

    $projectsRoot = Join-Path -Path $HOME -ChildPath 'Projects'

    if (-not (Test-Path -LiteralPath $projectsRoot -PathType Container)) {
        if ($ProjectName -and -not $Create) {
            Write-Warning "Projects directory does not exist: $projectsRoot"
            Write-Warning 'Use proj -Create <ProjectName> to create a project.'
            return
        }

        try {
            $null = New-Item -Path $projectsRoot -ItemType Directory -Force -ErrorAction Stop
        }
        catch {
            Write-Warning "Could not create Projects directory: $($_.Exception.Message)"
            return
        }
    }

    if ($List -or [string]::IsNullOrWhiteSpace($ProjectName)) {
        Get-ChildItem -LiteralPath $projectsRoot -Directory
        return
    }

    if (
        [IO.Path]::IsPathRooted($ProjectName) -or
        $ProjectName -in @('.', '..') -or
        $ProjectName.Contains('/') -or
        $ProjectName.Contains('\')
    ) {
        Write-Warning 'Provide a project name only, not a path.'
        return
    }

    if ($IsWindows) {
        $invalidCharacters = [IO.Path]::GetInvalidFileNameChars()
    }
    else {
        $invalidCharacters = @([char]'/') + @([char]0)
    }

    if ($ProjectName.IndexOfAny([char[]]$invalidCharacters) -ge 0) {
        Write-Warning 'The project name contains invalid characters.'
        return
    }

    $projectPath = Join-Path -Path $projectsRoot -ChildPath $ProjectName

    if (Test-Path -LiteralPath $projectPath -PathType Container) {
        Set-Location -LiteralPath $projectPath
        return
    }

    if (-not $Create) {
        Write-Warning "Project does not exist: $ProjectName"
        Write-Warning 'Use proj -Create <ProjectName> to create it.'
        return
    }

    try {
        $null = New-Item -Path $projectPath -ItemType Directory -Force -ErrorAction Stop
        Set-Location -LiteralPath $projectPath
    }
    catch {
        Write-Warning "Could not create project '$ProjectName': $($_.Exception.Message)"
    }
}

# ---------------------------------------------------------------------------
# Windows system information
# ---------------------------------------------------------------------------

function system-health {
    [CmdletBinding()]
    param()

    if (-not $IsWindows) {
        Write-Warning 'system-health is available only on Windows.'
        return
    }

    try {
        $processor = Get-CimInstance `
            -ClassName Win32_Processor `
            -ErrorAction Stop |
            Select-Object -First 1

        $operatingSystem = Get-CimInstance `
            -ClassName Win32_OperatingSystem `
            -ErrorAction Stop

        # Win32_OperatingSystem reports memory in KB.
        # Dividing by 1MB converts KB to GiB.
        $totalMemoryGiB = [math]::Round(
            [double]$operatingSystem.TotalVisibleMemorySize / 1MB,
            2
        )

        $freeMemoryGiB = [math]::Round(
            [double]$operatingSystem.FreePhysicalMemory / 1MB,
            2
        )

        $usedMemoryGiB = [math]::Round(
            $totalMemoryGiB - $freeMemoryGiB,
            2
        )

        $systemInfo = [PSCustomObject]@{
            ComputerName   = $env:COMPUTERNAME
            OperatingSystem = $operatingSystem.Caption
            CPU            = $processor.Name
            MemoryTotalGiB = $totalMemoryGiB
            MemoryUsedGiB  = $usedMemoryGiB
            MemoryFreeGiB  = $freeMemoryGiB
        }

        $systemInfo

        Get-PSDrive -PSProvider FileSystem |
            Select-Object Name,
                @{
                    Name = 'UsedGiB'
                    Expression = {
                        if ($null -ne $_.Used) {
                            [math]::Round($_.Used / 1GB, 2)
                        }
                        else {
                            $null
                        }
                    }
                },
                @{
                    Name = 'FreeGiB'
                    Expression = {
                        if ($null -ne $_.Free) {
                            [math]::Round($_.Free / 1GB, 2)
                        }
                        else {
                            $null
                        }
                    }
                }
    }
    catch {
        Write-Warning "Could not retrieve system information: $($_.Exception.Message)"
    }
}
