#Requires -Version 7.0

<#
.SYNOPSIS
    Configures optional fzf integration and fuzzy selection helpers.

.DESCRIPTION
    Provides interactive fuzzy selection for files, directories, text search,
    command history, and arbitrary string collections.

    Uses fd or ripgrep for file discovery when available, with a PowerShell
    fallback when neither tool is installed.

    This module is optional and portable across Windows, Linux, and macOS.
    It does not install tools, modify persistent settings, or replace existing
    commands.

.NOTES
    Requires fzf for interactive selection.
    File and directory discovery requires fd, ripgrep, or PowerShell.
    Interactive functions require a terminal.
#>

# ---------------------------------------------------------------------------
# Detect fzf
# ---------------------------------------------------------------------------

$FzfCommand = Get-Command -Name 'fzf' -CommandType Application -ErrorAction SilentlyContinue |
    Select-Object -First 1

if (-not $FzfCommand) {
    Write-Verbose 'fzf is not installed. Skipping fzf integration.'
    return
}

$script:PwshConfigFzfPath = $FzfCommand.Path

# ---------------------------------------------------------------------------
# Internal helpers
# ---------------------------------------------------------------------------

function Get-PwshConfigFzfArguments {
    [CmdletBinding()]
    param(
        [string]$Prompt = 'Select> ',
        [string]$Query,
        [switch]$Multi,
        [string[]]$FzfArgument = @()
    )

    $Arguments = [System.Collections.Generic.List[string]]::new()

    $Arguments.Add('--height=40%')
    $Arguments.Add('--layout=reverse')
    $Arguments.Add('--border')
    $Arguments.Add("--prompt=$Prompt")

    if ($Multi) {
        $Arguments.Add('--multi')
    }

    if (-not [string]::IsNullOrEmpty($Query)) {
        $Arguments.Add("--query=$Query")
    }

    foreach ($Argument in $FzfArgument) {
        if (-not [string]::IsNullOrWhiteSpace($Argument)) {
            $Arguments.Add($Argument)
        }
    }

    return $Arguments.ToArray()
}

# ---------------------------------------------------------------------------
# Select-Fuzzy
# ---------------------------------------------------------------------------

if (-not (Get-Command -Name 'Select-Fuzzy' -ErrorAction SilentlyContinue)) {
    function Select-Fuzzy {
        <#
        .SYNOPSIS
            Interactively selects one or more strings using fzf.
        #>

        [CmdletBinding()]
        param(
            [Parameter(ValueFromPipeline, ValueFromPipelineByPropertyName)]
            [AllowEmptyString()]
            [string[]]$InputObject,

            [string]$Query,

            [string]$Prompt = 'Select> ',

            [switch]$Multi,

            [string[]]$FzfArgument = @()
        )

        begin {
            $Items = [System.Collections.Generic.List[string]]::new()
        }

        process {
            foreach ($Item in $InputObject) {
                if ($null -ne $Item) {
                    $Items.Add($Item)
                }
            }
        }

        end {
            if ($Items.Count -eq 0) {
                return
            }

            $Arguments = Get-PwshConfigFzfArguments `
                -Prompt $Prompt `
                -Query $Query `
                -Multi:$Multi `
                -FzfArgument $FzfArgument

            $NativeArguments = @($Arguments)

            $Items.ToArray() | & $script:PwshConfigFzfPath @NativeArguments
        }
    }
}

# ---------------------------------------------------------------------------
# Find-FileFuzzy
# ---------------------------------------------------------------------------

if (-not (Get-Command -Name 'Find-FileFuzzy' -ErrorAction SilentlyContinue)) {
    function Find-FileFuzzy {
        <#
        .SYNOPSIS
            Finds files interactively using fzf.
        #>

        [CmdletBinding()]
        param(
            [string]$Path = '.',

            [string]$Query,

            [switch]$Multi,

            [string[]]$FzfArgument = @()
        )

        if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
            Write-Error "Directory does not exist: $Path"
            return
        }

        $Arguments = Get-PwshConfigFzfArguments `
            -Prompt 'Files> ' `
            -Query $Query `
            -Multi:$Multi `
            -FzfArgument $FzfArgument

        $NativeArguments = @($Arguments)

        $FdCommand = Get-Command -Name 'fd' -CommandType Application -ErrorAction SilentlyContinue |
            Select-Object -First 1

        $RgCommand = Get-Command -Name 'rg' -CommandType Application -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($FdCommand) {
            $FdArguments = @(
                '--type', 'f',
                '--hidden',
                '--exclude', '.git',
                '--color', 'never',
                '.',
                $Path
            )

            & $FdCommand.Path @FdArguments |
                & $script:PwshConfigFzfPath @NativeArguments

            return
        }

        if ($RgCommand) {
            $RgArguments = @(
                '--files',
                '--hidden',
                '--glob', '!.git',
                '--color', 'never',
                '--',
                $Path
            )

            & $RgCommand.Path @RgArguments |
                & $script:PwshConfigFzfPath @NativeArguments

            return
        }

        Get-ChildItem -LiteralPath $Path -File -Recurse -Force -ErrorAction SilentlyContinue |
            Where-Object {
                $_.FullName -notmatch '(^|[\\/])\.git([\\/]|$)'
            } |
            ForEach-Object {
                $_.FullName
            } |
            & $script:PwshConfigFzfPath @NativeArguments
    }
}

# ---------------------------------------------------------------------------
# Find-DirectoryFuzzy
# ---------------------------------------------------------------------------

