
#Requires -Version 7.0

<#
.SYNOPSIS
    Provides optional ripgrep search functions.

.DESCRIPTION
    Integrates ripgrep with the PowerShell profile through two commands:

      Search-Text
      Search-TextFiles

    This module:
      - Registers its commands even when ripgrep is unavailable.
      - Checks dependencies when commands are invoked.
      - Preserves existing user commands, aliases, and cmdlets.
      - Replaces its own function definitions when the profile is re-sourced.
      - Supports Windows, Linux, and macOS.
      - Does not install or update external tools.
      - Does not modify persistent environment variables.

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
    Search-Text 'TODO' -Path ./src -Type ps -RipgrepArgument '--no-config'

.NOTES
    Load order: module 13 of the shared profile runtime.

    This file must be dot-sourced from the top-level profile. Sourcing it
    inside a function or child scope will discard its functions when that
    scope ends.

    Exit codes:
      0 = one or more matches
      1 = no matches
      2 = an error occurred

    The native exit code is preserved in $LASTEXITCODE. Inspect it
    immediately after calling either search function.

    Configuration:
      RIPGREP_CONFIG_PATH is honored by ripgrep.
      Use -RipgrepArgument '--no-config' to disable configuration for
      an individual invocation.

    File types:
      -Type accepts ripgrep type names. Run 'rg --type-list' to inspect them.
      Use -Glob for additional filename filtering.

    Paths:
      A leading '~' is expanded to the current user's home directory.
      Other paths are passed to ripgrep as supplied.

    Native executables are ignored when checking whether a PowerShell
    command name is available. User customizations loaded after this module
    can override these functions.
#>

# ---------------------------------------------------------------------------
# Diagnostics integration
#
# Use the shared diagnostics function when available.
# Do not create global diagnostic functions or temporary shims.
# ---------------------------------------------------------------------------

$PwshConfigRipgrepDiagnosticCommand = Get-Command `
    -Name 'Write-PwshConfigDiagnostic' `
    -CommandType Function `
    -ErrorAction SilentlyContinue |
    Select-Object -First 1

# ---------------------------------------------------------------------------
# Diagnostic wrapper
# ---------------------------------------------------------------------------

$PwshConfigRipgrepWriteDiagnostic = {
    param(
        [Parameter(Mandatory)]
        [string]$Status,

        [Parameter()]
        [string]$Message
    )

    if ($null -ne $PwshConfigRipgrepDiagnosticCommand) {
        Write-PwshConfigDiagnostic `
            -Module '13-ripgrep' `
            -Status $Status `
            -Message $Message
    }
    else {
        $Prefix = "pwsh-config [13-ripgrep] $Status"

        if ([string]::IsNullOrWhiteSpace($Message)) {
            Write-Verbose $Prefix
        }
        else {
            Write-Verbose "$Prefix : $Message"
        }
    }
}.GetNewClosure()

# ---------------------------------------------------------------------------
# Command ownership checks
#
# Preserve existing aliases, functions, cmdlets, scripts, and filters.
# Replace only functions carrying this module's ownership marker.
#
# External applications do not block PowerShell function registration.
# ---------------------------------------------------------------------------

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
        if ($ExistingCommand.CommandType -ne 'Function') {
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

        .PARAMETER RipgrepArgument
            Additional native arguments passed to ripgrep. These arguments
            are appended after generated options and before the pattern.
        #>

        # pwsh-config:13-ripgrep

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
            [string[]]$RipgrepArgument
        )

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

        # End option parsing before the pattern and paths.
        $Arguments.Add('--')
        $Arguments.Add($Pattern)

        foreach ($ResolvedPath in $ResolvedPaths) {
            $Arguments.Add($ResolvedPath)
        }

        # Preserve ripgrep's normal exit codes instead of converting them
        # into PowerShell exceptions through ErrorActionPreference.
        $PSNativeCommandUseErrorActionPreference = $false

        # Native-command splatting requires a variable, not a method call.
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

        .PARAMETER RipgrepArgument
            Additional native arguments passed to ripgrep. These arguments
            are appended after generated options and before the pattern.
        #>

        # pwsh-config:13-ripgrep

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
            [string[]]$RipgrepArgument
        )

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

        # End option parsing before the pattern and paths.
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

Remove-Variable -Name @(
    'PwshConfigRipgrepDiagnosticCommand',
    'PwshConfigRipgrepWriteDiagnostic',
    'PwshConfigRipgrepCanRegister'
) -ErrorAction SilentlyContinue
