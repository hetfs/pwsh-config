#!/usr/bin/env pwsh
#Requires -Version 7.0

<#
.SYNOPSIS
    Git Configuration Bootstrap for Windows.

.DESCRIPTION
    Configures Git for Windows with sensible defaults, optional Git Delta,
    interactive user identity setup, and a comprehensive alias collection.

    Existing Git identity is preserved unless -Reset is specified.
    The script is repeatable and uses explicit global Git configuration.

.PARAMETER Reset
    Remove the current global Git identity and prompt for a new one.

.PARAMETER CheckOnly
    Inspect Git and Delta configuration without modifying anything.
    Git must already be installed.

.PARAMETER Quiet
    Suppress non-essential status messages.

.PARAMETER Help
    Display usage information.

.EXAMPLE
    .\git-config.ps1

.EXAMPLE
    .\git-config.ps1 -CheckOnly

.EXAMPLE
    .\git-config.ps1 -Reset

.EXAMPLE
    .\git-config.ps1 -WhatIf

.NOTES
    Repository: https://github.com/hetfs/git-hubcraft
    Requires: PowerShell 7+, Git for Windows
#>

[CmdletBinding(SupportsShouldProcess)]
param(
    [switch]$Reset,
    [switch]$CheckOnly,
    [switch]$Quiet,
    [switch]$Help
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# -------------------------------------------------------
# Script state
# -------------------------------------------------------

$script:QuietMode = $Quiet
$script:GitCommand = $null
$script:DeltaCommand = $null

# -------------------------------------------------------
# Logging
# -------------------------------------------------------

function Write-SetupInfo {
    [CmdletBinding()]
    param([string]$Message)

    if (-not $script:QuietMode) {
        Write-Host "ℹ  $Message" -ForegroundColor Cyan
    }
}

function Write-SetupSuccess {
    [CmdletBinding()]
    param([string]$Message)

    if (-not $script:QuietMode) {
        Write-Host "✓  $Message" -ForegroundColor Green
    }
}

function Write-SetupWarning {
    [CmdletBinding()]
    param([string]$Message)

    Write-Host "⚠  $Message" -ForegroundColor Yellow
}

function Write-SetupFailure {
    [CmdletBinding()]
    param([string]$Message)

    Write-Host "✗  $Message" -ForegroundColor Red
}

function Write-SetupDebug {
    [CmdletBinding()]
    param([string]$Message)

    if (-not $script:QuietMode) {
        Write-Host "  $Message" -ForegroundColor DarkGray
    }
}

# -------------------------------------------------------
# Help
# -------------------------------------------------------

function Show-SetupHelp {
    @'
Git Configuration Bootstrap for Windows

Usage:
  .\git-config.ps1
  .\git-config.ps1 -CheckOnly
  .\git-config.ps1 -Reset
  .\git-config.ps1 -WhatIf

Options:
  -Reset       Reset Git identity and prompt for a new identity.
  -CheckOnly   Verify Git and current global configuration.
  -Quiet       Suppress non-essential status messages.
  -Help        Display this help.
  -WhatIf      Show changes without applying them.

The script configures:
  - Git user identity
  - Git for Windows defaults
  - Git Delta, when available
  - Productivity aliases
  - Git Credential Manager

Repository:
  https://github.com/hetfs/git-hubcraft
'@ | Write-Host
}

# -------------------------------------------------------
# Command discovery
# -------------------------------------------------------

function Get-CommandPath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    $command = Get-Command `
        -Name $Name `
        -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    if ($command) {
        return $command.Source
    }

    return $null
}

function Refresh-ProcessPath {
    [CmdletBinding()]
    param()

    $machinePath = [Environment]::GetEnvironmentVariable(
        'Path',
        [EnvironmentVariableTarget]::Machine
    )

    $userPath = [Environment]::GetEnvironmentVariable(
        'Path',
        [EnvironmentVariableTarget]::User
    )

    $env:Path = @(
        $machinePath
        $userPath
    ) -join ';'
}

# -------------------------------------------------------
# Git execution
# -------------------------------------------------------

