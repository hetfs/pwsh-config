#Requires -Version 7.0

<#
.SYNOPSIS
    Provides optional ripgrep integration and search helpers.

.DESCRIPTION
    Adds convenient PowerShell functions for searching text and
    locating files using ripgrep (rg).

    Ripgrep is an optional external dependency. This module:
      - Detects rg as an external application.
      - Does nothing when rg is unavailable.
      - Preserves existing PowerShell commands.
      - Provides cross-platform search functions.
      - Does not install, update, or configure external tools.
      - Does not modify persistent environment variables.

.COMMANDS
    Search-Text
        Searches file contents using ripgrep.

    Search-TextFiles
        Lists files containing matching text.

.EXAMPLE
    Search-Text 'TODO'

.EXAMPLE
    Search-Text 'function' -Path ./profile -Glob '*.ps1'

.EXAMPLE
    Search-Text 'error' -Path ./logs -IgnoreCase -Context 2

.EXAMPLE
    Search-TextFiles 'deprecated' -Path ./profile

.EXAMPLE
    Search-Text 'Get-Command' -Path . -FixedStrings
#>

# ============================================================
# Dependency Detection
# ============================================================

$RipgrepCommand = Get-Command -Name 'rg' `
    -CommandType Application `
    -ErrorAction SilentlyContinue |
    Select-Object -First 1

if (-not $RipgrepCommand) {
    Write-Verbose 'Ripgrep (rg) is not installed. Skipping ripgrep integration.'
    return
}

# ============================================================
# Search Text
# ============================================================

