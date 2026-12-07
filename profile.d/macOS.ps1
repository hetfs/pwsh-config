#Requires -Version 7.0

<#
.SYNOPSIS
    Defines macOS-specific PowerShell profile functions.

.DESCRIPTION
    Provides macOS system information, Trash operations,
    DNS cache management, and elevated PowerShell access.

    This extension is loaded only on macOS, after the shared
    profile modules.

.NOTES
    Project: https://github.com/hetfs/pwsh-config
    Module:  profile.d/macos.ps1
    Requires: PowerShell 7.0+
#>

# Do not enable strict mode in a dot-sourced interactive profile module.

# ============================================================
# File Utilities
# ============================================================

function Remove-ToTrash {
    <#
    .SYNOPSIS
        Moves files and directories to the macOS Trash.

    .DESCRIPTION
        Uses Finder's AppleScript interface to move filesystem
        items to the current user's Trash, rather than permanently
        deleting them.

        Supports -WhatIf and -Confirm.

    .EXAMPLE
        Remove-ToTrash ./old-file.txt

    .EXAMPLE
        Remove-ToTrash ./old-folder -Confirm

    .EXAMPLE
        Remove-ToTrash ./old-file.txt -WhatIf
    #>

    [CmdletBinding(
        SupportsShouldProcess,
        ConfirmImpact = 'Medium'
    )]
    param(
        [Parameter(
            Mandatory,
            ValueFromPipeline,
            ValueFromPipelineByPropertyName
        )]
        [Alias('FullName')]
        [string[]]$Path
    )

    begin {
        if (-not $IsMacOS) {
            throw 'Remove-ToTrash is supported only on macOS.'
        }

        $AppleScriptCommand = Get-Command `
            -Name osascript `
            -CommandType Application `
            -ErrorAction SilentlyContinue

        if ($null -eq $AppleScriptCommand) {
            throw 'osascript was not found. It is normally provided by macOS.'
        }
    }

    process {
        foreach ($ItemPath in $Path) {
            try {
                $ResolvedPaths = Resolve-Path `
                    -LiteralPath $ItemPath `
                    -ErrorAction Stop

                foreach ($ResolvedPath in $ResolvedPaths) {
                    if ($ResolvedPath.Provider.Name -ne 'FileSystem') {
                        Write-Warning "Only filesystem paths are supported: $ItemPath"
                        continue
                    }

                    $Item = Get-Item `
                        -LiteralPath $ResolvedPath.ProviderPath `
                        -Force `
                        -ErrorAction Stop

                    if (-not $PSCmdlet.ShouldProcess(
                        $Item.FullName,
                        'Move item to macOS Trash'
                    )) {
                        continue
                    }

                    # Use AppleScript's POSIX file conversion so paths
                    # containing spaces and Unicode are handled safely.
                    $PosixPath = $Item.FullName.Replace('\', '\\').Replace('"', '\"')
                    $AppleScript = @"
set targetItem to POSIX file "$PosixPath" as alias
tell application "Finder"
    delete targetItem
end tell
"@

                    & $AppleScriptCommand.Source -e $AppleScript

                    if ($LASTEXITCODE -ne 0) {
                        throw "osascript exited with code $LASTEXITCODE."
                    }

                    Write-Verbose "Moved to Trash: $($Item.FullName)"
                }
            }
            catch {
                Write-Error "Could not move '$ItemPath' to Trash: $($_.Exception.Message)"
            }
        }
    }
}

# ============================================================
# macOS System Utilities
# ============================================================

function Get-Uptime {
    <#
    .SYNOPSIS
        Displays macOS system uptime.

    .DESCRIPTION
        Uses sysctl kern.boottime to determine the system boot
        time and calculates the elapsed uptime.

    .EXAMPLE
        Get-Uptime
    #>

    [CmdletBinding()]
    param()

    if (-not $IsMacOS) {
        throw 'Get-Uptime in this platform extension is supported only on macOS.'
    }

    try {
        $BootTimeText = (& sysctl -n kern.boottime 2>$null)

        if ($LASTEXITCODE -ne 0 -or $BootTimeText -notmatch 'sec\s*=\s*(\d+)') {
            throw 'Could not read the system boot time from sysctl kern.boottime.'
        }

        $BootTimestamp = [long]$Matches[1]
        $LastBoot = [DateTimeOffset]::FromUnixTimeSeconds($BootTimestamp).LocalDateTime
        $Uptime = (Get-Date) - $LastBoot

        [PSCustomObject]@{
            ComputerName = [System.Environment]::MachineName
            LastBoot    = $LastBoot
            Days        = $Uptime.Days
            Hours       = $Uptime.Hours
            Minutes     = $Uptime.Minutes
            TotalHours  = [math]::Round($Uptime.TotalHours, 2)
        }
    }
    catch {
        Write-Error "Could not retrieve macOS system uptime: $($_.Exception.Message)"
    }
}

