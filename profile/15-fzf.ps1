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
# fzf command detection and helper
# ---------------------------------------------------------------------------

if (-not (Get-Command -Name 'Get-PwshConfigFzfCommand' -ErrorAction SilentlyContinue)) {
    function global:Get-PwshConfigFzfCommand {
        [CmdletBinding()]
        param()

        $Command = Get-Command `
            -Name 'fzf' `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($null -ne $Command -and -not [string]::IsNullOrWhiteSpace($Command.Source)) {
            return $Command.Source
        }

        return $null
    }
}

if (-not (Get-Command -Name 'Test-PwshConfigFzfAvailable' -ErrorAction SilentlyContinue)) {
    function global:Test-PwshConfigFzfAvailable {
        [CmdletBinding()]
        param()

        return $null -ne (Get-PwshConfigFzfCommand)
    }
}

if (-not (Get-Command -Name 'Get-PwshConfigFzfArguments' -ErrorAction SilentlyContinue)) {
    function global:Get-PwshConfigFzfArguments {
        [CmdletBinding()]
        param(
            [string] $Prompt = 'Select> ',
            [string] $Query,
            [switch] $Multi,
            [AllowEmptyCollection()]
            [string[]] $FzfArgument = @()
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
}

# ---------------------------------------------------------------------------
# Command registration helper
# ---------------------------------------------------------------------------

function Register-PwshConfigFzfFunction {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string] $Name,

        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [scriptblock] $ScriptBlock
    )

    if (Get-Command -Name $Name -ErrorAction SilentlyContinue) {
        Write-Verbose "Command '$Name' already exists. fzf function was not registered."
        return
    }

    Set-Item -Path "Function:Global:$Name" -Value $ScriptBlock
}

# ---------------------------------------------------------------------------
# Select-Fuzzy
# ---------------------------------------------------------------------------

Register-PwshConfigFzfFunction -Name 'Select-Fuzzy' -ScriptBlock {
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline, ValueFromPipelineByPropertyName)]
        [AllowEmptyString()]
        [string[]] $InputObject,

        [string] $Query,

        [string] $Prompt = 'Select> ',

        [switch] $Multi,

        [AllowEmptyCollection()]
        [string[]] $FzfArgument = @()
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

        $FzfPath = Get-PwshConfigFzfCommand
        if (-not $FzfPath) {
            Write-Warning 'fzf was not found. Install fzf and ensure it is available in PATH.'
            return
        }

        $Arguments = Get-PwshConfigFzfArguments `
            -Prompt $Prompt `
            -Query $Query `
            -Multi:$Multi `
            -FzfArgument $FzfArgument

        $NativeArguments = $Arguments
        $NativeInput = $Items.ToArray()

        $NativeInput | & $FzfPath @NativeArguments
    }
}

# ---------------------------------------------------------------------------
# Find-FileFuzzy
# ---------------------------------------------------------------------------

Register-PwshConfigFzfFunction -Name 'Find-FileFuzzy' -ScriptBlock {
    [CmdletBinding()]
    param(
        [string] $Path = '.',
        [string] $Query,
        [switch] $Multi,
        [AllowEmptyCollection()]
        [string[]] $FzfArgument = @()
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
        Write-Error "Directory does not exist: $Path"
        return
    }

    $FzfPath = Get-PwshConfigFzfCommand
    if (-not $FzfPath) {
        Write-Warning 'fzf was not found. Install fzf and ensure it is available in PATH.'
        return
    }

    $Arguments = Get-PwshConfigFzfArguments `
        -Prompt 'Files> ' `
        -Query $Query `
        -Multi:$Multi `
        -FzfArgument $FzfArgument
    $NativeFzfArguments = $Arguments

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

        & $FdCommand.Source @FdArguments |
            & $FzfPath @NativeFzfArguments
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

        & $RgCommand.Source @RgArguments |
            & $FzfPath @NativeFzfArguments
        return
    }

    Get-ChildItem -LiteralPath $Path -File -Recurse -Force -ErrorAction SilentlyContinue |
        Where-Object {
            $_.FullName -notmatch '(^|[\\/])\.git([\\/]|$)'
        } |
        ForEach-Object {
            $_.FullName
        } |
        & $FzfPath @NativeFzfArguments
}