if (-not (Get-Command -Name 'Search-Text' -ErrorAction SilentlyContinue)) {
    function Search-Text {
        <#
        .SYNOPSIS
            Searches file contents using ripgrep.

        .DESCRIPTION
            Provides a PowerShell-friendly interface to ripgrep.
            Supports common search options while retaining the
            ability to pass additional ripgrep arguments.

        .PARAMETER Pattern
            Text or regular expression to search for.

        .PARAMETER Path
            File or directory to search. Defaults to the current
            directory.

        .PARAMETER IgnoreCase
            Performs case-insensitive searches.

        .PARAMETER FixedStrings
            Treats the pattern as literal text instead of a regex.

        .PARAMETER Word
            Matches whole words.

        .PARAMETER Hidden
            Includes hidden files and directories.

        .PARAMETER Follow
            Follows symbolic links.

        .PARAMETER NoIgnore
            Searches files normally excluded by ignore rules.

        .PARAMETER Glob
            Includes or excludes files using ripgrep glob patterns.

        .PARAMETER Type
            Restricts the search to a ripgrep file type.

        .PARAMETER Context
            Displays the specified number of surrounding lines.

        .PARAMETER BeforeContext
            Displays lines preceding each match.

        .PARAMETER AfterContext
            Displays lines following each match.

        .PARAMETER Count
            Displays the number of matches per file.

        .PARAMETER FilesOnly
            Displays only filenames containing matches.

        .PARAMETER RipgrepArgument
            Additional arguments passed directly to ripgrep.

        .EXAMPLE
            Search-Text 'TODO'

        .EXAMPLE
            Search-Text 'function' -Path ./profile -Glob '*.ps1'

        .EXAMPLE
            Search-Text 'error' -IgnoreCase -Context 3

        .EXAMPLE
            Search-Text 'main' -Path . -FixedStrings -Word
        #>

        [CmdletBinding()]
        param(
            [Parameter(Mandatory, Position = 0)]
            [ValidateNotNullOrEmpty()]
            [string]$Pattern,

            [Parameter(Position = 1)]
            [string[]]$Path = @('.'),

            [Parameter()]
            [switch]$IgnoreCase,

            [Parameter()]
            [switch]$FixedStrings,

            [Parameter()]
            [switch]$Word,

            [Parameter()]
            [switch]$Hidden,

            [Parameter()]
            [switch]$Follow,

            [Parameter()]
            [switch]$NoIgnore,

            [Parameter()]
            [string[]]$Glob,

            [Parameter()]
            [string[]]$Type,

            [Parameter()]
            [ValidateRange(0, 1000)]
            [int]$Context,

            [Parameter()]
            [ValidateRange(0, 1000)]
            [int]$BeforeContext,

            [Parameter()]
            [ValidateRange(0, 1000)]
            [int]$AfterContext,

            [Parameter()]
            [switch]$Count,

            [Parameter()]
            [switch]$FilesOnly,

            [Parameter()]
            [string[]]$RipgrepArgument
        )

        if ($Count -and $FilesOnly) {
            throw 'The -Count and -FilesOnly options cannot be used together.'
        }

        $Executable = Get-Command -Name 'rg' `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if (-not $Executable) {
            Write-Error 'Ripgrep (rg) is no longer available.'
            return
        }

        $Arguments = [System.Collections.Generic.List[string]]::new()

        # Search behavior

        if ($IgnoreCase) {
            $Arguments.Add('--ignore-case')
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

        if ($Follow) {
            $Arguments.Add('--follow')
        }

        if ($NoIgnore) {
            $Arguments.Add('--no-ignore')
        }

        # Output options

        if ($Count) {
            $Arguments.Add('--count')
        }

        if ($FilesOnly) {
            $Arguments.Add('--files-with-matches')
        }

        # Context options

        if ($PSBoundParameters.ContainsKey('Context')) {
            $Arguments.Add('--context')
            $Arguments.Add(
                $Context.ToString(
                    [System.Globalization.CultureInfo]::InvariantCulture
                )
            )
        }

        if ($PSBoundParameters.ContainsKey('BeforeContext')) {
            $Arguments.Add('--before-context')
            $Arguments.Add(
                $BeforeContext.ToString(
                    [System.Globalization.CultureInfo]::InvariantCulture
                )
            )
        }

        if ($PSBoundParameters.ContainsKey('AfterContext')) {
            $Arguments.Add('--after-context')
            $Arguments.Add(
                $AfterContext.ToString(
                    [System.Globalization.CultureInfo]::InvariantCulture
                )
            )
        }

        # File filtering

        foreach ($GlobPattern in $Glob) {
            $Arguments.Add('--glob')
            $Arguments.Add($GlobPattern)
        }

        foreach ($FileType in $Type) {
            $Arguments.Add('--type')
            $Arguments.Add($FileType)
        }

        # Additional ripgrep arguments

        foreach ($Argument in $RipgrepArgument) {
            $Arguments.Add($Argument)
        }

        # Separate options from the search pattern.

        $Arguments.Add('--')
        $Arguments.Add($Pattern)

        # Search paths

        foreach ($SearchPath in $Path) {
            $Arguments.Add($SearchPath)
        }

        # Convert the argument list before splatting.

        $NativeArguments = $Arguments.ToArray()
        $ExecutablePath = $Executable.Path

        & $ExecutablePath @NativeArguments
    }
}

# ============================================================
# Search Files
# ============================================================

if (-not (Get-Command -Name 'Search-TextFiles' -ErrorAction SilentlyContinue)) {
    function Search-TextFiles {
        <#
        .SYNOPSIS
            Lists files containing matching text.

        .DESCRIPTION
            Uses ripgrep's files-with-matches output to return
            filenames instead of matching lines.

        .PARAMETER Pattern
            Text or regular expression to search for.

        .PARAMETER Path
            File or directory to search.

        .PARAMETER IgnoreCase
            Performs case-insensitive searches.

        .PARAMETER FixedStrings
            Treats the pattern as literal text.

        .PARAMETER Hidden
            Includes hidden files and directories.

        .PARAMETER Glob
            Includes or excludes files using glob patterns.

        .PARAMETER Type
            Restricts the search to a ripgrep file type.

        .EXAMPLE
            Search-TextFiles 'TODO'

        .EXAMPLE
            Search-TextFiles 'function' -Path ./profile -Type ps1
        #>

        [CmdletBinding()]
        param(
            [Parameter(Mandatory, Position = 0)]
            [ValidateNotNullOrEmpty()]
            [string]$Pattern,

            [Parameter(Position = 1)]
            [string[]]$Path = @('.'),

            [Parameter()]
            [switch]$IgnoreCase,

            [Parameter()]
            [switch]$FixedStrings,

            [Parameter()]
            [switch]$Hidden,

            [Parameter()]
            [string[]]$Glob,

            [Parameter()]
            [string[]]$Type
        )

        $Executable = Get-Command -Name 'rg' `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if (-not $Executable) {
            Write-Error 'Ripgrep (rg) is no longer available.'
            return
        }

        $Arguments = [System.Collections.Generic.List[string]]::new()

        # Output mode

        $Arguments.Add('--files-with-matches')

        # Search behavior

        if ($IgnoreCase) {
            $Arguments.Add('--ignore-case')
        }

        if ($FixedStrings) {
            $Arguments.Add('--fixed-strings')
        }

        if ($Hidden) {
            $Arguments.Add('--hidden')
        }

        # File filtering

        foreach ($GlobPattern in $Glob) {
            $Arguments.Add('--glob')
            $Arguments.Add($GlobPattern)
        }

        foreach ($FileType in $Type) {
            $Arguments.Add('--type')
            $Arguments.Add($FileType)
        }

        # Separate options from the search pattern.

        $Arguments.Add('--')
        $Arguments.Add($Pattern)

        # Search paths

        foreach ($SearchPath in $Path) {
            $Arguments.Add($SearchPath)
        }

        # Convert the argument list before splatting.

        $NativeArguments = $Arguments.ToArray()
        $ExecutablePath = $Executable.Path

        & $ExecutablePath @NativeArguments
    }
}

# ============================================================
# Cleanup
# ============================================================

Remove-Variable -Name RipgrepCommand -ErrorAction SilentlyContinue