function Invoke-Git {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string[]]$Arguments,

        [switch]$AllowFailure
    )

    if (-not $script:GitCommand) {
        $script:GitCommand = Get-CommandPath -Name 'git'
    }

    if (-not $script:GitCommand) {
        throw 'Git is not installed or could not be found in PATH.'
    }

    $output = & $script:GitCommand @Arguments 2>$null
    $exitCode = $LASTEXITCODE

    if ($exitCode -ne 0 -and -not $AllowFailure) {
        throw "Git command failed: git $($Arguments -join ' ') (exit code $exitCode)"
    }

    return $output
}

# -------------------------------------------------------
# Git configuration helpers
# -------------------------------------------------------

function Set-GitConfigValue {
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)]
        [string]$Key,

        [Parameter(Mandatory)]
        [string]$Value
    )

    if ($PSCmdlet.ShouldProcess(
        "global Git config: $Key",
        "Set value to '$Value'"
    )) {
        Invoke-Git -Arguments @(
            'config'
            '--global'
            '--replace-all'
            $Key
            $Value
        ) | Out-Null
    }
}

function Remove-GitConfigValue {
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)]
        [string]$Key
    )

    if ($PSCmdlet.ShouldProcess(
        "global Git config: $Key",
        'Remove value'
    )) {
        Invoke-Git -Arguments @(
            'config'
            '--global'
            '--unset-all'
            $Key
        ) -AllowFailure | Out-Null
    }
}

# -------------------------------------------------------
# Package manager detection
# -------------------------------------------------------

function Get-PackageManager {
    [CmdletBinding()]
    param()

    foreach ($manager in @('winget', 'choco', 'scoop')) {
        if (Get-CommandPath -Name $manager) {
            return $manager
        }
    }

    return 'unknown'
}

# -------------------------------------------------------
# Package installation
# -------------------------------------------------------

function Install-SetupPackage {
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)]
        [string]$PackageName,

        [Parameter(Mandatory)]
        [string]$CommandName,

        [Parameter(Mandatory)]
        [hashtable]$PackageIds
    )

    if (Get-CommandPath -Name $CommandName) {
        Write-SetupSuccess "$CommandName is already installed"
        return $true
    }

    $packageManager = Get-PackageManager

    if ($packageManager -eq 'unknown') {
        Write-SetupFailure 'No supported package manager was found.'
        Write-Host 'Install one of the following:'
        Write-Host '  WinGet: https://aka.ms/getwinget'
        Write-Host '  Chocolatey: https://chocolatey.org/install'
        Write-Host '  Scoop: https://scoop.sh'
        return $false
    }

    $packageId = $PackageIds[$packageManager]

    if (-not $packageId) {
        Write-SetupFailure "No package ID is defined for $PackageName with $packageManager."
        return $false
    }

    if (-not $PSCmdlet.ShouldProcess(
        $PackageName,
        "Install using $packageManager"
    )) {
        Write-SetupWarning "Installation of $PackageName was skipped."
        return $false
    }

    Write-SetupInfo "Installing $PackageName using $packageManager..."

    try {
        switch ($packageManager) {
            'winget' {
                $managerPath = Get-CommandPath -Name 'winget'

                & $managerPath install `
                    --id $packageId `
                    --exact `
                    --source winget `
                    --silent `
                    --accept-package-agreements `
                    --accept-source-agreements

                $installExitCode = $LASTEXITCODE
            }

            'choco' {
                $managerPath = Get-CommandPath -Name 'choco'

                & $managerPath install $packageId -y

                $installExitCode = $LASTEXITCODE
            }

            'scoop' {
                $managerPath = Get-CommandPath -Name 'scoop'

                & $managerPath install $packageId

                $installExitCode = $LASTEXITCODE
            }

            default {
                throw "Unsupported package manager: $packageManager"
            }
        }

        if ($installExitCode -ne 0) {
            Write-SetupFailure "$PackageName installation failed (exit code $installExitCode)."
            return $false
        }

        Refresh-ProcessPath

        if (Get-CommandPath -Name $CommandName) {
            Write-SetupSuccess "$PackageName installed successfully"
            return $true
        }

        Write-SetupWarning "$PackageName was installed, but '$CommandName' is not available in the current PATH."
        return $false
    }
    catch {
        Write-SetupFailure "Installation failed: $($_.Exception.Message)"
        return $false
    }
}

# -------------------------------------------------------
# Ensure Git and Delta
# -------------------------------------------------------

