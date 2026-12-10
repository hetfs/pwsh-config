#Requires -Version 7.0

<#
.SYNOPSIS
    Configures optional fzf integration and fuzzy selection helpers.

.DESCRIPTION
    Provides interactive fuzzy selection for files, directories, text search,
    command history, and arbitrary string collections.

    Uses fd (or fdfind), ripgrep, or a PowerShell fallback for file discovery.

    This module is portable across Windows, Linux, and macOS. It does not
    install tools, modify persistent settings, or replace existing commands.

    Commands:
        Select-Fuzzy          Pick from piped strings.
        Find-FileFuzzy        Pick a file under a directory.
        Find-DirectoryFuzzy   Pick a directory under a directory.
        Search-ContentFuzzy   Pick from ripgrep matches.
        Find-HistoryFuzzy     Pick from command history, newest first.

.NOTES
    Load order: module 15 of the shared profile runtime.

    Dot-source this file from the top-level profile. Do not dot-source it
    inside a function or child scope.

    Dependencies:
        - fzf: required by all public commands.
        - fd or fdfind: optional file and directory discovery.
        - rg: optional file discovery; required by Search-ContentFuzzy.
        - PSReadLine: optional persisted command history.

    Commands require an interactive session and non-redirected stdin.
    Redirecting output is supported.

    File and directory results are relative to the current location.
    fd and rg honor their ignore rules. The PowerShell fallback does not
    reproduce all ignore-file behavior, but always excludes .git directories.

    fzf exit codes:
        0   Selection made.
        1   No match.
        130 Cancelled.

    When fzf runs, $LASTEXITCODE reflects its exit code.

    FZF_DEFAULT_OPTS is honored. -FzfArgument values are appended last.

    Native command encoding follows PowerShell's native argument and
    encoding settings. Configure $OutputEncoding and [Console]::OutputEncoding
    as UTF-8 in your profile when required for non-ASCII Windows input.
#>

# ---------------------------------------------------------------------------
# Diagnostics integration
# ---------------------------------------------------------------------------

# Use the diagnostics function from 00-core.ps1 when available.
# Do not create a global diagnostics function or shim.

$PwshConfigFzfDiagnosticCommand = Get-Command `
    -Name 'Write-PwshConfigDiagnostic' `
    -CommandType Function `
    -ErrorAction SilentlyContinue |
    Select-Object -First 1

$PwshConfigFzfDiagnostic = {
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Loaded', 'Skipped', 'Warning', 'Error', 'Info')]
        [string]$Status,

        [Parameter()]
        [AllowEmptyString()]
        [string]$Message = ''
    )

    if ($PwshConfigFzfDiagnosticCommand) {
        Write-PwshConfigDiagnostic `
            -Module '15-fzf' `
            -Status $Status `
            -Message $Message

        return
    }

    $Prefix = "pwsh-config [15-fzf] $Status"

    if ([string]::IsNullOrWhiteSpace($Message)) {
        Write-Verbose $Prefix
    }
    else {
        Write-Verbose "$Prefix : $Message"
    }
}.GetNewClosure()

# ---------------------------------------------------------------------------
# Internal helpers
# ---------------------------------------------------------------------------

# These names are deliberately namespaced. They are implementation details
# and are not intended as public commands.

function Get-PwshConfigFzfCommand {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    $Command = Get-Command `
        -Name 'fzf' `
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

function Test-PwshConfigFzfAvailable {
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    return $null -ne (Get-PwshConfigFzfCommand)
}

function Assert-PwshConfigFzf {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    $FzfPath = Get-PwshConfigFzfCommand

    if (-not $FzfPath) {
        throw 'fzf was not found. Install fzf and ensure it is available in PATH.'
    }

    return $FzfPath
}

function Assert-PwshConfigFzfTerminal {
    [CmdletBinding()]
    param()

    if (-not [Environment]::UserInteractive) {
        throw 'fzf commands require a user-interactive session.'
    }

    if ([Console]::IsInputRedirected) {
        throw 'fzf commands require an interactive terminal on stdin. Redirected input is not supported.'
    }
}

function Expand-PwshConfigFzfPath {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path
    )

    if ($Path -eq '~') {
        return $HOME
    }

    if ($Path.StartsWith('~/') -or $Path.StartsWith('~\')) {
        return $HOME + $Path.Substring(1)
    }

    return $Path
}

function Get-PwshConfigFzfRoot {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path
    )

    if ($PWD.Provider.Name -ne 'FileSystem') {
        throw 'fzf file pickers must be run from a file system location.'
    }

    $ExpandedPath = Expand-PwshConfigFzfPath -Path $Path

    try {
        $ResolvedPath = Resolve-Path `
            -LiteralPath $ExpandedPath `
            -ErrorAction Stop
    }
    catch {
        throw "Could not resolve directory '$Path': $($_.Exception.Message)"
    }

    if (
        $ResolvedPath.Provider.Name -ne 'FileSystem' -or
        -not (
            Test-Path `
                -LiteralPath $ResolvedPath.ProviderPath `
                -PathType Container
        )
    ) {
        throw "Path is not an existing file system directory: $Path"
    }

    return $ResolvedPath.ProviderPath
}

