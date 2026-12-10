#Requires -Version 7.0

<#
.SYNOPSIS
Configures the PowerShell prompt.

.DESCRIPTION
Provides a native PowerShell prompt by default and supports Starship as
an optional external prompt engine.

Design principles:
  - Native is the default prompt mode.
  - Starship is optional and explicitly selected.
  - Non-interactive sessions skip prompt initialization.
  - Custom mode does not replace the existing prompt.
  - Existing user-defined prompts are preserved.
  - Re-sourcing replaces only prompt functions owned by this module.
  - Starship initialization is bounded by a configurable timeout.
  - Starship output is parsed before it is executed.
  - Starship initialization executes in the profile's current scope.
  - Failed Starship initialization restores the previous prompt.
  - Existing Starship configuration is never overwritten.
  - Project TOML is copied only when the selected configuration file
    does not already exist.
  - No software is installed, updated, or downloaded at startup.
  - Supports Windows, Linux, and macOS.

Native prompt formats:
  - Path: display the current filesystem path.
  - PathAndGit: display the path and current Git branch.
  - Minimal: display only the configured user or administrator marker.

.NOTES
Load order: module 09 of the shared profile runtime.

Configuration variables (all optional):

  PWSH_CONFIG_PROMPT
      Native | Starship | Custom
      Default: Native

  PWSH_CONFIG_PROMPT_STRICT
      0 | 1
      Default: 0

  PWSH_CONFIG_PROMPT_VERBOSE
      0 | 1
      Default: 0

  PWSH_CONFIG_NATIVE_PROMPT_FORMAT
      Path | PathAndGit | Minimal
      Default: Path

  PWSH_CONFIG_NATIVE_PROMPT_PATH_MAX
      Integer from 0 to 200.
      Default: 0 (unlimited)

  PWSH_CONFIG_NATIVE_PROMPT_ADMIN_MARKER
      Default: #

  PWSH_CONFIG_NATIVE_PROMPT_USER_MARKER
      Default: $

  PWSH_CONFIG_NATIVE_PROMPT_SHOW_EXIT
      0 | 1
      Default: 1

  PWSH_CONFIG_WINDOW_TITLE
      0 | 1
      Default: 1

  PWSH_CONFIG_STARSHIP_COPY_TOML
      0 | 1
      Default: 1

  PWSH_CONFIG_STARSHIP_TIMEOUT_MS
      Integer from 100 to 5000.
      Default: 2000

  PWSH_CONFIG_STARSHIP_PREFER_FLAT
      0 | 1
      Default: 0

Starship configuration precedence:

  1. Process-scope STARSHIP_CONFIG.
  2. Windows User-scope STARSHIP_CONFIG.
  3. Project convention:
     <config-root>/starship/starship.toml
  4. Standard flat configuration:
     <config-root>/starship.toml

The configuration root is XDG_CONFIG_HOME when set. Otherwise it is
~/.config.

PWSH_CONFIG_STARSHIP_PREFER_FLAT=1 reverses the order of candidates 3
and 4.

If neither candidate exists, the project convention path is used as
the copy target. An existing configuration file is never overwritten.

Custom mode leaves the prompt unchanged. Define a custom prompt in
HETFSCustom.ps1 or another user-owned profile component.

Elevation status is cached for the lifetime of the PowerShell process.
A newly elevated process calculates its own status.

The [ADMIN] window-title suffix and administrator prompt marker are
shown only when the current process is elevated.
#>

# ---------------------------------------------------------------------------
# Interactive-session detection
# ---------------------------------------------------------------------------

$PwshConfig09Interactive = $false

try {
    $PwshConfig09Interactive = (
        -not [Console]::IsInputRedirected -and
        -not [Console]::IsOutputRedirected
    )
}
catch {
    $PwshConfig09Interactive = $false
}

if (-not $PwshConfig09Interactive) {
    Write-Verbose 'pwsh-config [09-prompt] Skipped: Non-interactive session.'
    return
}

# ---------------------------------------------------------------------------
# Internal command ownership
# ---------------------------------------------------------------------------

$PwshConfig09Marker = 'pwsh-config:09-prompt'