function Ensure-Git {
    [CmdletBinding()]
    param()

    $script:GitCommand = Get-CommandPath -Name 'git'

    if ($script:GitCommand) {
        Write-SetupSuccess 'Git is installed'
        return $true
    }

    if ($CheckOnly) {
        Write-SetupFailure 'Git is not installed. -CheckOnly will not install packages.'
        return $false
    }

    $packageIds = @{
        winget = 'Git.Git'
        choco  = 'git'
        scoop  = 'git'
    }

    $installed = Install-SetupPackage `
        -PackageName 'Git' `
        -CommandName 'git' `
        -PackageIds $packageIds

    $script:GitCommand = Get-CommandPath -Name 'git'

    return $installed -and [bool]$script:GitCommand
}

function Ensure-Delta {
    [CmdletBinding()]
    param()

    $script:DeltaCommand = Get-CommandPath -Name 'delta'

    if ($script:DeltaCommand) {
        Write-SetupSuccess 'Git Delta is installed'
        return $true
    }

    if ($CheckOnly) {
        Write-SetupWarning 'Git Delta is not installed.'
        return $false
    }

    $packageIds = @{
        winget = 'Dandavison.Delta'
        choco  = 'git-delta'
        scoop  = 'delta'
    }

    $installed = Install-SetupPackage `
        -PackageName 'Git Delta' `
        -CommandName 'delta' `
        -PackageIds $packageIds

    $script:DeltaCommand = Get-CommandPath -Name 'delta'

    return $installed -and [bool]$script:DeltaCommand
}

# -------------------------------------------------------
# Git identity
# -------------------------------------------------------

function Set-GitIdentity {
    [CmdletBinding()]
    param()

    $currentName = Invoke-Git -Arguments @(
        'config', '--global', '--get', 'user.name'
    ) -AllowFailure

    $currentEmail = Invoke-Git -Arguments @(
        'config', '--global', '--get', 'user.email'
    ) -AllowFailure

    if ($Reset) {
        Write-SetupWarning 'Resetting global Git identity.'

        Remove-GitConfigValue -Key 'user.name'
        Remove-GitConfigValue -Key 'user.email'

        $currentName = $null
        $currentEmail = $null
    }

    if ($WhatIfPreference) {
        Write-SetupInfo 'WhatIf: Git identity would be checked or prompted for.'
        return
    }

    if ($currentName -and $currentEmail) {
        Write-Host ''
        Write-Host 'Current Git identity:' -ForegroundColor Cyan
        Write-Host "  Name:  $currentName"
        Write-Host "  Email: $currentEmail"

        $answer = Read-Host 'Use this identity? [Y/n]'

        if ([string]::IsNullOrWhiteSpace($answer) -or $answer -match '^(y|yes)$') {
            Write-SetupSuccess 'Keeping existing Git identity'
            return
        }
    }

    do {
        $gitName = (Read-Host 'Enter your Git user name').Trim()

        if ([string]::IsNullOrWhiteSpace($gitName)) {
            Write-SetupWarning 'Name cannot be empty.'
        }
    } while ([string]::IsNullOrWhiteSpace($gitName))

    do {
        $gitEmail = (Read-Host 'Enter your Git email').Trim()

        if (
            [string]::IsNullOrWhiteSpace($gitEmail) -or
            $gitEmail -notmatch '^[^@\s]+@[^@\s]+$'
        ) {
            Write-SetupWarning 'Enter a valid email address.'
        }
    } while (
        [string]::IsNullOrWhiteSpace($gitEmail) -or
        $gitEmail -notmatch '^[^@\s]+@[^@\s]+$'
    )

    Set-GitConfigValue -Key 'user.name' -Value $gitName
    Set-GitConfigValue -Key 'user.email' -Value $gitEmail

    Write-SetupSuccess 'Git identity configured'
}

# -------------------------------------------------------
# Core Git configuration
# -------------------------------------------------------

