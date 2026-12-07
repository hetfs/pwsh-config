#Requires -Version 7.0

<#
.SYNOPSIS
    Defines Windows-specific PowerShell profile functions.

.DESCRIPTION
    Provides Windows system information, Recycle Bin operations,
    DNS cache management, and elevated PowerShell access.

    This extension is loaded only on Windows, after the shared
    profile modules.

.NOTES
    Project: https://github.com/hetfs/pwsh-config
    Module:  profile.d/windows.ps1
    Requires: PowerShell 7.0+
#>

# Do not enable strict mode in a dot-sourced interactive profile module.

# ============================================================
# File Utilities
# ============================================================

function Remove-ToRecycleBin {
    <#
    .SYNOPSIS
        Moves files and directories to the Windows Recycle Bin.

    .DESCRIPTION
        Uses Microsoft.VisualBasic.FileIO instead of permanently
        deleting items.

        Supports -WhatIf and -Confirm.

    .EXAMPLE
        Remove-ToRecycleBin .\old-file.txt

    .EXAMPLE
        Remove-ToRecycleBin .\old-folder -Confirm

    .EXAMPLE
        Remove-ToRecycleBin .\old-file.txt -WhatIf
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
        if (-not $IsWindows) {
            throw 'Remove-ToRecycleBin is supported only on Windows.'
        }

        try {
            Add-Type -AssemblyName Microsoft.VisualBasic -ErrorAction Stop
        }
        catch {
            throw "Could not load Microsoft.VisualBasic for Recycle Bin operations: $($_.Exception.Message)"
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

                    $Operation = if ($Item.PSIsContainer) {
                        'Move directory to Recycle Bin'
                    }
                    else {
                        'Move file to Recycle Bin'
                    }

                    if (-not $PSCmdlet.ShouldProcess(
                        $Item.FullName,
                        $Operation
                    )) {
                        continue
                    }

                    if ($Item.PSIsContainer) {
                        [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory(
                            $Item.FullName,
                            [Microsoft.VisualBasic.FileIO.UIOption]::OnlyErrorDialogs,
                            [Microsoft.VisualBasic.FileIO.RecycleOption]::SendToRecycleBin
                        )
                    }
                    else {
                        [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile(
                            $Item.FullName,
                            [Microsoft.VisualBasic.FileIO.UIOption]::OnlyErrorDialogs,
                            [Microsoft.VisualBasic.FileIO.RecycleOption]::SendToRecycleBin
                        )
                    }

                    Write-Verbose "Moved to Recycle Bin: $($Item.FullName)"
                }
            }
            catch {
                Write-Error "Could not recycle '$ItemPath': $($_.Exception.Message)"
            }
        }
    }
}

# ============================================================
# Windows System Utilities
# ============================================================

function Get-Uptime {
    <#
    .SYNOPSIS
        Displays Windows system uptime.

    .DESCRIPTION
        Uses Win32_OperatingSystem to retrieve the last boot time.

    .EXAMPLE
        Get-Uptime
    #>

    [CmdletBinding()]
    param()

    try {
        $OperatingSystem = Get-CimInstance `
            -ClassName Win32_OperatingSystem `
            -ErrorAction Stop

        $LastBoot = $OperatingSystem.LastBootUpTime
        $Uptime = (Get-Date) - $LastBoot

        [PSCustomObject]@{
            ComputerName = $env:COMPUTERNAME
            LastBoot    = $LastBoot
            Days        = $Uptime.Days
            Hours       = $Uptime.Hours
            Minutes     = $Uptime.Minutes
            TotalHours  = [math]::Round($Uptime.TotalHours, 2)
        }
    }
    catch {
        Write-Error "Could not retrieve system uptime: $($_.Exception.Message)"
    }
}

function Get-SystemInfo {
    <#
    .SYNOPSIS
        Displays detailed Windows system information.

    .DESCRIPTION
        Uses Windows CIM classes to retrieve manufacturer, model,
        operating system, and Windows user identity.

    .EXAMPLE
        Get-SystemInfo
    #>

    [CmdletBinding()]
    param()

    try {
        $OperatingSystem = Get-CimInstance `
            -ClassName Win32_OperatingSystem `
            -ErrorAction Stop

        $ComputerSystem = Get-CimInstance `
            -ClassName Win32_ComputerSystem `
            -ErrorAction Stop

        [PSCustomObject]@{
            ComputerName    = $env:COMPUTERNAME
            Manufacturer    = $ComputerSystem.Manufacturer
            Model           = $ComputerSystem.Model
            OperatingSystem = $OperatingSystem.Caption
            Version         = $OperatingSystem.Version
            Architecture    = $OperatingSystem.OSArchitecture
            PowerShell      = $PSVersionTable.PSVersion.ToString()
            UserName        = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
        }
    }
    catch {
        Write-Error "Could not retrieve system information: $($_.Exception.Message)"
    }
}

# ============================================================
# Network Utilities
# ============================================================

function Clear-DnsCache {
    <#
    .SYNOPSIS
        Clears the Windows DNS resolver cache.

    .DESCRIPTION
        Requires explicit invocation and supports -WhatIf and -Confirm.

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

    if (-not $PSCmdlet.ShouldProcess(
        $env:COMPUTERNAME,
        'Clear Windows DNS resolver cache'
    )) {
        return
    }

    try {
        $DnsCommand = Get-Command `
            -Name Clear-DnsClientCache `
            -CommandType Cmdlet `
            -ErrorAction SilentlyContinue

        if ($null -ne $DnsCommand) {
            Clear-DnsClientCache -ErrorAction Stop
        }
        else {
            $IpConfig = Get-Command `
                -Name ipconfig.exe `
                -CommandType Application `
                -ErrorAction Stop

            & $IpConfig.Source /flushdns

            if ($LASTEXITCODE -ne 0) {
                throw "ipconfig.exe exited with code $LASTEXITCODE."
            }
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
        Starts a new PowerShell process with administrator privileges
        in the current filesystem working directory.

    .EXAMPLE
        Start-AdminShell
    #>

    [CmdletBinding()]
    param()

    if (-not $IsWindows) {
        throw 'Start-AdminShell is supported only on Windows.'
    }

    $PowerShell = Get-Command `
        -Name pwsh.exe `
        -CommandType Application `
        -ErrorAction SilentlyContinue

    if ($null -eq $PowerShell) {
        $PowerShell = Get-Command `
            -Name pwsh `
            -CommandType Application `
            -ErrorAction SilentlyContinue
    }

    if ($null -eq $PowerShell) {
        throw 'PowerShell 7 (pwsh.exe) was not found.'
    }

    $CurrentLocation = Get-Location

    if ($CurrentLocation.Provider.Name -ne 'FileSystem') {
        throw 'Start-AdminShell requires a filesystem working directory.'
    }

    $WorkingDirectory = $CurrentLocation.ProviderPath

    Start-Process `
        -FilePath $PowerShell.Source `
        -WorkingDirectory $WorkingDirectory `
        -Verb RunAs
}

