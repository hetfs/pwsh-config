#Requires -Version 7.0

<#
.SYNOPSIS
    Detects and configures the preferred command-line editor.

.DESCRIPTION
    Preserves valid EDITOR and VISUAL environment settings.

    If neither setting points to an available application, detects
    an editor using the configured fallback order.

    Environment changes apply only to the current PowerShell process.
#>

# ============================================================
# Editor Detection
# ============================================================

function Get-ProfileEditorCommand {
    <#
    .SYNOPSIS
        Resolves an editor executable.

    .DESCRIPTION
        Resolves an executable name or an existing executable path.

        Paths containing spaces are accepted when they identify an
        existing file. Command strings containing arguments are not
        supported.

    .PARAMETER Name
        Executable name or path.
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name
    )

    $PwshProfileEditorCommandName = $Name.Trim()

    if ([string]::IsNullOrWhiteSpace($PwshProfileEditorCommandName)) {
        return
    }

    # Remove matching surrounding quotes from executable paths.
    if (
        $PwshProfileEditorCommandName.Length -ge 2 -and
        (
            (
                $PwshProfileEditorCommandName.StartsWith('"') -and
                $PwshProfileEditorCommandName.EndsWith('"')
            ) -or
            (
                $PwshProfileEditorCommandName.StartsWith("'") -and
                $PwshProfileEditorCommandName.EndsWith("'")
            )
        )
    ) {
        $PwshProfileEditorCommandName =
            $PwshProfileEditorCommandName.Substring(
                1,
                $PwshProfileEditorCommandName.Length - 2
            )
    }

    # A command name containing whitespace must be an existing path.
    # This prevents values such as "code --wait" from being treated
    # as an executable name.
    if (
        $PwshProfileEditorCommandName -match '\s' -and
        -not (
            Test-Path -LiteralPath $PwshProfileEditorCommandName `
                -PathType Leaf
        )
    ) {
        Write-Verbose (
            'Editor setting contains arguments or is not a valid ' +
            "executable path: $Name"
        )

        return
    }

    return Get-Command -Name $PwshProfileEditorCommandName `
        -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1
}

# ============================================================
# Editor Selection
# ============================================================

$script:PwshProfileEditorCommand = $null
$script:PwshProfileEditorSetting = $null
$script:PwshDefaultEditor = $null

# Respect the user's existing EDITOR setting.
if (-not [string]::IsNullOrWhiteSpace($env:EDITOR)) {
    $script:PwshProfileEditorCommand =
        Get-ProfileEditorCommand -Name $env:EDITOR

    if ($null -ne $script:PwshProfileEditorCommand) {
        $script:PwshProfileEditorSetting = $env:EDITOR
    }
}

# Use VISUAL if EDITOR is not configured or unavailable.
if (
    $null -eq $script:PwshProfileEditorCommand -and
    -not [string]::IsNullOrWhiteSpace($env:VISUAL)
) {
    $script:PwshProfileEditorCommand =
        Get-ProfileEditorCommand -Name $env:VISUAL

    if ($null -ne $script:PwshProfileEditorCommand) {
        $script:PwshProfileEditorSetting = $env:VISUAL
    }
}

# Detect an available editor when neither setting is valid.
if ($null -eq $script:PwshProfileEditorCommand) {
    $script:PwshProfileEditorCandidates = @(
        'nvim'
        'vim'
    )

    if ($IsWindows) {
        $script:PwshProfileEditorCandidates += 'notepad.exe'
    }
    else {
        $script:PwshProfileEditorCandidates += 'vi'
    }

    foreach (
        $script:PwshProfileEditorCandidate in
        $script:PwshProfileEditorCandidates
    ) {
        $script:PwshProfileEditorCommand =
            Get-ProfileEditorCommand `
                -Name $script:PwshProfileEditorCandidate

        if ($null -ne $script:PwshProfileEditorCommand) {
            $script:PwshProfileEditorSetting =
                $script:PwshProfileEditorCandidate

            break
        }
    }
}

# ============================================================
# Environment Configuration
# ============================================================

if ($null -ne $script:PwshProfileEditorCommand) {
    # Set EDITOR only when its current value is unavailable.
    if (
        [string]::IsNullOrWhiteSpace($env:EDITOR) -or
        $null -eq (Get-ProfileEditorCommand -Name $env:EDITOR)
    ) {
        $env:EDITOR = $script:PwshProfileEditorSetting
    }

    # Set VISUAL only when its current value is unavailable.
    if (
        [string]::IsNullOrWhiteSpace($env:VISUAL) -or
        $null -eq (Get-ProfileEditorCommand -Name $env:VISUAL)
    ) {
        $env:VISUAL = $script:PwshProfileEditorSetting
    }

    $script:PwshDefaultEditor = $env:EDITOR

    Write-Verbose "Default editor: $($script:PwshDefaultEditor)"
}
else {
    Write-Verbose 'No supported editor was found.'
}

# ============================================================
# Public Helper
# ============================================================

function Get-ProfileEditor {
    <#
    .SYNOPSIS
        Returns the configured profile editor.

    .OUTPUTS
        System.Management.Automation.ApplicationInfo
    #>

    [CmdletBinding()]
    param()

    if ([string]::IsNullOrWhiteSpace($env:EDITOR)) {
        return
    }

    return Get-ProfileEditorCommand -Name $env:EDITOR
}
