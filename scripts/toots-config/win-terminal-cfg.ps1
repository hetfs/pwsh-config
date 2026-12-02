#Requires -Version 7.0

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Write-Host 'Loading Windows Terminal settings...' -ForegroundColor Cyan

# ------------------------------------------------------------
# User preferences
# ------------------------------------------------------------

$FontName   = 'JetBrains Mono Nerd Font'
$FontSize   = 11
$SchemeName = 'Catppuccin Mocha'

$DesiredProfileSettings = [ordered]@{
    colorScheme = $SchemeName
    padding     = '8,8,8,8'
    snapOnInput = $true
    useAcrylic  = $true
    opacity     = 90
}

# ------------------------------------------------------------
# Resolve Windows Terminal settings paths
# Stable + Preview
# ------------------------------------------------------------

$TerminalPackages = @(
    'Microsoft.WindowsTerminal_8wekyb3d8bbwe',
    'Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe'
)

$SettingsPaths = @(
    foreach ($Package in $TerminalPackages) {
        $SettingsPath = Join-Path `
            $env:LOCALAPPDATA `
            "Packages\$Package\LocalState\settings.json"

        if (Test-Path -LiteralPath $SettingsPath -PathType Leaf) {
            $SettingsPath
        }
    }
)

if ($SettingsPaths.Count -eq 0) {
    throw 'Windows Terminal settings.json was not found for Stable or Preview.'
}

# ------------------------------------------------------------
# JSONC comment removal
# ------------------------------------------------------------

function Remove-JsoncComments {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Text
    )

    $Builder = [System.Text.StringBuilder]::new()
    $InString = $false
    $Escaped = $false
    $Index = 0

    while ($Index -lt $Text.Length) {
        $Character = $Text[$Index]

        if ($InString) {
            [void]$Builder.Append($Character)

            if ($Escaped) {
                $Escaped = $false
            }
            elseif ($Character -eq '\') {
                $Escaped = $true
            }
            elseif ($Character -eq '"') {
                $InString = $false
            }

            $Index++
            continue
        }

        if ($Character -eq '"') {
            $InString = $true
            [void]$Builder.Append($Character)
            $Index++
            continue
        }

        # Single-line comment.
        if (
            $Character -eq '/' -and
            ($Index + 1) -lt $Text.Length -and
            $Text[$Index + 1] -eq '/'
        ) {
            $Index += 2

            while (
                $Index -lt $Text.Length -and
                $Text[$Index] -ne "`n" -and
                $Text[$Index] -ne "`r"
            ) {
                $Index++
            }

            continue
        }

        # Multi-line comment.
        if (
            $Character -eq '/' -and
            ($Index + 1) -lt $Text.Length -and
            $Text[$Index + 1] -eq '*'
        ) {
            $Index += 2
            $CommentClosed = $false

            while ($Index -lt $Text.Length) {
                if (
                    $Text[$Index] -eq '*' -and
                    ($Index + 1) -lt $Text.Length -and
                    $Text[$Index + 1] -eq '/'
                ) {
                    $Index += 2
                    $CommentClosed = $true
                    break
                }

                # Preserve line endings for readable error locations.
                if ($Text[$Index] -eq "`n" -or $Text[$Index] -eq "`r") {
                    [void]$Builder.Append($Text[$Index])
                }

                $Index++
            }

            if (-not $CommentClosed) {
                throw 'Unterminated JSONC block comment.'
            }

            continue
        }

        [void]$Builder.Append($Character)
        $Index++
    }

    if ($InString) {
        throw 'Unterminated JSON string.'
    }

    return $Builder.ToString()
}

# ------------------------------------------------------------
# Remove trailing commas outside JSON strings
# ------------------------------------------------------------

function Remove-JsonTrailingCommas {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Text
    )

    $Builder = [System.Text.StringBuilder]::new()
    $InString = $false
    $Escaped = $false
    $Index = 0

    while ($Index -lt $Text.Length) {
        $Character = $Text[$Index]

        if ($InString) {
            [void]$Builder.Append($Character)

            if ($Escaped) {
                $Escaped = $false
            }
            elseif ($Character -eq '\') {
                $Escaped = $true
            }
            elseif ($Character -eq '"') {
                $InString = $false
            }

            $Index++
            continue
        }

        if ($Character -eq '"') {
            $InString = $true
            [void]$Builder.Append($Character)
            $Index++
            continue
        }

        if ($Character -eq ',') {
            $LookAhead = $Index + 1

            while (
                $LookAhead -lt $Text.Length -and
                [char]::IsWhiteSpace($Text[$LookAhead])
            ) {
                $LookAhead++
            }

            if (
                $LookAhead -lt $Text.Length -and
                ($Text[$LookAhead] -eq '}' -or $Text[$LookAhead] -eq ']')
            ) {
                $Index++
                continue
            }
        }

        [void]$Builder.Append($Character)
        $Index++
    }

    return $Builder.ToString()
}

