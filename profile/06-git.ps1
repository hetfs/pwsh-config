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
  - Do not automatically stage, commit, push, pull, or rewrite history.
  - Do not automatically delete branches or perform destructive Git operations.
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
  - Git emits uncolored output in the managed Delta pipeline.
  - Delta paging is disabled for the managed process pipeline.
  - Git and Delta exit codes are evaluated independently.
  - Git's nonzero exit code takes precedence over Delta's exit code.
  - Direct Git output retains Git's normal color behavior.

Lazygit integration:
  - Launches Lazygit with the repository root when inside a repository.
  - Launches Lazygit without a path when outside a repository.
  - Falls back to Git status when Lazygit is unavailable.

.NOTES
Load order: module 06 of the shared profile runtime.

Environment variables:

  PWSH_CONFIG_GIT_USE_DELTA
      0 | 1 | true | false | yes | no
      Default: 1

  PWSH_CONFIG_GIT_DELTA_ARGS
      Additional Delta arguments.
      Supports whitespace-separated and single- or double-quoted values.
      Quotes are removed during parsing. Backslash escapes the next
      character inside a quoted value.

The Delta process pipeline uses System.Diagnostics.Process to connect
Git stdout to Delta stdin. This avoids relying on PowerShell's native
pipeline exit-code behavior, where the final native process can hide
an earlier process failure.

The Delta argument parser does not invoke a shell and does not perform
variable expansion, command substitution, or shell evaluation.

Internal helper functions use the pwsh-config namespace and ownership
markers. They are globally available because public global functions
must be able to resolve them after profile initialization.

This module does not modify Git configuration. Lazygit is an interactive
application and retains its own Git operation capabilities.
#>

# ---------------------------------------------------------------------------
# Internal command ownership
# ---------------------------------------------------------------------------

$PwshConfig06Marker = 'pwsh-config:06-git'

$PwshConfig06InternalNames = @(
    '__PwshConfig06_Diagnostic'
    '__PwshConfig06_GetGitCommand'
    '__PwshConfig06_GetLazygitCommand'
    '__PwshConfig06_GetDeltaCommand'
    '__PwshConfig06_GetEnvironmentValue'
    '__PwshConfig06_TestDeltaEnabled'
    '__PwshConfig06_GetDeltaArguments'
    '__PwshConfig06_NormalizeArguments'
    '__PwshConfig06_InvokeGit'
    '__PwshConfig06_InvokeGitDelta'
    '__PwshConfig06_GetRepositoryRoot'
    '__PwshConfig06_CanRegisterPublicCommand'
)

foreach ($PwshConfig06Name in $PwshConfig06InternalNames) {
    $Existing = Get-Command `
        -Name $PwshConfig06Name `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    if ($null -eq $Existing) {
        continue
    }

    $IsOwnedFunction = (
        $Existing.CommandType -eq 'Function' -and
        $Existing.ScriptBlock.ToString().Contains($PwshConfig06Marker)
    )

    if (-not $IsOwnedFunction) {
        Write-Warning (
            "pwsh-config [06-git]: Internal command collision with " +
            "'$PwshConfig06Name'. Git integration was not loaded."
        )

        return
    }
}

# ---------------------------------------------------------------------------
# Diagnostics
# ---------------------------------------------------------------------------

function global:__PwshConfig06_Diagnostic {
    # pwsh-config:06-git

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Loaded', 'Skipped', 'Warning', 'Error', 'Info')]
        [string]$Status,

        [Parameter()]
        [AllowEmptyString()]
        [string]$Message = ''
    )

    $Diagnostic = Get-Command `
        -Name 'Write-PwshConfigDiagnostic' `
        -CommandType Function `
        -ErrorAction SilentlyContinue

    if ($null -ne $Diagnostic) {
        try {
            $null = Write-PwshConfigDiagnostic `
                -Module '06-git.ps1' `
                -Status $Status `
                -Message $Message

            return
        }
        catch {
            Write-Verbose (
                'The core diagnostic function could not record the Git ' +
                "diagnostic: $($_.Exception.Message)"
            )
        }
    }

    $FullMessage = 'pwsh-config [06-git] {0}: {1}' -f $Status, $Message

    switch ($Status) {
        'Error' {
            Write-Error -Message $FullMessage -ErrorAction Continue
        }

        'Warning' {
            Write-Warning -Message $FullMessage -WarningAction Continue
        }

        default {
            Write-Verbose -Message $FullMessage
        }
    }
}

