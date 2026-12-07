#Requires -Version 7.0

<#
.SYNOPSIS
    Configures optional eza integration, environment, wrappers, and shortcuts.

.DESCRIPTION
    Provides optional eza directory-listing wrappers and diagnostic commands.

    The module preserves existing user commands and environment settings.
    It does not install eza, download themes, or modify persistent settings.

    This module is shared across Windows, Linux, and macOS.

.NOTES
    eza installation and theme configuration belong in separate setup scripts.
#>

# ---------------------------------------------------------------------------
# Environment
# ---------------------------------------------------------------------------

# Preserve a user-defined eza configuration directory.
# Otherwise, use the conventional user configuration location.
if ([string]::IsNullOrWhiteSpace($env:EZA_CONFIG_DIR)) {
    $EzaConfigDirectory = Join-Path -Path $HOME -ChildPath '.config'
    $EzaConfigDirectory = Join-Path -Path $EzaConfigDirectory -ChildPath 'eza'

    try {
        $env:EZA_CONFIG_DIR = $EzaConfigDirectory
    }
    catch {
        Write-Verbose (
            'Unable to set the process EZA_CONFIG_DIR variable: ' +
            $_.Exception.Message
        )
    }
}

# Preserve existing LS_COLORS and EZA_COLORS values.
# Theme installation and color configuration belong in setup scripts.

# ---------------------------------------------------------------------------
# Internal helpers
# ---------------------------------------------------------------------------

function Test-PwshConfigEzaAvailable {
    [CmdletBinding()]
    param()

    return [bool](
        Get-Command -Name 'eza' -CommandType Application -ErrorAction SilentlyContinue |
            Select-Object -First 1
    )
}

function Invoke-PwshConfigEza {
    [CmdletBinding()]
    param(
        [Parameter(Position = 0)]
        [AllowEmptyCollection()]
        [string[]]$EzaArguments = @()
    )

    $EzaCommand = Get-Command `
        -Name 'eza' `
        -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    if (-not $EzaCommand) {
        Write-Warning 'eza is not installed or is not available on PATH.'
        return
    }

    & $EzaCommand.Source @EzaArguments
}

# ---------------------------------------------------------------------------
# Directory listing wrappers
# ---------------------------------------------------------------------------

$EzaAvailable = Test-PwshConfigEzaAvailable

if ($EzaAvailable) {
    # Replace only PowerShell's built-in ls alias.
    # Preserve user-defined functions, aliases, and external commands.
    $LsAlias = Get-Alias -Name 'ls' -ErrorAction SilentlyContinue

    if (
        $LsAlias -and
        $LsAlias.Definition -in @('Get-ChildItem', 'gci')
    ) {
        Remove-Item -Path 'Alias:\ls' -Force -ErrorAction SilentlyContinue
    }

    if (-not (Get-Command -Name 'ls' -ErrorAction SilentlyContinue)) {
        function ls {
            Invoke-PwshConfigEza -EzaArguments @($args)
        }
    }

    if (-not (Get-Command -Name 'll' -ErrorAction SilentlyContinue)) {
        function ll {
            Invoke-PwshConfigEza -EzaArguments (@('-l', '--icons=auto') + @($args))
        }
    }

    if (-not (Get-Command -Name 'la' -ErrorAction SilentlyContinue)) {
        function la {
            Invoke-PwshConfigEza -EzaArguments (@('-la', '--icons=auto') + @($args))
        }
    }

    if (-not (Get-Command -Name 'lt' -ErrorAction SilentlyContinue)) {
        function lt {
            Invoke-PwshConfigEza -EzaArguments (@('--tree', '--level=2') + @($args))
        }
    }

    if (-not (Get-Command -Name 'treeg' -ErrorAction SilentlyContinue)) {
        function treeg {
            Invoke-PwshConfigEza -EzaArguments (@('--tree', '--git-ignore', '--level=3') + @($args))
        }
    }

    if (-not (Get-Command -Name 'llt' -ErrorAction SilentlyContinue)) {
        function llt {
            Invoke-PwshConfigEza -EzaArguments (@('-l', '--tree', '--level=2') + @($args))
        }
    }

    if (-not (Get-Command -Name 'lls' -ErrorAction SilentlyContinue)) {
        function lls {
            Invoke-PwshConfigEza -EzaArguments (@('-l', '--sort=size') + @($args))
        }
    }

    if (-not (Get-Command -Name 'lsd' -ErrorAction SilentlyContinue)) {
        function lsd {
            Invoke-PwshConfigEza -EzaArguments (@('--only-dirs') + @($args))
        }
    }
}
else {
    Write-Verbose 'eza is not installed. Skipping eza listing wrappers.'
}

# ---------------------------------------------------------------------------
# eza diagnostics
# ---------------------------------------------------------------------------

if (-not (Get-Command -Name 'eza-info' -ErrorAction SilentlyContinue)) {
    function eza-info {
        <#
        .SYNOPSIS
            Displays eza installation and configuration information.
        #>

        [CmdletBinding()]
        param()

        Write-Host 'eza integration'
        Write-Host "Config directory: $env:EZA_CONFIG_DIR"

        if (-not [string]::IsNullOrWhiteSpace($env:EZA_CONFIG_DIR)) {
            $ThemeFile = Join-Path -Path $env:EZA_CONFIG_DIR -ChildPath 'theme.yml'

            if (Test-Path -LiteralPath $ThemeFile -PathType Leaf) {
                Write-Host "Theme file:      $ThemeFile"
            }
            else {
                Write-Host 'Theme file:      Not found'
            }
        }
        else {
            Write-Host 'Theme file:      Configuration directory not set'
        }

        $EzaCommand = Get-Command `
            -Name 'eza' `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($EzaCommand) {
            Write-Host "Executable:      $($EzaCommand.Source)"
            & $EzaCommand.Source --version
        }
        else {
            Write-Warning 'eza is not installed or is not available on PATH.'
        }
    }
}

if (-not (Get-Command -Name 'eza-test' -ErrorAction SilentlyContinue)) {
    function eza-test {
        <#
        .SYNOPSIS
            Tests eza availability and basic directory listing.
        #>

        [CmdletBinding()]
        param()

        $EzaCommand = Get-Command `
            -Name 'eza' `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if (-not $EzaCommand) {
            Write-Warning 'eza test skipped: eza is not available on PATH.'
            return
        }

        Write-Host 'Checking eza version...'

        & $EzaCommand.Source --version

        if ($LASTEXITCODE -ne 0) {
            Write-Warning 'eza version check failed.'
            return
        }

        Write-Host 'Testing directory listing...'

        & $EzaCommand.Source --color=never --icons=never .

        if ($LASTEXITCODE -eq 0) {
            Write-Host 'eza test: PASS'
        }
        else {
            Write-Warning 'eza directory listing test failed.'
        }
    }
}

# ---------------------------------------------------------------------------
# Cleanup
# ---------------------------------------------------------------------------

Remove-Variable -Name @(
    'EzaConfigDirectory',
    'EzaAvailable',
    'EzaCommand',
    'LsAlias',
    'ThemeFile'
) -ErrorAction SilentlyContinue