if (-not (Get-Command -Name 'Find-DirectoryFuzzy' -ErrorAction SilentlyContinue)) {
    function Find-DirectoryFuzzy {
        <#
        .SYNOPSIS
            Finds directories interactively using fzf.
        #>

        [CmdletBinding()]
        param(
            [string]$Path = '.',

            [string]$Query,

            [switch]$Multi,

            [string[]]$FzfArgument = @()
        )

        if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
            Write-Error "Directory does not exist: $Path"
            return
        }

        $Arguments = Get-PwshConfigFzfArguments `
            -Prompt 'Directories> ' `
            -Query $Query `
            -Multi:$Multi `
            -FzfArgument $FzfArgument

        $NativeArguments = @($Arguments)

        $FdCommand = Get-Command -Name 'fd' -CommandType Application -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($FdCommand) {
            $FdArguments = @(
                '--type', 'd',
                '--hidden',
                '--exclude', '.git',
                '--color', 'never',
                '.',
                $Path
            )

            & $FdCommand.Path @FdArguments |
                & $script:PwshConfigFzfPath @NativeArguments

            return
        }

        Get-ChildItem -LiteralPath $Path -Directory -Recurse -Force -ErrorAction SilentlyContinue |
            Where-Object {
                $_.FullName -notmatch '(^|[\\/])\.git([\\/]|$)'
            } |
            ForEach-Object {
                $_.FullName
            } |
            & $script:PwshConfigFzfPath @NativeArguments
    }
}

# ---------------------------------------------------------------------------
# Search-ContentFuzzy
# ---------------------------------------------------------------------------

if (-not (Get-Command -Name 'Search-ContentFuzzy' -ErrorAction SilentlyContinue)) {
    function Search-ContentFuzzy {
        <#
        .SYNOPSIS
            Searches file contents and interactively filters the results.
        #>

        [CmdletBinding()]
        param(
            [Parameter(Mandatory, Position = 0)]
            [string]$Pattern,

            [string]$Path = '.',

            [switch]$IgnoreCase,

            [switch]$FixedStrings,

            [string[]]$Glob = @(),

            [string]$Query,

            [switch]$Multi,

            [string[]]$FzfArgument = @()
        )

        $RgCommand = Get-Command -Name 'rg' -CommandType Application -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if (-not $RgCommand) {
            Write-Warning 'Search-ContentFuzzy requires ripgrep (rg).'
            return
        }

        $RgArguments = [System.Collections.Generic.List[string]]::new()

        $RgArguments.Add('--line-number')
        $RgArguments.Add('--column')
        $RgArguments.Add('--color=never')
        $RgArguments.Add('--hidden')
        $RgArguments.Add('--glob')
        $RgArguments.Add('!.git')

        if ($IgnoreCase) {
            $RgArguments.Add('--ignore-case')
        }
        else {
            $RgArguments.Add('--smart-case')
        }

        if ($FixedStrings) {
            $RgArguments.Add('--fixed-strings')
        }

        foreach ($GlobPattern in $Glob) {
            $RgArguments.Add('--glob')
            $RgArguments.Add($GlobPattern)
        }

        $RgArguments.Add('--')
        $RgArguments.Add($Pattern)
        $RgArguments.Add($Path)

        $NativeRgArguments = $RgArguments.ToArray()

        $FzfArguments = Get-PwshConfigFzfArguments `
            -Prompt 'Search> ' `
            -Query $Query `
            -Multi:$Multi `
            -FzfArgument $FzfArgument

        $NativeFzfArguments = @($FzfArguments)

        & $RgCommand.Path @NativeRgArguments |
            & $script:PwshConfigFzfPath @NativeFzfArguments
    }
}

# ---------------------------------------------------------------------------
# Find-HistoryFuzzy
# ---------------------------------------------------------------------------

if (-not (Get-Command -Name 'Find-HistoryFuzzy' -ErrorAction SilentlyContinue)) {
    function Find-HistoryFuzzy {
        <#
        .SYNOPSIS
            Searches PowerShell command history using fzf.
        #>

        [CmdletBinding()]
        param(
            [string]$Query,

            [switch]$Multi,

            [string[]]$FzfArgument = @()
        )

        $HistoryPath = $null

        if (Get-Command -Name 'Get-PSReadLineOption' -ErrorAction SilentlyContinue) {
            try {
                $HistoryPath = (Get-PSReadLineOption).HistorySavePath
            }
            catch {
                Write-Verbose "Could not retrieve the PSReadLine history path: $($_.Exception.Message)"
            }
        }

        $Arguments = Get-PwshConfigFzfArguments `
            -Prompt 'History> ' `
            -Query $Query `
            -Multi:$Multi `
            -FzfArgument (@('--tac') + $FzfArgument)

        $NativeArguments = @($Arguments)

        if (
            $HistoryPath -and
            (Test-Path -LiteralPath $HistoryPath -PathType Leaf)
        ) {
            Get-Content -LiteralPath $HistoryPath -ErrorAction SilentlyContinue |
                Where-Object {
                    -not [string]::IsNullOrWhiteSpace($_)
                } |
                & $script:PwshConfigFzfPath @NativeArguments

            return
        }

        Get-History |
            Sort-Object -Property Id -Descending |
            ForEach-Object {
                $_.CommandLine
            } |
            Where-Object {
                -not [string]::IsNullOrWhiteSpace($_)
            } |
            & $script:PwshConfigFzfPath @NativeArguments
    }
}

# ---------------------------------------------------------------------------
# Cleanup
# ---------------------------------------------------------------------------

Remove-Variable -Name @(
    'FzfCommand',
    'FdCommand',
    'RgCommand',
    'HistoryPath'
) -ErrorAction SilentlyContinue