function Get-SystemInfo {
    <#
    .SYNOPSIS
        Displays macOS system information.

    .DESCRIPTION
        Uses sw_vers and uname to retrieve the macOS product
        version, build, kernel, and machine architecture.

    .EXAMPLE
        Get-SystemInfo
    #>

    [CmdletBinding()]
    param()

    if (-not $IsMacOS) {
        throw 'Get-SystemInfo in this platform extension is supported only on macOS.'
    }

    try {
        $ProductName = (& sw_vers -productName 2>$null)
        if ($LASTEXITCODE -ne 0) {
            throw 'sw_vers could not retrieve the product name.'
        }

        $ProductVersion = (& sw_vers -productVersion 2>$null)
        if ($LASTEXITCODE -ne 0) {
            throw 'sw_vers could not retrieve the product version.'
        }

        $BuildVersion = (& sw_vers -buildVersion 2>$null)
        if ($LASTEXITCODE -ne 0) {
            throw 'sw_vers could not retrieve the build version.'
        }

        $KernelName = (& uname -s 2>$null)
        if ($LASTEXITCODE -ne 0) {
            throw 'uname could not retrieve the kernel name.'
        }

        $KernelRelease = (& uname -r 2>$null)
        if ($LASTEXITCODE -ne 0) {
            throw 'uname could not retrieve the kernel release.'
        }

        $Machine = (& uname -m 2>$null)
        if ($LASTEXITCODE -ne 0) {
            throw 'uname could not retrieve the machine architecture.'
        }

        [PSCustomObject]@{
            ComputerName    = [System.Environment]::MachineName
            OperatingSystem = $ProductName
            Version         = $ProductVersion
            Build           = $BuildVersion
            Kernel         = "$KernelName $KernelRelease"
            Architecture   = $Machine
            PowerShell     = $PSVersionTable.PSVersion.ToString()
            UserName       = [System.Environment]::UserName
        }
    }
    catch {
        Write-Error "Could not retrieve macOS system information: $($_.Exception.Message)"
    }
}

# ============================================================
# Network Utilities
# ============================================================

function Clear-DnsCache {
    <#
    .SYNOPSIS
        Flushes the macOS DNS resolver cache.

    .DESCRIPTION
        Uses dscacheutil and mDNSResponder's cache-flush signal.
        Administrative privileges may be required.

        Supports -WhatIf and -Confirm.

    .EXAMPLE
        Clear-DnsCache

    .EXAMPLE
        Clear-DnsCache -WhatIf
    #>

    [CmdletBinding(
        SupportsShouldProcess,
        ConfirmImpact = 'Medium'
    )]
    param()

    if (-not $IsMacOS) {
        throw 'Clear-DnsCache in this platform extension is supported only on macOS.'
    }

    if (-not $PSCmdlet.ShouldProcess(
        [System.Environment]::MachineName,
        'Flush macOS DNS resolver cache'
    )) {
        return
    }

    try {
        $Dscacheutil = Get-Command `
            -Name dscacheutil `
            -CommandType Application `
            -ErrorAction Stop

        $Killall = Get-Command `
            -Name killall `
            -CommandType Application `
            -ErrorAction Stop

        & $Dscacheutil.Source -flushcache

        if ($LASTEXITCODE -ne 0) {
            throw "dscacheutil exited with code $LASTEXITCODE."
        }

        & $Killall.Source -HUP mDNSResponder

        if ($LASTEXITCODE -ne 0) {
            throw "killall exited with code $LASTEXITCODE. Try running this function from an administrator shell."
        }

        Write-Verbose 'DNS resolver cache flush requested.'
    }
    catch {
        Write-Error "Could not flush the DNS cache: $($_.Exception.Message)"
    }
}

# ============================================================
# Administrative Utilities
# ============================================================

function Start-AdminShell {
    <#
    .SYNOPSIS
        Opens an elevated PowerShell 7 session.

    .DESCRIPTION
        Starts PowerShell through sudo in the current filesystem
        working directory. sudo may prompt for authentication.

    .EXAMPLE
        Start-AdminShell
    #>

    [CmdletBinding()]
    param()

    if (-not $IsMacOS) {
        throw 'Start-AdminShell in this platform extension is supported only on macOS.'
    }

    $PowerShell = Get-Command `
        -Name pwsh `
        -CommandType Application `
        -ErrorAction SilentlyContinue

    if ($null -eq $PowerShell) {
        throw 'PowerShell 7 (pwsh) was not found.'
    }

    $Sudo = Get-Command `
        -Name sudo `
        -CommandType Application `
        -ErrorAction SilentlyContinue

    if ($null -eq $Sudo) {
        throw 'sudo was not found.'
    }

    $CurrentLocation = Get-Location

    if ($CurrentLocation.Provider.Name -ne 'FileSystem') {
        throw 'Start-AdminShell requires a filesystem working directory.'
    }

    $WorkingDirectory = $CurrentLocation.ProviderPath.Replace("'", "''")
    $Command = "Set-Location -LiteralPath '$WorkingDirectory';"

    & $Sudo.Source $PowerShell.Source -NoExit -Command $Command
}
