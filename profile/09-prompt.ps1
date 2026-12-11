#Requires -Version 7.0

<#
.SYNOPSIS
    Configures the pwsh-config command prompt.

.DESCRIPTION
    Supports Native, Starship, and Custom prompt modes.

    Native:
        Provides a configurable PowerShell prompt.

    Starship:
        Initializes Starship when available.
        Falls back to Native unless strict mode is enabled.

    Custom:
        Restores the original prompt when pwsh-config owns the active prompt.
        Otherwise, preserves the existing prompt.

    Supports Windows, Linux, and macOS.

    Startup restrictions:
    - Does not install, update, or download software.
    - Does not create directories or copy configuration files.
    - Does not modify persistent environment variables.
    - Does not overwrite prompts owned by other tools.
    - Preserves the original prompt across profile re-sourcing.
    - Applies a configurable timeout to external initialization processes.

.NOTES
    Configuration variables:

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

    PWSH_CONFIG_STARSHIP_TIMEOUT_MS
        Integer from 100 to 5000.
        Default: 2000

    PWSH_CONFIG_STARSHIP_PREFER_FLAT
        0 | 1
        Default: 0

    Starship configuration precedence:

    1. Process-level STARSHIP_CONFIG.
    2. Windows user-level STARSHIP_CONFIG.
    3. Repository starship/starship.toml.
    4. Repository starship/default-starship.toml.
    5. XDG configuration directory starship/starship.toml.
    6. XDG configuration directory starship.toml.

    PWSH_CONFIG_STARSHIP_PREFER_FLAT=1 prioritizes the flat
    XDG configuration file over repository configuration files.

    Existing configuration files are never modified by this module.
    Configuration provisioning belongs in an explicit setup script.
#>

# ---------------------------------------------------------------------------
# Interactive session detection
# ---------------------------------------------------------------------------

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
    return
}

# ---------------------------------------------------------------------------
# Repository context
# ---------------------------------------------------------------------------

$script:PwshConfig09RepositoryRoot = Split-Path `
    -Path $PSScriptRoot `
    -Parent

# ---------------------------------------------------------------------------
# Environment configuration
# ---------------------------------------------------------------------------

function Get-PwshConfig09EnvironmentValue {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name,

        [Parameter()]
        [ValidateSet('String', 'Integer', 'Boolean')]
        [string]$Type = 'String',

        [Parameter()]
        [object]$Default
    )

    $Value = [Environment]::GetEnvironmentVariable(
        $Name,
        [EnvironmentVariableTarget]::Process
    )

    if ([string]::IsNullOrWhiteSpace($Value)) {
        return $Default
    }

    switch ($Type) {
        'Integer' {
            $ParsedValue = 0

            if ([int]::TryParse($Value, [ref]$ParsedValue)) {
                return $ParsedValue
            }

            return $Default
        }

        'Boolean' {
            switch ($Value.Trim().ToLowerInvariant()) {
                { $_ -in @('1', 'true', 'yes', 'on') } {
                    return $true
                }

                { $_ -in @('0', 'false', 'no', 'off') } {
                    return $false
                }

                default {
                    return $Default
                }
            }
        }

        default {
            return $Value
        }
    }
}

function ConvertTo-PwshConfig09Literal {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Value
    )

    return "'" + $Value.Replace("'", "''") + "'"
}

# ---------------------------------------------------------------------------
# Diagnostics
# ---------------------------------------------------------------------------

function Write-PwshConfig09Diagnostic {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Message,

        [Parameter()]
        [ValidateSet('Verbose', 'Warning', 'Error')]
        [string]$Level = 'Verbose'
    )

    $VerboseEnabled = Get-PwshConfig09EnvironmentValue `
        -Name 'PWSH_CONFIG_PROMPT_VERBOSE' `
        -Type Boolean `
        -Default $false

    if ($Level -eq 'Verbose' -and -not $VerboseEnabled) {
        return
    }

    $DiagnosticStatus = switch ($Level) {
        'Warning' { 'Warning' }
        'Error'   { 'Error' }
        default   { 'Info' }
    }

    $DiagnosticCommand = Get-Command Write-PwshConfigDiagnostic `
        -CommandType Function `
        -ErrorAction Ignore

    if ($null -ne $DiagnosticCommand) {
        Write-PwshConfigDiagnostic `
            -Module '09-prompt.ps1' `
            -Status $DiagnosticStatus `
            -Message $Message

        return
    }

    switch ($Level) {
        'Warning' {
            Write-Warning "pwsh-config prompt: $Message"
        }

        'Error' {
            Write-Error "pwsh-config prompt: $Message"
        }

        default {
            Write-Verbose "pwsh-config prompt: $Message"
        }
    }
}

# ---------------------------------------------------------------------------
# Prompt command discovery and identity
# ---------------------------------------------------------------------------

function Get-PwshConfig09ResolvedPrompt {
    [CmdletBinding()]
    param()

    return Get-Command prompt `
        -CommandType Function `
        -ErrorAction Ignore |
        Select-Object -First 1
}

