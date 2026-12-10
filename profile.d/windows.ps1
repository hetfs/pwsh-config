#Requires -Version 7.0

<#
.SYNOPSIS
    Defines Windows-specific PowerShell profile functions.

.DESCRIPTION
    Provides Windows system information, Recycle Bin operations,
    DNS cache management, and elevated PowerShell access.

    This extension is loaded only on Windows, after the shared
    profile modules.

    Design principles:
      - Register no functions on non-Windows hosts.
      - Keep diagnostic functions pipeline-friendly.
      - Use CIM instead of legacy WMI.
      - Support -WhatIf and -Confirm for destructive operations.
      - Prefer PowerShell cmdlets over external executables.
      - Capture native process exit codes immediately.
      - Preserve existing user-defined commands and aliases.
      - Avoid persistent user or machine configuration changes.

.NOTES
    Project: https://github.com/hetfs/pwsh-config
    Module:  profile.d/windows.ps1
    Requires: PowerShell 7.0+
#>

# Do not enable strict mode in a dot-sourced interactive profile module.

if (-not $IsWindows) {
    Write-Verbose 'Skipping Windows-specific profile functions on non-Windows host.'
    return
}

# ---------------------------------------------------------------------------
# File Utilities
# ---------------------------------------------------------------------------

function Remove-ToRecycleBin {
    <#
    .SYNOPSIS
        Moves files and directories to the Windows Recycle Bin.

    .DESCRIPTION
        Uses Microsoft.VisualBasic.FileIO instead of permanently
        deleting filesystem items.

        Supports pipeline input and per-item error handling.
        Duplicate paths within the same pipeline invocation are
        processed only once.

    .PARAMETER Path
        One or more filesystem paths to recycle.
        Accepts pipeline input by value or through the FullName property.

    .EXAMPLE
        Remove-ToRecycleBin .\old-file.txt

    .EXAMPLE
        Remove-ToRecycleBin .\old-folder -Confirm

    .EXAMPLE
        Get-ChildItem .\old-logs | Remove-ToRecycleBin -WhatIf
    #>

    [CmdletBinding(
        SupportsShouldProcess = $true,
        ConfirmImpact = 'Medium'
    )]
    param(
        [Parameter(
            Mandatory = $true,
            ValueFromPipeline = $true,
            ValueFromPipelineByPropertyName = $true
        )]
        [Alias('FullName')]
        [ValidateNotNullOrEmpty()]
        [string[]]$Path
    )

    begin {
        try {
            Add-Type -AssemblyName Microsoft.VisualBasic -ErrorAction Stop
        }
        catch {
            throw "Could not load Microsoft.VisualBasic: $($_.Exception.Message)"
        }

        $processedPaths = [System.Collections.Generic.HashSet[string]]::new(
            [StringComparer]::OrdinalIgnoreCase
        )
    }

    process {
        foreach ($itemPath in $Path) {
            if ([string]::IsNullOrWhiteSpace($itemPath)) {
                continue
            }

            try {
                $resolvedPaths = @(
                    Resolve-Path -LiteralPath $itemPath -ErrorAction Stop
                )
            }
            catch {
                Write-Error -Message (
                    "Could not resolve path '$itemPath': $($_.Exception.Message)"
                ) -ErrorAction Continue

                continue
            }

            foreach ($resolvedPath in $resolvedPaths) {
                if ($resolvedPath.Provider.Name -ne 'FileSystem') {
                    Write-Warning "Only filesystem paths are supported: $itemPath"
                    continue
                }

                $fullPath = $resolvedPath.ProviderPath

                if (-not $processedPaths.Add($fullPath)) {
                    Write-Verbose "Skipping duplicate path: $fullPath"
                    continue
                }

                try {
                    $item = Get-Item `
                        -LiteralPath $fullPath `
                        -Force `
                        -ErrorAction Stop
                }
                catch {
                    Write-Error -Message (
                        "Could not inspect '$fullPath': $($_.Exception.Message)"
                    ) -ErrorAction Continue

                    continue
                }

                $operation = if ($item.PSIsContainer) {
                    'Move directory to Recycle Bin'
                }
                else {
                    'Move file to Recycle Bin'
                }

                if (-not $PSCmdlet.ShouldProcess($item.FullName, $operation)) {
                    continue
                }

                try {
                    if ($item.PSIsContainer) {
                        [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory(
                            $item.FullName,
                            [Microsoft.VisualBasic.FileIO.UIOption]::DoNothing,
                            [Microsoft.VisualBasic.FileIO.RecycleOption]::SendToRecycleBin
                        )
                    }
                    else {
                        [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile(
                            $item.FullName,
                            [Microsoft.VisualBasic.FileIO.UIOption]::DoNothing,
                            [Microsoft.VisualBasic.FileIO.RecycleOption]::SendToRecycleBin
                        )
                    }

                    Write-Verbose "Moved to Recycle Bin: $($item.FullName)"
                }
                catch {
                    Write-Error -Message (
                        "Could not recycle '$($item.FullName)': $($_.Exception.Message)"
                    ) -ErrorAction Continue
                }
            }
        }
    }
}

# ---------------------------------------------------------------------------
# Windows System Utilities
# ---------------------------------------------------------------------------

function Get-Uptime {
    <#
    .SYNOPSIS
        Returns Windows system uptime.

    .DESCRIPTION
        Retrieves the last boot time through Win32_OperatingSystem
        and calculates the elapsed time.

        Returns $null with a warning when CIM retrieval fails.

    .OUTPUTS
        PSCustomObject with ComputerName, LastBoot, Days, Hours,
        Minutes, and TotalHours.

    .EXAMPLE
        Get-Uptime

    .EXAMPLE
        Get-Uptime | Format-List
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param()

    try {
        $operatingSystem = Get-CimInstance `
            -ClassName Win32_OperatingSystem `
            -ErrorAction Stop

        if ($null -eq $operatingSystem.LastBootUpTime) {
            Write-Warning 'Win32_OperatingSystem did not return LastBootUpTime.'
            return $null
        }

        $lastBoot = $operatingSystem.LastBootUpTime
        $uptime = (Get-Date) - $lastBoot

        [PSCustomObject]@{
            ComputerName = $env:COMPUTERNAME
            LastBoot     = $lastBoot
            Days         = [int][math]::Floor($uptime.TotalDays)
            Hours        = $uptime.Hours
            Minutes      = $uptime.Minutes
            TotalHours   = [math]::Round($uptime.TotalHours, 2)
        }
    }
    catch {
        Write-Warning "Could not retrieve system uptime: $($_.Exception.Message)"
        return $null
    }
}

function Get-SystemInfo {
    <#
    .SYNOPSIS
        Returns detailed Windows system information.

    .DESCRIPTION
        Uses CIM to retrieve computer manufacturer, model,
        operating system details, and architecture.

        Returns $null with a warning when retrieval fails.

    .OUTPUTS
        PSCustomObject containing computer, operating system,
        PowerShell, and user information.

    .EXAMPLE
        Get-SystemInfo

    .EXAMPLE
        Get-SystemInfo | Format-List
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param()

    try {
        $operatingSystem = Get-CimInstance `
            -ClassName Win32_OperatingSystem `
            -ErrorAction Stop

        $computerSystem = Get-CimInstance `
            -ClassName Win32_ComputerSystem `
            -ErrorAction Stop

        $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()

        [PSCustomObject]@{
            ComputerName    = $env:COMPUTERNAME
            Manufacturer    = $computerSystem.Manufacturer
            Model           = $computerSystem.Model
            OperatingSystem = $operatingSystem.Caption
            Version         = $operatingSystem.Version
            BuildNumber     = $operatingSystem.BuildNumber
            Architecture    = $operatingSystem.OSArchitecture
            PowerShell      = $PSVersionTable.PSVersion.ToString()
            UserName        = $identity.Name
        }
    }
    catch {
        Write-Warning "Could not retrieve system information: $($_.Exception.Message)"
        return $null
    }
}

# ---------------------------------------------------------------------------
# Network Utilities
# ---------------------------------------------------------------------------

function Clear-DnsCache {
    <#
    .SYNOPSIS
        Clears the Windows DNS resolver cache.

    .DESCRIPTION
        Uses Clear-DnsClientCache when available.
        Falls back to ipconfig.exe /flushdns when the cmdlet
        is unavailable.

        Supports -WhatIf and -Confirm.

    .EXAMPLE
        Clear-DnsCache

    .EXAMPLE
        Clear-DnsCache -WhatIf
    #>

    [CmdletBinding(
        SupportsShouldProcess = $true,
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
        $dnsCommand = Get-Command `
            -Name Clear-DnsClientCache `
            -CommandType Cmdlet `
            -ErrorAction SilentlyContinue

        if ($null -ne $dnsCommand) {
            Clear-DnsClientCache -ErrorAction Stop
        }
        else {
            $ipConfig = Get-Command `
                -Name ipconfig.exe `
                -CommandType Application `
                -ErrorAction Stop

            # Keep native process error handling explicit.
            $PSNativeCommandUseErrorActionPreference = $false

            & $ipConfig.Source /flushdns

            # Capture the native exit code immediately.
            $exitCode = $LASTEXITCODE

            if ($null -eq $exitCode -or $exitCode -ne 0) {
                throw "ipconfig.exe failed with exit code '$exitCode'."
            }
        }

        Write-Verbose 'Windows DNS resolver cache cleared.'
    }
    catch {
        Write-Error -Message (
            "Could not clear the DNS cache: $($_.Exception.Message)"
        ) -ErrorAction Continue
    }
}

# ---------------------------------------------------------------------------
# Administrative Utilities
# ---------------------------------------------------------------------------

function Start-AdminPowerShell {
    <#
    .SYNOPSIS
        Opens an elevated PowerShell 7 session.

    .DESCRIPTION
        Starts a new PowerShell 7 process with administrator privileges
        in the current filesystem working directory.

        When -Command is supplied, the command runs in the elevated
        session. The command is encoded as UTF-16LE Base64 to preserve
        quoting and prevent argument-boundary problems.

        When -Command is omitted, an interactive elevated session opens.

    .PARAMETER Command
        Optional PowerShell command to execute in the elevated session.

    .EXAMPLE
        Start-AdminPowerShell

    .EXAMPLE
        Start-AdminPowerShell -Command 'Get-Service | Where-Object Status -eq "Stopped"'
    #>

    [CmdletBinding()]
    param(
        [Parameter()]
        [AllowEmptyString()]
        [string]$Command
    )

    $powerShell = Get-Command `
        -Name pwsh.exe `
        -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    if ($null -eq $powerShell) {
        throw 'PowerShell 7 (pwsh.exe) was not found.'
    }

    $currentLocation = Get-Location

    if ($currentLocation.Provider.Name -ne 'FileSystem') {
        throw 'Start-AdminPowerShell requires a filesystem working directory.'
    }

    $workingDirectory = $currentLocation.ProviderPath

    $startProcessParameters = @{
        FilePath         = $powerShell.Source
        WorkingDirectory = $workingDirectory
        Verb             = 'RunAs'
        ErrorAction      = 'Stop'
    }

    if (-not [string]::IsNullOrWhiteSpace($Command)) {
        $encodedCommand = [Convert]::ToBase64String(
            [Text.Encoding]::Unicode.GetBytes($Command)
        )

        $startProcessParameters.ArgumentList = @(
            '-NoExit'
            '-EncodedCommand'
            $encodedCommand
        )
    }

    Start-Process @startProcessParameters
}

# ---------------------------------------------------------------------------
# Backward Compatibility
# ---------------------------------------------------------------------------

# Preserve an existing command named Start-AdminShell.
$existingAdminShellCommand = Get-Command `
    -Name Start-AdminShell `
    -ErrorAction SilentlyContinue

if ($null -eq $existingAdminShellCommand) {
    Set-Alias `
        -Name Start-AdminShell `
        -Value Start-AdminPowerShell `
        -Scope Global `
        -ErrorAction Stop

    Write-Verbose 'Registered backward-compatible alias: Start-AdminShell'
}
elseif (
    $existingAdminShellCommand.CommandType -eq 'Alias' -and
    $existingAdminShellCommand.Definition -eq 'Start-AdminPowerShell'
) {
    Write-Verbose 'Backward-compatible alias Start-AdminShell is already registered.'
}
else {
    Write-Warning (
        'Start-AdminShell already belongs to another command. ' +
        'The existing command was preserved.'
    )
}

Write-Verbose 'Windows-specific profile functions loaded.'

