#Requires -Version 7.0

# profile/13-bat.ps1
# Shared BAT integration for Windows, Linux, and macOS.
#
# Responsibilities:
# - Detect the optional bat/batcat executable.
# - Provide optional BAT helper functions.
# - Preserve existing commands and user configuration.
# - Avoid installation, downloads, and persistent environment changes.

# ---------------------------------------------------------------------------
# BAT executable detection
# ---------------------------------------------------------------------------

function Get-PwshConfigBatCommand {
    foreach ($CommandName in @('bat', 'batcat')) {
        $Command = Get-Command -Name $CommandName -CommandType Application -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($null -ne $Command) {
            return $Command.Source
        }
    }

    return $null
}

function Test-PwshConfigBatAvailable {
    return $null -ne (Get-PwshConfigBatCommand)
}

function Invoke-PwshConfigBat {
    [CmdletBinding()]
    param(
        [Parameter(ValueFromRemainingArguments)]
        [string[]] $Arguments
    )

    $BatCommand = Get-PwshConfigBatCommand

    if (-not $BatCommand) {
        Write-Warning 'BAT is not installed or could not be found. Install bat or batcat to use this integration.'
        return
    }

    & $BatCommand @Arguments
}

# ---------------------------------------------------------------------------
# BAT help viewer
# ---------------------------------------------------------------------------

if (-not (Get-Command -Name 'bathelp' -ErrorAction SilentlyContinue)) {
    function bathelp {
        [CmdletBinding()]
        param(
            [Parameter(Mandatory, Position = 0)]
            [string] $Name
        )

        $BatCommand = Get-PwshConfigBatCommand

        if (-not $BatCommand) {
            Write-Warning 'BAT is not installed or could not be found.'
            return
        }

        $HelpText = Get-Help -Name $Name -Full -ErrorAction SilentlyContinue |
            Out-String -Width 240

        if ([string]::IsNullOrWhiteSpace($HelpText)) {
            Write-Warning "No PowerShell help was found for '$Name'."
            return
        }

        $HelpText | & $BatCommand `
            --language=help `
            --style=plain `
            --paging=never
    }
}

# ---------------------------------------------------------------------------
# Git diff viewer
# ---------------------------------------------------------------------------

if (-not (Get-Command -Name 'batdiff' -ErrorAction SilentlyContinue)) {
    function batdiff {
        [CmdletBinding()]
        param(
            [Parameter(ValueFromRemainingArguments)]
            [string[]] $GitDiffArguments
        )

        $BatCommand = Get-PwshConfigBatCommand

        if (-not $BatCommand) {
            Write-Warning 'BAT is not installed or could not be found.'
            return
        }

        $GitCommand = Get-Command -Name 'git' -CommandType Application -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($null -eq $GitCommand) {
            Write-Warning 'Git is not installed or could not be found.'
            return
        }

        & $GitCommand.Source diff @GitDiffArguments --color=always |
            & $BatCommand --language=diff --paging=never
    }
}

# ---------------------------------------------------------------------------
# BAT diagnostics
# ---------------------------------------------------------------------------

if (-not (Get-Command -Name 'bat-info' -ErrorAction SilentlyContinue)) {
    function bat-info {
        [CmdletBinding()]
        param()

        $BatCommand = Get-PwshConfigBatCommand

        if (-not $BatCommand) {
            Write-Warning 'BAT is not installed or could not be found.'
            return
        }

        Write-Host "Executable: $BatCommand"

        & $BatCommand --version

        Write-Host ''
        Write-Host 'Available themes:'

        & $BatCommand --list-themes
    }
}

if (-not (Get-Command -Name 'bat-test' -ErrorAction SilentlyContinue)) {
    function bat-test {
        [CmdletBinding()]
        param()

        $BatCommand = Get-PwshConfigBatCommand

        if (-not $BatCommand) {
            Write-Warning 'BAT is not installed or could not be found.'
            return
        }

        $VersionOutput = & $BatCommand --version 2>&1

        if ($LASTEXITCODE -ne 0) {
            Write-Warning 'BAT version check failed.'
            return
        }

        Write-Host "BAT test: PASS"
        Write-Host $VersionOutput
    }
}
