#Requires -Version 7.0

<#
.SYNOPSIS
    Provides optional ripgrep integration and search helpers.

.DESCRIPTION
    Adds PowerShell-friendly functions for searching text with ripgrep (rg).

    Commands:
      Search-Text       Searches file contents.
      Search-TextFiles  Lists files containing matching text.

    Ripgrep availability is checked at invocation time. The commands remain
    available when rg is not installed, allowing installation during the
    current session without reloading the profile.

    This module:
      - Resolves rg as an external application.
      - Preserves existing user commands, aliases, and cmdlets.
      - Supports Windows, Linux, and macOS.
      - Does not install, update, or configure external tools.
      - Does not modify persistent environment variables.
      - Replaces its own definitions when the profile is re-sourced.

.EXAMPLE
    Search-Text 'TODO'

.EXAMPLE
    Search-Text 'function' -Path ./profile -Glob '*.ps1'

.EXAMPLE
    Search-Text 'error' -Path ./logs -IgnoreCase -Context 2

.EXAMPLE
    Search-TextFiles 'deprecated' -Path ./profile -Glob '*.ps1'

.EXAMPLE
    Search-Text 'Get-Command' -FixedStrings -Word

.EXAMPLE
    Search-Text 'TODO' -Path ./src -Type ps -NoConfig

.EXAMPLE
    Search-Text 'TODO' -Path ./src -Hidden -NoIgnore

.NOTES
    Load order: module 13 of the shared profile runtime.

    This file must be dot-sourced from the top-level profile. Sourcing it
    inside a function or child scope will discard its functions when that
    scope ends.

    Exit codes:
      0 = one or more matches
      1 = no matches
      2 = an error occurred

    The native exit code remains available through $LASTEXITCODE. Inspect it
    immediately after calling either search function.

    Configuration:
      RIPGREP_CONFIG_PATH is honored by ripgrep.
      Use -NoConfig to disable ripgrep configuration for an invocation.

    File types:
      -Type accepts ripgrep type names. Run 'rg --type-list' to inspect them.
      Use -Glob for additional filename filtering.

    Paths:
      A leading '~' is expanded to the current user's home directory.
      Other paths are passed to rg as supplied.

    -RipgrepArgument is an advanced escape hatch for additional native
    options. It can change or override the behavior of generated options.
    Prefer the named PowerShell parameters for normal usage.

    Native executables are ignored when checking whether a PowerShell
    command name is available. User customizations loaded after this module
    can override these functions.
#>

# ---------------------------------------------------------------------------
# Module identity
# ---------------------------------------------------------------------------

$PwshConfigRipgrepModule = '13-ripgrep'
$PwshConfigRipgrepMarker = 'pwsh-config:13-ripgrep'
$PwshConfigRipgrepDiagnosticShimCreated = $false

# ---------------------------------------------------------------------------
# Diagnostics integration
#
# 00-core.ps1 normally provides Write-PwshConfigDiagnostic.
# Create a temporary fallback only when the command name is completely free.
# ---------------------------------------------------------------------------

$PwshConfigRipgrepDiagnosticCommand = Get-Command `
    -Name 'Write-PwshConfigDiagnostic' `
    -ErrorAction SilentlyContinue

if ($null -eq $PwshConfigRipgrepDiagnosticCommand) {
    function Write-PwshConfigDiagnostic {
        [CmdletBinding()]
        param(
            [Parameter(Mandatory)]
            [string]$Module,

            [Parameter(Mandatory)]
            [ValidateSet('Loaded', 'Skipped', 'Warning', 'Error', 'Info')]
            [string]$Status,

            [Parameter()]
            [string]$Message
        )

        $Prefix = "pwsh-config [$Module] $Status"

        if ([string]::IsNullOrWhiteSpace($Message)) {
            Write-Verbose $Prefix
        }
        else {
            Write-Verbose "$Prefix : $Message"
        }
    }

    $PwshConfigRipgrepDiagnosticShimCreated = $true
}

# ---------------------------------------------------------------------------
# Internal diagnostic and registration helpers
#
# These scriptblocks are private to this module and are removed after use.
# ---------------------------------------------------------------------------