function Get-PwshConfigFzfApplication {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string[]]$Name
    )

    foreach ($CommandName in $Name) {
        $Command = Get-Command `
            -Name $CommandName `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($null -eq $Command) {
            continue
        }

        if (-not [string]::IsNullOrWhiteSpace($Command.Source)) {
            return $Command.Source
        }

        if (-not [string]::IsNullOrWhiteSpace($Command.Definition)) {
            return $Command.Definition
        }
    }

    return $null
}

function Get-PwshConfigFzfFdPath {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    return Get-PwshConfigFzfApplication -Name @('fd', 'fdfind')
}

function Get-PwshConfigFzfRipgrepPath {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    return Get-PwshConfigFzfApplication -Name @('rg')
}

function Get-PwshConfigFzfArguments {
    [CmdletBinding()]
    [OutputType([string[]])]
    param(
        [Parameter()]
        [string]$Prompt = 'Select> ',

        [Parameter()]
        [AllowEmptyString()]
        [string]$Query,

        [Parameter()]
        [switch]$Multi,

        [Parameter()]
        [AllowEmptyCollection()]
        [string[]]$FzfArgument = @()
    )

    $Arguments = [System.Collections.Generic.List[string]]::new()

    $Arguments.Add('--height=40%')
    $Arguments.Add('--layout=reverse')
    $Arguments.Add('--border')
    $Arguments.Add('--ansi')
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

function Invoke-PwshConfigFzfDiscovery {
    <#
    .SYNOPSIS
        Runs a discovery executable and returns its output and exit code.

    .DESCRIPTION
        Native stderr remains visible. PowerShell's native-command preference
        is disabled locally so a non-zero native exit code can be handled
        explicitly by the caller.
    #>
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Executable,

        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [string[]]$ArgumentList
    )

    $PSNativeCommandUseErrorActionPreference = $false

    $Output = @(& $Executable @ArgumentList)
    $ExitCode = $LASTEXITCODE

    return [pscustomobject]@{
        Output   = $Output
        ExitCode = $ExitCode
    }
}

function ConvertTo-PwshConfigFzfRelativePath {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string]$Base,

        [Parameter(Mandatory)]
        [string]$Target
    )

    $RelativePath = [System.IO.Path]::GetRelativePath($Base, $Target)

    if ($RelativePath -eq '.') {
        return '.'
    }

    return $RelativePath
}

