
#Requires -Version 7.0

<#
.SYNOPSIS
    Initializes Starship as the PowerShell prompt.

.DESCRIPTION
    Integrates Starship with the modular PowerShell profile.

    Design principles:
      - Starship is the sole prompt manager.
      - Respect an explicitly configured STARSHIP_CONFIG.
      - Use the project configuration as the default when available.
      - Initialize Starship only once per PowerShell session.
      - Do not install, update, or download anything at startup.
      - Preserve normal PowerShell behavior if Starship is unavailable.
#>

Set-StrictMode -Version Latest

# ---------------------------------------------------------------------------
# Check whether Starship is already initialized
# ---------------------------------------------------------------------------

$StarshipState = Get-Variable `
    -Name PwshConfigStarshipInitialized `
    -Scope Global `
    -ErrorAction SilentlyContinue

if ($StarshipState -and $StarshipState.Value -eq $true) {
    return
}

# ---------------------------------------------------------------------------
# Locate Starship
# ---------------------------------------------------------------------------

$StarshipCommand = Get-Command `
    -Name starship `
    -CommandType Application `
    -ErrorAction SilentlyContinue

if (-not $StarshipCommand) {
    Write-Verbose 'Starship was not found. The default PowerShell prompt will be used.'
    return
}

# ---------------------------------------------------------------------------
# Configure the project Starship configuration
# ---------------------------------------------------------------------------

if ([string]::IsNullOrWhiteSpace($env:STARSHIP_CONFIG)) {
    $ProjectRoot = Split-Path -Path $PSScriptRoot -Parent

    $ProjectStarshipConfig = Join-Path `
        -Path $ProjectRoot `
        -ChildPath 'starship\00-starship.toml'

    if (Test-Path -LiteralPath $ProjectStarshipConfig -PathType Leaf) {
        $env:STARSHIP_CONFIG = $ProjectStarshipConfig
        Write-Verbose "Using project Starship configuration: $ProjectStarshipConfig"
    }
    else {
        Write-Verbose 'Project Starship configuration was not found. Starship will use its default configuration.'
    }
}

# ---------------------------------------------------------------------------
# Initialize Starship
# ---------------------------------------------------------------------------

try {
    $StarshipInitOutput = & $StarshipCommand.Source init powershell
    $StarshipExitCode = $LASTEXITCODE

    if ($StarshipExitCode -ne 0) {
        throw "Starship initialization exited with code $StarshipExitCode."
    }

    $StarshipInitScript = $StarshipInitOutput -join [Environment]::NewLine

    if ([string]::IsNullOrWhiteSpace($StarshipInitScript)) {
        throw 'Starship returned an empty initialization script.'
    }

    Invoke-Expression -Command $StarshipInitScript

    $global:PwshConfigStarshipInitialized = $true

    Write-Verbose 'Starship initialized successfully.'
}
catch {
    Write-Warning "Unable to initialize Starship: $($_.Exception.Message)"
}