$PwshConfig09InternalNames = @(
    '__PwshConfig09_Diagnostic'
    '__PwshConfig09_GetEnv'
    '__PwshConfig09_TestAdmin'
    '__PwshConfig09_GetGitBranch'
    '__PwshConfig09_GetPromptPath'
    '__PwshConfig09_NewNativePrompt'
    '__PwshConfig09_IsOwnedNativePrompt'
    '__PwshConfig09_IsOwnedStarshipPrompt'
    '__PwshConfig09_CanReplacePrompt'
    '__PwshConfig09_InstallNativePrompt'
    '__PwshConfig09_GetStarshipCommand'
    '__PwshConfig09_GetStarshipConfigPath'
    '__PwshConfig09_InvokeStarshipInit'
    '__PwshConfig09_InitializeStarship'
    '__PwshConfig09_SetWindowTitle'
)

foreach ($PwshConfig09Name in $PwshConfig09InternalNames) {
    $PwshConfig09Existing = Get-Command -Name $PwshConfig09Name `
        -CommandType Function -ErrorAction SilentlyContinue

    if (
        $null -ne $PwshConfig09Existing -and
        -not $PwshConfig09Existing.ScriptBlock.ToString().Contains($PwshConfig09Marker)
    ) {
        throw "pwsh-config [09-prompt]: Internal command collision: $PwshConfig09Name"
    }
}

# ---------------------------------------------------------------------------
# Diagnostics and configuration helpers
# ---------------------------------------------------------------------------

function global:__PwshConfig09_Diagnostic {
    # pwsh-config:09-prompt

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Loaded', 'Skipped', 'Warning', 'Error', 'Info')]
        [string]$Status,

        [Parameter()]
        [AllowEmptyString()]
        [string]$Message
    )

    $VerboseEnabled = __PwshConfig09_GetEnv `
        -Name 'PWSH_CONFIG_PROMPT_VERBOSE' `
        -Default $false -Type Bool

    $Diagnostic = Get-Command -Name 'Write-PwshConfigDiagnostic' `
        -CommandType Function -ErrorAction SilentlyContinue

    if ($null -ne $Diagnostic) {
        try {
            Write-PwshConfigDiagnostic -Module '09-prompt' `
                -Status $Status -Message $Message
            return
        }
        catch {
            # Fall back to local verbose output.
        }
    }

    if (-not $VerboseEnabled -and $Status -notin @('Warning', 'Error')) {
        return
    }

    $Prefix = "pwsh-config [09-prompt] $Status"

    if ([string]::IsNullOrWhiteSpace($Message)) {
        Write-Verbose $Prefix
    }
    else {
        Write-Verbose "$Prefix : $Message"
    }
}

function global:__PwshConfig09_GetEnv {
    # pwsh-config:09-prompt

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name,

        [Parameter(Mandatory)]
        $Default,

        [ValidateSet('String', 'Int', 'Bool')]
        [string]$Type = 'String'
    )

    $Raw = [Environment]::GetEnvironmentVariable($Name, 'Process')

    if ([string]::IsNullOrWhiteSpace($Raw)) {
        return $Default
    }

    switch ($Type) {
        'Int' {
            $Parsed = 0

            if ([int]::TryParse($Raw.Trim(), [ref]$Parsed)) {
                return $Parsed
            }

            return $Default
        }

        'Bool' {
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

        default {
            return $Raw.Trim()
        }
    }
}

function global:__PwshConfig09_TestAdmin {
    # pwsh-config:09-prompt

    [CmdletBinding()]
    [OutputType([bool])]
    param()

    if ($null -ne $script:PwshConfig09IsAdmin) {
        return [bool]$script:PwshConfig09IsAdmin
    }

    $IsAdmin = $false

    try {
        if ($IsWindows) {
            $Identity = [Security.Principal.WindowsIdentity]::GetCurrent()
            $Principal = [Security.Principal.WindowsPrincipal]::new($Identity)

            $IsAdmin = $Principal.IsInRole(
                [Security.Principal.WindowsBuiltInRole]::Administrator
            )
        }
        else {
            $IdCommand = Get-Command -Name 'id' -CommandType Application `
                -ErrorAction SilentlyContinue | Select-Object -First 1

            if ($null -ne $IdCommand) {
                $IdPath = if ($IdCommand.Source) {
                    $IdCommand.Source
                }
                else {
                    $IdCommand.Definition
                }

                $SavedExitCode = $global:LASTEXITCODE

                try {
                    $Uid = & $IdPath -u 2>$null
                    $IsAdmin = ($LASTEXITCODE -eq 0 -and "$Uid".Trim() -eq '0')
                }
                finally {
                    $global:LASTEXITCODE = $SavedExitCode
                }
            }
        }
    }
    catch {
        $IsAdmin = $false
    }

    $script:PwshConfig09IsAdmin = $IsAdmin
    return $IsAdmin
}

