#Requires -Version 7.0

<#
.SYNOPSIS
Provides optional tre tree-visualization and fzf selection helpers.

.DESCRIPTION
Integrates tre-command with the PowerShell profile runtime.

Provides:
  tre          Pass-through wrapper when no command named tre exists.
  ttree        Git-aware tree view with a configurable depth limit.
  ttreeall     Tree view that includes Git-ignored paths.
  ttreeedit    Tree view with tre editor aliases.
  ttreefzf     Interactive selection from tre's displayed tree output.

tre and fzf are optional. Their executable paths are resolved when a
wrapper is invoked, so installing either tool during the current session
does not require reloading the profile.

Design principles:
  - Do not install tools or modify persistent tool configuration.
  - Preserve user-owned commands and aliases.
  - Replace only functions owned by this module when re-sourced.
  - Resolve external executables at invocation time.
  - Keep helper names private and namespaced.
  - Avoid creating or removing shared diagnostic functions.
  - Preserve native command exit-code behavior.
  - Support Windows, Linux, and macOS.

.NOTES
Load order: module 18 of the shared profile runtime.

Requires PowerShell 7.0 or later.

tre is provided by the tre-command project:
  https://github.com/dduan/tre

Supported environment variables:
  PWSH_CONFIG_TRE_DEPTH
      Default tree depth. Valid range: 1-100. Default: 3.

tre respects .gitignore by default. Use ttreeall to include paths
normally excluded by Git ignore rules.

ttreeedit invokes tre's editor-alias mode. tre creates its alias file,
but this module does not automatically dot-source that file.

ttreefzf returns the selected display line. It does not return a
guaranteed filesystem path. Use it for interactive inspection or
custom selection workflows, not as a direct editor-path resolver.

This module does not modify persistent environment variables.

#>

---------------------------------------------------------------------------

Module identity and ownership

---------------------------------------------------------------------------

$script:__PwshConfig18_ModuleId = '18-tre'
$script:__PwshConfig18_OwnershipMarker = 'pwsh-config:18-tre'

Internal functions use a reserved namespace. Refuse to overwrite a

pre-existing function that is not owned by this module.

$script:__PwshConfig18_InternalFunctionNames = @(
'__PwshConfig18_WriteDiagnostic'
'__PwshConfig18_GetApplication'
'__PwshConfig18_GetTreCommand'
'__PwshConfig18_GetFzfCommand'
'__PwshConfig18_GetDepth'
'__PwshConfig18_ResolveDirectory'
'__PwshConfig18_AssertTre'
'__PwshConfig18_AssertFzf'
'__PwshConfig18_RegisterFunction'
)

foreach ($FunctionName in $script:__PwshConfig18_InternalFunctionNames) {
$ExistingCommand = Get-Command -Name $FunctionName -ErrorAction SilentlyContinue |
Select-Object -First 1

if ($null -eq $ExistingCommand) {
    continue
}

$IsOwnedFunction = (
    $ExistingCommand.CommandType -eq [System.Management.Automation.CommandTypes]::Function -and
    $ExistingCommand.ScriptBlock.ToString().Contains($script:__PwshConfig18_OwnershipMarker)
)

if (-not $IsOwnedFunction) {
    throw "pwsh-config [$($script:__PwshConfig18_ModuleId)] cannot initialize: reserved helper name '$FunctionName' is already in use."
}

}

---------------------------------------------------------------------------

Internal helper functions

---------------------------------------------------------------------------

function __PwshConfig18_WriteDiagnostic {
<#
pwsh-config:18-tre

Uses the shared diagnostic function when available. Falls back to
Write-Verbose without creating a shared global diagnostic shim.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Loaded', 'Skipped', 'Warning', 'Error', 'Info')]
    [string]$Status,

    [Parameter()]
    [AllowEmptyString()]
    [string]$Message
)