$PwshConfigRipgrepWriteDiagnostic = {
    param(
        [Parameter(Mandatory)]
        [string]$Status,

        [Parameter()]
        [string]$Message
    )

    $DiagnosticFunction = Get-Command `
        -Name 'Write-PwshConfigDiagnostic' `
        -CommandType Function `
        -ErrorAction SilentlyContinue

    if ($null -ne $DiagnosticFunction) {
        Write-PwshConfigDiagnostic `
            -Module '13-ripgrep' `
            -Status $Status `
            -Message $Message
    }
    else {
        $Prefix = 'pwsh-config [13-ripgrep]'

        if ([string]::IsNullOrWhiteSpace($Message)) {
            Write-Verbose "$Prefix $Status"
        }
        else {
            Write-Verbose "$Prefix $Status : $Message"
        }
    }
}.GetNewClosure()

$PwshConfigRipgrepCanRegister = {
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    $ExistingCommands = @(
        Get-Command `
            -Name $Name `
            -All `
            -ErrorAction SilentlyContinue |
            Where-Object {
                $_.CommandType.ToString() -in @(
                    'Alias',
                    'Function',
                    'Cmdlet',
                    'ExternalScript',
                    'Filter',
                    'Configuration'
                )
            }
    )

    if ($ExistingCommands.Count -eq 0) {
        return $true
    }

    foreach ($ExistingCommand in $ExistingCommands) {
        if ($ExistingCommand.CommandType.ToString() -ne 'Function') {
            return $false
        }

        $Definition = $ExistingCommand.ScriptBlock.ToString()

        if (-not $Definition.Contains('pwsh-config:13-ripgrep')) {
            return $false
        }
    }

    return $true
}.GetNewClosure()

# ---------------------------------------------------------------------------
# Search-Text
# ---------------------------------------------------------------------------

if (& $PwshConfigRipgrepCanRegister -Name 'Search-Text') {
    function Search-Text {
        <#
        .SYNOPSIS
            Searches file contents using ripgrep.

        .DESCRIPTION
            Runs ripgrep against the supplied paths. Search options are
            translated into native ripgrep arguments.

            The native exit code remains available through $LASTEXITCODE.

        .PARAMETER Pattern
            The search pattern. Regular expressions are used by default.

        .PARAMETER Path
            One or more files or directories to search. Defaults to the
            current directory.

        .PARAMETER Glob
            Include or exclude files using ripgrep glob syntax.

        .PARAMETER Type
            Restrict the search to ripgrep file types.

        .PARAMETER IgnoreCase
            Perform case-insensitive matching.

        .PARAMETER CaseSensitive
            Force case-sensitive matching.

        .PARAMETER FixedStrings
            Treat the pattern as literal text instead of a regular expression.

        .PARAMETER Word
            Match whole words.

        .PARAMETER Context
            Show the specified number of lines before and after each match.

        .PARAMETER BeforeContext
            Show the specified number of lines before each match.

        .PARAMETER AfterContext
            Show the specified number of lines after each match.

        .PARAMETER Hidden
            Search hidden files and directories.

        .PARAMETER NoIgnore
            Search files and directories ignored by ignore files.

        .PARAMETER Follow
            Follow symbolic links.

        .PARAMETER NoConfig
            Disable ripgrep configuration for this invocation.

        .PARAMETER RipgrepArgument
            Additional native options passed to ripgrep. These options are
            appended after the generated options and before the pattern.
        #>

        [CmdletBinding()]
        param(
            [Parameter(Mandatory, Position = 0)]
            [ValidateNotNullOrEmpty()]
            [string]$Pattern,

            [Parameter(Position = 1)]
            [ValidateNotNullOrEmpty()]
            [string[]]$Path = @('.'),

            [Parameter()]
            [Alias('G')]
            [string[]]$Glob,

            [Parameter()]
            [string[]]$Type,

            [Parameter()]
            [switch]$IgnoreCase,

            [Parameter()]
            [switch]$CaseSensitive,

            [Parameter()]
            [switch]$FixedStrings,

            [Parameter()]
            [switch]$Word,

            [Parameter()]
            [ValidateRange(0, 2147483647)]
            [int]$Context,

            [Parameter()]
            [ValidateRange(0, 2147483647)]
            [int]$BeforeContext,

            [Parameter()]
            [ValidateRange(0, 2147483647)]
            [int]$AfterContext,

            [Parameter()]
            [switch]$Hidden,

            [Parameter()]
            [switch]$NoIgnore,

            [Parameter()]
            [switch]$Follow,

            [Parameter()]
            [switch]$NoConfig,

            [Parameter()]
            [string[]]$RipgrepArgument
        )

        # pwsh-config:13-ripgrep

        if ($IgnoreCase -and $CaseSensitive) {
            throw 'Use either -IgnoreCase or -CaseSensitive, not both.'
        }

        if (
            $PSBoundParameters.ContainsKey('Context') -and
            (
                $PSBoundParameters.ContainsKey('BeforeContext') -or
                $PSBoundParameters.ContainsKey('AfterContext')
            )
        ) {
            throw 'Use -Context or the -BeforeContext and -AfterContext options, not both.'
        }

        # Resolve rg at invocation time so installing it during the current
        # session does not require reloading the profile.

        $Executable = Get-Command `
            -Name 'rg' `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($null -eq $Executable) {
            throw 'ripgrep (rg) was not found. Install ripgrep and ensure it is available in PATH.'
        }

        $ExecutablePath = $Executable.Source

        if ([string]::IsNullOrWhiteSpace($ExecutablePath)) {
            $ExecutablePath = $Executable.Definition
        }

        if ([string]::IsNullOrWhiteSpace($ExecutablePath)) {
            throw 'ripgrep was found, but its executable path could not be resolved.'
        }

        $Arguments = [System.Collections.Generic.List[string]]::new()

        if ($IgnoreCase) {
            $Arguments.Add('--ignore-case')
        }

        if ($CaseSensitive) {
            $Arguments.Add('--case-sensitive')
        }

        if ($FixedStrings) {
            $Arguments.Add('--fixed-strings')
        }

        if ($Word) {
            $Arguments.Add('--word-regexp')
        }

        if ($PSBoundParameters.ContainsKey('Context')) {
            $Arguments.Add('--context')
            $Arguments.Add(
                $Context.ToString(
                    [Globalization.CultureInfo]::InvariantCulture
                )
            )
        }

        if ($PSBoundParameters.ContainsKey('BeforeContext')) {
            $Arguments.Add('--before-context')
            $Arguments.Add(
                $BeforeContext.ToString(
                    [Globalization.CultureInfo]::InvariantCulture
                )
            )
        }

        if ($PSBoundParameters.ContainsKey('AfterContext')) {
            $Arguments.Add('--after-context')
            $Arguments.Add(
                $AfterContext.ToString(
                    [Globalization.CultureInfo]::InvariantCulture
                )
            )
        }

        if ($Hidden) {
            $Arguments.Add('--hidden')
        }

        if ($NoIgnore) {
            $Arguments.Add('--no-ignore')
        }

        if ($Follow) {
            $Arguments.Add('--follow')
        }

        if ($NoConfig) {
            $Arguments.Add('--no-config')
        }

        foreach ($GlobPattern in $Glob) {
            if ([string]::IsNullOrWhiteSpace($GlobPattern)) {
                throw 'Glob patterns cannot be empty.'
            }

            $Arguments.Add('--glob')
            $Arguments.Add($GlobPattern)
        }

        foreach ($FileType in $Type) {
            if ([string]::IsNullOrWhiteSpace($FileType)) {
                throw 'File type names cannot be empty.'
            }

            $Arguments.Add('--type')
            $Arguments.Add($FileType)
        }

        foreach ($ExtraArgument in $RipgrepArgument) {
            if ($null -eq $ExtraArgument) {
                throw 'RipgrepArgument cannot contain null values.'
            }

            if ($ExtraArgument -eq '--') {
                throw "Do not pass '--' through -RipgrepArgument. The module adds the option terminator automatically."
            }

            $Arguments.Add($ExtraArgument)
        }

        # Expand only a leading home-directory marker.
        $ResolvedPaths = foreach ($SearchPath in $Path) {
            if ([string]::IsNullOrWhiteSpace($SearchPath)) {
                throw 'Search paths cannot be empty.'
            }

            if ($SearchPath -eq '~') {
                $HOME
            }
            elseif (
                $SearchPath.StartsWith('~/') -or
                $SearchPath.StartsWith('~\')
            ) {
                [System.IO.Path]::Combine(
                    $HOME,
                    $SearchPath.Substring(2)
                )
            }
            else {
                $SearchPath
            }
        }

        $Arguments.Add('--')
        $Arguments.Add($Pattern)

        foreach ($ResolvedPath in $ResolvedPaths) {
            $Arguments.Add($ResolvedPath)
        }

        # Preserve ripgrep's native exit codes, including 1 for no matches.
        $PSNativeCommandUseErrorActionPreference = $false

        $NativeArguments = $Arguments.ToArray()

        & $ExecutablePath @NativeArguments
    }

    & $PwshConfigRipgrepWriteDiagnostic `
        -Status 'Loaded' `
        -Message 'Registered Search-Text.'
}
else {
    & $PwshConfigRipgrepWriteDiagnostic `
        -Status 'Skipped' `
        -Message 'Search-Text already exists and is not owned by this module.'
}

# ---------------------------------------------------------------------------
# Search-TextFiles
# ---------------------------------------------------------------------------

if (& $PwshConfigRipgrepCanRegister -Name 'Search-TextFiles') {
    function Search-TextFiles {
        <#
        .SYNOPSIS
            Lists files containing matching text.

        .DESCRIPTION
            Uses ripgrep's --files-with-matches option to return file paths
            instead of matching lines.

            The native exit code remains available through $LASTEXITCODE.

        .PARAMETER Pattern
            The search pattern. Regular expressions are used by default.

        .PARAMETER Path
            One or more files or directories to search. Defaults to the
            current directory.

        .PARAMETER Glob
            Include or exclude files using ripgrep glob syntax.

        .PARAMETER Type
            Restrict the search to ripgrep file types.

        .PARAMETER IgnoreCase
            Perform case-insensitive matching.

        .PARAMETER CaseSensitive
            Force case-sensitive matching.

        .PARAMETER FixedStrings
            Treat the pattern as literal text instead of a regular expression.

        .PARAMETER Word
            Match whole words.

        .PARAMETER Hidden
            Search hidden files and directories.

        .PARAMETER NoIgnore
            Search files and directories ignored by ignore files.

        .PARAMETER Follow
            Follow symbolic links.

        .PARAMETER NoConfig
            Disable ripgrep configuration for this invocation.

        .PARAMETER RipgrepArgument
            Additional native options passed to ripgrep. These options are
            appended after the generated options and before the pattern.
        #>

        [CmdletBinding()]
        param(
            [Parameter(Mandatory, Position = 0)]
            [ValidateNotNullOrEmpty()]
            [string]$Pattern,

            [Parameter(Position = 1)]
            [ValidateNotNullOrEmpty()]
            [string[]]$Path = @('.'),

            [Parameter()]
            [Alias('G')]
            [string[]]$Glob,

            [Parameter()]
            [string[]]$Type,

            [Parameter()]
            [switch]$IgnoreCase,

            [Parameter()]
            [switch]$CaseSensitive,

            [Parameter()]
            [switch]$FixedStrings,

            [Parameter()]
            [switch]$Word,

            [Parameter()]
            [switch]$Hidden,

            [Parameter()]
            [switch]$NoIgnore,

            [Parameter()]
            [switch]$Follow,

            [Parameter()]
            [switch]$NoConfig,

            [Parameter()]
            [string[]]$RipgrepArgument
        )

        # pwsh-config:13-ripgrep

        if ($IgnoreCase -and $CaseSensitive) {
            throw 'Use either -IgnoreCase or -CaseSensitive, not both.'
        }

        $Executable = Get-Command `
            -Name 'rg' `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($null -eq $Executable) {
            throw 'ripgrep (rg) was not found. Install ripgrep and ensure it is available in PATH.'
        }

        $ExecutablePath = $Executable.Source

        if ([string]::IsNullOrWhiteSpace($ExecutablePath)) {
            $ExecutablePath = $Executable.Definition
        }

        if ([string]::IsNullOrWhiteSpace($ExecutablePath)) {
            throw 'ripgrep was found, but its executable path could not be resolved.'
        }

        $Arguments = [System.Collections.Generic.List[string]]::new()

        $Arguments.Add('--files-with-matches')

        if ($IgnoreCase) {
            $Arguments.Add('--ignore-case')
        }

        if ($CaseSensitive) {
            $Arguments.Add('--case-sensitive')
        }

        if ($FixedStrings) {
            $Arguments.Add('--fixed-strings')
        }

        if ($Word) {
            $Arguments.Add('--word-regexp')
        }

        if ($Hidden) {
            $Arguments.Add('--hidden')
        }

        if ($NoIgnore) {
            $Arguments.Add('--no-ignore')
        }

        if ($Follow) {
            $Arguments.Add('--follow')
        }

        if ($NoConfig) {
            $Arguments.Add('--no-config')
        }

        foreach ($GlobPattern in $Glob) {
            if ([string]::IsNullOrWhiteSpace($GlobPattern)) {
                throw 'Glob patterns cannot be empty.'
            }

            $Arguments.Add('--glob')
            $Arguments.Add($GlobPattern)
        }

        foreach ($FileType in $Type) {
            if ([string]::IsNullOrWhiteSpace($FileType)) {
                throw 'File type names cannot be empty.'
            }

            $Arguments.Add('--type')
            $Arguments.Add($FileType)
        }

        foreach ($ExtraArgument in $RipgrepArgument) {
            if ($null -eq $ExtraArgument) {
                throw 'RipgrepArgument cannot contain null values.'
            }

            if ($ExtraArgument -eq '--') {
                throw "Do not pass '--' through -RipgrepArgument. The module adds the option terminator automatically."
            }

            $Arguments.Add($ExtraArgument)
        }

        # Expand only a leading home-directory marker.
        $ResolvedPaths = foreach ($SearchPath in $Path) {
            if ([string]::IsNullOrWhiteSpace($SearchPath)) {
                throw 'Search paths cannot be empty.'
            }

            if ($SearchPath -eq '~') {
                $HOME
            }
            elseif (
                $SearchPath.StartsWith('~/') -or
                $SearchPath.StartsWith('~\')
            ) {
                [System.IO.Path]::Combine(
                    $HOME,
                    $SearchPath.Substring(2)
                )
            }
            else {
                $SearchPath
            }
        }

        $Arguments.Add('--')
        $Arguments.Add($Pattern)

        foreach ($ResolvedPath in $ResolvedPaths) {
            $Arguments.Add($ResolvedPath)
        }

        $PSNativeCommandUseErrorActionPreference = $false

        $NativeArguments = $Arguments.ToArray()

        & $ExecutablePath @NativeArguments
    }

    & $PwshConfigRipgrepWriteDiagnostic `
        -Status 'Loaded' `
        -Message 'Registered Search-TextFiles.'
}
else {
    & $PwshConfigRipgrepWriteDiagnostic `
        -Status 'Skipped' `
        -Message 'Search-TextFiles already exists and is not owned by this module.'
}

# ---------------------------------------------------------------------------
# Cleanup
# ---------------------------------------------------------------------------

if ($PwshConfigRipgrepDiagnosticShimCreated) {
    Remove-Item `
        -Path Function:\Write-PwshConfigDiagnostic `
        -ErrorAction SilentlyContinue
}

Remove-Variable `
    -Name @(
        'PwshConfigRipgrepModule',
        'PwshConfigRipgrepMarker',
        'PwshConfigRipgrepDiagnosticShimCreated',
        'PwshConfigRipgrepDiagnosticCommand',
        'PwshConfigRipgrepWriteDiagnostic',
        'PwshConfigRipgrepCanRegister'
    ) `
    -ErrorAction SilentlyContinue