function global:__PwshConfig09_GetGitBranch {
    # pwsh-config:09-prompt

    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    $GitCommand = Get-Command -Name 'git' -CommandType Application `
        -ErrorAction SilentlyContinue | Select-Object -First 1

    if ($null -eq $GitCommand) {
        return $null
    }

    $GitPath = if ($GitCommand.Source) {
        $GitCommand.Source
    }
    else {
        $GitCommand.Definition
    }

    $SavedExitCode = $global:LASTEXITCODE
    $Branch = $null
    $Succeeded = $false

    try {
        $Branch = & $GitPath -C $Path rev-parse --abbrev-ref HEAD 2>$null
        $Succeeded = ($LASTEXITCODE -eq 0)
    }
    catch {
        $Succeeded = $false
    }
    finally {
        $global:LASTEXITCODE = $SavedExitCode
    }

    if (-not $Succeeded -or [string]::IsNullOrWhiteSpace("$Branch")) {
        return $null
    }

    return ([string]$Branch).Trim()
}

function global:__PwshConfig09_GetPromptPath {
    # pwsh-config:09-prompt

    [CmdletBinding()]
    [OutputType([string])]
    param()

    $Location = Get-Location

    if ($Location.Provider.Name -eq 'FileSystem') {
        return $Location.ProviderPath
    }

    return $Location.Path
}

# ---------------------------------------------------------------------------
# Native prompt implementation
# ---------------------------------------------------------------------------

function global:__PwshConfig09_NewNativePrompt {
    # pwsh-config:09-prompt

    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter()]
        [bool]$LastSucceeded = $true,

        [Parameter()]
        $LastExitCode = $null
    )

    $Format = __PwshConfig09_GetEnv `
        -Name 'PWSH_CONFIG_NATIVE_PROMPT_FORMAT' `
        -Default 'Path'

    if ($Format -notin @('Path', 'PathAndGit', 'Minimal')) {
        $Format = 'Path'
    }

    $MaxLength = __PwshConfig09_GetEnv `
        -Name 'PWSH_CONFIG_NATIVE_PROMPT_PATH_MAX' `
        -Default 0 -Type Int

    $MaxLength = [Math]::Clamp($MaxLength, 0, 200)

    $AdminMarker = __PwshConfig09_GetEnv `
        -Name 'PWSH_CONFIG_NATIVE_PROMPT_ADMIN_MARKER' `
        -Default '#'

    $UserMarker = __PwshConfig09_GetEnv `
        -Name 'PWSH_CONFIG_NATIVE_PROMPT_USER_MARKER' `
        -Default '$'

    $ShowExit = __PwshConfig09_GetEnv `
        -Name 'PWSH_CONFIG_NATIVE_PROMPT_SHOW_EXIT' `
        -Default $true -Type Bool

    $Marker = if (__PwshConfig09_TestAdmin) {
        $AdminMarker
    }
    else {
        $UserMarker
    }

    if ($Format -eq 'Minimal') {
        return "$Marker "
    }

    # Keep the real path separate from its display representation.
    $FullLocation = __PwshConfig09_GetPromptPath
    $Location = $FullLocation

    if (
        $MaxLength -gt 0 -and
        $Location.Length -gt $MaxLength
    ) {
        if ($MaxLength -eq 1) {
            $Location = '…'
        }
        else {
            $Location = '…' + $Location.Substring(
                $Location.Length - ($MaxLength - 1)
            )
        }
    }

    $Branch = ''

    if ($Format -eq 'PathAndGit') {
        $CurrentLocation = Get-Location

        if ($CurrentLocation.Provider.Name -eq 'FileSystem') {
            $BranchName = __PwshConfig09_GetGitBranch -Path $FullLocation

            if ($BranchName) {
                $Branch = " ($BranchName)"
            }
        }
    }

    $Exit = ''

    if ($ShowExit -and -not $LastSucceeded) {
        if (
            $null -ne $LastExitCode -and
            "$LastExitCode" -match '^-?\d+$' -and
            [int]$LastExitCode -ne 0
        ) {
            $Exit = " ✗ [$LastExitCode]"
        }
        else {
            $Exit = ' ✗'
        }
    }

    return "[$Location]$Branch $Marker$Exit "
}

function global:__PwshConfig09_IsOwnedNativePrompt {
    # pwsh-config:09-prompt

    [CmdletBinding()]
    [OutputType([bool])]
    param()

    $Current = Get-Command -Name 'prompt' -CommandType Function `
        -ErrorAction SilentlyContinue

    if ($null -eq $Current) {
        return $false
    }

    return $Current.ScriptBlock.ToString().Contains(
        'pwsh-config:09-prompt:native'
    )
}

