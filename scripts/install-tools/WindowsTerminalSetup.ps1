#Requires -Version 7.2

<#
.SYNOPSIS
    Standalone PowerShell profile and Windows Terminal installer.

.DESCRIPTION
    Supports two execution modes.

    Dot-sourced:
        . $PROFILE

        Configures:
        - PSStyle formatting
        - Editor detection
        - PSReadLine

    Executed:
        pwsh -File .\WindowsTerminalSetup.ps1

        Configures:
        - Windows Terminal color schemes
        - Font family and size
        - Profile appearance
        - PowerShell profile -NoLogo argument

    Design principles:
        - PowerShell 7.2+
        - No external dependencies
        - No package installation
        - No PATH modifications
        - No aliases or custom functions in the caller
        - No global strict-mode changes
        - No backup files
        - Atomic settings.json writes
        - Supports Windows Terminal Stable, Preview, Canary,
          and unpackaged installations

    JSONC comments and formatting are not preserved when settings
    are rewritten. The saved JSON is parsed again to verify the write.

.PARAMETER FontName
    Terminal font family.
    Default: JetBrainsMono Nerd Font.

.PARAMETER FontSize
    Font size in points.
    Valid range: 6-72.
    Default: 11.

.PARAMETER ApplyToDefaults
    Apply appearance to profiles.defaults instead of individual
    PowerShell profiles.

.PARAMETER SettingsPath
    Explicit settings.json paths.
    Skips automatic detection.

.PARAMETER SchemeFile
    Path to a Windows Terminal color scheme JSON file.
    Defaults to Catppuccin Mocha Bright.

.PARAMETER SchemeName
    Override the registered color scheme name.

.PARAMETER Force
    Update an existing scheme with the supplied scheme definition.

.PARAMETER Reset
    Remove matching appearance values, the matching color scheme
    definition, and the injected -NoLogo argument.

    Use the same FontName, FontSize, SchemeFile, and SchemeName
    parameters used during installation.

.PARAMETER AllowRunningTerminal
    Allow modification while Windows Terminal is running.
    Windows Terminal may overwrite settings.json when it exits.

.PARAMETER SkipProfile
    Skip profile initialization when dot-sourced.

.PARAMETER SkipTerminal
    Skip Windows Terminal installation.

.EXAMPLE
    . $PROFILE

.EXAMPLE
    pwsh -File .\WindowsTerminalSetup.ps1 -WhatIf

.EXAMPLE
    pwsh -File .\WindowsTerminalSetup.ps1 -ApplyToDefaults

.EXAMPLE
    pwsh -File .\WindowsTerminalSetup.ps1 -SchemeFile .\dracula.json -Force

.EXAMPLE
    pwsh -File .\WindowsTerminalSetup.ps1 -Reset

.EXAMPLE
    pwsh -File .\WindowsTerminalSetup.ps1 -Reset -ApplyToDefaults

.NOTES
    ConfirmImpact is High.
    Automated execution should use -Confirm:$false when appropriate.

    Reset removes a color scheme only when its required values still
    match the supplied scheme definition. Modified schemes are preserved.

    Reset cannot distinguish a user-authored -NoLogo argument placed
    immediately after the executable from an identical argument
    previously injected by this script. Review commandline values
    before resetting profiles with custom launch configurations.

.OUTPUTS
    PSCustomObject:
        Updated
        Skipped
        Failed
        Warnings
        ExitCode
        SchemeName
#>

[CmdletBinding(
    SupportsShouldProcess,
    ConfirmImpact = 'High',
    DefaultParameterSetName = 'Install'
)]
param(
    [Parameter(ParameterSetName = 'Install')]
    [ValidateNotNullOrEmpty()]
    [ArgumentCompleter({
        param($CommandName, $ParameterName, $WordToComplete)

        try {
            Add-Type -AssemblyName System.Drawing -ErrorAction Stop

            [System.Drawing.Text.InstalledFontCollection]::new().Families.Name |
                Where-Object { $_ -like "$WordToComplete*" } |
                Sort-Object
        }
        catch {
            # Font completion is optional.
        }
    })]
    [string]$FontName = 'JetBrainsMono Nerd Font',

    [Parameter(ParameterSetName = 'Install')]
    [ValidateRange(6, 72)]
    [double]$FontSize = 11,

    [Parameter(ParameterSetName = 'Install')]
    [switch]$ApplyToDefaults,

    [Parameter(ParameterSetName = 'Install')]
    [string[]]$SettingsPath,

    [Parameter(ParameterSetName = 'Install')]
    [string]$SchemeFile,

    [Parameter(ParameterSetName = 'Install')]
    [string]$SchemeName,

    [Parameter(ParameterSetName = 'Install')]
    [switch]$Force,

    [Parameter(ParameterSetName = 'Install')]
    [switch]$Reset,

    [Parameter(ParameterSetName = 'Install')]
    [switch]$AllowRunningTerminal,

    [switch]$SkipProfile,

    [switch]$SkipTerminal
)

# ============================================================
# Invocation detection
# ============================================================

# Dot-sourcing is the installation signal.
# Do not infer dot-sourcing from the script path alone:
# pwsh -File can execute a file that happens to be $PROFILE.

$script:IsDotSourced = (
    $MyInvocation.InvocationName -eq '.' -or
    (
        -not [string]::IsNullOrWhiteSpace($MyInvocation.Line) -and
        $MyInvocation.Line -match '^\s*\.\s+'
    )
)

$installerKeys = @(
    'FontName'
    'FontSize'
    'ApplyToDefaults'
    'SettingsPath'
    'SchemeFile'
    'SchemeName'
    'Force'
    'Reset'
    'AllowRunningTerminal'
)

$hasInstallerArgs = [bool](
    $PSBoundParameters.Keys |
        Where-Object { $_ -in $installerKeys }
)

$script:RunProfile = (
    $script:IsDotSourced -and
    -not $SkipProfile
)