# ---------------------------------------------------------------------------
# Environment configuration
# ---------------------------------------------------------------------------

function global:__PwshConfig06_GetEnvironmentValue {
    # pwsh-config:06-git

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name,

        [Parameter(Mandatory)]
        [AllowNull()]
        [object]$Default,

        [Parameter()]
        [ValidateSet('String', 'Bool')]
        [string]$Type = 'String'
    )

    $Raw = [Environment]::GetEnvironmentVariable(
        $Name,
        [EnvironmentVariableTarget]::Process
    )

    if ([string]::IsNullOrWhiteSpace($Raw)) {
        return $Default
    }

    $Value = $Raw.Trim()

    if ($Type -eq 'Bool') {
        switch ($Value.ToLowerInvariant()) {
            { $_ -in @('1', 'true', 'yes') } {
                return $true
            }

            { $_ -in @('0', 'false', 'no') } {
                return $false
            }

            default {
                return $Default
            }
        }
    }

    return $Value
}

# ---------------------------------------------------------------------------
# Executable resolution
# ---------------------------------------------------------------------------

function global:__PwshConfig06_GetGitCommand {
    # pwsh-config:06-git

    [CmdletBinding()]
    [OutputType([string])]
    param()

    $Command = Get-Command `
        -Name 'git' `
        -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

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

    $Command = Get-Command `
        -Name 'lazygit' `
        -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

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

    $Command = Get-Command `
        -Name 'delta' `
        -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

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
        -Default $true `
        -Type Bool

    if (-not $Enabled) {
        return $false
    }

    return $null -ne (__PwshConfig06_GetDeltaCommand)
}

# ---------------------------------------------------------------------------
# Argument normalization
# ---------------------------------------------------------------------------

function global:__PwshConfig06_NormalizeArguments {
    # pwsh-config:06-git

    [CmdletBinding()]
    [OutputType([string[]])]
    param(
        [Parameter()]
        [AllowNull()]
        [AllowEmptyCollection()]
        [string[]]$Arguments = @()
    )

    $NormalizedArguments = [System.Collections.Generic.List[string]]::new()

    foreach ($Argument in $Arguments) {
        if ($null -eq $Argument -or $Argument.Length -eq 0) {
            continue
        }

        $NormalizedArguments.Add($Argument)
    }

    return ,([string[]]$NormalizedArguments.ToArray())
}

# ---------------------------------------------------------------------------
# Delta argument parsing
# ---------------------------------------------------------------------------

function global:__PwshConfig06_GetDeltaArguments {
    # pwsh-config:06-git

    [CmdletBinding()]
    [OutputType([string[]])]
    param()

    $Raw = __PwshConfig06_GetEnvironmentValue `
        -Name 'PWSH_CONFIG_GIT_DELTA_ARGS' `
        -Default ''

    if ([string]::IsNullOrWhiteSpace($Raw)) {
        return ,([string[]]@())
    }

    $Arguments = [System.Collections.Generic.List[string]]::new()
    $Builder = [System.Text.StringBuilder]::new()

    $Quote = [char]0
    $TokenStarted = $false

    for ($Index = 0; $Index -lt $Raw.Length; $Index++) {
        $Character = $Raw[$Index]

        if ($Quote -ne [char]0) {
            if ($Character -eq '\') {
                if ($Index + 1 -lt $Raw.Length) {
                    $Index++
                    $null = $Builder.Append($Raw[$Index])
                }
                else {
                    $null = $Builder.Append($Character)
                }

                continue
            }

            if ($Character -eq $Quote) {
                $Quote = [char]0
                continue
            }

            $null = $Builder.Append($Character)
            continue
        }

        if ($Character -eq '"' -or $Character -eq "'") {
            $Quote = $Character
            $TokenStarted = $true
            continue
        }

        if ([char]::IsWhiteSpace($Character)) {
            if ($TokenStarted) {
                $Arguments.Add($Builder.ToString())
                $null = $Builder.Clear()
                $TokenStarted = $false
            }

            continue
        }

        $null = $Builder.Append($Character)
        $TokenStarted = $true
    }

    if ($Quote -ne [char]0) {
        throw 'PWSH_CONFIG_GIT_DELTA_ARGS contains an unclosed quoted value.'
    }

    if ($TokenStarted) {
        $Arguments.Add($Builder.ToString())
    }

    return ,([string[]]$Arguments.ToArray())
}

# ---------------------------------------------------------------------------
# Native Git invocation
# ---------------------------------------------------------------------------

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
    # PSNativeCommandUseErrorActionPreference is enabled by the caller.
    # This local assignment does not change the caller's preference.
    $PSNativeCommandUseErrorActionPreference = $false

    & $GitPath @Arguments
}

# ---------------------------------------------------------------------------
# Managed Git-to-Delta process pipeline
# ---------------------------------------------------------------------------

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

    # ProcessStartInfo uses the process working directory, not the
    # runspace-specific current location used by PowerShell commands.
    # Resolve the current PowerShell location and pass it to both processes.
    $CurrentLocation = Get-Location

    if ($CurrentLocation.Provider.Name -ne 'FileSystem') {
        throw 'Git-to-Delta operations require a FileSystem location.'
    }

    $WorkingDirectory = $CurrentLocation.ProviderPath

    $GitStartInfo = [System.Diagnostics.ProcessStartInfo]::new()
    $GitStartInfo.FileName = $GitPath
    $GitStartInfo.WorkingDirectory = $WorkingDirectory
    $GitStartInfo.UseShellExecute = $false
    $GitStartInfo.CreateNoWindow = $false
    $GitStartInfo.RedirectStandardOutput = $true
    $GitStartInfo.RedirectStandardError = $false

    foreach ($Argument in $GitArguments) {
        $GitStartInfo.ArgumentList.Add($Argument)
    }

    $DeltaStartInfo = [System.Diagnostics.ProcessStartInfo]::new()
    $DeltaStartInfo.FileName = $DeltaPath
    $DeltaStartInfo.WorkingDirectory = $WorkingDirectory
    $DeltaStartInfo.UseShellExecute = $false
    $DeltaStartInfo.CreateNoWindow = $false
    $DeltaStartInfo.RedirectStandardInput = $true
    $DeltaStartInfo.RedirectStandardOutput = $false
    $DeltaStartInfo.RedirectStandardError = $false

    foreach ($Argument in $DeltaArguments) {
        $DeltaStartInfo.ArgumentList.Add($Argument)
    }

    # Keep the managed pipeline noninteractive even if a custom argument
    # attempts to enable Delta paging.
    $DeltaStartInfo.ArgumentList.Add('--paging=never')

    $GitProcess = $null
    $DeltaProcess = $null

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

        # Drain Git stdout before closing Delta stdin. Suppress the
        # VoidTaskResult returned by GetResult from entering PowerShell output.
        $null = $CopyTask.GetAwaiter().GetResult()

        $DeltaProcess.StandardInput.Close()

        $DeltaProcess.WaitForExit()
        $DeltaExitCode = $DeltaProcess.ExitCode

        # Git's failure takes precedence. Otherwise return Delta's status.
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
                # Best-effort process cleanup.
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
                # Best-effort process cleanup.
            }
        }

        $global:LASTEXITCODE = 1

        throw (
            'Git-to-Delta execution failed: {0}' -f
            $_.Exception.Message
        )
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

# ---------------------------------------------------------------------------
# Repository root
# ---------------------------------------------------------------------------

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

    $RootText = ($RepositoryRoot -join "`n").Trim()

    if (
        -not $Succeeded -or
        [string]::IsNullOrWhiteSpace($RootText)
    ) {
        throw 'The current location is not inside a Git repository.'
    }

    if (-not (Test-Path -LiteralPath $RootText -PathType Container)) {
        throw "Git returned an invalid repository root: $RootText"
    }

    return $RootText
}

