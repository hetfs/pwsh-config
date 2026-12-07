#Requires -Version 7.0

<#
.SYNOPSIS
    Provides optional bat helpers for the PowerShell profile.

.DESCRIPTION
    Detects bat or batcat at invocation time and provides helpers for viewing
    PowerShell help, Git diffs, and BAT diagnostics.

    This module is shared across Windows, Linux, and macOS. It does not install
    software, download files, or make persistent environment changes.
#>

# ---------------------------------------------------------------------------
# BAT command detection and invocation
# ---------------------------------------------------------------------------

if (-not (Get-Command -Name 'Get-PwshConfigBatCommand' -ErrorAction SilentlyContinue)) {
    function global:Get-PwshConfigBatCommand {
        [CmdletBinding()]
        param()

        foreach ($CommandName in @('bat', 'batcat')) {
            $Command = Get-Command `
                -Name $CommandName `
                -CommandType Application `
                -ErrorAction SilentlyContinue |
                Select-Object -First 1

            if ($null -ne $Command -and -not [string]::IsNullOrWhiteSpace($Command.Source)) {
                return $Command.Source
            }
        }

        return $null
    }
}

if (-not (Get-Command -Name 'Test-PwshConfigBatAvailable' -ErrorAction SilentlyContinue)) {
    function global:Test-PwshConfigBatAvailable {
        [CmdletBinding()]
        param()

        return $null -ne (Get-PwshConfigBatCommand)
    }
}

if (-not (Get-Command -Name 'Invoke-PwshConfigBat' -ErrorAction SilentlyContinue)) {
    function global:Invoke-PwshConfigBat {
        [CmdletBinding()]
        param(
            [Parameter(ValueFromRemainingArguments)]
            [AllowEmptyCollection()]
            [string[]] $Arguments
        )

        $BatCommand = Get-PwshConfigBatCommand

        if (-not $BatCommand) {
            Write-Warning 'BAT was not found. Install bat or batcat and ensure it is available in PATH.'
            return
        }

        & $BatCommand @Arguments
    }
}

# ---------------------------------------------------------------------------
# Command registration helper
# ---------------------------------------------------------------------------

function Register-PwshConfigBatFunction {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string] $Name,

        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [scriptblock] $ScriptBlock
    )

    if (Get-Command -Name $Name -ErrorAction SilentlyContinue) {
        Write-Verbose "Command '$Name' already exists. BAT function was not registered."
        return
    }

    Set-Item -Path "Function:Global:$Name" -Value $ScriptBlock
}

# ---------------------------------------------------------------------------
# BAT help viewer
# ---------------------------------------------------------------------------

Register-PwshConfigBatFunction -Name 'bathelp' -ScriptBlock {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0)]
        [ValidateNotNullOrEmpty()]
        [string] $Name
    )

    $BatCommand = Get-PwshConfigBatCommand

    if (-not $BatCommand) {
        Write-Warning 'BAT was not found. Install bat or batcat and ensure it is available in PATH.'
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

# ---------------------------------------------------------------------------
# Git diff viewer
# ---------------------------------------------------------------------------

Register-PwshConfigBatFunction -Name 'batdiff' -ScriptBlock {
    [CmdletBinding()]
    param(
        [Parameter(ValueFromRemainingArguments)]
        [AllowEmptyCollection()]
        [string[]] $GitDiffArguments
    )

    $BatCommand = Get-PwshConfigBatCommand

    if (-not $BatCommand) {
        Write-Warning 'BAT was not found. Install bat or batcat and ensure it is available in PATH.'
        return
    }

    $GitCommand = Get-Command `
        -Name 'git' `
        -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    if ($null -eq $GitCommand -or [string]::IsNullOrWhiteSpace($GitCommand.Source)) {
        Write-Warning 'Git was not found. Install Git and ensure it is available in PATH.'
        return
    }

    & $GitCommand.Source diff --color=always @GitDiffArguments |
        & $BatCommand --language=diff --paging=never
}

# ---------------------------------------------------------------------------
# BAT diagnostics
# ---------------------------------------------------------------------------

Register-PwshConfigBatFunction -Name 'bat-info' -ScriptBlock {
    [CmdletBinding()]
    param()

    $BatCommand = Get-PwshConfigBatCommand

    if (-not $BatCommand) {
        Write-Warning 'BAT was not found. Install bat or batcat and ensure it is available in PATH.'
        return
    }

    Write-Host "Executable: $BatCommand"

    & $BatCommand --version

    Write-Host ''
    Write-Host 'Available themes:'

    & $BatCommand --list-themes
}

Register-PwshConfigBatFunction -Name 'bat-test' -ScriptBlock {
    [CmdletBinding()]
    param()

    $BatCommand = Get-PwshConfigBatCommand

    if (-not $BatCommand) {
        Write-Warning 'BAT was not found. Install bat or batcat and ensure it is available in PATH.'
        return
    }

    $VersionOutput = & $BatCommand --version 2>&1

    if ($LASTEXITCODE -ne 0) {
        Write-Warning 'BAT version check failed.'
        return
    }

    Write-Host 'BAT test: PASS'
    $VersionOutput
}

# ---------------------------------------------------------------------------
# Cleanup registration helper
# ---------------------------------------------------------------------------

Remove-Item `
    -Path 'Function:\Register-PwshConfigBatFunction' `
    -ErrorAction SilentlyContinue