# ------------------------------------------------------------
# Load JSONC safely
# ------------------------------------------------------------

function Read-TerminalJson {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    $Raw = Get-Content -LiteralPath $Path -Raw -Encoding UTF8

    if ([string]::IsNullOrWhiteSpace($Raw)) {
        throw "settings.json is empty: $Path"
    }

    try {
        $Json = Remove-JsoncComments -Text $Raw
        $Json = Remove-JsonTrailingCommas -Text $Json

        return ConvertFrom-Json -InputObject $Json -Depth 100
    }
    catch {
        throw "Unable to parse Windows Terminal settings '$Path': $($_.Exception.Message)"
    }
}

# ------------------------------------------------------------
# Property helpers
# ------------------------------------------------------------

function Set-ObjectProperty {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$Object,

        [Parameter(Mandatory)]
        [string]$Name,

        [Parameter(Mandatory)]
        [object]$Value
    )

    $Property = $Object.PSObject.Properties[$Name]

    if ($Property) {
        if ($Property.Value -cne $Value) {
            $Object.$Name = $Value
            $script:FileChanged = $true
        }

        return
    }

    $Object | Add-Member `
        -MemberType NoteProperty `
        -Name $Name `
        -Value $Value

    $script:FileChanged = $true
}

# ------------------------------------------------------------
# Validate Windows Terminal schema
# ------------------------------------------------------------

function Test-TerminalSchema {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$Settings
    )

    if (-not $Settings.PSObject.Properties['profiles']) {
        throw 'Invalid Windows Terminal settings: missing profiles.'
    }

    if (-not $Settings.profiles.PSObject.Properties['list']) {
        throw 'Invalid Windows Terminal settings: profiles.list is missing.'
    }

    if ($null -eq $Settings.profiles.list) {
        throw 'Invalid Windows Terminal settings: profiles.list is null.'
    }

    if ($Settings.profiles.list -is [string]) {
        throw 'Invalid Windows Terminal settings: profiles.list must be an array.'
    }

    if ($Settings.profiles.list -isnot [System.Collections.IEnumerable]) {
        throw 'Invalid Windows Terminal settings: profiles.list must be enumerable.'
    }
}

# ------------------------------------------------------------
# Detect PowerShell profiles
# ------------------------------------------------------------

function Test-IsPowerShellProfile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$Profile
    )

    if (
        $Profile.PSObject.Properties['name'] -and
        $Profile.name -match 'PowerShell'
    ) {
        return $true
    }

    if (
        $Profile.PSObject.Properties['commandline'] -and
        $Profile.commandline -match '(?i)pwsh(?:\.exe)?|powershell(?:\.exe)?'
    ) {
        return $true
    }

    if (
        $Profile.PSObject.Properties['source'] -and
        $Profile.source -match 'PowerShell'
    ) {
        return $true
    }

    if ($Profile.PSObject.Properties['guid']) {
        $KnownGuids = @(
            '{61c54bbd-c2c6-5271-96e7-009a87ff44bf}'
            '{574e775e-4f2a-5b96-ac1e-a2962a402336}'
        )

        return $KnownGuids -contains [string]$Profile.guid
    }

    return $false
}

# ------------------------------------------------------------
# Catppuccin Mocha color scheme
# ------------------------------------------------------------

$CatppuccinMochaScheme = [ordered]@{
    name                = 'Catppuccin Mocha'
    foreground          = '#CDD6F4'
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
    white               = '#BAC2DE'

    brightBlack         = '#585B70'
    brightRed           = '#F38BA8'
    brightGreen         = '#A6E3A1'
    brightYellow        = '#F9E2AF'
    brightBlue          = '#89B4FA'
    brightPurple        = '#CBA6F7'
    brightCyan          = '#94E2D5'
    brightWhite         = '#A6ADC8'
}

# ------------------------------------------------------------
# Update color scheme
# ------------------------------------------------------------

function Set-TerminalColorScheme {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$Settings
    )

    if (-not $Settings.PSObject.Properties['schemes']) {
        Set-ObjectProperty `
            -Object $Settings `
            -Name 'schemes' `
            -Value @()
    }

    $Schemes = @($Settings.schemes)

    $ExistingScheme = $Schemes |
        Where-Object {
            $_.PSObject.Properties['name'] -and
            $_.name -eq $SchemeName
        } |
        Select-Object -First 1

    if (-not $ExistingScheme) {
        $Settings.schemes = @(
            $Schemes
            [pscustomobject]$CatppuccinMochaScheme
        )

        $script:FileChanged = $true
        Write-Host "  Added color scheme: $SchemeName" -ForegroundColor Green
        return
    }

    foreach ($Key in $CatppuccinMochaScheme.Keys) {
        Set-ObjectProperty `
            -Object $ExistingScheme `
            -Name $Key `
            -Value $CatppuccinMochaScheme[$Key]
    }
}

# ------------------------------------------------------------
# Update PowerShell profile font and defaults
# ------------------------------------------------------------

function Set-TerminalPowerShellProfile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$Profile
    )

    # Use modern Windows Terminal font settings.
    if (-not $Profile.PSObject.Properties['font']) {
        $Profile | Add-Member `
            -MemberType NoteProperty `
            -Name 'font' `
            -Value ([pscustomobject]@{})

        $script:FileChanged = $true
    }

    if ($null -eq $Profile.font) {
        $Profile.font = [pscustomobject]@{}
        $script:FileChanged = $true
    }

    if ($Profile.font -isnot [pscustomobject]) {
        throw "PowerShell profile '$($Profile.name)' has an invalid font property."
    }

    Set-ObjectProperty `
        -Object $Profile.font `
        -Name 'face' `
        -Value $FontName

    Set-ObjectProperty `
        -Object $Profile.font `
        -Name 'size' `
        -Value $FontSize

    foreach ($Key in $DesiredProfileSettings.Keys) {
        Set-ObjectProperty `
            -Object $Profile `
            -Name $Key `
            -Value $DesiredProfileSettings[$Key]
    }
}

# ------------------------------------------------------------
# Write settings safely
# ------------------------------------------------------------

function Write-TerminalJson {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [object]$Object
    )

    $Directory = Split-Path -Parent $Path
    $FileName = Split-Path -Leaf $Path

    $TemporaryPath = Join-Path $Directory "$FileName.tmp"
    $BackupPath = "$Path.bak"

    $Json = $Object | ConvertTo-Json -Depth 100
    $Json = $Json -replace "`r`n", "`n"
    $Json += "`n"

    $Utf8NoBom = [System.Text.UTF8Encoding]::new($false)

    try {
        [System.IO.File]::WriteAllText(
            $TemporaryPath,
            $Json,
            $Utf8NoBom
        )

        # Preserve a backup of the current settings before replacing it.
        Copy-Item `
            -LiteralPath $Path `
            -Destination $BackupPath `
            -Force

        Move-Item `
            -LiteralPath $TemporaryPath `
            -Destination $Path `
            -Force

        Write-Host "  Backup: $BackupPath" -ForegroundColor DarkGray
    }
    finally {
        if (Test-Path -LiteralPath $TemporaryPath) {
            Remove-Item -LiteralPath $TemporaryPath -Force
        }
    }
}

