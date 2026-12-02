
#Requires -Version 7.0

<#
.SYNOPSIS
    Defines general-purpose functions for the PowerShell profile.

.DESCRIPTION
    Provides profile editing, file utilities, system information,
    administrative shell access, and eza convenience functions.

    Design principles:
      - Preserve existing PowerShell commands and aliases.
      - Avoid automatic installation, updates, and maintenance.
      - Require explicit invocation for network operations.
      - Protect existing files from accidental overwrites.
      - Use the Windows Recycle Bin for trash operations.
      - Support ShouldProcess for destructive operations.
      - Keep navigation and Git functions in separate modules.

.NOTES
    Project: https://github.com/hetfs/pwsh-config
    Module:  04-functions.ps1
    Requires: PowerShell 7.0+
#>

Set-StrictMode -Version Latest

# ============================================================
# Profile Management
# ============================================================

function Edit-Profile {
    <#
    .SYNOPSIS
        Opens the main PowerShell profile configuration.

    .EXAMPLE
        Edit-Profile
    #>

    [CmdletBinding()]
    param()

    $ProfilePath = Get-ProfilePath -RelativePath 'Microsoft.PowerShell_profile.ps1'

    if (-not (Test-Path -LiteralPath $ProfilePath -PathType Leaf)) {
        throw "Profile entry point was not found: $ProfilePath"
    }

    $Editor = Get-ProfileEditor

    if ($null -eq $Editor) {
        throw 'No supported profile editor is available.'
    }

    $EditorPath = if ($Editor.Source) {
        $Editor.Source
    }
    else {
        $Editor.Name
    }

    & $EditorPath $ProfilePath
}

# ============================================================
# File Utilities
# ============================================================

function touch {
    <#
    .SYNOPSIS
        Creates a file or updates an existing file's timestamp.

    .DESCRIPTION
        Creates a new empty file when the specified path does not exist.
        Existing files are never overwritten; only their LastWriteTime
        is updated.

    .EXAMPLE
        touch notes.txt

    .EXAMPLE
        touch file1.txt, file2.txt
    #>

    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(
            Mandatory,
            ValueFromPipeline,
            ValueFromPipelineByPropertyName
        )]
        [Alias('FullName')]
        [string[]]$Path
    )

    process {
        foreach ($FilePath in $Path) {
            if ([string]::IsNullOrWhiteSpace($FilePath)) {
                Write-Warning 'Skipping an empty file path.'
                continue
            }

            try {
                if (Test-Path -LiteralPath $FilePath) {
                    $Item = Get-Item -LiteralPath $FilePath -ErrorAction Stop

                    if ($Item.PSIsContainer) {
                        Write-Warning "Skipping directory: $FilePath"
                        continue
                    }

                    if ($PSCmdlet.ShouldProcess(
                        $Item.FullName,
                        'Update file timestamp'
                    )) {
                        $Item.LastWriteTime = Get-Date
                    }
                }
                else {
                    if ($PSCmdlet.ShouldProcess(
                        $FilePath,
                        'Create empty file'
                    )) {
                        New-Item `
                            -ItemType File `
                            -Path $FilePath `
                            -ErrorAction Stop |
                            Out-Null
                    }
                }
            }
            catch {
                Write-Error "Could not process '$FilePath': $($_.Exception.Message)"
            }
        }
    }
}

function Find-File {
    <#
    .SYNOPSIS
        Searches recursively for files by name.

    .EXAMPLE
        Find-File -Name '*.ps1'

    .EXAMPLE
        Find-File -Name 'README.md' -Path C:\Projects
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0)]
        [string]$Name,

        [Parameter(Position = 1)]
        [string]$Path = '.'
    )

    Get-ChildItem `
        -LiteralPath $Path `
        -Filter $Name `
        -File `
        -Recurse `
        -ErrorAction SilentlyContinue
}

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
        Add-Type -AssemblyName Microsoft.VisualBasic -ErrorAction Stop
    }

    process {
        foreach ($ItemPath in $Path) {
            try {
                $ResolvedPath = Resolve-Path `
                    -LiteralPath $ItemPath `
                    -ErrorAction Stop

                if ($ResolvedPath.Provider.Name -ne 'FileSystem') {
                    Write-Warning "Only filesystem paths are supported: $ItemPath"
                    continue
                }

                $Item = Get-Item `
                    -LiteralPath $ResolvedPath.ProviderPath `
                    -Force `
                    -ErrorAction Stop

                if ($Item.PSIsContainer) {
                    $Operation = 'Move directory to Recycle Bin'
                }
                else {
                    $Operation = 'Move file to Recycle Bin'
                }

                if (-not $PSCmdlet.ShouldProcess($Item.FullName, $Operation)) {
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
            catch {
                Write-Error "Could not recycle '$ItemPath': $($_.Exception.Message)"
            }
        }
    }
}

# ============================================================
# System Utilities
# ============================================================

function Get-PublicIP {
    <#
    .SYNOPSIS
        Retrieves the public IP address.

    .DESCRIPTION
        Makes an HTTPS request only when explicitly invoked.

    .EXAMPLE
        Get-PublicIP
    #>

    [CmdletBinding()]
    param()

    try {
        Invoke-RestMethod `
            -Uri 'https://api.ipify.org' `
            -TimeoutSec 10 `
            -ErrorAction Stop
    }
    catch {
        Write-Error "Could not retrieve the public IP address: $($_.Exception.Message)"
    }
}

function Get-Uptime {
    <#
    .SYNOPSIS
        Displays the Windows system uptime.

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
            LastBoot     = $LastBoot
            Days         = $Uptime.Days
            Hours        = $Uptime.Hours
            Minutes      = $Uptime.Minutes
            TotalHours   = [math]::Round($Uptime.TotalHours, 2)
        }
    }
    catch {
        Write-Error "Could not retrieve system uptime: $($_.Exception.Message)"
    }
}

function Get-SystemInfo {
    <#
    .SYNOPSIS
        Displays basic Windows system information.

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
            ComputerName = $env:COMPUTERNAME
            Manufacturer = $ComputerSystem.Manufacturer
            Model        = $ComputerSystem.Model
            OperatingSystem = $OperatingSystem.Caption
            Version      = $OperatingSystem.Version
            Architecture = $OperatingSystem.OSArchitecture
            PowerShell   = $PSVersionTable.PSVersion.ToString()
            UserName     = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
        }
    }
    catch {
        Write-Error "Could not retrieve system information: $($_.Exception.Message)"
    }
}

