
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

    return Get-Command -Name $Name `
        -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1
}

# ============================================================
# Preferred Editor
# ============================================================

$SelectedEditor = $null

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

# Fall back to available editors.
if ($null -eq $SelectedEditor) {
    $EditorCandidates = @(
        'nvim'
        'code'
        'notepad++'
        'notepad'
    )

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
    # Keep an existing valid EDITOR value.
    if (
        [string]::IsNullOrWhiteSpace($env:EDITOR) -or
        $null -eq (Get-ProfileEditorCommand -Name $env:EDITOR)
    ) {
        $env:EDITOR = $SelectedEditor.Name
    }

    # Keep an existing valid VISUAL value.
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