# ---------------------------------------------------------------------------
# Public command ownership
# ---------------------------------------------------------------------------

function global:__PwshConfig06_CanRegisterPublicCommand {
    # pwsh-config:06-git

    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    $Existing = Get-Command `
        -Name $Name `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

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

# ---------------------------------------------------------------------------
# Git status
# ---------------------------------------------------------------------------

if (__PwshConfig06_CanRegisterPublicCommand -Name 'gst') {
    function global:gst {
        <#
        .SYNOPSIS
        Displays Git repository status.

        .DESCRIPTION
        Displays the status of the current Git working tree.
        Additional arguments are forwarded to git status.

        .EXAMPLE
        gst

        .EXAMPLE
        gst --short

        .EXAMPLE
        gst --branch
        #>

        # pwsh-config:06-git:public

        [CmdletBinding()]
        param(
            [Parameter(ValueFromRemainingArguments)]
            [AllowEmptyCollection()]
            [string[]]$GitArgument
        )

        $GitArgument = __PwshConfig06_NormalizeArguments -Arguments $GitArgument

        [void](__PwshConfig06_GetRepositoryRoot)

        __PwshConfig06_InvokeGit -Arguments (
            @('--no-pager', 'status') + $GitArgument
        )
    }
}

# ---------------------------------------------------------------------------
# Branch listing
# ---------------------------------------------------------------------------

if (__PwshConfig06_CanRegisterPublicCommand -Name 'gbr') {
    function global:gbr {
        <#
        .SYNOPSIS
        Lists Git branches.

        .DESCRIPTION
        Lists branches and forwards additional arguments to git branch.

        .EXAMPLE
        gbr

        .EXAMPLE
        gbr --all

        .EXAMPLE
        gbr --sort=-committerdate
        #>

        # pwsh-config:06-git:public

        [CmdletBinding()]
        param(
            [Parameter(ValueFromRemainingArguments)]
            [AllowEmptyCollection()]
            [string[]]$GitArgument
        )

        $GitArgument = __PwshConfig06_NormalizeArguments -Arguments $GitArgument

        [void](__PwshConfig06_GetRepositoryRoot)

        __PwshConfig06_InvokeGit -Arguments (
            @('--no-pager', 'branch') + $GitArgument
        )
    }
}

# ---------------------------------------------------------------------------
# Git history
# ---------------------------------------------------------------------------

if (__PwshConfig06_CanRegisterPublicCommand -Name 'glog') {
    function global:glog {
        <#
        .SYNOPSIS
        Displays a concise Git commit history.

        .DESCRIPTION
        Shows the latest 15 commits by default. Delta is used when
        installed and enabled. Additional arguments are forwarded
        to git log.

        .EXAMPLE
        glog

        .EXAMPLE
        glog --all

        .EXAMPLE
        glog -n 50

        .EXAMPLE
        glog --graph --oneline --all
        #>

        # pwsh-config:06-git:public

        [CmdletBinding()]
        param(
            [Parameter(ValueFromRemainingArguments)]
            [AllowEmptyCollection()]
            [string[]]$GitArgument
        )

        $GitArgument = __PwshConfig06_NormalizeArguments -Arguments $GitArgument

        [void](__PwshConfig06_GetRepositoryRoot)

        $GitPath = __PwshConfig06_GetGitCommand

        if (-not $GitPath) {
            throw 'Git is not available on PATH.'
        }

        $LogArguments = @(
            '--no-pager'
            'log'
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
                -GitArguments ($LogArguments + @('--no-color')) `
                -DeltaArguments $DeltaArguments

            return
        }

        __PwshConfig06_InvokeGit -Arguments $LogArguments
    }
}

# ---------------------------------------------------------------------------
# Unstaged differences
# ---------------------------------------------------------------------------

if (__PwshConfig06_CanRegisterPublicCommand -Name 'gdiff') {
    function global:gdiff {
        <#
        .SYNOPSIS
        Displays unstaged Git changes.

        .DESCRIPTION
        Uses Delta when installed and enabled. Otherwise, displays
        standard Git diff output. Additional arguments are forwarded
        to git diff.

        .EXAMPLE
        gdiff

        .EXAMPLE
        gdiff HEAD~2

        .EXAMPLE
        gdiff --stat

        .EXAMPLE
        gdiff --word-diff
        #>

        # pwsh-config:06-git:public

        [CmdletBinding()]
        param(
            [Parameter(ValueFromRemainingArguments)]
            [AllowEmptyCollection()]
            [string[]]$GitArgument
        )

        $GitArgument = __PwshConfig06_NormalizeArguments -Arguments $GitArgument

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
            ) + $GitArgument + @('--no-color')

            __PwshConfig06_InvokeGitDelta `
                -GitPath $GitPath `
                -DeltaPath $DeltaPath `
                -GitArguments $DiffArguments `
                -DeltaArguments $DeltaArguments

            return
        }

        __PwshConfig06_InvokeGit -Arguments (
            @('--no-pager', 'diff', '--color=auto') + $GitArgument
        )
    }
}

# ---------------------------------------------------------------------------
# Staged differences
# ---------------------------------------------------------------------------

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

        .EXAMPLE
        gds --stat

        .EXAMPLE
        gds HEAD~1
        #>

        # pwsh-config:06-git:public

        [CmdletBinding()]
        param(
            [Parameter(ValueFromRemainingArguments)]
            [AllowEmptyCollection()]
            [string[]]$GitArgument
        )

        $GitArgument = __PwshConfig06_NormalizeArguments -Arguments $GitArgument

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
            ) + $GitArgument + @('--no-color')

            __PwshConfig06_InvokeGitDelta `
                -GitPath $GitPath `
                -DeltaPath $DeltaPath `
                -GitArguments $DiffArguments `
                -DeltaArguments $DeltaArguments

            return
        }

        __PwshConfig06_InvokeGit -Arguments (
            @('--no-pager', 'diff', '--cached', '--color=auto') + $GitArgument
        )
    }
}

# ---------------------------------------------------------------------------
# Lazygit
# ---------------------------------------------------------------------------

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

        .EXAMPLE
        lg --help
        #>

        # pwsh-config:06-git:public

        [CmdletBinding()]
        param(
            [Parameter(ValueFromRemainingArguments)]
            [AllowEmptyCollection()]
            [string[]]$LazygitArgument
        )

        $LazygitArgument = __PwshConfig06_NormalizeArguments -Arguments $LazygitArgument

        $LazygitPath = __PwshConfig06_GetLazygitCommand

        if (-not $LazygitPath) {
            __PwshConfig06_Diagnostic `
                -Status Warning `
                -Message 'Lazygit is unavailable; falling back to git status.'

            __PwshConfig06_InvokeGit -Arguments @('status')
            return
        }

        $RepositoryRoot = $null

        try {
            $RepositoryRoot = __PwshConfig06_GetRepositoryRoot
        }
        catch {
            if (
                $_.Exception.Message -ne
                'The current location is not inside a Git repository.'
            ) {
                throw
            }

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

# ---------------------------------------------------------------------------
# Repository navigation
# ---------------------------------------------------------------------------

if (__PwshConfig06_CanRegisterPublicCommand -Name 'groot') {
    function global:groot {
        <#
        .SYNOPSIS
        Changes the current location to the Git repository root.

        .DESCRIPTION
        Navigates to the top-level directory of the current Git
        repository. An error is reported when the current location
        is not inside a Git repository.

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

# ---------------------------------------------------------------------------
# Module diagnostics
# ---------------------------------------------------------------------------

$GitAvailable = $null -ne (__PwshConfig06_GetGitCommand)
$LazygitAvailable = $null -ne (__PwshConfig06_GetLazygitCommand)
$DeltaAvailable = $null -ne (__PwshConfig06_GetDeltaCommand)

$PublicCommandNames = @(
    'gst'
    'gbr'
    'glog'
    'gdiff'
    'gds'
    'lg'
    'groot'
)

$RegisteredCommands = [System.Collections.Generic.List[string]]::new()
$PreservedCommands = [System.Collections.Generic.List[string]]::new()

foreach ($CommandName in $PublicCommandNames) {
    $Command = Get-Command `
        -Name $CommandName `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    if (
        $null -ne $Command -and
        $Command.CommandType -eq 'Function' -and
        $Command.ScriptBlock.ToString().Contains(
            'pwsh-config:06-git:public'
        )
    ) {
        $RegisteredCommands.Add($CommandName)
    }
    else {
        $PreservedCommands.Add($CommandName)
    }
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

$RegistrationSummary = if ($RegisteredCommands.Count -gt 0) {
    $RegisteredCommands -join ', '
}
else {
    'none'
}

$PreservedSummary = if ($PreservedCommands.Count -gt 0) {
    $PreservedCommands -join ', '
}
else {
    'none'
}

if (-not $GitAvailable) {
    __PwshConfig06_Diagnostic `
        -Status Warning `
        -Message 'Git is not currently available. Git commands will report an error when invoked.'
}

$ModuleStatus = if ($GitAvailable) {
    'Loaded'
}
else {
    'Warning'
}

__PwshConfig06_Diagnostic `
    -Status $ModuleStatus `
    -Message (
        "Registered commands: $RegistrationSummary; " +
        "preserved command names: $PreservedSummary; " +
        "available tools: $ToolSummary."
    )