function Set-GitCoreConfiguration {
    [CmdletBinding()]
    param()

    Write-SetupInfo 'Applying core Git configuration...'

    $settings = [ordered]@{
        'core.editor'          = 'nvim'
        'init.defaultBranch'  = 'main'
        'color.ui'            = 'auto'
        'merge.conflictStyle' = 'zdiff3'
        'diff.colorMoved'     = 'default'
        'pull.rebase'         = 'true'
        'push.default'        = 'simple'
        'push.autoSetupRemote'= 'true'
        'fetch.prune'         = 'true'
        'credential.helper'   = 'manager'
        'feature.manyFiles'   = 'true'
        'core.autocrlf'       = 'true'
        'core.safecrlf'       = 'warn'
        'core.longpaths'      = 'true'
    }

    foreach ($setting in $settings.GetEnumerator()) {
        Set-GitConfigValue `
            -Key $setting.Key `
            -Value $setting.Value
    }

    # Configure Neovim as the merge tool.
    Set-GitConfigValue -Key 'merge.tool' -Value 'nvim'

    Set-GitConfigValue `
        -Key 'mergetool.nvim.cmd' `
        -Value 'nvim -d "$LOCAL" "$REMOTE" "$MERGED"'

    Set-GitConfigValue `
        -Key 'mergetool.nvim.trustExitCode' `
        -Value 'false'

    Write-SetupSuccess 'Core Git settings configured'
}

# -------------------------------------------------------
# Delta configuration
# -------------------------------------------------------

function Set-DeltaConfiguration {
    [CmdletBinding()]
    param()

    if (-not $script:DeltaCommand) {
        Write-SetupWarning 'Delta is unavailable; skipping Delta configuration.'
        return
    }

    Write-SetupInfo 'Configuring Git Delta...'

    $settings = [ordered]@{
        'core.pager'                              = 'delta'
        'interactive.diffFilter'                  = 'delta --color-only'
        'pager.diff'                              = 'delta'
        'pager.log'                               = 'delta'
        'pager.show'                              = 'delta'
        'delta.navigate'                          = 'true'
        'delta.line-numbers'                      = 'true'
        'delta.side-by-side'                      = 'true'
        'delta.syntax-theme'                      = 'Monokai Extended'
        'delta.decorations.commit-decoration-style'= 'bold yellow box ul'
        'delta.decorations.file-style'             = 'bold yellow'
        'delta.decorations.file-decoration-style'  = 'none'
    }

    foreach ($setting in $settings.GetEnumerator()) {
        Set-GitConfigValue `
            -Key $setting.Key `
            -Value $setting.Value
    }

    Write-SetupSuccess 'Delta configured'
}

# -------------------------------------------------------
# Git aliases
# -------------------------------------------------------

