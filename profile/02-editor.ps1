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

    .PARAMETER Name
        Executable name or path.
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name
    )

    $CommandName = $Name.Trim()

    if ([string]::IsNullOrWhiteSpace($CommandName)) {
        return
    }

    # Remove matching surrounding quotes from executable paths.
    if (
        $CommandName.Length -ge 2 -and
        (
            (
                $CommandName.StartsWith('"') -and
                $CommandName.EndsWith('"')
            ) -or
            (
                $CommandName.StartsWith("'") -and
                $CommandName.EndsWith("'")
            )
        )
    ) {
        $CommandName = $CommandName.Substring(
            1,
            $CommandName.Length - 2
        )
    }

    # EDITOR and VISUAL should identify an executable, not a command
    # line containing arguments such as "code --wait".
    if ($CommandName -match '\s') {
        Write-Verbose "Editor setting contains arguments and cannot be resolved as a single executable: $Name"
        return
    }

    return Get-Command -Name $CommandName `
        -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1
}

# ============================================================
# Editor Selection
# ============================================================

$SelectedEditor = $null
$EditorCandidates = @()

# Respect the user's existing EDITOR setting.
if (-not [string]::IsNullOrWhiteSpace($env:EDITOR)) {
    $SelectedEditor = Get-ProfileEditorCommand -Name $env:EDITOR
}

# Use VISUAL if EDITOR is not configured or unavailable.
if (
    $null -eq $SelectedEditor -and
    -not [string]::IsNullOrWhiteSpace($env:VISUAL)
) {
    $SelectedEditor = Get-ProfileEditorCommand -Name $env:VISUAL
}

# Detect an available editor when neither setting is valid.
if ($null -eq $SelectedEditor) {
    $EditorCandidates = @(
        'nvim'
        'vim'
        'code'
        'notepad++'
    )

    if ($IsWindows) {
        $EditorCandidates += 'notepad.exe'
    }
    else {
        $EditorCandidates += 'vi'
    }

    foreach ($Candidate in $EditorCandidates) {
        $SelectedEditor = Get-ProfileEditorCommand -Name $Candidate

        if ($null -ne $SelectedEditor) {
            break
        }
    }
}

# ============================================================
# Environment Configuration
# ============================================================

if ($null -ne $SelectedEditor) {
    # Set EDITOR only when its current value is unavailable.
    if (
        [string]::IsNullOrWhiteSpace($env:EDITOR) -or
        $null -eq (Get-ProfileEditorCommand -Name $env:EDITOR)
    ) {
        $env:EDITOR = $SelectedEditor.Name
    }

    # Set VISUAL only when its current value is unavailable.
    if (
        [string]::IsNullOrWhiteSpace($env:VISUAL) -or
        $null -eq (Get-ProfileEditorCommand -Name $env:VISUAL)
    ) {
        $env:VISUAL = $SelectedEditor.Name
    }

    $script:PwshDefaultEditor = $env:EDITOR

    Write-Verbose "Default editor: $($script:PwshDefaultEditor)"
}
else {
    $script:PwshDefaultEditor = $null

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

# ============================================================
# Cleanup
# ============================================================

Remove-Variable SelectedEditor, EditorCandidates, Candidate `
    -ErrorAction SilentlyContinue