function global:__PwshConfig09_IsOwnedStarshipPrompt {
    # pwsh-config:09-prompt

    [CmdletBinding()]
    [OutputType([bool])]
    param()

    if ($null -eq $script:PwshConfig09StarshipPrompt) {
        return $false
    }

    $Current = Get-Command -Name 'prompt' -CommandType Function `
        -ErrorAction SilentlyContinue

    if ($null -eq $Current) {
        return $false
    }

    return (
        $Current.ScriptBlock.ToString() -eq
        $script:PwshConfig09StarshipPrompt.ToString()
    )
}

function global:__PwshConfig09_CanReplacePrompt {
    # pwsh-config:09-prompt

    [CmdletBinding()]
    [OutputType([bool])]
    param()

    $Current = Get-Command -Name 'prompt' -CommandType Function `
        -ErrorAction SilentlyContinue

    if ($null -eq $Current) {
        return $true
    }

    if (
        (__PwshConfig09_IsOwnedNativePrompt) -or
        (__PwshConfig09_IsOwnedStarshipPrompt)
    ) {
        return $true
    }

    # Recognize the standard PowerShell prompt implementation. Do not
    # replace an unrelated user-defined prompt.
    $Definition = $Current.ScriptBlock.ToString()

    return (
        $Definition -match 'executionContext\.SessionState\.Path\.CurrentLocation' -or
        $Definition -match 'nestedPromptLevel'
    )
}

