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
      - Support -WhatIf and -Confirm for destructive operations.
      - Validate paths and native command results.
      - Preserve existing commands and aliases.
#>

if (-not $IsWindows) {
    Write-Verbose 'Windows profile extension skipped: the current platform is not Windows.'
    return
}

function Remove-ToRecycleBin {
    <#
    .SYNOPSIS
        Moves files and directories to the Windows Recycle Bin.

    .DESCRIPTION
        Accepts filesystem paths from parameters or the pipeline.
        Supports -WhatIf and -Confirm.

    .PARAMETER Path
        One or more filesystem paths to move to the Recycle Bin.

    .EXAMPLE
        Remove-ToRecycleBin -Path '.\temporary.txt'

    .EXAMPLE
        Get-ChildItem -File | Remove-ToRecycleBin -WhatIf
    #>
    [CmdletBinding(
        SupportsShouldProcess = $true,
        ConfirmImpact = 'Medium'
    )]
    param(
        [Parameter(
            Mandatory = $true,
            Position = 0,
            ValueFromPipeline = $true,
            ValueFromPipelineByPropertyName = $true
        )]
        [Alias('FullName')]
        [string[]]$Path
    )

    begin {
        try {
            Add-Type -AssemblyName Microsoft.VisualBasic -ErrorAction Stop
        }
        catch {
            throw "Unable to load the Microsoft.VisualBasic assembly: $($_.Exception.Message)"
        }

        $seenPaths = [System.Collections.Generic.HashSet[string]]::new(
            [System.StringComparer]::OrdinalIgnoreCase
        )
    }

    process {
        foreach ($candidatePath in $Path) {
            try {
                if ([string]::IsNullOrWhiteSpace($candidatePath)) {
                    throw 'The supplied path is empty or contains only whitespace.'
                }

                $resolvedPath = Resolve-Path `
                    -LiteralPath $candidatePath `
                    -ErrorAction Stop

                if ($resolvedPath.Provider.Name -ne 'FileSystem') {
                    throw "The path '$candidatePath' is not a filesystem path."
                }

                $item = Get-Item `
                    -LiteralPath $resolvedPath.ProviderPath `
                    -Force `
                    -ErrorAction Stop

                if (-not $seenPaths.Add($item.FullName)) {
                    Write-Verbose "Skipping duplicate path: $($item.FullName)"
                    continue
                }

                if (-not $PSCmdlet.ShouldProcess(
                    $item.FullName,
                    'Move to the Recycle Bin'
                )) {
                    continue
                }

                if ($item.PSIsContainer) {
                    [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory(
                        $item.FullName,
                        [Microsoft.VisualBasic.FileIO.UIOption]::OnlyErrorDialogs,
                        [Microsoft.VisualBasic.FileIO.RecycleOption]::SendToRecycleBin
                    )
                }
                else {
                    [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile(
                        $item.FullName,
                        [Microsoft.VisualBasic.FileIO.UIOption]::OnlyErrorDialogs,
                        [Microsoft.VisualBasic.FileIO.RecycleOption]::SendToRecycleBin
                    )
                }

                Write-Verbose "Moved to Recycle Bin: $($item.FullName)"
            }
            catch {
                Write-Error `
                    -Message "Unable to move '$candidatePath' to the Recycle Bin: $($_.Exception.Message)" `
                    -Category WriteError `
                    -TargetObject $candidatePath `
                    -ErrorAction Continue
            }
        }
    }
}

function Get-Uptime {
    <#
    .SYNOPSIS
        Gets the Windows system uptime.

    .OUTPUTS
        PSCustomObject containing the computer name, last boot time,
        uptime components, and total uptime in hours.
    #>
    [CmdletBinding()]
    param()

    try {
        $operatingSystem = Get-CimInstance `
            -ClassName Win32_OperatingSystem `
            -ErrorAction Stop

        $lastBoot = [datetime]$operatingSystem.LastBootUpTime
        $uptime = (Get-Date) - $lastBoot

        [pscustomobject]@{
            ComputerName = $env:COMPUTERNAME
            LastBoot     = $lastBoot
            Days         = [int][math]::Floor($uptime.TotalDays)
            Hours        = $uptime.Hours
            Minutes      = $uptime.Minutes
            TotalHours   = [math]::Round($uptime.TotalHours, 2)
        }
    }
    catch {
        Write-Warning "Unable to retrieve system uptime: $($_.Exception.Message)"
    }
}

function Get-SystemInfo {
    <#
    .SYNOPSIS
        Gets basic Windows system information.

    .OUTPUTS
        PSCustomObject containing operating system, hardware,
        architecture, PowerShell, and user information.
    #>
    [CmdletBinding()]
    param()

    try {
        $operatingSystem = Get-CimInstance `
            -ClassName Win32_OperatingSystem `
            -ErrorAction Stop

        $computerSystem = Get-CimInstance `
            -ClassName Win32_ComputerSystem `
            -ErrorAction Stop

        $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()

        [pscustomobject]@{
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
        Write-Warning "Unable to retrieve system information: $($_.Exception.Message)"
    }
}

function Clear-DnsCache {
    <#
    .SYNOPSIS
        Clears the local Windows DNS resolver cache.

    .DESCRIPTION
        Uses Clear-DnsClientCache when available.
        Falls back to ipconfig.exe /flushdns.

        Supports -WhatIf and -Confirm.
    #>
    [CmdletBinding(
        SupportsShouldProcess = $true,
        ConfirmImpact = 'Medium'
    )]
    param()

    if (-not $PSCmdlet.ShouldProcess(
        $env:COMPUTERNAME,
        'Clear the Windows DNS resolver cache'
    )) {
        return
    }

    try {
        $dnsCommand = Get-Command `
            -Name Clear-DnsClientCache `
            -CommandType Cmdlet `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($null -ne $dnsCommand) {
            & $dnsCommand -ErrorAction Stop
            Write-Verbose 'Windows DNS resolver cache cleared using Clear-DnsClientCache.'
            return
        }

        $ipconfig = Get-Command `
            -Name ipconfig.exe `
            -CommandType Application `
            -ErrorAction Stop

        $PSNativeCommandUseErrorActionPreference = $false

        $nativeOutput = & $ipconfig.Source /flushdns 2>&1
        $exitCode = $LASTEXITCODE

        if ($exitCode -ne 0) {
            $outputText = ($nativeOutput | Out-String).Trim()

            throw "ipconfig.exe /flushdns failed with exit code $exitCode. $outputText"
        }

        Write-Verbose 'Windows DNS resolver cache cleared using ipconfig.exe.'
    }
    catch {
        Write-Error `
            -Message "Unable to clear the Windows DNS resolver cache: $($_.Exception.Message)" `
            -Category OperationStopped `
            -TargetObject $env:COMPUTERNAME
    }
}

function Start-AdminPowerShell {
    <#
    .SYNOPSIS
        Opens an elevated PowerShell 7 session.

    .DESCRIPTION
        Starts pwsh.exe with Windows administrator privileges.
        Preserves the current filesystem working directory.

        When -Command is supplied, the command is encoded before
        being passed to the elevated PowerShell process.

    .PARAMETER Command
        Optional PowerShell command to execute in the elevated session.

    .EXAMPLE
        Start-AdminPowerShell

    .EXAMPLE
        Start-AdminPowerShell -Command 'Get-Service'
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0)]
        [string]$Command
    )

    try {
        $pwsh = Get-Command `
            -Name pwsh.exe `
            -CommandType Application `
            -ErrorAction Stop

        $currentLocation = Get-Location

        if ($currentLocation.Provider.Name -ne 'FileSystem') {
            throw 'The current location must be a filesystem directory.'
        }

        $arguments = @('-NoExit')

        if (-not [string]::IsNullOrWhiteSpace($Command)) {
            $encodedCommand = [Convert]::ToBase64String(
                [System.Text.Encoding]::Unicode.GetBytes($Command)
            )

            $arguments += @(
                '-EncodedCommand'
                $encodedCommand
            )
        }

        Start-Process `
            -FilePath $pwsh.Source `
            -Verb RunAs `
            -WorkingDirectory $currentLocation.Path `
            -ArgumentList $arguments `
            -ErrorAction Stop
    }
    catch {
        Write-Error `
            -Message "Unable to start an elevated PowerShell session: $($_.Exception.Message)" `
            -Category OperationStopped `
            -TargetObject 'Start-AdminPowerShell'
    }
}

# Register the compatibility alias only when its name is available.
# Existing functions, aliases, and other commands are preserved.

$existingAdminCommand = Get-Command `
    -Name Start-AdminShell `
    -ErrorAction SilentlyContinue

if ($null -eq $existingAdminCommand) {
    Set-Alias `
        -Name Start-AdminShell `
        -Value Start-AdminPowerShell `
        -Scope Global
}
elseif (
    $existingAdminCommand.CommandType -eq 'Alias' -and
    $existingAdminCommand.Definition -eq 'Start-AdminPowerShell'
) {
    Write-Verbose 'Start-AdminShell compatibility alias is already registered.'
}
else {
    Write-Verbose 'Start-AdminShell already exists and was preserved.'
}

Write-Verbose 'Windows profile extension loaded.'