$script:RunTerminal = (
    -not $SkipTerminal -and
    (
        -not $script:IsDotSourced -or
        $hasInstallerArgs
    )
)

$script:IsInteractiveSession = $false

try {
    $nonInteractive = @(
        [Environment]::GetCommandLineArgs() |
            Where-Object { $_ -match '(?i)^[-/]noni(?:$|:)'}
    ).Count -gt 0

    $script:IsInteractiveSession = (
        [Environment]::UserInteractive -and
        -not [Console]::IsInputRedirected -and
        -not $nonInteractive
    )
}
catch {
    $script:IsInteractiveSession = $false
}

$script:InstallResult = $null

# ============================================================
# PROFILE INITIALIZATION
# ============================================================

if ($script:RunProfile) {

    & {

        # ----------------------------------------------------
        # PSStyle
        # ----------------------------------------------------

        try {
            $PSStyle.Formatting.TableHeader = $PSStyle.Foreground.Cyan
            $PSStyle.Formatting.Error       = $PSStyle.Foreground.Red
            $PSStyle.Formatting.Warning     = $PSStyle.Foreground.Yellow
            $PSStyle.FileInfo.Directory     = $PSStyle.Foreground.Blue
        }
        catch {
            Write-Verbose "PSStyle configuration unavailable: $($_.Exception.Message)"
        }

        # ----------------------------------------------------
        # Editor detection
        # ----------------------------------------------------

        # Preserve an explicitly configured editor.

        if ([string]::IsNullOrWhiteSpace($env:EDITOR)) {

            $editor = 'notepad.exe'

            foreach ($candidate in 'nvim', 'vim') {

                $command = Get-Command $candidate `
                    -CommandType Application `
                    -ErrorAction SilentlyContinue |
                    Select-Object -First 1

                if ($null -ne $command) {
                    $editor = $candidate
                    break
                }
            }

            $env:EDITOR = $editor
        }

        # ----------------------------------------------------
        # PSReadLine
        # ----------------------------------------------------

        if (
            $script:IsInteractiveSession -and
            (
                (Get-Module -Name PSReadLine) -or
                (Get-Module -ListAvailable -Name PSReadLine)
            )
        ) {

            try {

                Import-Module PSReadLine -ErrorAction Stop

                # Core configuration.

                Set-PSReadLineOption -EditMode Emacs
                Set-PSReadLineOption -BellStyle None
                Set-PSReadLineOption -HistorySearchCursorMovesToEnd
                Set-PSReadLineOption -MaximumHistoryCount 20000
                Set-PSReadLineOption -HistoryNoDuplicates
                Set-PSReadLineOption -HistorySaveStyle SaveIncrementally

                # History filtering.

                try {

                    Set-PSReadLineOption -AddToHistoryHandler {
                        param([string]$Line)

                        $Line -notmatch (
                            '(?i)\b(password|passwd|secret|token|api[_-]?key)\b\s*(?:=|:)'
                        )
                    }
                }
                catch {
                    Write-Verbose "History filtering unavailable: $($_.Exception.Message)"
                }

                # Prediction support.

                try {

                    if ($Host.UI.SupportsVirtualTerminal) {

                        Set-PSReadLineOption -PredictionSource History
                        Set-PSReadLineOption -PredictionViewStyle ListView
                    }
                }
                catch {
                    Write-Verbose "PSReadLine predictions unavailable: $($_.Exception.Message)"
                }

                # Key handlers.

                Set-PSReadLineKeyHandler `
                    -Key UpArrow `
                    -Function HistorySearchBackward

                Set-PSReadLineKeyHandler `
                    -Key DownArrow `
                    -Function HistorySearchForward

                Set-PSReadLineKeyHandler `
                    -Key Tab `
                    -Function MenuComplete

                # Syntax highlighting.

                Set-PSReadLineOption -Colors @{
                    Command   = 'Cyan'
                    String    = 'Green'
                    Parameter = 'DarkGray'
                    Error     = 'Red'
                }

            }
            catch {
                Write-Warning "PSReadLine configuration failed: $($_.Exception.Message)"
            }
        }
    }
}

# ============================================================
# WINDOWS TERMINAL INSTALLER
# ============================================================