function global:__PwshConfig09_InstallNativePrompt {
    # pwsh-config:09-prompt

    [CmdletBinding()]
    [OutputType([bool])]
    param()

    if (-not (__PwshConfig09_CanReplacePrompt)) {
        __PwshConfig09_Diagnostic -Status 'Warning' `
            -Message 'An existing custom prompt was preserved.'
        return $false
    }

    function global:prompt {
        # pwsh-config:09-prompt:native

        $PwshConfig09Succeeded = $?
        $PwshConfig09ExitCode = $global:LASTEXITCODE

        __PwshConfig09_NewNativePrompt `
            -LastSucceeded $PwshConfig09Succeeded `
            -LastExitCode $PwshConfig09ExitCode
    }

    $script:PwshConfig09StarshipPrompt = $null
    return $true
}

# ---------------------------------------------------------------------------
# Starship executable and configuration
# ---------------------------------------------------------------------------

function global:__PwshConfig09_GetStarshipCommand {
    # pwsh-config:09-prompt

    [CmdletBinding()]
    [OutputType([string])]
    param()

    $Command = Get-Command -Name 'starship' -CommandType Application `
        -ErrorAction SilentlyContinue | Select-Object -First 1

    if ($null -eq $Command) {
        return $null
    }

    if (-not [string]::IsNullOrWhiteSpace($Command.Source)) {
        return $Command.Source
    }

    return $Command.Definition
}

function global:__PwshConfig09_GetStarshipConfigPath {
    # pwsh-config:09-prompt

    [CmdletBinding()]
    [OutputType([string])]
    param()

    # An explicitly configured process value always wins.
    if (-not [string]::IsNullOrWhiteSpace($env:STARSHIP_CONFIG)) {
        return $env:STARSHIP_CONFIG
    }

    # Respect a Windows User-scope setting without replacing it.
    if ($IsWindows) {
        try {
            $UserValue = [Environment]::GetEnvironmentVariable(
                'STARSHIP_CONFIG',
                'User'
            )

            if (-not [string]::IsNullOrWhiteSpace($UserValue)) {
                $env:STARSHIP_CONFIG = $UserValue
                return $UserValue
            }
        }
        catch {
            __PwshConfig09_Diagnostic -Status 'Info' `
                -Message "Unable to read User-scope STARSHIP_CONFIG: $($_.Exception.Message)"
        }
    }

    $ConfigRoot = if (
        -not [string]::IsNullOrWhiteSpace($env:XDG_CONFIG_HOME)
    ) {
        $env:XDG_CONFIG_HOME
    }
    else {
        Join-Path $HOME '.config'
    }

    $ProjectConvention = Join-Path (
        Join-Path $ConfigRoot 'starship'
    ) 'starship.toml'

    $FlatConvention = Join-Path $ConfigRoot 'starship.toml'

    $PreferFlat = __PwshConfig09_GetEnv `
        -Name 'PWSH_CONFIG_STARSHIP_PREFER_FLAT' `
        -Default $false -Type Bool

    $Candidates = if ($PreferFlat) {
        @($FlatConvention, $ProjectConvention)
    }
    else {
        @($ProjectConvention, $FlatConvention)
    }

    foreach ($Candidate in $Candidates) {
        if (Test-Path -LiteralPath $Candidate -PathType Leaf) {
            return $Candidate
        }
    }

    # New installations use the project convention.
    return $ProjectConvention
}

# ---------------------------------------------------------------------------
# Bounded Starship process execution
# ---------------------------------------------------------------------------

function global:__PwshConfig09_InvokeStarshipInit {
    # pwsh-config:09-prompt

    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string]$StarshipPath,

        [Parameter(Mandatory)]
        [ValidateRange(100, 5000)]
        [int]$TimeoutMilliseconds
    )

    $StartInfo = [System.Diagnostics.ProcessStartInfo]::new()
    $StartInfo.FileName = $StarshipPath
    $StartInfo.UseShellExecute = $false
    $StartInfo.CreateNoWindow = $true
    $StartInfo.RedirectStandardOutput = $true
    $StartInfo.RedirectStandardError = $true
    $StartInfo.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    $StartInfo.StandardErrorEncoding = [System.Text.Encoding]::UTF8

    $StartInfo.ArgumentList.Add('init')
    $StartInfo.ArgumentList.Add('powershell')
    $StartInfo.ArgumentList.Add('--print-full-init')

    $Process = $null
    $Output = $null
    $ErrorOutput = $null

    try {
        $Process = [System.Diagnostics.Process]::new()
        $Process.StartInfo = $StartInfo

        if (-not $Process.Start()) {
            throw 'Unable to start the Starship process.'
        }

        # Start both reads before waiting to avoid pipe-buffer deadlocks.
        $OutputTask = $Process.StandardOutput.ReadToEndAsync()
        $ErrorTask = $Process.StandardError.ReadToEndAsync()

        if (-not $Process.WaitForExit($TimeoutMilliseconds)) {
            try {
                $Process.Kill($true)
                $null = $Process.WaitForExit(1000)
            }
            catch {
                # The process may have exited between the timeout and Kill.
            }

            throw "Starship initialization timed out after $TimeoutMilliseconds ms."
        }

        $Process.WaitForExit()

        $Output = $OutputTask.GetAwaiter().GetResult()
        $ErrorOutput = $ErrorTask.GetAwaiter().GetResult()

        if ($Process.ExitCode -ne 0) {
            $Detail = if ([string]::IsNullOrWhiteSpace($ErrorOutput)) {
                'No error output was returned.'
            }
            else {
                $ErrorOutput.Trim()
            }

            throw "Starship exited with code $($Process.ExitCode): $Detail"
        }

        if ([string]::IsNullOrWhiteSpace($Output)) {
            throw 'Starship returned empty initialization output.'
        }

        return $Output
    }
    finally {
        if ($null -ne $Process) {
            if (-not $Process.HasExited) {
                try {
                    $Process.Kill($true)
                    $null = $Process.WaitForExit(1000)
                }
                catch {
                    # Best-effort cleanup.
                }
            }

            $Process.Dispose()
        }
    }
}

# ---------------------------------------------------------------------------
# Starship initialization preparation
# ---------------------------------------------------------------------------

function global:__PwshConfig09_InitializeStarship {
    # pwsh-config:09-prompt

    [CmdletBinding()]
    [OutputType([scriptblock])]
    param()

    if (-not (__PwshConfig09_CanReplacePrompt)) {
        __PwshConfig09_Diagnostic -Status 'Warning' `
            -Message 'An existing custom prompt was preserved; Starship was not initialized.'
        return $null
    }

    $StarshipPath = __PwshConfig09_GetStarshipCommand

    if (-not $StarshipPath) {
        __PwshConfig09_Diagnostic -Status 'Skipped' `
            -Message 'Starship was not found on PATH.'
        return $null
    }

    $ConfigPath = __PwshConfig09_GetStarshipConfigPath

    if ([string]::IsNullOrWhiteSpace($ConfigPath)) {
        __PwshConfig09_Diagnostic -Status 'Warning' `
            -Message 'No valid Starship configuration path could be resolved.'
        return $null
    }

    # Normalize a leading home-directory marker without changing the
    # meaning of an explicitly configured absolute path.
    if ($ConfigPath -match '^~([/\\]|$)') {
        $ConfigPath = Join-Path $HOME $ConfigPath.Substring(2)
    }

    if ([string]::IsNullOrWhiteSpace($env:STARSHIP_CONFIG)) {
        $env:STARSHIP_CONFIG = $ConfigPath
    }

    if (
        __PwshConfig09_GetEnv `
            -Name 'PWSH_CONFIG_STARSHIP_COPY_TOML' `
            -Default $true -Type Bool
    ) {
        $RepositoryRoot = Split-Path -Parent $PSScriptRoot
        $ProjectToml = Join-Path $RepositoryRoot 'starship/starship.toml'

        if (
            (Test-Path -LiteralPath $ProjectToml -PathType Leaf) -and
            -not (Test-Path -LiteralPath $ConfigPath -PathType Leaf)
        ) {
            try {
                $ConfigDirectory = Split-Path -Parent $ConfigPath

                if (
                    -not [string]::IsNullOrWhiteSpace($ConfigDirectory) -and
                    -not (Test-Path -LiteralPath $ConfigDirectory -PathType Container)
                ) {
                    $null = New-Item -Path $ConfigDirectory `
                        -ItemType Directory -Force -ErrorAction Stop
                }

                # Recheck immediately before copying. Never overwrite.
                if (-not (Test-Path -LiteralPath $ConfigPath -PathType Leaf)) {
                    Copy-Item -LiteralPath $ProjectToml `
                        -Destination $ConfigPath -ErrorAction Stop

                    __PwshConfig09_Diagnostic -Status 'Info' `
                        -Message "Copied project Starship configuration to $ConfigPath."
                }
            }
            catch {
                __PwshConfig09_Diagnostic -Status 'Warning' `
                    -Message "Unable to copy the project Starship configuration: $($_.Exception.Message)"
            }
        }
    }

    $Timeout = __PwshConfig09_GetEnv `
        -Name 'PWSH_CONFIG_STARSHIP_TIMEOUT_MS' `
        -Default 2000 -Type Int

    $Timeout = [Math]::Clamp($Timeout, 100, 5000)

    try {
        $InitScript = __PwshConfig09_InvokeStarshipInit `
            -StarshipPath $StarshipPath `
            -TimeoutMilliseconds $Timeout
    }
    catch {
        __PwshConfig09_Diagnostic -Status 'Warning' `
            -Message "Starship initialization preparation failed: $($_.Exception.Message)"
        return $null
    }

    if (
        $InitScript -notmatch '(?im)^\s*function\s+(?:global:)?prompt\b'
    ) {
        __PwshConfig09_Diagnostic -Status 'Warning' `
            -Message 'Starship output did not contain a prompt function definition.'
        return $null
    }

    # Parse the generated script before executing it.
    try {
        return [scriptblock]::Create($InitScript)
    }
    catch {
        __PwshConfig09_Diagnostic -Status 'Warning' `
            -Message "Starship generated invalid PowerShell: $($_.Exception.Message)"
        return $null
    }
}

# ---------------------------------------------------------------------------
# Window title
# ---------------------------------------------------------------------------

function global:__PwshConfig09_SetWindowTitle {
    # pwsh-config:09-prompt

    [CmdletBinding()]
    param()

    $Enabled = __PwshConfig09_GetEnv `
        -Name 'PWSH_CONFIG_WINDOW_TITLE' `
        -Default $true -Type Bool

    if (-not $Enabled) {
        return
    }

    try {
        $AdminSuffix = if (__PwshConfig09_TestAdmin) {
            ' [ADMIN]'
        }
        else {
            ''
        }

        $Host.UI.RawUI.WindowTitle = (
            "PowerShell $($PSVersionTable.PSVersion)$AdminSuffix"
        )
    }
    catch {
        __PwshConfig09_Diagnostic -Status 'Info' `
            -Message "Unable to set the console window title: $($_.Exception.Message)"
    }
}

# ---------------------------------------------------------------------------
# Prompt mode selection
# ---------------------------------------------------------------------------

$PromptMode = __PwshConfig09_GetEnv `
    -Name 'PWSH_CONFIG_PROMPT' -Default 'Native'

$PromptMode = $PromptMode.Trim()

switch -Regex ($PromptMode) {
    '^(?i:Native)$' {
        if (__PwshConfig09_InstallNativePrompt) {
            __PwshConfig09_Diagnostic -Status 'Loaded' `
                -Message 'Native prompt active.'
        }

        break
    }

    '^(?i:Starship)$' {
        if (__PwshConfig09_IsOwnedStarshipPrompt) {
            __PwshConfig09_Diagnostic -Status 'Loaded' `
                -Message 'Starship prompt is already active.'
            break
        }

        $PwshConfig09InitBlock = __PwshConfig09_InitializeStarship

        if ($null -ne $PwshConfig09InitBlock) {
            $PwshConfig09PreviousPrompt = Get-Command -Name 'prompt' `
                -CommandType Function -ErrorAction SilentlyContinue

            $PwshConfig09PreviousScriptBlock = if (
                $null -ne $PwshConfig09PreviousPrompt
            ) {
                $PwshConfig09PreviousPrompt.ScriptBlock
            }
            else {
                $null
            }

            $PwshConfig09StarshipLoaded = $false

            try {
                # IMPORTANT:
                # Dot-source at profile scope, not inside a helper function.
                # Starship's functions and script state must persist after
                # this profile script finishes executing.
                $null = . $PwshConfig09InitBlock

                $PwshConfig09CurrentPrompt = Get-Command -Name 'prompt' `
                    -CommandType Function -ErrorAction SilentlyContinue

                if (
                    $null -ne $PwshConfig09CurrentPrompt -and
                    (
                        $null -eq $PwshConfig09PreviousScriptBlock -or
                        $PwshConfig09PreviousScriptBlock.ToString() -ne
                            $PwshConfig09CurrentPrompt.ScriptBlock.ToString()
                    )
                ) {
                    $PwshConfig09StarshipLoaded = $true
                }
                else {
                    throw 'Starship initialization did not replace the prompt function.'
                }
            }
            catch {
                # Restore the previous prompt if initialization failed.
                if ($null -ne $PwshConfig09PreviousScriptBlock) {
                    Set-Item -Path 'Function:\global:prompt' `
                        -Value $PwshConfig09PreviousScriptBlock -Force
                }
                else {
                    Remove-Item -Path 'Function:\global:prompt' `
                        -ErrorAction SilentlyContinue
                }

                __PwshConfig09_Diagnostic -Status 'Warning' `
                    -Message "Starship initialization failed: $($_.Exception.Message)"
            }

            if ($PwshConfig09StarshipLoaded) {
                $script:PwshConfig09StarshipPrompt = (
                    Get-Command -Name 'prompt' -CommandType Function
                ).ScriptBlock

                __PwshConfig09_Diagnostic -Status 'Loaded' `
                    -Message "Starship prompt initialized. Configuration: $env:STARSHIP_CONFIG"
            }
        }

        if (-not $PwshConfig09StarshipLoaded) {
            $Strict = __PwshConfig09_GetEnv `
                -Name 'PWSH_CONFIG_PROMPT_STRICT' `
                -Default $false -Type Bool

            if ($Strict) {
                throw 'Starship initialization failed and PWSH_CONFIG_PROMPT_STRICT is enabled.'
            }

            if (__PwshConfig09_InstallNativePrompt) {
                __PwshConfig09_Diagnostic -Status 'Warning' `
                    -Message 'Starship failed; native prompt installed.'
            }
        }

        break
    }

    '^(?i:Custom)$' {
        __PwshConfig09_Diagnostic -Status 'Info' `
            -Message 'Custom prompt mode; the existing prompt was left unchanged.'
        break
    }

    default {
        __PwshConfig09_Diagnostic -Status 'Warning' `
            -Message "Unknown PWSH_CONFIG_PROMPT value '$PromptMode'."

        if (__PwshConfig09_InstallNativePrompt) {
            __PwshConfig09_Diagnostic -Status 'Loaded' `
                -Message 'Native prompt installed as the fallback mode.'
        }

        break
    }
}

__PwshConfig09_SetWindowTitle