function Set-GitAliases {
    [CmdletBinding()]
    param()

    Write-SetupInfo 'Configuring Git aliases...'

    # Simple aliases: Git command or command plus options.
    $aliases = [ordered]@{
        # Add
        a      = 'add'
        aa     = 'add --all'
        ap     = 'add --patch'
        au     = 'add --update'

        # Branch
        b      = 'branch'
        bm     = 'branch --merged'
        bnm    = 'branch --no-merged'
        bed    = 'branch --edit-description'
        bsd    = 'branch --show-description'
        bv     = 'branch -v'
        bra    = 'branch -a'

        # Commit
        c      = 'commit'
        ca     = 'commit --amend'
        cane   = 'commit --amend --no-edit'
        caa    = 'commit --amend --all'
        caane  = 'commit --amend --all --no-edit'
        ci     = 'commit --interactive'
        cm     = 'commit --message'

        # Checkout
        co     = 'checkout'
        cob    = 'checkout -b'
        cong   = 'checkout --no-guess'

        # Cherry-pick
        cp     = 'cherry-pick'
        cpa    = 'cherry-pick --abort'
        cpc    = 'cherry-pick --continue'
        cpn    = 'cherry-pick -n'
        cpnx   = 'cherry-pick -n -x'

        # Diff
        d      = 'diff'
        dc     = 'diff --cached'
        ds     = 'diff --staged'
        dwd    = 'diff --word-diff'

        # Fetch
        f      = 'fetch'
        fa     = 'fetch --all'
        fav    = 'fetch --all --verbose'
        fap    = 'fetch --all --prune'

        # Grep
        g      = 'grep'
        gn     = 'grep -n'

        # Log
        l      = 'log'
        lo     = 'log --oneline'
        lg     = 'log --graph --decorate --oneline'
        lor    = 'log --oneline --reverse'
        lp     = 'log --patch'
        lfp    = 'log --first-parent'
        lto    = 'log --topo-order'

        # Files
        ls     = 'ls-files'
        lsd    = 'ls-files --debug'
        lsfn   = 'ls-files --full-name'
        lsio   = 'ls-files --ignored --others --exclude-standard'

        # Merge
        m      = 'merge'
        ma     = 'merge --abort'
        mc     = 'merge --continue'
        mncnf  = 'merge --no-commit --no-ff'

        # Pull
        p      = 'pull'
        pf     = 'pull --ff-only'
        pr     = 'pull --rebase'

        # Rebase
        rb     = 'rebase'
        rba    = 'rebase --abort'
        rbc    = 'rebase --continue'
        rbs    = 'rebase --skip'
        rbi    = 'rebase --interactive'

        # Reflog
        rl     = 'reflog'

        # Remote
        rr     = 'remote'
        rrs    = 'remote show'
        rru    = 'remote update'
        rrp    = 'remote prune'

        # Revert
        rv     = 'revert'
        rvnc   = 'revert --no-commit'

        # Show branch
        sb     = 'show-branch'
        sbdo   = 'show-branch --date-order'
        sbto   = 'show-branch --topo-order'

        # Submodule
        sm     = 'submodule'
        smi    = 'submodule init'
        sma    = 'submodule add'
        sms    = 'submodule sync'
        smu    = 'submodule update'
        smui   = 'submodule update --init'
        smuir  = 'submodule update --init --recursive'

        # Status
        s      = 'status -sb'
        ss     = 'status --short'
        ssb    = 'status --short --branch'
        st     = 'status'

        # Other
        w      = 'whatchanged'
        chart  = 'shortlog -sn'
        summary= 'shortlog -s -n'

        cloner = 'clone --recursive'
        top    = 'rev-parse --show-toplevel'
        heads  = 'log --oneline --decorate'
        fixup  = 'commit --fixup'
        branches = 'branch -a'
        tags   = 'tag -l'
        stashes= 'stash list'

        optimizer = 'gc'
        repacker  = 'repack -a -d'

        uncommit = 'reset --soft HEAD~1'
        undo     = 'reset --soft HEAD~1'
        unadd    = 'reset'

        get      = 'pull --ff-only'
        put      = 'push'
        publish  = 'push -u origin HEAD'
        pull1    = 'pull origin HEAD'
        push1    = 'push origin HEAD'

        graphviz = 'log --graph --oneline --all'
        orphans  = 'fsck --unreachable'

        # Preview only: these do not delete files.
        # clean-preview     = 'clean -nd'
        # clean-preview-all = 'clean -ndx'

        cvse = 'cvsexportcommit'
        cvsi = 'cvsimport'
    }

    foreach ($aliasName in $aliases.Keys) {
        Set-GitConfigValue `
            -Key "alias.$aliasName" `
            -Value $aliases[$aliasName]
    }

    # Git shell aliases.
    # Hyphenated keys are quoted to avoid PowerShell parsing ambiguity.
    $shellAliases = [ordered]@{
        'initer'          = '!f() { git init && git commit --allow-empty -m "Initial empty commit"; }; f'
        'init-empty'      = '!f() { git init && git commit --allow-empty -m "Initial empty commit"; }; f'
        'default-branch'  = '!git symbolic-ref refs/remotes/origin/HEAD'
        'upstream-branch' = '!git rev-parse --abbrev-ref --symbolic-full-name @{u}'
        'inbound'         = '!git fetch && git log ..@{u}'
        'outbound'        = '!git log @{u}..'
        'snapshot'        = '!git stash push -m snapshot'
        'wip'             = '!git stash push -m wip'
        'unwip'           = 'stash pop'
        'ours'            = 'checkout --ours'
        'theirs'          = 'checkout --theirs'
        'topic-sync'      = '!git fetch && git rebase'
        'aliases'         = '!git config --get-regexp "^alias\."'
        'aliases-list'    = '!git config --get-regexp "^alias\."'
        'clean-preview'   = 'clean -nd'
        'clean-preview-all' = 'clean -ndx'
        'serve'           = 'daemon --reuseaddr --base-path=. --export-all --verbose'
    }

    foreach ($aliasName in $shellAliases.Keys) {
        Set-GitConfigValue `
            -Key "alias.$aliasName" `
            -Value $shellAliases[$aliasName]
    }

    Write-SetupSuccess "Configured $($aliases.Count + $shellAliases.Count) Git aliases"
}

