#Requires -Version 7.0

<#
.SYNOPSIS
    Defines Linux-specific PowerShell profile functions.

.DESCRIPTION
    Provides Linux system information, desktop trash operations,
    DNS cache management, and elevated PowerShell access.

    This extension is loaded only on Linux, after the shared
    profile modules.

.NOTES
    Project: https://github.com/hetfs/pwsh-config
    Module:  profile.d/linux.ps1
    Requires: PowerShell 7.0+
#>

# Do not enable strict mode in a dot-sourced interactive profile module.

# ============================================================
# File Utilities
# ============================================================

function Remove-ToTrash {
    <#
    .SYNOPSIS
        Moves files and directories to the user's trash.

    .DESCRIPTION
        Uses gio trash or trash-put when available. Items are not
        permanently deleted.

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
        if (-not $IsLinux) {
            throw 'Remove-ToTrash is supported only on Linux.'
        }

        $TrashCommand = Get-Command gio, trash-put `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($null -eq $TrashCommand) {
            throw 'A trash utility is required. Install gio (usually provided by GLib) or trash-cli.'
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
                        'Move item to Trash'
                    )) {
                        continue
                    }

                    if ($TrashCommand.Name -eq 'gio') {
                        & $TrashCommand.Source trash -- $Item.FullName
                    }
                    else {
                        & $TrashCommand.Source -- $Item.FullName
                    }

                    if ($LASTEXITCODE -ne 0) {
                        throw "$($TrashCommand.Name) exited with code $LASTEXITCODE."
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
# Linux System Utilities
# ============================================================

function Get-Uptime {
    <#
    .SYNOPSIS
        Displays Linux system uptime.

    .DESCRIPTION
        Reads the Linux /proc/uptime file and returns the elapsed
        time since the system booted.

    .EXAMPLE
        Get-Uptime
    #>

    [CmdletBinding()]
    param()

    if (-not $IsLinux) {
        throw 'Get-Uptime in this platform extension is supported only on Linux.'
    }

    try {
        $UptimeFile = '/proc/uptime'

        if (-not (Test-Path -LiteralPath $UptimeFile -PathType Leaf)) {
            throw 'The /proc/uptime file is unavailable.'
        }

        $UptimeText = Get-Content -LiteralPath $UptimeFile -Raw -ErrorAction Stop
        $UptimeSeconds = [double](($UptimeText -split '\s+')[0])
        $Uptime = [TimeSpan]::FromSeconds($UptimeSeconds)

        [PSCustomObject]@{
            ComputerName = [System.Environment]::MachineName
            Uptime      = $Uptime
            Days        = [math]::Floor($Uptime.TotalDays)
            Hours       = $Uptime.Hours
            Minutes     = $Uptime.Minutes
            TotalHours  = [math]::Round($Uptime.TotalHours, 2)
        }
    }
    catch {
        Write-Error "Could not retrieve Linux system uptime: $($_.Exception.Message)"
    }
}

function Get-SystemInfo {
    <#
    .SYNOPSIS
        Displays Linux system information.

    .DESCRIPTION
        Reads distribution details from /etc/os-release and uses
        uname for kernel and machine architecture information.

    .EXAMPLE
        Get-SystemInfo
    #>

    [CmdletBinding()]
    param()

    if (-not $IsLinux) {
        throw 'Get-SystemInfo in this platform extension is supported only on Linux.'
    }

    try {
        $OsReleasePath = '/etc/os-release'
        $OsRelease = @{}

        if (Test-Path -LiteralPath $OsReleasePath -PathType Leaf) {
            foreach ($Line in Get-Content -LiteralPath $OsReleasePath -ErrorAction Stop) {
                if ($Line -match '^\s*([A-Z][A-Z0-9_]*)=(.*)$') {
                    $Key = $Matches[1]
                    $Value = $Matches[2].Trim()

                    if (
                        $Value.Length -ge 2 -and
                        (
                            ($Value.StartsWith('"') -and $Value.EndsWith('"')) -or
                            ($Value.StartsWith("'") -and $Value.EndsWith("'"))
                        )
                    ) {
                        $Value = $Value.Substring(1, $Value.Length - 2)
                    }

                    $OsRelease[$Key] = $Value
                }
            }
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
            Distribution   = $OsRelease['NAME']
            DistributionId = $OsRelease['ID']
            Version        = $OsRelease['VERSION_ID']
            PrettyName     = $OsRelease['PRETTY_NAME']
            Kernel        = "$KernelName $KernelRelease"
            Architecture  = $Machine
            PowerShell    = $PSVersionTable.PSVersion.ToString()
            UserName      = [System.Environment]::UserName
        }
    }
    catch {
        Write-Error "Could not retrieve Linux system information: $($_.Exception.Message)"
    }
}

# ============================================================
# Network Utilities
# ============================================================

function Clear-DnsCache {
    <#
    .SYNOPSIS
        Clears a supported Linux DNS resolver cache.

    .DESCRIPTION
        Supports systemd-resolved (resolvectl or systemd-resolve)
        and nscd. Linux does not have one universal DNS cache, so
        the function uses an available cache-management utility.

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

    if (-not $IsLinux) {
        throw 'Clear-DnsCache in this platform extension is supported only on Linux.'
    }

    if (-not $PSCmdlet.ShouldProcess(
        [System.Environment]::MachineName,
        'Clear Linux DNS resolver cache'
    )) {
        return
    }

    try {
        $ResolverCommand = Get-Command resolvectl, systemd-resolve, nscd `
            -CommandType Application `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($null -eq $ResolverCommand) {
            throw 'No supported DNS cache utility was found (resolvectl, systemd-resolve, or nscd).'
        }

        switch ($ResolverCommand.Name) {
            'resolvectl' {
                & $ResolverCommand.Source flush-caches
            }

            'systemd-resolve' {
                & $ResolverCommand.Source --flush-caches
            }

            'nscd' {
                & $ResolverCommand.Source --invalidate=hosts
            }
        }

        if ($LASTEXITCODE -ne 0) {
            throw "$($ResolverCommand.Name) exited with code $LASTEXITCODE."
        }

        Write-Verbose 'DNS resolver cache cleared.'
    }
    catch {
        Write-Error "Could not clear the DNS cache: $($_.Exception.Message)"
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

    if (-not $IsLinux) {
        throw 'Start-AdminShell in this platform extension is supported only on Linux.'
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
        throw 'sudo was not found. Install sudo or use an administrative shell provided by your distribution.'
    }

    $CurrentLocation = Get-Location

    if ($CurrentLocation.Provider.Name -ne 'FileSystem') {
        throw 'Start-AdminShell requires a filesystem working directory.'
    }

    $WorkingDirectory = $CurrentLocation.ProviderPath.Replace("'", "''")
    $Command = "Set-Location -LiteralPath '$WorkingDirectory';"

    & $Sudo.Source $PowerShell.Source -NoExit -Command $Command
}