if ($script:RunTerminal) {

    & {

        Set-StrictMode -Version Latest

        # ----------------------------------------------------
        # Result object
        # ----------------------------------------------------

        $result = [pscustomobject]@{
            Updated    = [System.Collections.Generic.List[string]]::new()
            Skipped    = [System.Collections.Generic.List[string]]::new()
            Failed     = [System.Collections.Generic.List[string]]::new()
            Warnings   = [System.Collections.Generic.List[string]]::new()
            ExitCode   = 0
            SchemeName = $null
        }

        # ----------------------------------------------------
        # Helpers
        # ----------------------------------------------------

        function Get-PropertyValue {
            param(
                [AllowNull()]
                [object]$Object,

                [Parameter(Mandatory)]
                [string]$Name
            )

            if ($null -eq $Object) {
                return $null
            }

            $property = $Object.PSObject.Properties[$Name]

            if ($null -eq $property) {
                return $null
            }

            $value = $property.Value

            if ($value -is [array]) {
                return ,$value
            }

            return $value
        }

        function Resolve-RealPath {
            [OutputType([string])]
            param(
                [Parameter(Mandatory)]
                [string]$Path
            )

            $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop

            try {
                $target = $item.ResolveLinkTarget($true)

                if ($null -ne $target) {
                    return $target.FullName
                }
            }
            catch {
                # Link resolution is optional; retain the resolved item path.
                Write-Verbose "Unable to resolve link target for '$Path': $($_.Exception.Message)"
            }

            return $item.FullName
        }

        function Get-TerminalSettingsPath {
            [OutputType([string[]])]
            param()

            if ([string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
                throw 'LOCALAPPDATA is not set.'
            }

            $packages = @(
                'Microsoft.WindowsTerminal_8wekyb3d8bbwe'
                'Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe'
                'Microsoft.WindowsTerminalCanary_8wekyb3d8bbwe'
            )

            $candidates = @(
                foreach ($package in $packages) {

                    Join-Path $env:LOCALAPPDATA (
                        "Packages\$package\LocalState\settings.json"
                    )
                }

                Join-Path $env:LOCALAPPDATA (
                    'Microsoft\Windows Terminal\settings.json'
                )
            )

            $resolved = @(
                foreach ($candidate in $candidates) {

                    if (Test-Path -LiteralPath $candidate -PathType Leaf) {
                        Resolve-RealPath -Path $candidate
                    }
                }
            )

            return @($resolved | Select-Object -Unique)
        }

        # ----------------------------------------------------
        # JSONC parsing
        # ----------------------------------------------------

        function Remove-JsoncComments {
            [OutputType([string])]
            param(
                [Parameter(Mandatory)]
                [string]$Text
            )

            $builder = [System.Text.StringBuilder]::new($Text.Length)

            $inString = $false
            $escaped = $false
            $index = 0

            while ($index -lt $Text.Length) {

                $character = $Text[$index]

                if ($inString) {

                    [void]$builder.Append($character)

                    if ($escaped) {
                        $escaped = $false
                    }
                    elseif ($character -eq '\') {
                        $escaped = $true
                    }
                    elseif ($character -eq '"') {
                        $inString = $false
                    }

                    $index++
                    continue
                }

                if ($character -eq '"') {

                    $inString = $true
                    [void]$builder.Append($character)

                    $index++
                    continue
                }

                $hasNext = ($index + 1) -lt $Text.Length

                # Single-line comments.

                if (
                    $character -eq '/' -and
                    $hasNext -and
                    $Text[$index + 1] -eq '/'
                ) {

                    $index += 2

                    while (
                        $index -lt $Text.Length -and
                        $Text[$index] -ne "`n" -and
                        $Text[$index] -ne "`r"
                    ) {
                        $index++
                    }

                    continue
                }

                # Block comments.

                if (
                    $character -eq '/' -and
                    $hasNext -and
                    $Text[$index + 1] -eq '*'
                ) {

                    $index += 2
                    $closed = $false

                    while ($index -lt $Text.Length) {

                        if (
                            $Text[$index] -eq '*' -and
                            ($index + 1) -lt $Text.Length -and
                            $Text[$index + 1] -eq '/'
                        ) {

                            $index += 2
                            $closed = $true
                            break
                        }

                        if (
                            $Text[$index] -eq "`n" -or
                            $Text[$index] -eq "`r"
                        ) {
                            [void]$builder.Append($Text[$index])
                        }

                        $index++
                    }

                    if (-not $closed) {
                        throw 'Unterminated JSON block comment.'
                    }

                    [void]$builder.Append(' ')
                    continue
                }

                [void]$builder.Append($character)
                $index++
            }

            if ($inString) {
                throw 'Unterminated JSON string.'
            }

            return $builder.ToString()
        }

        function Remove-JsonTrailingCommas {
            [OutputType([string])]
            param(
                [Parameter(Mandatory)]
                [string]$Text
            )

            $builder = [System.Text.StringBuilder]::new($Text.Length)

            $inString = $false
            $escaped = $false
            $index = 0

            while ($index -lt $Text.Length) {

                $character = $Text[$index]

                if ($inString) {

                    [void]$builder.Append($character)

                    if ($escaped) {
                        $escaped = $false
                    }
                    elseif ($character -eq '\') {
                        $escaped = $true
                    }
                    elseif ($character -eq '"') {
                        $inString = $false
                    }

                    $index++
                    continue
                }

                if ($character -eq '"') {

                    $inString = $true
                    [void]$builder.Append($character)

                    $index++
                    continue
                }

                if ($character -eq ',') {

                    $lookAhead = $index + 1

                    while (
                        $lookAhead -lt $Text.Length -and
                        [char]::IsWhiteSpace($Text[$lookAhead])
                    ) {
                        $lookAhead++
                    }

                    if (
                        $lookAhead -lt $Text.Length -and
                        $Text[$lookAhead] -in @('}', ']')
                    ) {
                        $index++
                        continue
                    }
                }

                [void]$builder.Append($character)
                $index++
            }

            return $builder.ToString()
        }

        function Read-TerminalJson {
            [OutputType([pscustomobject])]
            param(
                [Parameter(Mandatory)]
                [string]$Path
            )

            $raw = Get-Content `
                -LiteralPath $Path `
                -Raw `
                -Encoding UTF8 `
                -ErrorAction Stop

            if ([string]::IsNullOrWhiteSpace($raw)) {
                throw "settings.json is empty: $Path"
            }

            try {

                $json = Remove-JsoncComments -Text $raw

                $json = Remove-JsonTrailingCommas -Text $json

                return ConvertFrom-Json `
                    -InputObject $json `
                    -Depth 100 `
                    -ErrorAction Stop
            }
            catch {
                throw "Unable to parse '$Path': $($_.Exception.Message)"
            }
        }

        # ----------------------------------------------------
        # JSON object manipulation
        # ----------------------------------------------------

        function Set-ObjectProperty {
            [OutputType([bool])]
            param(
                [Parameter(Mandatory)]
                [object]$Object,

                [Parameter(Mandatory)]
                [string]$Name,

                [Parameter(Mandatory)]
                [AllowNull()]
                [object]$Value
            )

            $property = $Object.PSObject.Properties[$Name]

            if ($null -eq $property) {

                $Object | Add-Member `
                    -MemberType NoteProperty `
                    -Name $Name `
                    -Value $Value

                return $true
            }

            if ($null -eq $property.Value -and $null -eq $Value) {
                return $false
            }

            if (
                $null -ne $property.Value -and
                $null -ne $Value -and
                $property.Value -ceq $Value
            ) {
                return $false
            }

            try {
                $Object.$Name = $Value
            }
            catch {

                $Object.PSObject.Properties.Remove($Name)

                $Object | Add-Member `
                    -MemberType NoteProperty `
                    -Name $Name `
                    -Value $Value
            }

            return $true
        }

        function Get-OrCreateObjectProperty {
            param(
                [Parameter(Mandatory)]
                [object]$Object,

                [Parameter(Mandatory)]
                [string]$Name,

                [Parameter(Mandatory)]
                [string]$Description,

                [Parameter(Mandatory)]
                [ref]$Changed
            )

            $property = $Object.PSObject.Properties[$Name]

            if (
                $null -eq $property -or
                $null -eq $property.Value
            ) {

                $created = [pscustomobject]@{}

                if ($null -eq $property) {

                    $Object | Add-Member `
                        -MemberType NoteProperty `
                        -Name $Name `
                        -Value $created
                }
                else {
                    $Object.$Name = $created
                }

                $Changed.Value = $true

                return $created
            }

            if ($property.Value -isnot [pscustomobject]) {
                throw "$Description has an invalid '$Name' property. Expected an object."
            }

            return $property.Value
        }

        # ----------------------------------------------------
        # Color scheme
        # ----------------------------------------------------

        function Resolve-Scheme {
            [OutputType([hashtable])]
            param(
                [string]$File,
                [string]$Name
            )

            $builtIn = [ordered]@{
                name                = 'Catppuccin Mocha Bright'
                foreground          = '#F5E0DC'
                background          = '#1E1E2E'
                cursorColor         = '#F5E0DC'
                selectionBackground = '#585B70'
                black               = '#45475A'
                red                 = '#F38BA8'
                green               = '#A6E3A1'
                yellow              = '#F9E2AF'
                blue                = '#89B4FA'
                purple              = '#CBA6F7'
                cyan                = '#94E2D5'
                white               = '#CDD6F4'
                brightBlack         = '#6C7086'
                brightRed           = '#F5A0B5'
                brightGreen         = '#B5E8B0'
                brightYellow        = '#FAE8BC'
                brightBlue          = '#A5C8FF'
                brightPurple        = '#D8B4FE'
                brightCyan          = '#A6E8DC'
                brightWhite         = '#FFFFFF'
            }

            if ([string]::IsNullOrWhiteSpace($File)) {

                if (-not [string]::IsNullOrWhiteSpace($Name)) {
                    $builtIn.name = $Name
                }

                return @{
                    Scheme = $builtIn
                    Name   = [string]$builtIn.name
                }
            }

            if (-not (Test-Path -LiteralPath $File -PathType Leaf)) {
                throw "Scheme file not found: $File"
            }

            $raw = Get-Content `
                -LiteralPath $File `
                -Raw `
                -Encoding UTF8 `
                -ErrorAction Stop

            try {
                $scheme = ConvertFrom-Json `
                    -InputObject $raw `
                    -Depth 20 `
                    -ErrorAction Stop
            }
            catch {
                throw "Unable to parse scheme file '$File': $($_.Exception.Message)"
            }

            if ($scheme -isnot [pscustomobject]) {
                throw "Scheme file '$File' must contain a JSON object."
            }

            $required = @(
                'name'
                'foreground'
                'background'
                'black'
                'red'
                'green'
                'yellow'
                'blue'
                'purple'
                'cyan'
                'white'
                'brightBlack'
                'brightRed'
                'brightGreen'
                'brightYellow'
                'brightBlue'
                'brightPurple'
                'brightCyan'
                'brightWhite'
            )

            foreach ($key in $required) {

                $value = Get-PropertyValue -Object $scheme -Name $key

                if ([string]::IsNullOrWhiteSpace([string]$value)) {
                    throw "Scheme file '$File' is missing required key '$key'."
                }
            }

            $hexPattern = '^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$'

            foreach ($key in $required) {

                if ($key -eq 'name') {
                    continue
                }

                if ([string]$scheme.$key -notmatch $hexPattern) {
                    throw "Scheme file '$File' contains an invalid color in '$key'."
                }
            }

            if (-not [string]::IsNullOrWhiteSpace($Name)) {
                $scheme.name = $Name
            }

            $orderedScheme = [ordered]@{}

            foreach ($property in $scheme.PSObject.Properties) {
                $orderedScheme[$property.Name] = $property.Value
            }

            return @{
                Scheme = $orderedScheme
                Name   = [string]$scheme.name
            }
        }

        # ----------------------------------------------------
        # Font detection
        # ----------------------------------------------------

        function Test-FontInstalled {
            [OutputType([bool])]
            param(
                [Parameter(Mandatory)]
                [string]$Name
            )

            try {

                Add-Type -AssemblyName System.Drawing -ErrorAction Stop

                $families = [System.Drawing.Text.InstalledFontCollection]::new().Families.Name

                if ($families -contains $Name) {
                    return $true
                }
            }
            catch {
                Write-Verbose "GDI font detection unavailable: $($_.Exception.Message)"
            }

            # Registry fallback for per-user fonts.

            $registryKeys = @(
                'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts'
                'HKCU:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts'
            )

            $pattern = [WildcardPattern]::Escape($Name) + '*'

            foreach ($key in $registryKeys) {

                try {
                    if (-not (Test-Path -LiteralPath $key -ErrorAction Stop)) {
                        continue
                    }

                    $registryItem = Get-Item `
                        -LiteralPath $key `
                        -ErrorAction Stop

                    if ($null -eq $registryItem) {
                        continue
                    }

                    $fontNames = @($registryItem.GetValueNames())

                    if (@($fontNames | Where-Object { $_ -like $pattern }).Count -gt 0) {
                        return $true
                    }
                }
                catch {
                    Write-Verbose "Unable to inspect font registry key '$key': $($_.Exception.Message)"
                }
            }

            return $false
        }

        # ----------------------------------------------------
        # Windows Terminal schema validation
        # ----------------------------------------------------

        function Test-TerminalSchema {
            param(
                [Parameter(Mandatory)]
                [object]$Settings
            )

            $profiles = Get-PropertyValue $Settings 'profiles'

            if ($profiles -isnot [pscustomobject]) {
                throw '"profiles" must be a JSON object.'
            }

            $list = Get-PropertyValue $profiles 'list'

            if ($list -isnot [array]) {
                throw '"profiles.list" must be a JSON array.'
            }

            $defaults = Get-PropertyValue $profiles 'defaults'

            if (
                $null -ne $defaults -and
                $defaults -isnot [pscustomobject]
            ) {
                throw '"profiles.defaults" must be a JSON object.'
            }

            $schemes = Get-PropertyValue $Settings 'schemes'

            if (
                $null -ne $schemes -and
                $schemes -isnot [array]
            ) {
                throw '"schemes" must be a JSON array.'
            }

            foreach ($profile in $list) {
                if ($profile -isnot [pscustomobject]) {
                    throw 'Every entry in "profiles.list" must be a JSON object.'
                }
            }

            foreach ($scheme in $schemes) {
                if ($scheme -isnot [pscustomobject]) {
                    throw 'Every entry in "schemes" must be a JSON object.'
                }
            }
        }

        # ----------------------------------------------------
        # PowerShell profile detection
        # ----------------------------------------------------

        $pwshGuid = '{574e775e-4f2a-5b96-ac1e-a2962a402336}'

        $winPsGuid = '{61c54bbd-c2c6-5271-96e7-009a87ff44bf}'

        function Test-IsPowerShellProfile {
            [OutputType([bool])]
            param(
                [Parameter(Mandatory)]
                [AllowNull()]
                [object]$TerminalProfile
            )

            if (
                $null -eq $TerminalProfile -or
                $TerminalProfile -isnot [pscustomobject]
            ) {
                return $false
            }

            $source = Get-PropertyValue $TerminalProfile 'source'

            $name = Get-PropertyValue $TerminalProfile 'name'

            $commandline = Get-PropertyValue $TerminalProfile 'commandline'

            if ([string]$source -match '(?i)PowerShell') {
                return $true
            }

            if ([string]$name -match '(?i)PowerShell') {
                return $true
            }

            if (
                [string]$commandline -match (
                    '(?i)(^|[\\/"\s])(pwsh|powershell)(\.exe)?(["\s]|$)'
                )
            ) {
                return $true
            }

            $guid = [string](Get-PropertyValue $TerminalProfile 'guid')

            if ($guid) {

                return (
                    @($pwshGuid, $winPsGuid) -contains
                    $guid.ToLowerInvariant()
                )
            }

            return $false
        }

        # ----------------------------------------------------
        # NoLogo management
        # ----------------------------------------------------

        function Get-NoLogoCommandline {
            [OutputType([string])]
            param(
                [Parameter(Mandatory)]
                [AllowNull()]
                [object]$TerminalProfile,

                [Parameter(Mandatory)]
                [bool]$Enable
            )

            if (-not (Test-IsPowerShellProfile $TerminalProfile)) {
                return $null
            }

            $commandline = Get-PropertyValue $TerminalProfile 'commandline'

            if (-not $Enable) {

                if ([string]::IsNullOrWhiteSpace([string]$commandline)) {
                    return $null
                }

                # Remove only the argument immediately following the
                # executable, which is where this script inserts it.

                $pattern = '(?i)^(\s*(?:"[^"]+"|\S+))\s+[-/]NoLogo\b'

                $cleaned = [string]$commandline -replace $pattern, '$1'

                return $cleaned.Trim()
            }

            if ([string]::IsNullOrWhiteSpace([string]$commandline)) {

                $guid = [string](Get-PropertyValue $TerminalProfile 'guid')

                switch ($guid.ToLowerInvariant()) {

                    $pwshGuid {
                        return 'pwsh.exe -NoLogo'
                    }

                    $winPsGuid {
                        return 'powershell.exe -NoLogo'
                    }
                }

                return $null
            }

            $commandline = [string]$commandline

            if ($commandline -match '(?i)(?:^|\s)[-/]NoLogo\b') {
                return $commandline
            }

            # Do not insert arguments into command payloads.

            if (
                $commandline -match (
                    '(?i)\s[-/](c|command|f|file|e|ec|encodedcommand)\b'
                )
            ) {
                return $commandline
            }

            return (
                $commandline -replace
                '(?i)^(\s*(?:"[^"]*"|\S+))',
                '$1 -NoLogo'
            )
        }

        function Test-SchemeDefinition {
            [OutputType([bool])]
            param(
                [Parameter(Mandatory)]
                [object]$Existing,

                [Parameter(Mandatory)]
                [System.Collections.IDictionary]$Expected
            )

            if ($Existing -isnot [pscustomobject]) {
                return $false
            }

            foreach ($key in $Expected.Keys) {
                $property = $Existing.PSObject.Properties[$key]

                if (
                    $null -eq $property -or
                    $property.Value -cne $Expected[$key]
                ) {
                    return $false
                }
            }

            return $true
        }

        function Sync-NoLogo {
            [OutputType([bool])]
            param(
                [Parameter(Mandatory)]
                [object]$TerminalProfile,

                [Parameter(Mandatory)]
                [bool]$Enable
            )

            $new = Get-NoLogoCommandline `
                -TerminalProfile $TerminalProfile `
                -Enable $Enable

            if ($null -eq $new) {
                return $false
            }

            $old = Get-PropertyValue $TerminalProfile 'commandline'

            if (
                $null -ne $old -and
                $new -ceq [string]$old
            ) {
                return $false
            }

            # Always preserve the property and other launch arguments.

            $TerminalProfile | Add-Member `
                -MemberType NoteProperty `
                -Name 'commandline' `
                -Value $new `
                -Force

            return $true
        }

        # ----------------------------------------------------
        # Managed settings removal
        # ----------------------------------------------------

        function Remove-ManagedSettings {
            [OutputType([bool])]
            param(
                [Parameter(Mandatory)]
                [object]$Target,

                [Parameter(Mandatory)]
                [System.Collections.IDictionary]$Desired,

                [Parameter(Mandatory)]
                [string]$Face,

                [Parameter(Mandatory)]
                [double]$Size
            )

            $changed = $false

            $font = Get-PropertyValue $Target 'font'

            if ($font -is [pscustomobject]) {

                $fontFace = Get-PropertyValue $font 'face'

                if (
                    $null -ne $fontFace -and
                    $fontFace -ceq $Face
                ) {

                    $font.PSObject.Properties.Remove('face')

                    $changed = $true
                }

                $fontSize = Get-PropertyValue $font 'size'

                if (
                    $null -ne $fontSize -and
                    $fontSize -eq $Size
                ) {

                    $font.PSObject.Properties.Remove('size')

                    $changed = $true
                }

                if (@($font.PSObject.Properties).Count -eq 0) {

                    $Target.PSObject.Properties.Remove('font')

                    $changed = $true
                }
            }

            foreach ($key in $Desired.Keys) {

                $current = Get-PropertyValue $Target $key

                if (
                    $null -ne $current -and
                    $current -ceq $Desired[$key]
                ) {

                    $Target.PSObject.Properties.Remove($key)

                    $changed = $true
                }
            }

            return $changed
        }

        # ----------------------------------------------------
        # Atomic JSON writer
        # ----------------------------------------------------

        function Save-TerminalJsonFresh {
            param(
                [Parameter(Mandatory)]
                [string]$Path,

                [Parameter(Mandatory)]
                [object]$Object
            )

            $json = $Object |
                ConvertTo-Json -Depth 100 -ErrorAction Stop

            $json = $json -replace "`r?`n", "`n"

            $json += "`n"

            # Validate generated JSON before touching the file.

            $document = $null

            try {

                $document = [System.Text.Json.JsonDocument]::Parse($json)
            }
            catch {
                throw "Generated JSON validation failed: $($_.Exception.Message)"
            }
            finally {

                if ($null -ne $document) {
                    $document.Dispose()
                }
            }

            $directory = Split-Path -Parent $Path

            $leaf = Split-Path -Leaf $Path

            $temporary = Join-Path $directory (
                ".$leaf.$([guid]::NewGuid().ToString('N')).tmp"
            )

            try {

                [System.IO.File]::WriteAllText(
                    $temporary,
                    $json,
                    [System.Text.UTF8Encoding]::new($false)
                )

                try {

                    # Atomic replacement on supported file systems.

                    [System.IO.File]::Replace(
                        $temporary,
                        $Path,
                        $null
                    )
                }
                catch {
                    $replaceError = $_.Exception.Message

                    try {
                        # Fallback: overwrite-move. Never delete the original first.
                        [System.IO.File]::Move(
                            $temporary,
                            $Path,
                            $true
                        )
                    }
                    catch {
                        throw (
                            "Unable to replace '$Path'. Atomic replace failed: $replaceError. " +
                            "Fallback move failed: $($_.Exception.Message)"
                        )
                    }
                }

                if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
                    throw "Settings file was not created: $Path"
                }

                $savedJson = [System.IO.File]::ReadAllText($Path)

                if ($savedJson -cne $json) {
                    throw "Post-write verification failed: saved content differs from the generated settings for '$Path'."
                }

                $verification = $null
                try {
                    $verification = [System.Text.Json.JsonDocument]::Parse($savedJson)
                }
                catch {
                    throw "Post-write JSON validation failed for '$Path': $($_.Exception.Message)"
                }
                finally {
                    if ($null -ne $verification) {
                        $verification.Dispose()
                    }
                }
            }
            finally {

                if (Test-Path -LiteralPath $temporary) {

                    Remove-Item `
                        -LiteralPath $temporary `
                        -Force `
                        -ErrorAction SilentlyContinue
                }
            }
        }

        # ====================================================
        # INSTALLER EXECUTION
        # ====================================================

        try {

            if (-not $IsWindows) {
                throw 'The Windows Terminal installer supports Windows only.'
            }

            Write-Host 'Configuring Windows Terminal...' -ForegroundColor Cyan

            # ------------------------------------------------
            # Resolve color scheme
            # ------------------------------------------------

            $resolution = Resolve-Scheme `
                -File $SchemeFile `
                -Name $SchemeName

            $result.SchemeName = $resolution.Name

            # ------------------------------------------------
            # Desired appearance
            # ------------------------------------------------

            $desired = [ordered]@{
                colorScheme = $resolution.Name
                padding     = '8,8,8,8'
                snapOnInput = $true
                useAcrylic  = $true
                opacity     = 100
            }

            if (
                -not $Reset -and
                -not (Test-FontInstalled -Name $FontName)
            ) {

                $message = "Font '$FontName' is not installed. Windows Terminal may use a fallback font."

                Write-Warning $message

                $result.Warnings.Add($message)
            }

            # ------------------------------------------------
            # Locate settings files
            # ------------------------------------------------

            if ($SettingsPath) {

                $paths = @(
                    foreach ($entry in $SettingsPath) {

                        if (
                            -not (Test-Path -LiteralPath $entry -PathType Leaf)
                        ) {
                            throw "Settings file not found: $entry"
                        }

                        Resolve-RealPath -Path $entry
                    }
                )

                $paths = @($paths | Select-Object -Unique)
            }
            else {

                $paths = @(Get-TerminalSettingsPath)
            }

            if ($paths.Count -eq 0) {
                throw 'No Windows Terminal settings.json found.'
            }

            # ------------------------------------------------
            # Check running Windows Terminal
            # ------------------------------------------------

            $terminalProcesses = @(
                Get-Process -Name WindowsTerminal -ErrorAction SilentlyContinue
            )

            if ($terminalProcesses.Count -gt 0) {

                $message = (
                    'Windows Terminal is running and may overwrite settings.json on exit. ' +
                    'Close it or pass -AllowRunningTerminal.'
                )

                if ($AllowRunningTerminal -or $WhatIfPreference) {

                    Write-Warning $message

                    $result.Warnings.Add($message)
                }
                else {

                    throw $message
                }
            }

            # =================================================
            # PROCESS SETTINGS FILES
            # =================================================

            foreach ($path in $paths) {

                Write-Host ''
                Write-Host "Processing: $path" -ForegroundColor Yellow

                try {

                    $settings = Read-TerminalJson -Path $path

                    Test-TerminalSchema -Settings $settings

                    $changed = $false

                    # ----------------------------------------
                    # Find PowerShell profiles
                    # ----------------------------------------

                    $psProfiles = @(
                        $settings.profiles.list |
                            Where-Object {
                                $_ -is [pscustomobject] -and
                                (Test-IsPowerShellProfile $_)
                            }
                    )

                    # ========================================
                    # RESET
                    # ========================================

                    if ($Reset) {

                        # ------------------------------------
                        # Remove registered scheme
                        # ------------------------------------

                        if ($null -ne $settings.PSObject.Properties['schemes']) {

                            $existingSchemes = @(
                                $settings.schemes |
                                    Where-Object { $null -ne $_ }
                            )

                            $removedScheme = $false
                            $keptSchemes = @(
                                foreach ($candidate in $existingSchemes) {
                                    $schemeProperty = $candidate.PSObject.Properties['name']

                                    if (
                                        $null -ne $schemeProperty -and
                                        [string]$schemeProperty.Value -ceq $resolution.Name
                                    ) {
                                        if (
                                            Test-SchemeDefinition `
                                                -Existing $candidate `
                                                -Expected $resolution.Scheme
                                        ) {
                                            $removedScheme = $true
                                            continue
                                        }

                                        $message = (
                                            "Preserved scheme '$($resolution.Name)' because its values differ from the supplied definition."
                                        )

                                        Write-Warning $message
                                        $result.Warnings.Add($message)
                                    }

                                    $candidate
                                }
                            )

                            if ($removedScheme) {

                                $changed = $true

                                Write-Host (
                                    "  Removed scheme: $($resolution.Name)"
                                ) -ForegroundColor Yellow

                                if ($keptSchemes.Count -eq 0) {
                                    $settings.PSObject.Properties.Remove('schemes')
                                }
                                else {
                                    $settings.schemes = $keptSchemes
                                }
                            }
                        }

                        # ------------------------------------
                        # Appearance targets
                        # ------------------------------------

                        $targets = @()

                        if ($ApplyToDefaults) {

                            $defaults = Get-PropertyValue `
                                $settings.profiles `
                                'defaults'

                            if ($null -ne $defaults) {
                                $targets += $defaults
                            }
                        }
                        else {

                            $targets += $psProfiles
                        }

                        foreach ($target in $targets) {

                            if (
                                Remove-ManagedSettings `
                                    -Target $target `
                                    -Desired $desired `
                                    -Face $FontName `
                                    -Size $FontSize
                            ) {
                                $changed = $true
                            }
                        }

                        # ------------------------------------
                        # Remove injected NoLogo
                        # ------------------------------------

                        foreach ($profile in $psProfiles) {

                            if (
                                Sync-NoLogo `
                                    -TerminalProfile $profile `
                                    -Enable $false
                            ) {

                                $changed = $true

                                Write-Host '  Removed injected -NoLogo argument.' `
                                    -ForegroundColor Yellow
                            }
                        }
                    }

                    # ========================================
                    # INSTALL
                    # ========================================

                    else {

                        # ------------------------------------
                        # Register color scheme
                        # ------------------------------------

                        $schemeObject = [pscustomobject]$resolution.Scheme

                        if ($null -eq $settings.PSObject.Properties['schemes']) {

                            $settings | Add-Member `
                                -MemberType NoteProperty `
                                -Name 'schemes' `
                                -Value @($schemeObject)

                            Write-Host (
                                "  Added scheme: $($resolution.Name)"
                            ) -ForegroundColor Green

                            $changed = $true
                        }
                        else {

                            $existingSchemes = @(
                                $settings.schemes |
                                    Where-Object { $null -ne $_ }
                            )

                            $matchingScheme = $existingSchemes |
                                Where-Object {
                                    $_.PSObject.Properties['name'] -and
                                    $_.name -ceq $resolution.Name
                                } |
                                Select-Object -First 1

                            if ($null -eq $matchingScheme) {

                                $settings.schemes = @(
                                    $existingSchemes
                                ) + $schemeObject

                                Write-Host (
                                    "  Added scheme: $($resolution.Name)"
                                ) -ForegroundColor Green

                                $changed = $true
                            }
                            elseif ($Force) {

                                $schemeChanged = $false

                                foreach ($key in $resolution.Scheme.Keys) {

                                    if (
                                        Set-ObjectProperty `
                                            -Object $matchingScheme `
                                            -Name $key `
                                            -Value $resolution.Scheme[$key]
                                    ) {
                                        $schemeChanged = $true
                                    }
                                }

                                if ($schemeChanged) {

                                    Write-Host (
                                        "  Updated scheme: $($resolution.Name)"
                                    ) -ForegroundColor Green

                                    $changed = $true
                                }
                            }
                            else {

                                Write-Host (
                                    "  Scheme '$($resolution.Name)' already exists. Use -Force to overwrite."
                                ) -ForegroundColor DarkGray
                            }
                        }

                        # ------------------------------------
                        # Apply to defaults
                        # ------------------------------------

                        if ($ApplyToDefaults) {

                            $defaults = Get-OrCreateObjectProperty `
                                -Object $settings.profiles `
                                -Name 'defaults' `
                                -Description 'profiles' `
                                -Changed ([ref]$changed)

                            Write-Host '  Updating profiles.defaults.' `
                                -ForegroundColor DarkCyan

                            $font = Get-OrCreateObjectProperty `
                                -Object $defaults `
                                -Name 'font' `
                                -Description 'profiles.defaults' `
                                -Changed ([ref]$changed)

                            if (
                                Set-ObjectProperty `
                                    -Object $font `
                                    -Name 'face' `
                                    -Value $FontName
                            ) {
                                $changed = $true
                            }

                            if (
                                Set-ObjectProperty `
                                    -Object $font `
                                    -Name 'size' `
                                    -Value $FontSize
                            ) {
                                $changed = $true
                            }

                            foreach ($key in $desired.Keys) {

                                if (
                                    Set-ObjectProperty `
                                        -Object $defaults `
                                        -Name $key `
                                        -Value $desired[$key]
                                ) {
                                    $changed = $true
                                }
                            }
                        }
                        elseif ($psProfiles.Count -eq 0) {

                            Write-Host (
                                '  No PowerShell profiles found. Use -ApplyToDefaults to configure all profiles.'
                            ) -ForegroundColor Yellow
                        }

                        # ------------------------------------
                        # Apply to PowerShell profiles
                        # ------------------------------------

                        foreach ($profile in $psProfiles) {

                            $profileName = [string](
                                Get-PropertyValue $profile 'name'
                            )

                            if ([string]::IsNullOrWhiteSpace($profileName)) {
                                $profileName = '(unnamed)'
                            }

                            if (-not $ApplyToDefaults) {

                                Write-Host (
                                    "  Updating profile: $profileName"
                                ) -ForegroundColor DarkCyan

                                $font = Get-OrCreateObjectProperty `
                                    -Object $profile `
                                    -Name 'font' `
                                    -Description "Profile '$profileName'" `
                                    -Changed ([ref]$changed)

                                if (
                                    Set-ObjectProperty `
                                        -Object $font `
                                        -Name 'face' `
                                        -Value $FontName
                                ) {
                                    $changed = $true
                                }

                                if (
                                    Set-ObjectProperty `
                                        -Object $font `
                                        -Name 'size' `
                                        -Value $FontSize
                                ) {
                                    $changed = $true
                                }

                                foreach ($key in $desired.Keys) {

                                    if (
                                        Set-ObjectProperty `
                                            -Object $profile `
                                            -Name $key `
                                            -Value $desired[$key]
                                    ) {
                                        $changed = $true
                                    }
                                }
                            }

                            # -NoLogo applies to PowerShell profiles
                            # regardless of ApplyToDefaults.

                            if (
                                Sync-NoLogo `
                                    -TerminalProfile $profile `
                                    -Enable $true
                            ) {

                                $changed = $true

                                Write-Host (
                                    "  Injected -NoLogo into '$profileName'."
                                ) -ForegroundColor Green
                            }
                        }
                    }

                    # ========================================
                    # WRITE SETTINGS
                    # ========================================

                    if (-not $changed) {

                        Write-Host '  No changes needed.' `
                            -ForegroundColor DarkGray

                        $result.Skipped.Add($path)

                        continue
                    }

                    $action = (
                        'Rewrite settings.json (JSONC comments and formatting are not preserved)'
                    )

                    if (
                        $PSCmdlet.ShouldProcess(
                            $path,
                            $action
                        )
                    ) {

                        Save-TerminalJsonFresh `
                            -Path $path `
                            -Object $settings

                        Write-Host '  Written successfully.' `
                            -ForegroundColor Green

                        $result.Updated.Add($path)
                    }
                    else {

                        $result.Skipped.Add($path)
                    }
                }
                catch {

                    $message = (
                        "Failed on '$path': $($_.Exception.Message)"
                    )

                    Write-Warning $message

                    $result.Failed.Add($path)
                }
            }
        }
        catch {

            # Global installer failure.

            $message = "Installer failed: $($_.Exception.Message)"

            Write-Warning $message

            $result.Failed.Add('<installer>')

            $result.Warnings.Add($message)
        }

        # ====================================================
        # SUMMARY
        # ====================================================

        Write-Host ''

        Write-Host (
            'Summary: {0} updated, {1} skipped, {2} failed, {3} warning(s).' -f
            $result.Updated.Count,
            $result.Skipped.Count,
            $result.Failed.Count,
            $result.Warnings.Count
        ) -ForegroundColor Cyan

        if ($result.Failed.Count -gt 0) {
            $result.ExitCode = 1
        }

        $script:InstallResult = [pscustomobject]@{
            Updated    = @($result.Updated.ToArray())
            Skipped    = @($result.Skipped.ToArray())
            Failed     = @($result.Failed.ToArray())
            Warnings   = @($result.Warnings.ToArray())
            ExitCode   = $result.ExitCode
            SchemeName = $result.SchemeName
        }
    }
}

# ============================================================
# RESULT HANDLING AND CLEANUP
# ============================================================

$__exitCode = 0

if ($null -ne $script:InstallResult) {

    $__exitCode = $script:InstallResult.ExitCode

    $script:InstallResult
}

$__wasDotSourced = $script:IsDotSourced

$__ranTerminal = $script:RunTerminal

if ($__wasDotSourced) {

    # Remove script-owned state and parameter variables.
    # Installer functions and strict mode were confined to a child scope.

    Remove-Variable `
        -Name IsInteractiveSession, IsDotSourced, RunProfile,
             RunTerminal, InstallResult `
        -Scope Script `
        -ErrorAction SilentlyContinue

    Remove-Variable `
        -Name installerKeys, hasInstallerArgs, FontName, FontSize,
             ApplyToDefaults, SettingsPath, SchemeFile, SchemeName,
             Force, Reset, AllowRunningTerminal, SkipProfile,
             SkipTerminal `
        -ErrorAction SilentlyContinue
}

if ($__ranTerminal -and -not $__wasDotSourced) {

    exit $__exitCode
}

Remove-Variable `
    -Name __exitCode, __wasDotSourced, __ranTerminal `
    -ErrorAction SilentlyContinue