# ------------------------------------------------------------
# Apply configuration
# ------------------------------------------------------------

foreach ($SettingsPath in $SettingsPaths) {
    Write-Host ''
    Write-Host "Processing $SettingsPath" -ForegroundColor Yellow

    $script:FileChanged = $false

    $Settings = Read-TerminalJson -Path $SettingsPath
    Test-TerminalSchema -Settings $Settings

    # Ensure and update the requested color scheme.
    Set-TerminalColorScheme -Settings $Settings

    $PowerShellProfiles = @(
        foreach ($Profile in $Settings.profiles.list) {
            if (Test-IsPowerShellProfile -Profile $Profile) {
                $Profile
            }
        }
    )

    if ($PowerShellProfiles.Count -eq 0) {
        Write-Host '  No PowerShell profiles found.' -ForegroundColor Yellow
    }

    foreach ($Profile in $PowerShellProfiles) {
        $ProfileName = if (
            $Profile.PSObject.Properties['name'] -and
            $Profile.name
        ) {
            $Profile.name
        }
        else {
            '(unnamed PowerShell profile)'
        }

        Write-Host "  Updating profile: $ProfileName" -ForegroundColor DarkCyan

        Set-TerminalPowerShellProfile -Profile $Profile
    }

    if ($script:FileChanged) {
        Write-TerminalJson `
            -Path $SettingsPath `
            -Object $Settings

        Write-Host '  Settings updated.' -ForegroundColor Green
    }
    else {
        Write-Host '  No changes needed.' -ForegroundColor DarkGray
    }
}

Write-Host ''
Write-Host 'Windows Terminal configuration completed.' -ForegroundColor Green

