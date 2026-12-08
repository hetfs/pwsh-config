#Requires -Version 7.0

<#
.SYNOPSIS
Provides portable Git shortcuts and optional Lazygit and Delta integration.

.DESCRIPTION
Provides lightweight Git functions for interactive PowerShell workflows.

Git is resolved at invocation time. Lazygit and Delta are optional and
are also resolved dynamically, so installing or removing either tool
during a session does not require reloading the profile.

Design principles:
  - Preserve existing commands and user-defined functions.
  - Re-sourcing replaces only functions owned by this module.
  - Forward native arguments without unnecessary transformation.
  - Preserve native Git output and exit-code behavior.
  - Preserve Git's exit code when output is routed through Delta.
  - Do not modify Git configuration.
  - Do not stage, commit, push, pull, or rewrite repository history.
  - Do not delete branches or perform destructive Git operations.
  - Do not install or download tools.
  - Support Windows, Linux, and macOS.

Functions:
  gst     Git status.
  gbr     Git branch.
  glog    Git log with optional Delta rendering.
  gdiff   Unstaged Git diff with optional Delta rendering.
  gds     Staged Git diff with optional Delta rendering.
  lg      Launch Lazygit, with Git status fallback.
  groot   Navigate to the current repository root.

Delta integration:
  - Used only when Delta is installed and enabled.
  - Git's pager is disabled when output is piped to Delta.
  - Git color output is explicitly enabled for Delta.
  - Delta paging is disabled for the managed process pipeline.
  - Git and Delta exit codes are evaluated independently.
  - Git's nonzero exit code takes precedence over Delta's exit code.

Lazygit integration:
  - Launches Lazygit with the repository root when inside a repository.
  - Launches Lazygit without a path when outside a repository.
  - Falls back to git status when Lazygit is unavailable.

.NOTES
Load order: module 06 of the shared profile runtime.

Environment variables:

  PWSH_CONFIG_GIT_USE_DELTA
      0 | 1 | true | false | yes | no
      Default: 1

  PWSH_CONFIG_GIT_DELTA_ARGS
      Additional Delta arguments.
      Supports whitespace-separated and single- or double-quoted values.

The Delta process pipeline uses System.Diagnostics.Process to connect
Git stdout to Delta stdin. This avoids relying on PowerShell's native
pipeline exit-code behavior, where the final native process can hide
an earlier process failure.

No Git configuration is changed by this module.

#>

---------------------------------------------------------------------------

Internal command ownership

---------------------------------------------------------------------------

$PwshConfig06Marker = 'pwsh-config:06-git'

$PwshConfig06InternalNames = @(
'__PwshConfig06_Diagnostic'
'__PwshConfig06_GetGitCommand'
'__PwshConfig06_GetLazygitCommand'
'__PwshConfig06_GetDeltaCommand'
'__PwshConfig06_GetEnvironmentValue'
'__PwshConfig06_TestDeltaEnabled'
'__PwshConfig06_GetDeltaArguments'
'__PwshConfig06_InvokeGit'
'__PwshConfig06_InvokeGitDelta'
'__PwshConfig06_GetRepositoryRoot'
'__PwshConfig06_CanRegisterPublicCommand'
)

