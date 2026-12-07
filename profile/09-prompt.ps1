#Requires -Version 7.0

<#
.SYNOPSIS
    Configures the PowerShell prompt.

.DESCRIPTION
    Provides a native PowerShell prompt by default and supports
    Starship as an optional external prompt engine.

    Design principles:
      - Native is the default prompt mode.
      - Starship is optional and explicitly selected.
      - Respect an explicitly configured STARSHIP_CONFIG.
      - Use a user-level Starship configuration path by default.
      - Keep the project Starship TOML independent and version-controlled.
      - Copy the project TOML only when the default user-level file does not exist.
      - Never generate or overwrite TOML content.
      - Initialize Starship only once per PowerShell session.
      - Do not install, update, or download anything at startup.
      - Do not persist environment-variable changes during startup.
      - Preserve a native prompt if Starship is unavailable or fails.
      - Keep shared profile code portable across Windows, Linux, and macOS.
#>

& {
    # -----------------------------------------------------------------------
    # Native prompt
    # -----------------------------------------------------------------------

    $global:PwshConfigNativePrompt = {
        $Location = (Get-Location).Path
        $IsAdministrator = $false

        if ($IsWindows) {
            try {
                $WindowsIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
                $WindowsPrincipal = [Security.Principal.WindowsPrincipal]::new(
                    $WindowsIdentity
                )

                $IsAdministrator = $WindowsPrincipal.IsInRole(
                    [Security.Principal.WindowsBuiltInRole]::Administrator
                )
            }
            catch {
                $IsAdministrator = $false
            }
        }

        $PromptMarker = if ($IsAdministrator) { '#' } else { '$' }
        "[$Location] $PromptMarker "
    }

    # -----------------------------------------------------------------------
    # Determine prompt mode
    # -----------------------------------------------------------------------

    $PromptMode = $env:PWSH_CONFIG_PROMPT

    if ([string]::IsNullOrWhiteSpace($PromptMode)) {
        $PromptMode = 'Native'
    }

    $PromptMode = $PromptMode.Trim()

    if ($PromptMode -ieq 'Native') {
        $global:PwshConfigStarshipInitialized = $false
        function global:prompt {
            & $global:PwshConfigNativePrompt
        }
        return
    }

    if ($PromptMode -ine 'Starship') {
        Write-Verbose "Unknown prompt mode '$PromptMode'. Using the native PowerShell prompt."
        $global:PwshConfigStarshipInitialized = $false
        function global:prompt {
            & $global:PwshConfigNativePrompt
        }
        return
    }

    # -----------------------------------------------------------------------
    # Initialization guard
    # -----------------------------------------------------------------------

    $StarshipState = Get-Variable -Name PwshConfigStarshipInitialized `
        -Scope Global -ErrorAction SilentlyContinue

    if ($StarshipState -and $StarshipState.Value -eq $true) {
        return
    }

    # Install the native prompt as a fallback before attempting Starship.
    function global:prompt {
        & $global:PwshConfigNativePrompt
    }

    # -----------------------------------------------------------------------
    # Resolve Starship executable
    # -----------------------------------------------------------------------

    $StarshipCommand = Get-Command -Name starship -CommandType Application `
        -ErrorAction SilentlyContinue

    if (-not $StarshipCommand) {
        Write-Verbose 'Starship was not found. Using the native PowerShell prompt.'
        $global:PwshConfigStarshipInitialized = $false
        return
    }

    # -----------------------------------------------------------------------
    # Resolve default configuration paths
    # -----------------------------------------------------------------------

    $StarshipConfigUserPath = Join-Path -Path $HOME -ChildPath '.config'
    $StarshipConfigUserPath = Join-Path -Path $StarshipConfigUserPath `
        -ChildPath 'starship'
    $StarshipConfigUserPath = Join-Path -Path $StarshipConfigUserPath `
        -ChildPath 'starship.toml'

    $ProjectRoot = Split-Path -Parent $PSScriptRoot
    $StarshipConfigProjectPath = Join-Path -Path $ProjectRoot `
        -ChildPath 'starship'
    $StarshipConfigProjectPath = Join-Path -Path $StarshipConfigProjectPath `
        -ChildPath 'starship.toml'

    # -----------------------------------------------------------------------
    # Respect STARSHIP_CONFIG
    # -----------------------------------------------------------------------

    $StarshipConfigWasExplicit = -not [string]::IsNullOrWhiteSpace(
        $env:STARSHIP_CONFIG
    )

    if (-not $StarshipConfigWasExplicit -and $IsWindows) {
        try {
            $StarshipConfigUserValue = [Environment]::GetEnvironmentVariable(
                'STARSHIP_CONFIG',
                [EnvironmentVariableTarget]::User
            )

            if (-not [string]::IsNullOrWhiteSpace($StarshipConfigUserValue)) {
                $env:STARSHIP_CONFIG = $StarshipConfigUserValue
                $StarshipConfigWasExplicit = $true
            }
        }
        catch {
            Write-Verbose (
                'Unable to read the user STARSHIP_CONFIG variable: ' +
                $_.Exception.Message
            )
        }
    }

    # Only assign the default process-scoped value when no explicit setting
    # exists. This does not change the persistent user or system environment.
    if (-not $StarshipConfigWasExplicit) {
        $env:STARSHIP_CONFIG = $StarshipConfigUserPath
    }


    # -----------------------------------------------------------------------
    # Prepare the default user-level configuration
    # -----------------------------------------------------------------------

    # Prepare the project default independently of the active STARSHIP_CONFIG.
    # This does not change the selected configuration path and never
    # overwrites an existing user-level TOML file.
    $StarshipConfigDirectory = Split-Path -Parent $StarshipConfigUserPath

    try {
        if (-not (Test-Path -LiteralPath $StarshipConfigDirectory -PathType Container)) {
            $null = New-Item -Path $StarshipConfigDirectory `
                -ItemType Directory -Force -ErrorAction Stop
        }

        if (
            (Test-Path -LiteralPath $StarshipConfigProjectPath -PathType Leaf) -and
            -not (Test-Path -LiteralPath $StarshipConfigUserPath -PathType Leaf)
        ) {
            Copy-Item -LiteralPath $StarshipConfigProjectPath `
                -Destination $StarshipConfigUserPath -ErrorAction Stop
        }
    }
    catch {
        Write-Verbose (
            'Unable to prepare the default Starship configuration: ' +
            $_.Exception.Message
        )
    }

    # -----------------------------------------------------------------------
    # Initialize Starship
    # -----------------------------------------------------------------------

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

        # Starship's documented PowerShell integration emits a script that
        # must be evaluated to install its prompt function. The executable
        # above is resolved locally; no script is downloaded or fetched here.
        Invoke-Expression -Command $StarshipInitScript

        $global:PwshConfigStarshipInitialized = $true
        Write-Verbose 'Starship initialized successfully.'
    }
    catch {
        Write-Verbose (
            'Unable to initialize Starship. Using the native PowerShell prompt: ' +
            $_.Exception.Message
        )

        $global:PwshConfigStarshipInitialized = $false
        function global:prompt {
            & $global:PwshConfigNativePrompt
        }
    }
    finally {
        Remove-Variable -Name PromptMode,
            StarshipState,
            StarshipCommand,
            StarshipConfigUserPath,
            StarshipConfigProjectPath,
            StarshipConfigWasExplicit,
            StarshipConfigUserValue,
            StarshipConfigDirectory,
            ProjectRoot,
            StarshipInitOutput,
            StarshipExitCode,
            StarshipInitScript -ErrorAction SilentlyContinue
    }
}