# ---------------------------------------------------------------------------
# Find-DirectoryFuzzy
# ---------------------------------------------------------------------------

Register-PwshConfigFzfFunction -Name 'Find-DirectoryFuzzy' -ScriptBlock {
    [CmdletBinding()]
    param(
        [string] $Path = '.',
        [string] $Query,
        [switch] $Multi,
        [AllowEmptyCollection()]
        [string[]] $FzfArgument = @()
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
        Write-Error "Directory does not exist: $Path"
        return
    }

    $FzfPath = Get-PwshConfigFzfCommand
    if (-not $FzfPath) {
        Write-Warning 'fzf was not found. Install fzf and ensure it is available in PATH.'
        return
    }

    $Arguments = Get-PwshConfigFzfArguments `
        -Prompt 'Directories> ' `
        -Query $Query `
        -Multi:$Multi `
        -FzfArgument $FzfArgument
    $NativeFzfArguments = $Arguments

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

        & $FdCommand.Source @FdArguments |
            & $FzfPath @NativeFzfArguments
        return
    }

    Get-ChildItem -LiteralPath $Path -Directory -Recurse -Force -ErrorAction SilentlyContinue |
        Where-Object {
            $_.FullName -notmatch '(^|[\\/])\.git([\\/]|$)'
        } |
        ForEach-Object {
            $_.FullName
        } |
        & $FzfPath @NativeFzfArguments
}

# ---------------------------------------------------------------------------
# Search-ContentFuzzy
# ---------------------------------------------------------------------------

Register-PwshConfigFzfFunction -Name 'Search-ContentFuzzy' -ScriptBlock {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0)]
        [ValidateNotNullOrEmpty()]
        [string] $Pattern,

        [string] $Path = '.',
        [switch] $IgnoreCase,
        [switch] $FixedStrings,
        [string[]] $Glob = @(),
        [string] $Query,
        [switch] $Multi,
        [AllowEmptyCollection()]
        [string[]] $FzfArgument = @()
    )

    $FzfPath = Get-PwshConfigFzfCommand
    if (-not $FzfPath) {
        Write-Warning 'fzf was not found. Install fzf and ensure it is available in PATH.'
        return
    }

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
    $NativeFzfArguments = $FzfArguments

    & $RgCommand.Source @NativeRgArguments |
        & $FzfPath @NativeFzfArguments
}

# ---------------------------------------------------------------------------
# Find-HistoryFuzzy
# ---------------------------------------------------------------------------

Register-PwshConfigFzfFunction -Name 'Find-HistoryFuzzy' -ScriptBlock {
    [CmdletBinding()]
    param(
        [string] $Query,
        [switch] $Multi,
        [AllowEmptyCollection()]
        [string[]] $FzfArgument = @()
    )

    $FzfPath = Get-PwshConfigFzfCommand
    if (-not $FzfPath) {
        Write-Warning 'fzf was not found. Install fzf and ensure it is available in PATH.'
        return
    }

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
    $NativeFzfArguments = $Arguments

    if ($HistoryPath -and (Test-Path -LiteralPath $HistoryPath -PathType Leaf)) {
        Get-Content -LiteralPath $HistoryPath -ErrorAction SilentlyContinue |
            Where-Object {
                -not [string]::IsNullOrWhiteSpace($_)
            } |
            & $FzfPath @NativeFzfArguments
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
        & $FzfPath @NativeFzfArguments
}

# ---------------------------------------------------------------------------
# Cleanup registration helper
# ---------------------------------------------------------------------------

Remove-Item `
    -Path 'Function:\Register-PwshConfigFzfFunction' `
    -ErrorAction SilentlyContinue