function Get-PwshConfig09PromptModulePath {
    [CmdletBinding()]
    param(
        [Parameter()]
        [System.Management.Automation.CommandInfo]$Command
    )

    if ($null -eq $Command -or $null -eq $Command.Module) {
        return $null
    }

    return $Command.Module.Path
}

function Test-PwshConfig09PromptIdentity {
    [CmdletBinding()]
    param(
        [Parameter()]
        [System.Management.Automation.CommandInfo]$Command,

        [Parameter()]
        [AllowNull()]
        [scriptblock]$ScriptBlock,

        [Parameter()]
        [AllowNull()]
        [string]$ModulePath
    )

    if ($null -eq $Command -or $null -eq $ScriptBlock) {
        return $false
    }

    if ($Command.ScriptBlock.ToString() -cne $ScriptBlock.ToString()) {
        return $false
    }

    $CurrentModulePath = Get-PwshConfig09PromptModulePath `
        -Command $Command

    if (
        -not [string]::IsNullOrWhiteSpace($ModulePath) -and
        -not [string]::IsNullOrWhiteSpace($CurrentModulePath)
    ) {
        return $ModulePath -ceq $CurrentModulePath
    }

    return $true
}

function Test-PwshConfig09DefaultPrompt {
    [CmdletBinding()]
    param(
        [Parameter()]
        [System.Management.Automation.CommandInfo]$Command
    )

    if ($null -eq $Command) {
        return $true
    }

    $Definition = $Command.ScriptBlock.ToString()

    return (
        $Definition -match
            '(?i)executionContext\.SessionState\.Path\.CurrentLocation' -and
        $Definition -match
            '(?i)nestedPromptLevel'
    )
}

# ---------------------------------------------------------------------------
# Prompt state initialization and migration
# ---------------------------------------------------------------------------

$PwshConfig09StateName = '__PwshConfig09PromptState'

$PwshConfig09StateVariable = Get-Variable `
    -Name $PwshConfig09StateName `
    -Scope Global `
    -ErrorAction Ignore

$PwshConfig09CurrentPrompt = Get-PwshConfig09ResolvedPrompt

if ($null -eq $PwshConfig09StateVariable) {
    $PwshConfig09State = [pscustomobject]@{
        BaselinePrompt = if ($null -ne $PwshConfig09CurrentPrompt) {
            $PwshConfig09CurrentPrompt.ScriptBlock
        }
        else {
            $null
        }

        BaselineModule = if ($null -ne $PwshConfig09CurrentPrompt) {
            $PwshConfig09CurrentPrompt.Module
        }
        else {
            $null
        }

        BaselineModuleName = if ($null -ne $PwshConfig09CurrentPrompt) {
            $PwshConfig09CurrentPrompt.ModuleName
        }
        else {
            $null
        }

        BaselineModulePath = Get-PwshConfig09PromptModulePath `
            -Command $PwshConfig09CurrentPrompt

        OwnedPrompt        = $null
        OwnedModule        = $null
        OwnedModuleName    = $null
        OwnedModulePath    = $null
        OwnedKind          = $null

        IsAdmin            = $null

        StarshipExecutable = $null
        StarshipConfig     = $null
    }

    Set-Variable `
        -Name $PwshConfig09StateName `
        -Scope Global `
        -Value $PwshConfig09State `
        -Force
}
else {
    $PwshConfig09State = $PwshConfig09StateVariable.Value

    if ($null -eq $PwshConfig09State) {
        throw 'The global prompt state variable exists but has no value.'
    }

    # Preserve existing state while adding properties introduced by
    # newer versions of this module.
    $StateDefaults = [ordered]@{
        BaselinePrompt      = if ($null -ne $PwshConfig09CurrentPrompt) {
            $PwshConfig09CurrentPrompt.ScriptBlock
        }
        else {
            $null
        }

        BaselineModule      = if ($null -ne $PwshConfig09CurrentPrompt) {
            $PwshConfig09CurrentPrompt.Module
        }
        else {
            $null
        }

        BaselineModuleName  = if ($null -ne $PwshConfig09CurrentPrompt) {
            $PwshConfig09CurrentPrompt.ModuleName
        }
        else {
            $null
        }

        BaselineModulePath  = Get-PwshConfig09PromptModulePath `
            -Command $PwshConfig09CurrentPrompt

        OwnedPrompt         = $null
        OwnedModule         = $null
        OwnedModuleName     = $null
        OwnedModulePath     = $null
        OwnedKind           = $null

        IsAdmin             = $null

        StarshipExecutable  = $null
        StarshipConfig      = $null
    }

    foreach ($PropertyName in $StateDefaults.Keys) {
        if ($null -eq $PwshConfig09State.PSObject.Properties[$PropertyName]) {
            $PwshConfig09State |
                Add-Member `
                    -MemberType NoteProperty `
                    -Name $PropertyName `
                    -Value $StateDefaults[$PropertyName] `
                    -Force
        }
    }

    # Determine whether the active prompt still belongs to the previous
    # pwsh-config installation.
    $PwshConfig09LegacyOwned = $false

    if ($null -ne $PwshConfig09CurrentPrompt) {
        if ($null -ne $PwshConfig09State.OwnedPrompt) {
            $PwshConfig09LegacyOwned = (
                $PwshConfig09CurrentPrompt.ScriptBlock.ToString() -ceq
                $PwshConfig09State.OwnedPrompt.ToString()
            )
        }
    }

    if (-not $PwshConfig09LegacyOwned) {
        # The active prompt is not the previously recorded managed prompt.
        # Treat it as the current user or third-party baseline.
        if ($null -ne $PwshConfig09CurrentPrompt) {
            $PwshConfig09State.BaselinePrompt =
                $PwshConfig09CurrentPrompt.ScriptBlock

            $PwshConfig09State.BaselineModule =
                $PwshConfig09CurrentPrompt.Module

            $PwshConfig09State.BaselineModuleName =
                $PwshConfig09CurrentPrompt.ModuleName

            $PwshConfig09State.BaselineModulePath =
                Get-PwshConfig09PromptModulePath `
                    -Command $PwshConfig09CurrentPrompt
        }
        else {
            $PwshConfig09State.BaselinePrompt = $null
            $PwshConfig09State.BaselineModule = $null
            $PwshConfig09State.BaselineModuleName = $null
            $PwshConfig09State.BaselineModulePath = $null
        }

        $PwshConfig09State.OwnedPrompt = $null
        $PwshConfig09State.OwnedModule = $null
        $PwshConfig09State.OwnedModuleName = $null
        $PwshConfig09State.OwnedModulePath = $null
        $PwshConfig09State.OwnedKind = $null
    }
}

# ---------------------------------------------------------------------------
# Prompt ownership
# ---------------------------------------------------------------------------

function Test-PwshConfig09OwnedPrompt {
    [CmdletBinding()]
    param()

    $State = Get-Variable `
        -Name '__PwshConfig09PromptState' `
        -Scope Global `
        -ValueOnly `
        -ErrorAction Ignore

    if ($null -eq $State -or $null -eq $State.OwnedPrompt) {
        return $false
    }

    $CurrentPrompt = Get-PwshConfig09ResolvedPrompt

    return Test-PwshConfig09PromptIdentity `
        -Command $CurrentPrompt `
        -ScriptBlock $State.OwnedPrompt `
        -ModulePath $State.OwnedModulePath
}

function Set-PwshConfig09OwnedPromptState {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [System.Management.Automation.CommandInfo]$Command,

        [Parameter(Mandatory)]
        [ValidateSet('Global', 'Module')]
        [string]$Kind
    )

    $State = Get-Variable `
        -Name '__PwshConfig09PromptState' `
        -Scope Global `
        -ValueOnly

    $State.OwnedPrompt = $Command.ScriptBlock
    $State.OwnedModule = $Command.Module
    $State.OwnedModuleName = $Command.ModuleName
    $State.OwnedModulePath = Get-PwshConfig09PromptModulePath `
        -Command $Command

    $State.OwnedKind = $Kind
}

function Clear-PwshConfig09OwnedPromptState {
    [CmdletBinding()]
    param()

    $State = Get-Variable `
        -Name '__PwshConfig09PromptState' `
        -Scope Global `
        -ValueOnly

    $State.OwnedPrompt = $null
    $State.OwnedModule = $null
    $State.OwnedModuleName = $null
    $State.OwnedModulePath = $null
    $State.OwnedKind = $null
}

# ---------------------------------------------------------------------------
# Prompt restoration
# ---------------------------------------------------------------------------

function Restore-PwshConfig09BaselinePrompt {
    [CmdletBinding()]
    param()

    if (-not (Test-PwshConfig09OwnedPrompt)) {
        return
    }

    $State = Get-Variable `
        -Name '__PwshConfig09PromptState' `
        -Scope Global `
        -ValueOnly

    $BaselinePrompt = $State.BaselinePrompt

    # Starship creates its prompt inside a dynamic module. A global
    # function takes precedence over that module-associated prompt.
    if ($null -ne $BaselinePrompt) {
        Set-Item `
            -Path Function:\global:prompt `
            -Value $BaselinePrompt `
            -Force
    }
    else {
        Remove-Item `
            -Path Function:\global:prompt `
            -Force `
            -ErrorAction Ignore
    }

    Clear-PwshConfig09OwnedPromptState

    Write-PwshConfig09Diagnostic `
        -Message 'The original prompt has been restored.'
}

# ---------------------------------------------------------------------------
# Native process execution
# ---------------------------------------------------------------------------

function Invoke-PwshConfig09NativeCommand {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Executable,

        [Parameter()]
        [string[]]$ArgumentList = @(),

        [Parameter()]
        [ValidateRange(100, 10000)]
        [int]$TimeoutMilliseconds = 1500
    )

    $StartInfo = [System.Diagnostics.ProcessStartInfo]::new()

    $StartInfo.FileName = $Executable
    $StartInfo.UseShellExecute = $false
    $StartInfo.CreateNoWindow = $true
    $StartInfo.RedirectStandardOutput = $true
    $StartInfo.RedirectStandardError = $true

    foreach ($Argument in $ArgumentList) {
        [void]$StartInfo.ArgumentList.Add($Argument)
    }

    $Process = [System.Diagnostics.Process]::new()
    $Process.StartInfo = $StartInfo

    try {
        if (-not $Process.Start()) {
            throw "Unable to start native command: $Executable"
        }

        $StandardOutputTask = $Process.StandardOutput.ReadToEndAsync()
        $StandardErrorTask = $Process.StandardError.ReadToEndAsync()

        $Completed = $Process.WaitForExit($TimeoutMilliseconds)

        if (-not $Completed) {
            try {
                $Process.Kill($true)
            }
            catch {
                try {
                    $Process.Kill()
                }
                catch {
                    # Preserve the original timeout error.
                }
            }

            $Process.WaitForExit()

            throw (
                "Native command exceeded the " +
                "$TimeoutMilliseconds ms timeout: $Executable"
            )
        }

        $Process.WaitForExit()

        $StandardOutput = $StandardOutputTask.GetAwaiter().GetResult()
        $StandardError = $StandardErrorTask.GetAwaiter().GetResult()

        return [pscustomobject]@{
            Output   = $StandardOutput
            Error    = $StandardError
            ExitCode = $Process.ExitCode
        }
    }
    finally {
        $Process.Dispose()
    }
}

# ---------------------------------------------------------------------------
# Administrator detection
# ---------------------------------------------------------------------------

function Test-PwshConfig09Administrator {
    [CmdletBinding()]
    param()

    $State = Get-Variable `
        -Name '__PwshConfig09PromptState' `
        -Scope Global `
        -ValueOnly

    if ($null -ne $State.IsAdmin) {
        return [bool]$State.IsAdmin
    }

    $IsAdministrator = $false

    try {
        if ($IsWindows) {
            $Identity = [Security.Principal.WindowsIdentity]::GetCurrent()

            $Principal = [Security.Principal.WindowsPrincipal]::new(
                $Identity
            )

            $IsAdministrator = $Principal.IsInRole(
                [Security.Principal.WindowsBuiltInRole]::Administrator
            )
        }
        else {
            $IdCommand = Get-Command id `
                -CommandType Application `
                -ErrorAction Ignore |
                Select-Object -First 1

            if ($null -ne $IdCommand) {
                $Result = Invoke-PwshConfig09NativeCommand `
                    -Executable $IdCommand.Path `
                    -ArgumentList @('-u')

                $UserId = $Result.Output.Trim()

                $IsAdministrator = (
                    $Result.ExitCode -eq 0 -and
                    $UserId -eq '0'
                )
            }
        }
    }
    catch {
        $IsAdministrator = $false
    }

    $State.IsAdmin = $IsAdministrator

    return $IsAdministrator
}

# ---------------------------------------------------------------------------
# Git branch detection
# ---------------------------------------------------------------------------

function Get-PwshConfig09GitBranch {
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$Path = (Get-Location).Path
    )

    $GitCommand = Get-Command git `
        -CommandType Application `
        -ErrorAction Ignore |
        Select-Object -First 1

    if ($null -eq $GitCommand) {
        return $null
    }

    try {
        $Result = Invoke-PwshConfig09NativeCommand `
            -Executable $GitCommand.Path `
            -ArgumentList @(
                '-C'
                $Path
                'rev-parse'
                '--abbrev-ref'
                'HEAD'
            )

        if ($Result.ExitCode -ne 0) {
            return $null
        }

        $Branch = $Result.Output.Trim()

        if (
            [string]::IsNullOrWhiteSpace($Branch) -or
            $Branch -eq 'HEAD'
        ) {
            return $null
        }

        return $Branch
    }
    catch {
        return $null
    }
}

# ---------------------------------------------------------------------------
# Native prompt generation
# ---------------------------------------------------------------------------

function New-PwshConfig09NativePrompt {
    [CmdletBinding()]
    param()

    $PromptFormat = Get-PwshConfig09EnvironmentValue `
        -Name 'PWSH_CONFIG_NATIVE_PROMPT_FORMAT' `
        -Default 'Path'

    if ($PromptFormat -notin @('Path', 'PathAndGit', 'Minimal')) {
        $PromptFormat = 'Path'
    }

    $PathMaximum = Get-PwshConfig09EnvironmentValue `
        -Name 'PWSH_CONFIG_NATIVE_PROMPT_PATH_MAX' `
        -Type Integer `
        -Default 0

    $PathMaximum = [Math]::Clamp($PathMaximum, 0, 200)

    $AdminMarker = Get-PwshConfig09EnvironmentValue `
        -Name 'PWSH_CONFIG_NATIVE_PROMPT_ADMIN_MARKER' `
        -Default '#'

    $UserMarker = Get-PwshConfig09EnvironmentValue `
        -Name 'PWSH_CONFIG_NATIVE_PROMPT_USER_MARKER' `
        -Default '$'

    $ShowExit = Get-PwshConfig09EnvironmentValue `
        -Name 'PWSH_CONFIG_NATIVE_PROMPT_SHOW_EXIT' `
        -Type Boolean `
        -Default $true

    $AdminMarkerLiteral = ConvertTo-PwshConfig09Literal `
        -Value $AdminMarker

    $UserMarkerLiteral = ConvertTo-PwshConfig09Literal `
        -Value $UserMarker

    $PromptFormatLiteral = ConvertTo-PwshConfig09Literal `
        -Value $PromptFormat

    $ShowExitLiteral = if ($ShowExit) {
        '$true'
    }
    else {
        '$false'
    }

    $PromptSource = @'
# pwsh-config:09-prompt

$LastCommandSucceeded = $?
$PromptFormat = __PWC09_PROMPT_FORMAT__
$PathMaximum = __PWC09_PATH_MAXIMUM__
$AdminMarker = __PWC09_ADMIN_MARKER__
$UserMarker = __PWC09_USER_MARKER__
$ShowExit = __PWC09_SHOW_EXIT__

$IsAdmin = Test-PwshConfig09Administrator

$Marker = if ($IsAdmin) {
    $AdminMarker
}
else {
    $UserMarker
}

if ($PromptFormat -eq 'Minimal') {
    $PromptPath = ''
}
else {
    $PromptPath = (Get-Location).Path

    if ($PathMaximum -gt 0 -and $PromptPath.Length -gt $PathMaximum) {
        if ($PathMaximum -le 3) {
            $PromptPath = $PromptPath.Substring(
                $PromptPath.Length - $PathMaximum
            )
        }
        else {
            $PromptPath = '...' + $PromptPath.Substring(
                $PromptPath.Length - ($PathMaximum - 3)
            )
        }
    }
}

$GitSuffix = ''

if ($PromptFormat -eq 'PathAndGit') {
    $Branch = Get-PwshConfig09GitBranch

    if (-not [string]::IsNullOrWhiteSpace($Branch)) {
        $GitSuffix = " [$Branch]"
    }
}

$ExitSuffix = ''

if (-not $LastCommandSucceeded -and $ShowExit) {
    $ExitSuffix = ' !'
}

if ($PromptFormat -eq 'Minimal') {
    return "$Marker "
}

return "$PromptPath$GitSuffix$ExitSuffix`n$Marker "
'@

    $PromptSource = $PromptSource.Replace(
        '__PWC09_PROMPT_FORMAT__',
        $PromptFormatLiteral
    )

    $PromptSource = $PromptSource.Replace(
        '__PWC09_PATH_MAXIMUM__',
        [string]$PathMaximum
    )

    $PromptSource = $PromptSource.Replace(
        '__PWC09_ADMIN_MARKER__',
        $AdminMarkerLiteral
    )

    $PromptSource = $PromptSource.Replace(
        '__PWC09_USER_MARKER__',
        $UserMarkerLiteral
    )

    $PromptSource = $PromptSource.Replace(
        '__PWC09_SHOW_EXIT__',
        $ShowExitLiteral
    )

    $Tokens = $null
    $ParseErrors = $null

    [System.Management.Automation.Language.Parser]::ParseInput(
        $PromptSource,
        [ref]$Tokens,
        [ref]$ParseErrors
    ) | Out-Null

    if ($ParseErrors.Count -gt 0) {
        $ParseMessage = [string]::Join(
            '; ',
            [string[]]@(
                $ParseErrors | ForEach-Object { $_.Message }
            )
        )

        throw "Generated native prompt contains syntax errors: $ParseMessage"
    }

    return [scriptblock]::Create($PromptSource)
}

# ---------------------------------------------------------------------------
# Starship path resolution
# ---------------------------------------------------------------------------

function Resolve-PwshConfig09Path {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    $ResolvedPath = [Environment]::ExpandEnvironmentVariables(
        $Path.Trim()
    )

    if ($ResolvedPath -eq '~') {
        $ResolvedPath = $HOME
    }
    elseif (
        $ResolvedPath.StartsWith('~/') -or
        $ResolvedPath.StartsWith('~\')
    ) {
        $ResolvedPath = Join-Path `
            -Path $HOME `
            -ChildPath $ResolvedPath.Substring(2)
    }

    return [System.IO.Path]::GetFullPath($ResolvedPath)
}

# ---------------------------------------------------------------------------
# Starship configuration discovery
# ---------------------------------------------------------------------------

function Get-PwshConfig09StarshipConfig {
    [CmdletBinding()]
    param()

    # 1. Process-level configuration.
    $ProcessConfig = [Environment]::GetEnvironmentVariable(
        'STARSHIP_CONFIG',
        [EnvironmentVariableTarget]::Process
    )

    if (-not [string]::IsNullOrWhiteSpace($ProcessConfig)) {
        try {
            $ResolvedConfig = Resolve-PwshConfig09Path -Path $ProcessConfig

            if (Test-Path -LiteralPath $ResolvedConfig -PathType Leaf) {
                return $ResolvedConfig
            }

            Write-PwshConfig09Diagnostic `
                -Message "The process STARSHIP_CONFIG file does not exist: $ResolvedConfig" `
                -Level Warning

            return $null
        }
        catch {
            Write-PwshConfig09Diagnostic `
                -Message "The process STARSHIP_CONFIG path is invalid: $ProcessConfig" `
                -Level Warning

            return $null
        }
    }

    # 2. Windows user-level configuration.
    if ($IsWindows) {
        $UserConfig = [Environment]::GetEnvironmentVariable(
            'STARSHIP_CONFIG',
            [EnvironmentVariableTarget]::User
        )

        if (-not [string]::IsNullOrWhiteSpace($UserConfig)) {
            try {
                $ResolvedConfig = Resolve-PwshConfig09Path -Path $UserConfig

                if (Test-Path -LiteralPath $ResolvedConfig -PathType Leaf) {
                    return $ResolvedConfig
                }

                Write-PwshConfig09Diagnostic `
                    -Message "The user STARSHIP_CONFIG file does not exist: $ResolvedConfig" `
                    -Level Warning

                return $null
            }
            catch {
                Write-PwshConfig09Diagnostic `
                    -Message "The user STARSHIP_CONFIG path is invalid: $UserConfig" `
                    -Level Warning

                return $null
            }
        }
    }

    # 3. Resolve the XDG configuration root.
    $ConfigRoot = [Environment]::GetEnvironmentVariable(
        'XDG_CONFIG_HOME',
        [EnvironmentVariableTarget]::Process
    )

    if ([string]::IsNullOrWhiteSpace($ConfigRoot)) {
        $ConfigRoot = Join-Path -Path $HOME -ChildPath '.config'
    }

    try {
        $ConfigRoot = Resolve-PwshConfig09Path -Path $ConfigRoot
    }
    catch {
        Write-PwshConfig09Diagnostic `
            -Message 'Unable to resolve the Starship configuration directory.' `
            -Level Warning

        return $null
    }

    # 4. Repository and XDG candidates.
    $RepositoryRoot = $script:PwshConfig09RepositoryRoot

    $RepositoryConvention = Join-Path `
        -Path $RepositoryRoot `
        -ChildPath 'starship/starship.toml'

    $RepositoryDefault = Join-Path `
        -Path $RepositoryRoot `
        -ChildPath 'starship/default-starship.toml'

    $XdgNestedConfig = Join-Path `
        -Path $ConfigRoot `
        -ChildPath 'starship/starship.toml'

    $XdgFlatConfig = Join-Path `
        -Path $ConfigRoot `
        -ChildPath 'starship.toml'

    $PreferFlat = Get-PwshConfig09EnvironmentValue `
        -Name 'PWSH_CONFIG_STARSHIP_PREFER_FLAT' `
        -Type Boolean `
        -Default $false

    if ($PreferFlat) {
        $Candidates = @(
            $XdgFlatConfig
            $RepositoryConvention
            $RepositoryDefault
            $XdgNestedConfig
        )
    }
    else {
        $Candidates = @(
            $RepositoryConvention
            $RepositoryDefault
            $XdgNestedConfig
            $XdgFlatConfig
        )
    }

    foreach ($Candidate in $Candidates) {
        if (Test-Path -LiteralPath $Candidate -PathType Leaf) {
            return $Candidate
        }
    }

    return $null
}

# ---------------------------------------------------------------------------
# Starship initialization process
# ---------------------------------------------------------------------------

function Invoke-PwshConfig09StarshipInitialization {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Executable,

        [Parameter(Mandatory)]
        [ValidateRange(100, 5000)]
        [int]$TimeoutMilliseconds
    )

    $StartInfo = [System.Diagnostics.ProcessStartInfo]::new()

    $StartInfo.FileName = $Executable
    $StartInfo.UseShellExecute = $false
    $StartInfo.CreateNoWindow = $true
    $StartInfo.RedirectStandardOutput = $true
    $StartInfo.RedirectStandardError = $true

    [void]$StartInfo.ArgumentList.Add('init')
    [void]$StartInfo.ArgumentList.Add('powershell')
    [void]$StartInfo.ArgumentList.Add('--print-full-init')

    $Process = [System.Diagnostics.Process]::new()
    $Process.StartInfo = $StartInfo

    try {
        if (-not $Process.Start()) {
            throw 'Unable to start the Starship process.'
        }

        $StandardOutputTask = $Process.StandardOutput.ReadToEndAsync()
        $StandardErrorTask = $Process.StandardError.ReadToEndAsync()

        $Completed = $Process.WaitForExit($TimeoutMilliseconds)

        if (-not $Completed) {
            try {
                $Process.Kill($true)
            }
            catch {
                try {
                    $Process.Kill()
                }
                catch {
                    # Preserve the original timeout error.
                }
            }

            $Process.WaitForExit()

            throw "Starship initialization exceeded the $TimeoutMilliseconds ms timeout."
        }

        $Process.WaitForExit()

        $StandardOutput = $StandardOutputTask.GetAwaiter().GetResult()
        $StandardError = $StandardErrorTask.GetAwaiter().GetResult()

        if ($Process.ExitCode -ne 0) {
            $ErrorMessage = if (
                -not [string]::IsNullOrWhiteSpace($StandardError)
            ) {
                $StandardError.Trim()
            }
            else {
                "Starship exited with code $($Process.ExitCode)."
            }

            throw $ErrorMessage
        }

        if ([string]::IsNullOrWhiteSpace($StandardOutput)) {
            throw 'Starship returned an empty initialization script.'
        }

        if (
            $StandardOutput -notmatch
            '(?im)^\s*function\s+(global:)?prompt\b'
        ) {
            throw 'Starship output does not contain a recognized prompt function.'
        }

        $Tokens = $null
        $ParseErrors = $null

        [System.Management.Automation.Language.Parser]::ParseInput(
            $StandardOutput,
            [ref]$Tokens,
            [ref]$ParseErrors
        ) | Out-Null

        if ($ParseErrors.Count -gt 0) {
            $ParseMessage = [string]::Join(
                '; ',
                [string[]]@(
                    $ParseErrors | ForEach-Object { $_.Message }
                )
            )

            throw "Starship initialization contains syntax errors: $ParseMessage"
        }

        return [scriptblock]::Create($StandardOutput)
    }
    finally {
        $Process.Dispose()
    }
}

# ---------------------------------------------------------------------------
# Starship prompt identification
# ---------------------------------------------------------------------------

function Test-PwshConfig09StarshipPrompt {
    [CmdletBinding()]
    param(
        [Parameter()]
        [System.Management.Automation.CommandInfo]$Command
    )

    if ($null -eq $Command -or $null -eq $Command.ScriptBlock) {
        return $false
    }

    # Starship's generated prompt can be associated with a dynamic module.
    # Do not require ModuleName to equal "starship".
    if ($null -eq $Command.Module) {
        return $false
    }

    $Definition = $Command.ScriptBlock.ToString()

    return (
        $Definition -match '(?i)Invoke-Starship-PreCommand' -or
        $Definition -match '(?i)Enable-TransientPrompt' -or
        $Definition -match '(?i)Disable-TransientPrompt'
    )
}

# ---------------------------------------------------------------------------
# Starship prompt installation
# ---------------------------------------------------------------------------

function Enable-PwshConfig09Starship {
    [CmdletBinding()]
    param()

    $StarshipCommand = Get-Command starship `
        -CommandType Application `
        -ErrorAction Ignore |
        Select-Object -First 1

    if ($null -eq $StarshipCommand) {
        throw 'Starship was not found. Install it before selecting Starship mode.'
    }

    $ConfigPath = Get-PwshConfig09StarshipConfig

    if (-not [string]::IsNullOrWhiteSpace($ConfigPath)) {
        [Environment]::SetEnvironmentVariable(
            'STARSHIP_CONFIG',
            $ConfigPath,
            [EnvironmentVariableTarget]::Process
        )

        Write-PwshConfig09Diagnostic `
            -Message "Using Starship configuration: $ConfigPath"
    }
    else {
        Write-PwshConfig09Diagnostic `
            -Message 'No Starship configuration file was found. Starship defaults will be used.'
    }

    $State = Get-Variable `
        -Name '__PwshConfig09PromptState' `
        -Scope Global `
        -ValueOnly

    # Re-sourcing must not create another Starship dynamic module.
    if (
        (Test-PwshConfig09OwnedPrompt) -and
        $State.OwnedKind -eq 'Module' -and
        (Test-PwshConfig09StarshipPrompt -Command (
            Get-PwshConfig09ResolvedPrompt
        ))
    ) {
        Write-PwshConfig09Diagnostic `
            -Message 'The managed Starship prompt is already active.'

        return $true
    }

    # Restore a previously managed Native or Starship prompt.
    if (Test-PwshConfig09OwnedPrompt) {
        Restore-PwshConfig09BaselinePrompt
    }

    $Timeout = Get-PwshConfig09EnvironmentValue `
        -Name 'PWSH_CONFIG_STARSHIP_TIMEOUT_MS' `
        -Type Integer `
        -Default 2000

    $Timeout = [Math]::Clamp($Timeout, 100, 5000)

    $InitBlock = Invoke-PwshConfig09StarshipInitialization `
        -Executable $StarshipCommand.Path `
        -TimeoutMilliseconds $Timeout

    $PreviousPrompt = Get-PwshConfig09ResolvedPrompt

    $PreviousPromptBlock = if ($null -ne $PreviousPrompt) {
        $PreviousPrompt.ScriptBlock
    }
    else {
        $null
    }

    $PreviousModulePath = Get-PwshConfig09PromptModulePath `
        -Command $PreviousPrompt

    try {
        # Starship creates a dynamic module containing its prompt.
        . $InitBlock

        $InstalledPrompt = Get-PwshConfig09ResolvedPrompt

        if ($null -eq $InstalledPrompt) {
            throw 'Starship initialization did not create a discoverable prompt function.'
        }

        $PromptChanged = -not (
            Test-PwshConfig09PromptIdentity `
                -Command $InstalledPrompt `
                -ScriptBlock $PreviousPromptBlock `
                -ModulePath $PreviousModulePath
        )

        if (-not $PromptChanged) {
            throw 'Starship initialization did not replace the existing prompt.'
        }

        if (-not (Test-PwshConfig09StarshipPrompt -Command $InstalledPrompt)) {
            throw (
                'The active prompt does not match the expected ' +
                'Starship prompt implementation.'
            )
        }

        Set-PwshConfig09OwnedPromptState `
            -Command $InstalledPrompt `
            -Kind Module

        $State.StarshipExecutable = $StarshipCommand.Path
        $State.StarshipConfig = $ConfigPath

        Write-PwshConfig09Diagnostic `
            -Message 'Starship prompt initialized successfully.'

        return $true
    }
    catch {
        $InitializationError = $_

        # Restore the previous prompt without relying on Remove-Module.
        if ($null -ne $PreviousPromptBlock) {
            Set-Item `
                -Path Function:\global:prompt `
                -Value $PreviousPromptBlock `
                -Force
        }
        else {
            Remove-Item `
                -Path Function:\global:prompt `
                -Force `
                -ErrorAction Ignore
        }

        Clear-PwshConfig09OwnedPromptState

        throw $InitializationError
    }
}

# ---------------------------------------------------------------------------
# Native prompt installation
# ---------------------------------------------------------------------------

function Enable-PwshConfig09NativePrompt {
    [CmdletBinding()]
    param()

    $CurrentPrompt = Get-PwshConfig09ResolvedPrompt

    if (Test-PwshConfig09OwnedPrompt) {
        $State = Get-Variable `
            -Name '__PwshConfig09PromptState' `
            -Scope Global `
            -ValueOnly

        if ($State.OwnedKind -eq 'Global') {
            Write-PwshConfig09Diagnostic `
                -Message 'The managed Native prompt is already active.'

            return
        }

        Restore-PwshConfig09BaselinePrompt

        $CurrentPrompt = Get-PwshConfig09ResolvedPrompt
    }

    # Preserve custom and third-party prompts.
    if (-not (Test-PwshConfig09DefaultPrompt -Command $CurrentPrompt)) {
        Write-PwshConfig09Diagnostic `
            -Message 'An existing custom or third-party prompt was detected. Native prompt installation was skipped.'

        return
    }

    $NativePrompt = New-PwshConfig09NativePrompt

    Set-Item `
        -Path Function:\global:prompt `
        -Value $NativePrompt `
        -Force

    $InstalledPrompt = Get-PwshConfig09ResolvedPrompt

    if ($null -eq $InstalledPrompt) {
        throw 'Unable to install the Native prompt.'
    }

    if ($InstalledPrompt.ScriptBlock.ToString() -cne $NativePrompt.ToString()) {
        throw 'The Native prompt was installed but is not the active prompt.'
    }

    Set-PwshConfig09OwnedPromptState `
        -Command $InstalledPrompt `
        -Kind Global

    Write-PwshConfig09Diagnostic `
        -Message 'Native prompt initialized.'
}

# ---------------------------------------------------------------------------
# Terminal window title
# ---------------------------------------------------------------------------

function Set-PwshConfig09WindowTitle {
    [CmdletBinding()]
    param()

    $Enabled = Get-PwshConfig09EnvironmentValue `
        -Name 'PWSH_CONFIG_WINDOW_TITLE' `
        -Type Boolean `
        -Default $true

    if (-not $Enabled) {
        return
    }

    try {
        $IsAdmin = Test-PwshConfig09Administrator

        $Title = "PowerShell $($PSVersionTable.PSVersion)"

        if ($IsAdmin) {
            $Title += ' [ADMIN]'
        }

        if ($null -ne $Host.UI.RawUI) {
            $Host.UI.RawUI.WindowTitle = $Title
        }
    }
    catch {
        Write-PwshConfig09Diagnostic `
            -Message "Unable to update the terminal window title: $($_.Exception.Message)" `
            -Level Warning
    }
}

# ---------------------------------------------------------------------------
# Prompt mode selection
# ---------------------------------------------------------------------------

$PwshConfig09Mode = Get-PwshConfig09EnvironmentValue `
    -Name 'PWSH_CONFIG_PROMPT' `
    -Default 'Native'

$PwshConfig09Strict = Get-PwshConfig09EnvironmentValue `
    -Name 'PWSH_CONFIG_PROMPT_STRICT' `
    -Type Boolean `
    -Default $false

switch ($PwshConfig09Mode.Trim().ToLowerInvariant()) {
    'native' {
        Enable-PwshConfig09NativePrompt
    }

    'starship' {
        try {
            Enable-PwshConfig09Starship
        }
        catch {
            $StarshipError = $_.Exception.Message

            Write-PwshConfig09Diagnostic `
                -Message "Starship initialization failed: $StarshipError" `
                -Level Warning

            if ($PwshConfig09Strict) {
                throw "Starship prompt initialization failed: $StarshipError"
            }

            Enable-PwshConfig09NativePrompt
        }
    }

    'custom' {
        Restore-PwshConfig09BaselinePrompt

        Write-PwshConfig09Diagnostic `
            -Message 'Custom prompt mode selected. The existing prompt is preserved.'
    }

    default {
        Write-PwshConfig09Diagnostic `
            -Message "Unknown prompt mode '$PwshConfig09Mode'. Using the native prompt." `
            -Level Warning

        Enable-PwshConfig09NativePrompt
    }
}

# ---------------------------------------------------------------------------
# Window title initialization
# ---------------------------------------------------------------------------

Set-PwshConfig09WindowTitle

# ---------------------------------------------------------------------------
# End of module
# ---------------------------------------------------------------------------