# -------------------------------------------------------
# Configuration verification
# -------------------------------------------------------

function Test-GitConfiguration {
    [CmdletBinding()]
    param()

    Write-Host ''
    Write-Host 'Git Configuration Check' -ForegroundColor Cyan
    Write-Host '=======================' -ForegroundColor Cyan

    $gitVersion = Invoke-Git -Arguments @('--version')
    Write-Host "Git: $gitVersion"

    $name = Invoke-Git -Arguments @(
        'config', '--global', '--get', 'user.name'
    ) -AllowFailure

    $email = Invoke-Git -Arguments @(
        'config', '--global', '--get', 'user.email'
    ) -AllowFailure

    Write-Host ''
    Write-Host 'Identity:' -ForegroundColor Cyan
    Write-Host "  Name:  $(if ($name) { $name } else { '(not configured)' })"
    Write-Host "  Email: $(if ($email) { $email } else { '(not configured)' })"

    Write-Host ''
    Write-Host 'Core settings:' -ForegroundColor Cyan

    foreach ($key in @(
        'core.editor'
        'init.defaultBranch'
        'credential.helper'
        'pull.rebase'
        'push.autoSetupRemote'
    )) {
        $value = Invoke-Git -Arguments @(
            'config', '--global', '--get', $key
        ) -AllowFailure

        if (-not $value) {
            $value = '(not configured)'
        }

        Write-Host "  ${key}: $value"
    }

    Write-Host ''
    Write-Host 'Aliases:' -ForegroundColor Cyan

    $aliasOutput = Invoke-Git -Arguments @(
        'config', '--global', '--get-regexp', '^alias\.'
    ) -AllowFailure

    if ($aliasOutput) {
        $aliasCount = @($aliasOutput).Count
        Write-Host "  $aliasCount aliases configured"
    }
    else {
        Write-Host '  No aliases configured'
    }

    Write-Host ''
    Write-Host 'Delta:' -ForegroundColor Cyan

    $deltaPath = Get-CommandPath -Name 'delta'

    if ($deltaPath) {
        & $deltaPath --version
    }
    else {
        Write-Host '  Not installed'
    }

    Write-Host ''
}

# -------------------------------------------------------
# Main
# -------------------------------------------------------

function Start-GitConfiguration {
    [CmdletBinding()]
    param()

    if ($Help) {
        Show-SetupHelp
        return
    }

    Write-Host ''
    Write-Host '====================================================' -ForegroundColor Cyan
    Write-Host ' Git Configuration Bootstrap' -ForegroundColor Cyan
    Write-Host '====================================================' -ForegroundColor Cyan
    Write-Host ''

    if (-not (Ensure-Git)) {
        throw 'Git is required but could not be found or installed.'
    }

    if ($CheckOnly) {
        $script:DeltaCommand = Get-CommandPath -Name 'delta'
        Test-GitConfiguration
        return
    }

    $deltaAvailable = Ensure-Delta

    Set-GitIdentity
    Set-GitCoreConfiguration

    if ($deltaAvailable) {
        Set-DeltaConfiguration
    }
    else {
        Write-SetupWarning 'Continuing without Delta.'
    }

    Set-GitAliases
    Test-GitConfiguration

    Write-SetupSuccess 'Git configuration completed'

    Write-Host ''
    Write-Host 'Examples:' -ForegroundColor Cyan
    Write-Host '  git s                  Compact status'
    Write-Host '  git lg                 Graph log'
    Write-Host '  git dc                 Diff staged changes'
    Write-Host '  git cob feature/x      Create a branch'
    Write-Host '  git ca                 Amend last commit'
    Write-Host '  git wip                Stash work in progress'
    Write-Host '  git uncommit           Soft-reset last commit'
    Write-Host '  git aa                 Stage all changes'
    Write-Host '  git aliases            List configured aliases'
    Write-Host '  git clean-preview      Preview untracked cleanup'
    Write-Host ''
}

# -------------------------------------------------------
# Entry point
# -------------------------------------------------------

try {
    Start-GitConfiguration
}
catch {
    Write-SetupFailure "Setup failed: $($_.Exception.Message)"
    exit 1
}