$DiagnosticCommand = Get-Command `
    -Name 'Write-PwshConfigDiagnostic' `
    -CommandType Function `
    -ErrorAction SilentlyContinue |
    Select-Object -First 1

if ($null -ne $DiagnosticCommand) {
    try {
        Write-PwshConfigDiagnostic `
            -Module '18-tre' `
            -Status $Status `
            -Message $Message
        return
    }
    catch {
        Write-Verbose "pwsh-config [18-tre] diagnostic integration failed: $($_.Exception.Message)"
    }
}

$Prefix = "pwsh-config [18-tre] $Status"

if ([string]::IsNullOrWhiteSpace($Message)) {
    Write-Verbose $Prefix
}
else {
    Write-Verbose "${Prefix}: $Message"
}

}

function __PwshConfig18_GetApplication {
<#
pwsh-config:18-tre

Resolves an executable without invoking aliases or PowerShell functions.
Returns the executable path or $null.
#>
[CmdletBinding()]
[OutputType([string])]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$Name
)

$Command = Get-Command `
    -Name $Name `
    -CommandType Application `
    -ErrorAction SilentlyContinue |
    Select-Object -First 1

if ($null -eq $Command) {
    return $null
}

if (-not [string]::IsNullOrWhiteSpace($Command.Source)) {
    return $Command.Source
}

if (-not [string]::IsNullOrWhiteSpace($Command.Definition)) {
    return $Command.Definition
}

return $null

}

function __PwshConfig18_GetTreCommand {
<#
pwsh-config:18-tre

Resolves tre at invocation time.
#>
[CmdletBinding()]
[OutputType([string])]
param()

return __PwshConfig18_GetApplication -Name 'tre'

}

function __PwshConfig18_GetFzfCommand {
<#
pwsh-config:18-tre

Resolves fzf at invocation time.
#>
[CmdletBinding()]
[OutputType([string])]
param()

return __PwshConfig18_GetApplication -Name 'fzf'

}

function __PwshConfig18_GetDepth {
<#
pwsh-config:18-tre

Reads and validates the configured tree depth.
Invalid values fall back to the default.
#>
[CmdletBinding()]
[OutputType([int])]
param()

$DefaultDepth = 3
$VariableName = 'PWSH_CONFIG_TRE_DEPTH'
$RawValue = [Environment]::GetEnvironmentVariable(
    $VariableName,
    [System.EnvironmentVariableTarget]::Process
)

if ([string]::IsNullOrWhiteSpace($RawValue)) {
    return $DefaultDepth
}

$ParsedDepth = 0

$IsValidInteger = [int]::TryParse(
    $RawValue.Trim(),
    [System.Globalization.NumberStyles]::Integer,
    [System.Globalization.CultureInfo]::InvariantCulture,
    [ref]$ParsedDepth
)

if (-not $IsValidInteger -or $ParsedDepth -lt 1 -or $ParsedDepth -gt 100) {
    __PwshConfig18_WriteDiagnostic `
        -Status 'Warning' `
        -Message "$VariableName must be an integer between 1 and 100. Using the default depth of $DefaultDepth."

    return $DefaultDepth
}

return $ParsedDepth

}

function __PwshConfig18_ResolveDirectory {
<#
pwsh-config:18-tre

Resolves and validates a filesystem directory. Rejects paths belonging
to non-filesystem PowerShell providers.
#>
[CmdletBinding()]
[OutputType([string])]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$Path
)

try {
    $ResolvedItem = Get-Item -LiteralPath $Path -ErrorAction Stop
}
catch {
    throw "Directory does not exist or cannot be accessed: '$Path'. $($_.Exception.Message)"
}

if ($ResolvedItem.Provider.Name -ne 'FileSystem') {
    throw "The path must belong to the FileSystem provider: '$Path'."
}

if (-not $ResolvedItem.PSIsContainer) {
    throw "The path is not a directory: '$Path'."
}

return $ResolvedItem.FullName

}

function __PwshConfig18_AssertTre {
<#
pwsh-config:18-tre

Returns the tre executable path or throws a clear dependency error.
#>
[CmdletBinding()]
[OutputType([string])]
param()

$TrePath = __PwshConfig18_GetTreCommand

if ([string]::IsNullOrWhiteSpace($TrePath)) {
    throw 'tre was not found. Install tre-command and ensure the tre executable is available in PATH.'
}

return $TrePath

}

function __PwshConfig18_AssertFzf {
<#
pwsh-config:18-tre

Returns the fzf executable path or throws a clear dependency error.
#>
[CmdletBinding()]
[OutputType([string])]
param()

$FzfPath = __PwshConfig18_GetFzfCommand

if ([string]::IsNullOrWhiteSpace($FzfPath)) {
    throw 'fzf was not found. Install fzf and ensure the fzf executable is available in PATH.'
}

return $FzfPath

}

function __PwshConfig18_RegisterFunction {
<#
pwsh-config:18-tre

Registers a public function only when its name is available or the
existing function is already owned by this module.

User-owned functions, aliases, cmdlets, scripts, and applications are
preserved.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$Name,

    [Parameter(Mandatory)]
    [ValidateNotNull()]
    [scriptblock]$ScriptBlock
)

$ExistingCommand = Get-Command -Name $Name -ErrorAction SilentlyContinue |
    Select-Object -First 1

if ($null -ne $ExistingCommand) {
    $IsOwnedFunction = (
        $ExistingCommand.CommandType -eq [System.Management.Automation.CommandTypes]::Function -and
        $ExistingCommand.ScriptBlock.ToString().Contains($script:__PwshConfig18_OwnershipMarker)
    )

    if (-not $IsOwnedFunction) {
        __PwshConfig18_WriteDiagnostic `
            -Status 'Info' `
            -Message "Shortcut '$Name' was not registered because an existing command owns that name."

        return
    }
}

Set-Item -LiteralPath "Function:\$Name" -Value $ScriptBlock -Force

}

---------------------------------------------------------------------------

tre: pass-through wrapper

---------------------------------------------------------------------------

__PwshConfig18_RegisterFunction -Name 'tre' -ScriptBlock {
<#
pwsh-config:18-tre

.SYNOPSIS
    Invokes the tre executable.

.DESCRIPTION
    Passes all supplied arguments to the tre executable. The executable
    is resolved at invocation time.

.EXAMPLE
    tre

.EXAMPLE
    tre --limit 2

.EXAMPLE
    tre --all
#>
[CmdletBinding()]
param(
    [Parameter(ValueFromRemainingArguments)]
    [AllowEmptyCollection()]
    [string[]]$TreArgument
)

$TrePath = __PwshConfig18_AssertTre
& $TrePath @TreArgument

}

---------------------------------------------------------------------------

ttree: Git-aware tree view

---------------------------------------------------------------------------

__PwshConfig18_RegisterFunction -Name 'ttree' -ScriptBlock {
<#
pwsh-config:18-tre

.SYNOPSIS
    Displays a depth-limited, Git-aware directory tree.

.DESCRIPTION
    Uses tre's default .gitignore behavior and applies the configured
    depth limit. Additional tre arguments are forwarded.

.PARAMETER Path
    Directory to display. Defaults to the current directory.

.PARAMETER TreArgument
    Additional arguments passed to tre.

.EXAMPLE
    ttree

.EXAMPLE
    ttree -Path ./src

.EXAMPLE
    ttree ./src --all

.EXAMPLE
    ttree -Path ./src --exclude 'node_modules|dist'
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [ValidateNotNullOrEmpty()]
    [string]$Path = '.',

    [Parameter(ValueFromRemainingArguments)]
    [AllowEmptyCollection()]
    [string[]]$TreArgument
)

$ResolvedPath = __PwshConfig18_ResolveDirectory -Path $Path
$TrePath = __PwshConfig18_AssertTre
$Depth = __PwshConfig18_GetDepth

$Arguments = [System.Collections.Generic.List[string]]::new()
$Arguments.Add('--limit')
$Arguments.Add($Depth.ToString([System.Globalization.CultureInfo]::InvariantCulture))

foreach ($Argument in $TreArgument) {
    $Arguments.Add($Argument)
}

$Arguments.Add('--')
$Arguments.Add($ResolvedPath)

$TreArguments = $Arguments.ToArray()
& $TrePath @TreArguments

}

---------------------------------------------------------------------------

ttreeall: include Git-ignored paths

---------------------------------------------------------------------------

__PwshConfig18_RegisterFunction -Name 'ttreeall' -ScriptBlock {
<#
pwsh-config:18-tre

.SYNOPSIS
    Displays a tree including paths normally excluded by Git ignore rules.

.DESCRIPTION
    Uses tre's --simple option to bypass Git ignore filtering.
    Hidden files are not automatically included; use --all when needed.

.PARAMETER Path
    Directory to display. Defaults to the current directory.

.PARAMETER TreArgument
    Additional tre arguments.

.EXAMPLE
    ttreeall

.EXAMPLE
    ttreeall -Path ./build

.EXAMPLE
    ttreeall --all
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [ValidateNotNullOrEmpty()]
    [string]$Path = '.',

    [Parameter(ValueFromRemainingArguments)]
    [AllowEmptyCollection()]
    [string[]]$TreArgument
)

$ResolvedPath = __PwshConfig18_ResolveDirectory -Path $Path
$TrePath = __PwshConfig18_AssertTre
$Depth = __PwshConfig18_GetDepth

$Arguments = [System.Collections.Generic.List[string]]::new()
$Arguments.Add('--limit')
$Arguments.Add($Depth.ToString([System.Globalization.CultureInfo]::InvariantCulture))
$Arguments.Add('--simple')

foreach ($Argument in $TreArgument) {
    $Arguments.Add($Argument)
}

$Arguments.Add('--')
$Arguments.Add($ResolvedPath)

$TreArguments = $Arguments.ToArray()
& $TrePath @TreArguments

}

---------------------------------------------------------------------------

ttreeedit: editor alias mode

---------------------------------------------------------------------------

__PwshConfig18_RegisterFunction -Name 'ttreeedit' -ScriptBlock {
<#
pwsh-config:18-tre

.SYNOPSIS
    Displays a tree with tre editor aliases.

.DESCRIPTION
    Uses tre's --editor option. tre numbers the displayed entries and
    creates its shell-specific alias file.

    This wrapper does not automatically dot-source the generated file.
    Follow the instructions for your platform and shell to load the
    aliases.

.PARAMETER Path
    Directory to display. Defaults to the current directory.

.PARAMETER TreArgument
    Additional tre arguments.

.EXAMPLE
    ttreeedit

.EXAMPLE
    ttreeedit -Path ./src

.EXAMPLE
    ttreeedit -Path ./src --portable
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [ValidateNotNullOrEmpty()]
    [string]$Path = '.',

    [Parameter(ValueFromRemainingArguments)]
    [AllowEmptyCollection()]
    [string[]]$TreArgument
)

$ResolvedPath = __PwshConfig18_ResolveDirectory -Path $Path
$TrePath = __PwshConfig18_AssertTre
$Depth = __PwshConfig18_GetDepth

$Arguments = [System.Collections.Generic.List[string]]::new()
$Arguments.Add('--limit')
$Arguments.Add($Depth.ToString([System.Globalization.CultureInfo]::InvariantCulture))
$Arguments.Add('--editor')

foreach ($Argument in $TreArgument) {
    $Arguments.Add($Argument)
}

$Arguments.Add('--')
$Arguments.Add($ResolvedPath)

$TreArguments = $Arguments.ToArray()
& $TrePath @TreArguments

}

---------------------------------------------------------------------------

ttreefzf: interactive selection from tree output

---------------------------------------------------------------------------

__PwshConfig18_RegisterFunction -Name 'ttreefzf' -ScriptBlock {
<#
pwsh-config:18-tre

.SYNOPSIS
    Selects a displayed tre entry using fzf.

.DESCRIPTION
    Runs tre and passes its output to fzf. The selected display line is
    written to the PowerShell success stream.

    The selected value is a tree-display line, not a guaranteed
    filesystem path. This command is intended for interactive browsing
    and custom workflows that understand tre's output format.

    fzf's exit code is preserved. If tre fails before fzf is started,
    the function throws instead of presenting incomplete results.

.PARAMETER Path
    Directory to display. Defaults to the current directory.

.PARAMETER Query
    Initial fzf query.

.PARAMETER FzfArgument
    Additional arguments passed to fzf.

.EXAMPLE
    ttreefzf

.EXAMPLE
    ttreefzf -Path ./src -Query 'config'

.EXAMPLE
    $Selection = ttreefzf
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [ValidateNotNullOrEmpty()]
    [string]$Path = '.',

    [Parameter()]
    [AllowEmptyString()]
    [string]$Query,

    [Parameter(ValueFromRemainingArguments)]
    [AllowEmptyCollection()]
    [string[]]$FzfArgument
)

$ResolvedPath = __PwshConfig18_ResolveDirectory -Path $Path
$TrePath = __PwshConfig18_AssertTre
$FzfPath = __PwshConfig18_AssertFzf
$Depth = __PwshConfig18_GetDepth

$TreArguments = [System.Collections.Generic.List[string]]::new()
$TreArguments.Add('--limit')
$TreArguments.Add($Depth.ToString([System.Globalization.CultureInfo]::InvariantCulture))
$TreArguments.Add('--color')
$TreArguments.Add('always')
$TreArguments.Add('--')
$TreArguments.Add($ResolvedPath)

$TreeOutput = @(& $TrePath @($TreArguments.ToArray()))
$TreExitCode = $LASTEXITCODE

if ($TreExitCode -ne 0) {
    throw "tre failed with exit code $TreExitCode. fzf was not started."
}

if ($TreeOutput.Count -eq 0) {
    __PwshConfig18_WriteDiagnostic `
        -Status 'Info' `
        -Message 'tre returned no output; fzf was not started.'

    return
}

$FzfArguments = [System.Collections.Generic.List[string]]::new()
$FzfArguments.Add('--height=40%')
$FzfArguments.Add('--layout=reverse')
$FzfArguments.Add('--border')
$FzfArguments.Add('--ansi')
$FzfArguments.Add('--prompt=Select entry> ')

if (-not [string]::IsNullOrEmpty($Query)) {
    $FzfArguments.Add("--query=$Query")
}

foreach ($Argument in $FzfArgument) {
    if (-not [string]::IsNullOrWhiteSpace($Argument)) {
        $FzfArguments.Add($Argument)
    }
}

$FzfArgumentList = $FzfArguments.ToArray()
$TreeOutput | & $FzfPath @FzfArgumentList

}

---------------------------------------------------------------------------

Module diagnostics

---------------------------------------------------------------------------

$TreAvailable = $null -ne (__PwshConfig18_GetTreCommand)
$FzfAvailable = $null -ne (__PwshConfig18_GetFzfCommand)

if ($TreAvailable) {
$Message = 'tre is available. Tree helpers are registered where command names were available.'
if ($FzfAvailable) {
$Message += ' fzf is also available.'
}
else {
$Message += ' fzf is unavailable; ttreefzf will report a dependency error when invoked.'
}

__PwshConfig18_WriteDiagnostic -Status 'Loaded' -Message $Message

}
else {
__PwshConfig18_WriteDiagnostic "-Status 'Loaded'"
-Message 'tre is not currently on PATH. Wrappers are registered where possible and resolve the executable when invoked.'
}

---------------------------------------------------------------------------

End of module

---------------------------------------------------------------------------