function Get-PwshConfigFzfFileList {
    [CmdletBinding()]
    [OutputType([string[]])]
    param(
        [Parameter(Mandatory)]
        [string]$Root
    )

    $Base = $PWD.ProviderPath
    $FdPath = Get-PwshConfigFzfFdPath

    if ($FdPath) {
        $FdArguments = @(
            '--type', 'f',
            '--hidden',
            '--exclude', '.git',
            '--color', 'never',
            '--absolute-path',
            '.',
            $Root
        )

        $Result = Invoke-PwshConfigFzfDiscovery `
            -Executable $FdPath `
            -ArgumentList $FdArguments

        if ($Result.ExitCode -gt 1) {
            throw "fd file discovery failed with exit code $($Result.ExitCode)."
        }

        foreach ($Item in $Result.Output) {
            if (-not [string]::IsNullOrWhiteSpace([string]$Item)) {
                ConvertTo-PwshConfigFzfRelativePath `
                    -Base $Base `
                    -Target ([string]$Item)
            }
        }

        return
    }

    $RgPath = Get-PwshConfigFzfRipgrepPath

    if ($RgPath) {
        $RgArguments = @(
            '--files',
            '--hidden',
            '--glob', '!.git',
            '--color', 'never',
            '--',
            $Root
        )

        $Result = Invoke-PwshConfigFzfDiscovery `
            -Executable $RgPath `
            -ArgumentList $RgArguments

        if ($Result.ExitCode -gt 1) {
            throw "ripgrep file discovery failed with exit code $($Result.ExitCode)."
        }

        foreach ($Item in $Result.Output) {
            if (-not [string]::IsNullOrWhiteSpace([string]$Item)) {
                $Target = [string]$Item

                if (-not [System.IO.Path]::IsPathRooted($Target)) {
                    $Target = Join-Path -Path $Root -ChildPath $Target
                }

                ConvertTo-PwshConfigFzfRelativePath `
                    -Base $Base `
                    -Target $Target
            }
        }

        return
    }

    Get-ChildItem `
        -LiteralPath $Root `
        -File `
        -Recurse `
        -Force `
        -ErrorAction Stop |
        ForEach-Object {
            $RelativeToRoot = [System.IO.Path]::GetRelativePath(
                $Root,
                $_.FullName
            )

            if (($RelativeToRoot -split '[\\/]') -notcontains '.git') {
                ConvertTo-PwshConfigFzfRelativePath `
                    -Base $Base `
                    -Target $_.FullName
            }
        }
}

function Get-PwshConfigFzfDirectoryList {
    [CmdletBinding()]
    [OutputType([string[]])]
    param(
        [Parameter(Mandatory)]
        [string]$Root
    )

    $Base = $PWD.ProviderPath
    $FdPath = Get-PwshConfigFzfFdPath

    if ($FdPath) {
        $FdArguments = @(
            '--type', 'd',
            '--hidden',
            '--exclude', '.git',
            '--color', 'never',
            '--absolute-path',
            '.',
            $Root
        )

        $Result = Invoke-PwshConfigFzfDiscovery `
            -Executable $FdPath `
            -ArgumentList $FdArguments

        if ($Result.ExitCode -gt 1) {
            throw "fd directory discovery failed with exit code $($Result.ExitCode)."
        }

        foreach ($Item in $Result.Output) {
            if (-not [string]::IsNullOrWhiteSpace([string]$Item)) {
                $RelativePath = ConvertTo-PwshConfigFzfRelativePath `
                    -Base $Base `
                    -Target ([string]$Item)

                $RelativePath.TrimEnd([char[]]@('/', '\'))
            }
        }

        return
    }

    Get-ChildItem `
        -LiteralPath $Root `
        -Directory `
        -Recurse `
        -Force `
        -ErrorAction Stop |
        ForEach-Object {
            $RelativeToRoot = [System.IO.Path]::GetRelativePath(
                $Root,
                $_.FullName
            )

            if (($RelativeToRoot -split '[\\/]') -notcontains '.git') {
                $RelativePath = ConvertTo-PwshConfigFzfRelativePath `
                    -Base $Base `
                    -Target $_.FullName

                $RelativePath.TrimEnd([char[]]@('/', '\'))
            }
        }
}

function Get-PwshConfigFzfHistory {
    [CmdletBinding()]
    [OutputType([string[]])]
    param()

    $Entries = @()
    $HistoryPath = $null
    $UseSessionHistory = $true

    $ReadLineCommand = Get-Command `
        -Name 'Get-PSReadLineOption' `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    if ($ReadLineCommand) {
        try {
            $HistoryPath = (
                Get-PSReadLineOption -ErrorAction Stop
            ).HistorySavePath

            if (
                -not [string]::IsNullOrWhiteSpace($HistoryPath) -and
                (Test-Path -LiteralPath $HistoryPath -PathType Leaf)
            ) {
                $Entries = @(
                    Get-Content -LiteralPath $HistoryPath -ErrorAction Stop
                )

                [array]::Reverse($Entries)
                $UseSessionHistory = $false
            }
        }
        catch {
            Write-Verbose (
                'Could not read PSReadLine history. ' +
                "Using session history instead: $($_.Exception.Message)"
            )
        }
    }

    if ($UseSessionHistory) {
        $Entries = @(
            Get-History |
                Sort-Object -Property Id -Descending |
                ForEach-Object { $_.CommandLine }
        )
    }

    $Seen = [System.Collections.Generic.HashSet[string]]::new(
        [System.StringComparer]::Ordinal
    )

    foreach ($Entry in $Entries) {
        if (
            -not [string]::IsNullOrWhiteSpace([string]$Entry) -and
            $Seen.Add([string]$Entry)
        ) {
            [string]$Entry
        }
    }
}

# ---------------------------------------------------------------------------
# Public command registration
# ---------------------------------------------------------------------------

# Native executables do not reserve a PowerShell command name. Aliases,
# functions, and cmdlets do. A function containing this module's marker can
# be replaced when the profile is re-sourced.

$FzfMarker = 'pwsh-config:15-fzf'
$FzfSkipped = [System.Collections.Generic.List[string]]::new()

$FzfNameFree = {
    param(
        [Parameter(Mandatory)]
        [string]$CommandName
    )

    $Existing = Get-Command `
        -Name $CommandName `
        -CommandType Alias, Function, Cmdlet `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    if (-not $Existing) {
        return $true
    }

    if (
        $Existing.CommandType -eq 'Function' -and
        ([string]$Existing.Definition).Contains($FzfMarker)
    ) {
        return $true
    }

    return $false
}.GetNewClosure()

# ---------------------------------------------------------------------------
# Select-Fuzzy
# ---------------------------------------------------------------------------

if (& $FzfNameFree 'Select-Fuzzy') {
    function Select-Fuzzy {
        <#
        .SYNOPSIS
            Interactively selects one or more strings from pipeline input.
        #>
        # pwsh-config:15-fzf
        [CmdletBinding()]
        param(
            [Parameter(ValueFromPipeline)]
            [AllowEmptyString()]
            [string[]]$InputString,

            [Parameter()]
            [AllowEmptyString()]
            [string]$Query,

            [Parameter()]
            [string]$Prompt = 'Select> ',

            [Parameter()]
            [switch]$Multi,

            [Parameter()]
            [AllowEmptyCollection()]
            [string[]]$FzfArgument = @()
        )

        begin {
            $Items = [System.Collections.Generic.List[string]]::new()
        }

        process {
            foreach ($Item in $InputString) {
                if ($null -ne $Item) {
                    $Items.Add($Item)
                }
            }
        }

        end {
            if ($Items.Count -eq 0) {
                return
            }

            Assert-PwshConfigFzfTerminal
            $FzfPath = Assert-PwshConfigFzf

            $FzfArguments = Get-PwshConfigFzfArguments `
                -Prompt $Prompt `
                -Query $Query `
                -Multi:$Multi `
                -FzfArgument $FzfArgument

            $PSNativeCommandUseErrorActionPreference = $false
            $Items.ToArray() | & $FzfPath @FzfArguments
        }
    }
}
else {
    $FzfSkipped.Add('Select-Fuzzy')
}

# ---------------------------------------------------------------------------
# Find-FileFuzzy
# ---------------------------------------------------------------------------

if (& $FzfNameFree 'Find-FileFuzzy') {
    function Find-FileFuzzy {
        <#
        .SYNOPSIS
            Interactively selects a file under a directory.
        #>
        # pwsh-config:15-fzf
        [CmdletBinding()]
        param(
            [Parameter()]
            [ValidateNotNullOrEmpty()]
            [string]$Path = '.',

            [Parameter()]
            [AllowEmptyString()]
            [string]$Query,

            [Parameter()]
            [switch]$Multi,

            [Parameter()]
            [AllowEmptyCollection()]
            [string[]]$FzfArgument = @()
        )

        $Root = Get-PwshConfigFzfRoot -Path $Path

        Assert-PwshConfigFzfTerminal
        $FzfPath = Assert-PwshConfigFzf

        $Files = @(Get-PwshConfigFzfFileList -Root $Root)

        if ($Files.Count -eq 0) {
            Write-Verbose "No files found under '$Path'."
            return
        }

        $FzfArguments = Get-PwshConfigFzfArguments `
            -Prompt 'Files> ' `
            -Query $Query `
            -Multi:$Multi `
            -FzfArgument $FzfArgument

        $PSNativeCommandUseErrorActionPreference = $false
        $Files | & $FzfPath @FzfArguments
    }
}
else {
    $FzfSkipped.Add('Find-FileFuzzy')
}

# ---------------------------------------------------------------------------
# Find-DirectoryFuzzy
# ---------------------------------------------------------------------------

if (& $FzfNameFree 'Find-DirectoryFuzzy') {
    function Find-DirectoryFuzzy {
        <#
        .SYNOPSIS
            Interactively selects a directory under a directory.
        #>
        # pwsh-config:15-fzf
        [CmdletBinding()]
        param(
            [Parameter()]
            [ValidateNotNullOrEmpty()]
            [string]$Path = '.',

            [Parameter()]
            [AllowEmptyString()]
            [string]$Query,

            [Parameter()]
            [switch]$Multi,

            [Parameter()]
            [AllowEmptyCollection()]
            [string[]]$FzfArgument = @()
        )

        $Root = Get-PwshConfigFzfRoot -Path $Path

        Assert-PwshConfigFzfTerminal
        $FzfPath = Assert-PwshConfigFzf

        $Directories = @(Get-PwshConfigFzfDirectoryList -Root $Root)

        if ($Directories.Count -eq 0) {
            Write-Verbose "No directories found under '$Path'."
            return
        }

        $FzfArguments = Get-PwshConfigFzfArguments `
            -Prompt 'Directories> ' `
            -Query $Query `
            -Multi:$Multi `
            -FzfArgument $FzfArgument

        $PSNativeCommandUseErrorActionPreference = $false
        $Directories | & $FzfPath @FzfArguments
    }
}
else {
    $FzfSkipped.Add('Find-DirectoryFuzzy')
}

# ---------------------------------------------------------------------------
# Search-ContentFuzzy
# ---------------------------------------------------------------------------

if (& $FzfNameFree 'Search-ContentFuzzy') {
    function Search-ContentFuzzy {
        <#
        .SYNOPSIS
            Interactively selects from ripgrep search results.
        #>
        # pwsh-config:15-fzf
        [CmdletBinding()]
        param(
            [Parameter(Mandatory, Position = 0)]
            [ValidateNotNullOrEmpty()]
            [string]$Pattern,

            [Parameter(Position = 1)]
            [ValidateNotNullOrEmpty()]
            [string[]]$Path = @('.'),

            [Parameter()]
            [switch]$IgnoreCase,

            [Parameter()]
            [switch]$SmartCase,

            [Parameter()]
            [switch]$FixedStrings,

            [Parameter()]
            [AllowEmptyCollection()]
            [string[]]$Glob = @(),

            [Parameter()]
            [AllowEmptyCollection()]
            [string[]]$RipgrepArgument = @(),

            [Parameter()]
            [AllowEmptyString()]
            [string]$Query,

            [Parameter()]
            [switch]$Multi,

            [Parameter()]
            [AllowEmptyCollection()]
            [string[]]$FzfArgument = @()
        )

        if ($IgnoreCase -and $SmartCase) {
            throw 'The -IgnoreCase and -SmartCase options cannot be used together.'
        }

        if ($RipgrepArgument -contains '--') {
            throw 'Do not pass "--" via -RipgrepArgument. The module inserts the end-of-options separator.'
        }

        Assert-PwshConfigFzfTerminal
        $FzfPath = Assert-PwshConfigFzf

        $RgPath = Get-PwshConfigFzfRipgrepPath

        if (-not $RgPath) {
            throw 'Search-ContentFuzzy requires ripgrep (rg). Install ripgrep and ensure it is available in PATH.'
        }

        $RgArguments = [System.Collections.Generic.List[string]]::new()

        $RgArguments.Add('--line-number')
        $RgArguments.Add('--column')
        $RgArguments.Add('--with-filename')
        $RgArguments.Add('--no-heading')
        $RgArguments.Add('--color=never')
        $RgArguments.Add('--hidden')

        if ($IgnoreCase) {
            $RgArguments.Add('--ignore-case')
        }

        if ($SmartCase) {
            $RgArguments.Add('--smart-case')
        }

        if ($FixedStrings) {
            $RgArguments.Add('--fixed-strings')
        }

        foreach ($GlobPattern in $Glob) {
            if ([string]::IsNullOrWhiteSpace($GlobPattern)) {
                continue
            }

            $RgArguments.Add('--glob')
            $RgArguments.Add($GlobPattern)
        }

        foreach ($Extra in $RipgrepArgument) {
            if (-not [string]::IsNullOrWhiteSpace($Extra)) {
                $RgArguments.Add($Extra)
            }
        }

        # Apply this exclusion after caller-supplied arguments so the .git
        # exclusion remains in effect.
        $RgArguments.Add('--glob')
        $RgArguments.Add('!.git')

        $RgArguments.Add('--')
        $RgArguments.Add($Pattern)

        foreach ($SearchPath in $Path) {
            $ExpandedPath = Expand-PwshConfigFzfPath -Path $SearchPath
            $RgArguments.Add($ExpandedPath)
        }

        $PSNativeCommandUseErrorActionPreference = $false

        # PowerShell splatting requires a variable, not an expression.
        $RgArgumentArray = $RgArguments.ToArray()
        $ResultLines = @(& $RgPath @RgArgumentArray)
        $RgExitCode = $LASTEXITCODE

        if ($RgExitCode -gt 1 -and $ResultLines.Count -eq 0) {
            throw "ripgrep failed with exit code $RgExitCode."
        }

        if ($ResultLines.Count -eq 0) {
            Write-Verbose 'No matches found.'
            return
        }

        if ($RgExitCode -gt 1) {
            Write-Warning "ripgrep returned partial results with exit code $RgExitCode."
        }

        $FzfArguments = Get-PwshConfigFzfArguments `
            -Prompt 'Search> ' `
            -Query $Query `
            -Multi:$Multi `
            -FzfArgument $FzfArgument

        $ResultLines | & $FzfPath @FzfArguments
    }
}
else {
    $FzfSkipped.Add('Search-ContentFuzzy')
}

# ---------------------------------------------------------------------------
# Find-HistoryFuzzy
# ---------------------------------------------------------------------------

if (& $FzfNameFree 'Find-HistoryFuzzy') {
    function Find-HistoryFuzzy {
        <#
        .SYNOPSIS
            Interactively selects from command history, newest first.
        #>
        # pwsh-config:15-fzf
        [CmdletBinding()]
        param(
            [Parameter()]
            [AllowEmptyString()]
            [string]$Query,

            [Parameter()]
            [switch]$Multi,

            [Parameter()]
            [AllowEmptyCollection()]
            [string[]]$FzfArgument = @()
        )

        Assert-PwshConfigFzfTerminal
        $FzfPath = Assert-PwshConfigFzf

        $Entries = @(Get-PwshConfigFzfHistory)

        if ($Entries.Count -eq 0) {
            Write-Verbose 'No command history found.'
            return
        }

        $HistoryArguments = @('--no-sort') + $FzfArgument

        $FzfArguments = Get-PwshConfigFzfArguments `
            -Prompt 'History> ' `
            -Query $Query `
            -Multi:$Multi `
            -FzfArgument $HistoryArguments

        $PSNativeCommandUseErrorActionPreference = $false
        $Entries | & $FzfPath @FzfArguments
    }
}
else {
    $FzfSkipped.Add('Find-HistoryFuzzy')
}

# ---------------------------------------------------------------------------
# Diagnostics
# ---------------------------------------------------------------------------

if ($FzfSkipped.Count -gt 0) {
    & $PwshConfigFzfDiagnostic 'Info' (
        'Not registered because the command name is already in use: ' +
        ($FzfSkipped -join ', ')
    )
}

& $PwshConfigFzfDiagnostic 'Loaded' 'fzf integration registered.'

# ---------------------------------------------------------------------------
# Cleanup
# ---------------------------------------------------------------------------

# Public commands and namespaced helper functions remain available.
# The diagnostic closure retains its captured reference after cleanup.

Remove-Variable -Name @(
    'FzfMarker'
    'FzfSkipped'
    'FzfNameFree'
    'PwshConfigFzfDiagnosticCommand'
    'PwshConfigFzfDiagnostic'
) -ErrorAction SilentlyContinue
