#Requires -Version 7.0

# Managed by hetfs/pwsh-config
# https://github.com/hetfs/pwsh-config

<#
.SYNOPSIS
    Stable entry point installed at the current-host PowerShell profile path.

.DESCRIPTION
    Resolves the installed pwsh-config runtime relative to the profile
    directory, then loads its modular profile entry point.

    This file is generated from the canonical repository template:
    scripts/shared/pwsh-config-loader.ps1

    uninstall.ps1 compares the installed copy against this canonical
    template before removing it. Editing the installed copy will cause
    uninstall.ps1 to refuse removal without -Force.

    Do not edit the installed copy directly. Make changes to the
    canonical template and reinstall the managed profile.

.NOTES
    Project: https://github.com/hetfs/pwsh-config
    Requires: PowerShell 7.0 or later

    The loader is intentionally minimal and self-contained:
      - It resolves the runtime relative to $PSScriptRoot, so the
        installed profile works after the repository is moved or
        deleted.
      - It loads the entry point by dot-sourcing, so the entry point
        runs in the caller's scope.
      - It does not modify $PROFILE, environment variables, or any
        other persistent state.
      - It does not perform network operations.
      - It does not install, update, or configure external tools.

    Any change to this file requires users to re-run setprofile.ps1
    so the installed copy matches the canonical template.
#>

# ---------------------------------------------------------------------------
# Resolve installed runtime paths
# ---------------------------------------------------------------------------

$ProfileRuntimeRoot = Join-Path `
    -Path $PSScriptRoot `
    -ChildPath 'pwsh-config'

$ProfileEntryPoint = Join-Path `
    -Path $ProfileRuntimeRoot `
    -ChildPath 'Microsoft.PowerShell_profile.ps1'

# ---------------------------------------------------------------------------
# Verify the entry point exists and is a file
# ---------------------------------------------------------------------------

if (-not (Test-Path -LiteralPath $ProfileEntryPoint)) {
    Write-Warning (
        'The installed pwsh-config runtime was not found at: {0}. ' +
        'Run setprofile.ps1 to reinstall it.' -f
        $ProfileEntryPoint
    )
    return
}

if (-not (Test-Path -LiteralPath $ProfileEntryPoint -PathType Leaf)) {
    Write-Warning (
        'The pwsh-config entry point exists but is not a file: {0}' -f
        $ProfileEntryPoint
    )
    return
}

# ---------------------------------------------------------------------------
# Load the managed profile entry point
# ---------------------------------------------------------------------------

. $ProfileEntryPoint
