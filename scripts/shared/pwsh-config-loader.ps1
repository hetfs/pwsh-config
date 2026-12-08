
#Requires -Version 7.0

# Managed by hetfs/pwsh-config
# https://github.com/hetfs/pwsh-config

<#
.DESCRIPTION
    Stable entry point installed at the current-host PowerShell profile path.

    Resolves the installed pwsh-config runtime relative to the profile
    directory, then loads its modular profile entry point.

    This file is generated from the canonical repository template:
    scripts/shared/pwsh-config-loader.ps1

    Do not edit the installed copy directly. Make changes to the canonical
    template and reinstall the managed profile.
#>

$ProfileRuntimeRoot = Join-Path `
    -Path $PSScriptRoot `
    -ChildPath 'pwsh-config'

$ProfileEntryPoint = Join-Path `
    -Path $ProfileRuntimeRoot `
    -ChildPath 'Microsoft.PowerShell_profile.ps1'

if (-not (Test-Path `
    -LiteralPath $ProfileEntryPoint `
    -PathType Leaf `
    -ErrorAction SilentlyContinue)) {

    Write-Warning (
        'Installed PowerShell profile runtime not found: {0}' -f
        $ProfileEntryPoint
    )

    return
}

. $ProfileEntryPoint