function Clear-DnsCache {
    <#
    .SYNOPSIS
        Clears the Windows DNS resolver cache.

    .EXAMPLE
        Clear-DnsCache
    #>

    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
    param()

    if (-not $PSCmdlet.ShouldProcess(
        $env:COMPUTERNAME,
        'Clear Windows DNS resolver cache'
    )) {
        return
    }

    try {
        if (Get-Command Clear-DnsClientCache -ErrorAction SilentlyContinue) {
            Clear-DnsClientCache -ErrorAction Stop
        }
        else {
            $IpConfig = Get-Command ipconfig.exe -CommandType Application -ErrorAction Stop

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
        in the current working directory.

    .EXAMPLE
        Start-AdminShell
    #>

    [CmdletBinding()]
    param()

    $PowerShell = Get-Command `
        -Name pwsh `
        -CommandType Application `
        -ErrorAction SilentlyContinue

    if ($null -eq $PowerShell) {
        throw 'PowerShell 7 (pwsh.exe) was not found.'
    }

    $WorkingDirectory = (Get-Location).ProviderPath

    Start-Process `
        -FilePath $PowerShell.Source `
        -WorkingDirectory $WorkingDirectory `
        -Verb RunAs
}

# ============================================================
# eza Convenience Functions
# ============================================================

if (Test-ProfileCommand -Name 'eza') {

    # --------------------------------------------------------
    # Long listing
    # --------------------------------------------------------

    if (-not (Get-Command ll -ErrorAction SilentlyContinue)) {
        function global:ll {
            eza --long --header --group-directories-first @args
        }
    }

    # --------------------------------------------------------
    # Include hidden files
    # --------------------------------------------------------

    if (-not (Get-Command la -ErrorAction SilentlyContinue)) {
        function global:la {
            eza --long --all --header --group-directories-first @args
        }
    }

    # --------------------------------------------------------
    # Tree listing
    # --------------------------------------------------------

    if (-not (Get-Command lt -ErrorAction SilentlyContinue)) {
        function global:lt {
            eza --tree @args
        }
    }

    if (-not (Get-Command treeg -ErrorAction SilentlyContinue)) {
        function global:treeg {
            eza --tree --git-ignore @args
        }
    }

    if (-not (Get-Command llt -ErrorAction SilentlyContinue)) {
        function global:llt {
            eza --long --tree --header @args
        }
    }

    # --------------------------------------------------------
    # Sorting and directories
    # --------------------------------------------------------

    if (-not (Get-Command lls -ErrorAction SilentlyContinue)) {
        function global:lls {
            eza --long --sort=size --reverse @args
        }
    }

    if (-not (Get-Command lsd -ErrorAction SilentlyContinue)) {
        function global:lsd {
            eza --only-dirs --long --header @args
        }
    }

    # --------------------------------------------------------
    # eza diagnostics
    # --------------------------------------------------------

    if (-not (Get-Command eza-info -ErrorAction SilentlyContinue)) {
        function global:eza-info {
            eza --version
        }
    }

    if (-not (Get-Command eza-test -ErrorAction SilentlyContinue)) {
        function global:eza-test {
            eza --long --header --icons=always --git --group-directories-first .
        }
    }
}
else {
    Write-Verbose 'eza is unavailable; eza convenience functions were not registered.'
}

# ============================================================
# Cleanup
# ============================================================

Remove-Variable `
    -Name ProfilePath, Editor, EditorPath, OperatingSystem, ComputerSystem, `
           LastBoot, Uptime, PowerShell, WorkingDirectory, IpConfig `
    -ErrorAction SilentlyContinue