foreach ($PwshConfig06Name in $PwshConfig06InternalNames) {
$Existing = Get-Command -Name $PwshConfig06Name `
-ErrorAction SilentlyContinue

if ($null -ne $Existing) {
    $IsOwnedFunction = (
        $Existing.CommandType -eq 'Function' -and
        $Existing.ScriptBlock.ToString().Contains($PwshConfig06Marker)
    )

    if (-not $IsOwnedFunction) {
        throw "pwsh-config [06-git]: Internal command collision: $PwshConfig06Name"
    }
}

}

---------------------------------------------------------------------------

Diagnostics

---------------------------------------------------------------------------

function global:__PwshConfig06_Diagnostic {
# pwsh-config:06-git
[CmdletBinding()]
param(
[Parameter(Mandatory)]
[ValidateSet('Loaded', 'Skipped', 'Warning', 'Error', 'Info')]
[string]$Status,

    [Parameter()]
    [AllowEmptyString()]
    [string]$Message
)

$Diagnostic = Get-Command -Name 'Write-PwshConfigDiagnostic' `
    -CommandType Function -ErrorAction SilentlyContinue

if ($null -ne $Diagnostic) {
    try {
        Write-PwshConfigDiagnostic -Module '06-git' `
            -Status $Status -Message $Message
        return
    }
    catch {
        # Fall back to local verbose output.
    }
}

$Prefix = "pwsh-config [06-git] $Status"

if ([string]::IsNullOrWhiteSpace($Message)) {
    Write-Verbose $Prefix
}
else {
    Write-Verbose "$Prefix : $Message"
}

}

---------------------------------------------------------------------------

Environment configuration

---------------------------------------------------------------------------

function global:__PwshConfig06_GetEnvironmentValue {
# pwsh-config:06-git
[CmdletBinding()]
param(
[Parameter(Mandatory)]
[string]$Name,

    [Parameter(Mandatory)]
    $Default,

    [ValidateSet('String', 'Bool')]
    [string]$Type = 'String'
)

$Raw = [Environment]::GetEnvironmentVariable($Name, 'Process')

if ([string]::IsNullOrWhiteSpace($Raw)) {
    return $Default
}

if ($Type -eq 'Bool') {
    switch -CaseSensitive ($Raw.Trim()) {
        { $_ -in @('1', 'true', 'True', 'TRUE', 'yes', 'Yes', 'YES') } {
            return $true
        }

        { $_ -in @('0', 'false', 'False', 'FALSE', 'no', 'No', 'NO') } {
            return $false
        }

        default {
            return $Default
        }
    }
}

return $Raw.Trim()

}

---------------------------------------------------------------------------

Executable resolution

Resolve applications at invocation time. This supports tools installed,

removed, or moved during the current PowerShell session.

---------------------------------------------------------------------------

function global:__PwshConfig06_GetGitCommand {
# pwsh-config:06-git
[CmdletBinding()]
[OutputType([string])]
param()

$Command = Get-Command -Name 'git' -CommandType Application `
    -ErrorAction SilentlyContinue | Select-Object -First 1

if ($null -eq $Command) {
    return $null
}

if (-not [string]::IsNullOrWhiteSpace($Command.Source)) {
    return $Command.Source
}

return $Command.Definition

}

function global:__PwshConfig06_GetLazygitCommand {
# pwsh-config:06-git
[CmdletBinding()]
[OutputType([string])]
param()

$Command = Get-Command -Name 'lazygit' -CommandType Application `
    -ErrorAction SilentlyContinue | Select-Object -First 1

if ($null -eq $Command) {
    return $null
}

if (-not [string]::IsNullOrWhiteSpace($Command.Source)) {
    return $Command.Source
}

return $Command.Definition

}

function global:__PwshConfig06_GetDeltaCommand {
# pwsh-config:06-git
[CmdletBinding()]
[OutputType([string])]
param()

$Command = Get-Command -Name 'delta' -CommandType Application `
    -ErrorAction SilentlyContinue | Select-Object -First 1

if ($null -eq $Command) {
    return $null
}

if (-not [string]::IsNullOrWhiteSpace($Command.Source)) {
    return $Command.Source
}

return $Command.Definition

}

function global:__PwshConfig06_TestDeltaEnabled {
# pwsh-config:06-git
[CmdletBinding()]
[OutputType([bool])]
param()

$Enabled = __PwshConfig06_GetEnvironmentValue `
    -Name 'PWSH_CONFIG_GIT_USE_DELTA' `
    -Default $true -Type Bool

if (-not $Enabled) {
    return $false
}

return $null -ne (__PwshConfig06_GetDeltaCommand)

}

---------------------------------------------------------------------------

Delta argument parsing

Supports:

--syntax-theme Nord

'--syntax-theme' 'Nord'

"--paging=never"

This is intentionally a small argument parser, not a shell evaluator.

---------------------------------------------------------------------------

function global:__PwshConfig06_GetDeltaArguments {
# pwsh-config:06-git
[CmdletBinding()]
[OutputType([string[]])]
param()

$Raw = __PwshConfig06_GetEnvironmentValue `
    -Name 'PWSH_CONFIG_GIT_DELTA_ARGS' `
    -Default ''

if ([string]::IsNullOrWhiteSpace($Raw)) {
    return ,@()
}

$Pattern = '"([^"]*)"|''([^'']*)''|(\S+)'
$Matches = [regex]::Matches($Raw, $Pattern)

$Arguments = [System.Collections.Generic.List[string]]::new()

foreach ($Match in $Matches) {
    if ($Match.Groups[1].Success) {
        $Arguments.Add($Match.Groups[1].Value)
    }
    elseif ($Match.Groups[2].Success) {
        $Arguments.Add($Match.Groups[2].Value)
    }
    else {
        $Arguments.Add($Match.Groups[3].Value)
    }
}

return ,$Arguments.ToArray()

}

---------------------------------------------------------------------------

Native Git invocation

---------------------------------------------------------------------------

function global:__PwshConfig06_InvokeGit {
# pwsh-config:06-git
[CmdletBinding()]
param(
[Parameter(Mandatory)]
[AllowEmptyCollection()]
[string[]]$Arguments
)

$GitPath = __PwshConfig06_GetGitCommand

if (-not $GitPath) {
    throw 'Git is not available on PATH.'
}

# Keep native nonzero exit codes from becoming PowerShell errors when
# PSNativeCommandUseErrorActionPreference is enabled by the user.
$PSNativeCommandUseErrorActionPreference = $false

& $GitPath @Arguments

}

---------------------------------------------------------------------------

Managed Git-to-Delta process pipeline

Git stdout is copied directly to Delta stdin. Both processes are waited

for independently. Git's exit code takes precedence when it fails;

otherwise Delta's exit code is returned.

---------------------------------------------------------------------------

function global:__PwshConfig06_InvokeGitDelta {
# pwsh-config:06-git
[CmdletBinding()]
param(
[Parameter(Mandatory)]
[string]$GitPath,

    [Parameter(Mandatory)]
    [string]$DeltaPath,

    [Parameter(Mandatory)]
    [AllowEmptyCollection()]
    [string[]]$GitArguments,

    [Parameter()]
    [AllowEmptyCollection()]
    [string[]]$DeltaArguments = @()
)

$GitStartInfo = [System.Diagnostics.ProcessStartInfo]::new()
$GitStartInfo.FileName = $GitPath
$GitStartInfo.UseShellExecute = $false
$GitStartInfo.CreateNoWindow = $false
$GitStartInfo.RedirectStandardOutput = $true
$GitStartInfo.RedirectStandardError = $false

foreach ($Argument in $GitArguments) {
    $GitStartInfo.ArgumentList.Add($Argument)
}

$DeltaStartInfo = [System.Diagnostics.ProcessStartInfo]::new()
$DeltaStartInfo.FileName = $DeltaPath
$DeltaStartInfo.UseShellExecute = $false
$DeltaStartInfo.CreateNoWindow = $false
$DeltaStartInfo.RedirectStandardInput = $true
$DeltaStartInfo.RedirectStandardOutput = $false
$DeltaStartInfo.RedirectStandardError = $false

$DeltaStartInfo.ArgumentList.Add('--paging=never')

foreach ($Argument in $DeltaArguments) {
    $DeltaStartInfo.ArgumentList.Add($Argument)
}

$GitProcess = $null
$DeltaProcess = $null
$GitExitCode = 1
$DeltaExitCode = 1

try {
    # Start Delta first so it is ready to consume Git output.
    $DeltaProcess = [System.Diagnostics.Process]::new()
    $DeltaProcess.StartInfo = $DeltaStartInfo

    if (-not $DeltaProcess.Start()) {
        throw 'Unable to start Delta.'
    }

    $GitProcess = [System.Diagnostics.Process]::new()
    $GitProcess.StartInfo = $GitStartInfo

    if (-not $GitProcess.Start()) {
        throw 'Unable to start Git.'
    }

    $CopyTask = $GitProcess.StandardOutput.BaseStream.CopyToAsync(
        $DeltaProcess.StandardInput.BaseStream
    )

    $GitProcess.WaitForExit()
    $GitExitCode = $GitProcess.ExitCode

    # Finish transferring all output before closing Delta stdin.
    $CopyTask.GetAwaiter().GetResult()
    $DeltaProcess.StandardInput.Close()

    $DeltaProcess.WaitForExit()
    $DeltaExitCode = $DeltaProcess.ExitCode

    if ($GitExitCode -ne 0) {
        $global:LASTEXITCODE = $GitExitCode
    }
    else {
        $global:LASTEXITCODE = $DeltaExitCode
    }
}
catch {
    if ($null -ne $GitProcess) {
        try {
            if (-not $GitProcess.HasExited) {
                $GitProcess.Kill($true)
                $GitProcess.WaitForExit()
            }
        }
        catch {
            # Best-effort cleanup.
        }
    }

    if ($null -ne $DeltaProcess) {
        try {
            if (-not $DeltaProcess.HasExited) {
                $DeltaProcess.StandardInput.Close()
                $DeltaProcess.Kill($true)
                $DeltaProcess.WaitForExit()
            }
        }
        catch {
            # Best-effort cleanup.
        }
    }

    $global:LASTEXITCODE = 1
    throw "Git-to-Delta execution failed: $($_.Exception.Message)"
}
finally {
    if ($null -ne $GitProcess) {
        $GitProcess.Dispose()
    }

    if ($null -ne $DeltaProcess) {
        $DeltaProcess.Dispose()
    }
}

}

---------------------------------------------------------------------------

Repository root

---------------------------------------------------------------------------

function global:__PwshConfig06_GetRepositoryRoot {
# pwsh-config:06-git
[CmdletBinding()]
[OutputType([string])]
param()

$Location = Get-Location

if ($Location.Provider.Name -ne 'FileSystem') {
    throw 'Git repository operations require a FileSystem location.'
}

$GitPath = __PwshConfig06_GetGitCommand

if (-not $GitPath) {
    throw 'Git is not available on PATH.'
}

$SavedExitCode = $global:LASTEXITCODE
$RepositoryRoot = $null
$Succeeded = $false

try {
    $PSNativeCommandUseErrorActionPreference = $false
    $RepositoryRoot = & $GitPath rev-parse --show-toplevel 2>$null
    $Succeeded = ($LASTEXITCODE -eq 0)
}
finally {
    $global:LASTEXITCODE = $SavedExitCode
}

if (
    -not $Succeeded -or
    [string]::IsNullOrWhiteSpace(($RepositoryRoot -join ''))
) {
    throw 'The current directory is not inside a Git repository.'
}

$RepositoryRoot = ($RepositoryRoot -join "`n").Trim()

if (-not (Test-Path -LiteralPath $RepositoryRoot -PathType Container)) {
    throw "Git returned an invalid repository root: $RepositoryRoot"
}

return $RepositoryRoot

}

---------------------------------------------------------------------------

Public command registration

Existing aliases, functions, cmdlets, and applications are preserved.

Only functions carrying this module's ownership marker may be replaced.

---------------------------------------------------------------------------

function global:__PwshConfig06_CanRegisterPublicCommand {
# pwsh-config:06-git
[CmdletBinding()]
[OutputType([bool])]
param(
[Parameter(Mandatory)]
[string]$Name
)

$Existing = Get-Command -Name $Name -ErrorAction SilentlyContinue

if ($null -eq $Existing) {
    return $true
}

if ($Existing.CommandType -ne 'Function') {
    return $false
}

return $Existing.ScriptBlock.ToString().Contains(
    'pwsh-config:06-git:public'
)

}

---------------------------------------------------------------------------

Git status

---------------------------------------------------------------------------

if (__PwshConfig06_CanRegisterPublicCommand -Name 'gst') {
function global:gst {
<#
.SYNOPSIS
Displays Git repository status.

    .EXAMPLE
        gst
        gst --short
        gst --branch
    #>
    # pwsh-config:06-git:public
    [CmdletBinding()]
    param(
        [Parameter(ValueFromRemainingArguments)]
        [AllowEmptyCollection()]
        [string[]]$GitArgument
    )

    [void](__PwshConfig06_GetRepositoryRoot)

    __PwshConfig06_InvokeGit -Arguments (
        @('--no-pager', 'status') + $GitArgument
    )
}

}

---------------------------------------------------------------------------

Branch management

---------------------------------------------------------------------------

if (__PwshConfig06_CanRegisterPublicCommand -Name 'gbr') {
function global:gbr {
<#
.SYNOPSIS
Lists or manages Git branches.

    .EXAMPLE
        gbr
        gbr --all
        gbr --sort=-committerdate
    #>
    # pwsh-config:06-git:public
    [CmdletBinding()]
    param(
        [Parameter(ValueFromRemainingArguments)]
        [AllowEmptyCollection()]
        [string[]]$GitArgument
    )

    [void](__PwshConfig06_GetRepositoryRoot)

    __PwshConfig06_InvokeGit -Arguments (
        @('--no-pager', 'branch') + $GitArgument
    )
}

}

---------------------------------------------------------------------------

Git history

---------------------------------------------------------------------------

if (__PwshConfig06_CanRegisterPublicCommand -Name 'glog') {
function global:glog {
<#
.SYNOPSIS
Displays a concise Git commit history.

    .DESCRIPTION
        Shows the latest 15 commits by default. Delta is used when
        installed and enabled.

    .EXAMPLE
        glog
        glog --all
        glog -n 50
        glog --graph --oneline --all
    #>
    # pwsh-config:06-git:public
    [CmdletBinding()]
    param(
        [Parameter(ValueFromRemainingArguments)]
        [AllowEmptyCollection()]
        [string[]]$GitArgument
    )

    [void](__PwshConfig06_GetRepositoryRoot)

    $GitPath = __PwshConfig06_GetGitCommand

    if (-not $GitPath) {
        throw 'Git is not available on PATH.'
    }

    $LogArguments = @(
        '--no-pager'
        'log'
        '--color=always'
        '--oneline'
        '--decorate'
        '-15'
    ) + $GitArgument

    if (__PwshConfig06_TestDeltaEnabled) {
        $DeltaPath = __PwshConfig06_GetDeltaCommand
        $DeltaArguments = __PwshConfig06_GetDeltaArguments

        __PwshConfig06_InvokeGitDelta `
            -GitPath $GitPath `
            -DeltaPath $DeltaPath `
            -GitArguments $LogArguments `
            -DeltaArguments $DeltaArguments
        return
    }

    __PwshConfig06_InvokeGit -Arguments $LogArguments
}

}

---------------------------------------------------------------------------

Unstaged differences

---------------------------------------------------------------------------

if (__PwshConfig06_CanRegisterPublicCommand -Name 'gdiff') {
function global:gdiff {
<#
.SYNOPSIS
Displays unstaged Git changes.

    .DESCRIPTION
        Uses Delta when installed and enabled. Otherwise, displays
        standard Git diff output.

    .EXAMPLE
        gdiff
        gdiff HEAD~2
        gdiff --stat
        gdiff --word-diff
    #>
    # pwsh-config:06-git:public
    [CmdletBinding()]
    param(
        [Parameter(ValueFromRemainingArguments)]
        [AllowEmptyCollection()]
        [string[]]$GitArgument
    )

    [void](__PwshConfig06_GetRepositoryRoot)

    $GitPath = __PwshConfig06_GetGitCommand

    if (-not $GitPath) {
        throw 'Git is not available on PATH.'
    }

    if (__PwshConfig06_TestDeltaEnabled) {
        $DeltaPath = __PwshConfig06_GetDeltaCommand
        $DeltaArguments = __PwshConfig06_GetDeltaArguments

        $DiffArguments = @(
            '--no-pager'
            'diff'
            '--color=always'
        ) + $GitArgument

        __PwshConfig06_InvokeGitDelta `
            -GitPath $GitPath `
            -DeltaPath $DeltaPath `
            -GitArguments $DiffArguments `
            -DeltaArguments $DeltaArguments
        return
    }

    __PwshConfig06_InvokeGit -Arguments (
        @('diff') + $GitArgument
    )
}

}

---------------------------------------------------------------------------

Staged differences

---------------------------------------------------------------------------

if (__PwshConfig06_CanRegisterPublicCommand -Name 'gds') {
function global:gds {
<#
.SYNOPSIS
Displays staged Git changes.

    .DESCRIPTION
        Uses Delta when installed and enabled. Otherwise, displays
        standard Git diff --cached output.

    .EXAMPLE
        gds
        gds --stat
        gds HEAD~1
    #>
    # pwsh-config:06-git:public
    [CmdletBinding()]
    param(
        [Parameter(ValueFromRemainingArguments)]
        [AllowEmptyCollection()]
        [string[]]$GitArgument
    )

    [void](__PwshConfig06_GetRepositoryRoot)

    $GitPath = __PwshConfig06_GetGitCommand

    if (-not $GitPath) {
        throw 'Git is not available on PATH.'
    }

    if (__PwshConfig06_TestDeltaEnabled) {
        $DeltaPath = __PwshConfig06_GetDeltaCommand
        $DeltaArguments = __PwshConfig06_GetDeltaArguments

        $DiffArguments = @(
            '--no-pager'
            'diff'
            '--cached'
            '--color=always'
        ) + $GitArgument

        __PwshConfig06_InvokeGitDelta `
            -GitPath $GitPath `
            -DeltaPath $DeltaPath `
            -GitArguments $DiffArguments `
            -DeltaArguments $DeltaArguments
        return
    }

    __PwshConfig06_InvokeGit -Arguments (
        @('diff', '--cached') + $GitArgument
    )
}

}

---------------------------------------------------------------------------

Lazygit

---------------------------------------------------------------------------

if (__PwshConfig06_CanRegisterPublicCommand -Name 'lg') {
function global:lg {
<#
.SYNOPSIS
Launches Lazygit in the current repository.

    .DESCRIPTION
        When inside a repository, Lazygit receives the repository root
        explicitly. When outside a repository, Lazygit starts normally
        and can use its repository picker.

        If Lazygit is unavailable, the function falls back to Git status.

    .EXAMPLE
        lg
        lg --help
    #>
    # pwsh-config:06-git:public
    [CmdletBinding()]
    param(
        [Parameter(ValueFromRemainingArguments)]
        [AllowEmptyCollection()]
        [string[]]$LazygitArgument
    )

    $LazygitPath = __PwshConfig06_GetLazygitCommand

    if (-not $LazygitPath) {
        __PwshConfig06_Diagnostic -Status 'Warning' `
            -Message 'Lazygit is unavailable; falling back to git status.'

        __PwshConfig06_InvokeGit -Arguments @('status')
        return
    }

    $RepositoryRoot = $null

    try {
        $RepositoryRoot = __PwshConfig06_GetRepositoryRoot
    }
    catch {
        # Outside a repository: allow Lazygit to display its picker.
    }

    if ($RepositoryRoot) {
        & $LazygitPath -p $RepositoryRoot @LazygitArgument
    }
    else {
        & $LazygitPath @LazygitArgument
    }
}

}

---------------------------------------------------------------------------

Repository navigation

---------------------------------------------------------------------------

if (__PwshConfig06_CanRegisterPublicCommand -Name 'groot') {
function global:groot {
<#
.SYNOPSIS
Changes the current location to the Git repository root.

    .EXAMPLE
        groot
    #>
    # pwsh-config:06-git:public
    [CmdletBinding()]
    param()

    $RepositoryRoot = __PwshConfig06_GetRepositoryRoot

    Set-Location -LiteralPath $RepositoryRoot -ErrorAction Stop
}

}

---------------------------------------------------------------------------

Module diagnostics

---------------------------------------------------------------------------

$GitAvailable = $null -ne (__PwshConfig06_GetGitCommand)
$LazygitAvailable = $null -ne (__PwshConfig06_GetLazygitCommand)
$DeltaAvailable = $null -ne (__PwshConfig06_GetDeltaCommand)

$RegisteredCommands = @(
'gst'
'gbr'
'glog'
'gdiff'
'gds'
'lg'
'groot'
) | Where-Object {
$Command = Get-Command -Name $_ -CommandType Function `
-ErrorAction SilentlyContinue

$null -ne $Command -and
$Command.ScriptBlock.ToString().Contains('pwsh-config:06-git:public')

}

$AvailableTools = [System.Collections.Generic.List[string]]::new()

if ($GitAvailable) {
$AvailableTools.Add('git')
}

if ($LazygitAvailable) {
$AvailableTools.Add('lazygit')
}

if ($DeltaAvailable) {
$AvailableTools.Add('delta')
}

$ToolSummary = if ($AvailableTools.Count -gt 0) {
$AvailableTools -join ', '
}
else {
'none currently available'
}

__PwshConfig06_Diagnostic -Status 'Loaded' -Message (
"Registered commands: $($RegisteredCommands -join ', '); " +
"available tools: $ToolSummary."
)
