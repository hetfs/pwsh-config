#Requires -Version 7.0

<#
.SYNOPSIS
    Defines macOS-specific PowerShell profile functions.

.DESCRIPTION
    Provides macOS system information, Trash operations,
    DNS cache management, and elevated PowerShell access.

    This extension is loaded only on macOS, after the shared
    profile modules.

    Design principles:
      - Register no functions on non-macOS hosts.
      - Keep diagnostic functions pipeline-friendly.
      - Support -WhatIf and -Confirm for destructive operations.
      - Prefer the trash utility, with Finder as a fallback.
      - Use native macOS utilities for system information.
      - Capture native process exit codes immediately.
      - Avoid modifying persistent user or machine configuration.
      - Preserve existing commands when registering compatibility aliases.

.NOTES
    Project: https://github.com/hetfs/pwsh-config
    Module:  profile.d/macos.ps1
    Requires: PowerShell 7.0+
#>

# Do not enable strict mode in a dot-sourced interactive profile module.

if (-not $IsMacOS) {
    Write-Verbose 'Skipping macOS-specific profile functions on non-macOS host.'
    return
}

# ============================================================================
# Internal Helpers
# ============================================================================

function __PwshConfigMacOS_GetApplication {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name
    )

    Get-Command `
        -Name $Name `
        -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1
}

function __PwshConfigMacOS_InvokeNative {
    <#
    .SYNOPSIS
        Executes a native command and validates its exit code.

    .DESCRIPTION
        Preserves native stdout output and checks the process exit code.
        The exit code is captured immediately after invocation.
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$FilePath,

        [Parameter()]
        [string[]]$ArgumentList = @()
    )

    if (-not (Test-Path -LiteralPath $FilePath -PathType Leaf)) {
        throw "Executable not found: $FilePath"
    }

    $PSNativeCommandUseErrorActionPreference = $false

    & $FilePath @ArgumentList

    $exitCode = $LASTEXITCODE

    if ($null -eq $exitCode -or $exitCode -ne 0) {
        throw "Command '$FilePath' failed with exit code '$exitCode'."
    }
}

# ============================================================================
# File Utilities
# ============================================================================

function Remove-ToTrash {
    <#
    .SYNOPSIS
        Moves files and directories to the user's Trash.

    .DESCRIPTION
        Uses the trash command when available, falling back to
        AppleScript and Finder.

        Items are moved to the desktop Trash rather than permanently
        deleted. Supports pipeline input, -WhatIf, and -Confirm.

        Individual failures are reported without stopping the
        remaining pipeline items.

    .PARAMETER Path
        One or more filesystem paths to move to the Trash.
        Accepts pipeline input by value and through the FullName property.

    .EXAMPLE
        Remove-ToTrash ./old-file.txt

    .EXAMPLE
        Remove-ToTrash ./old-folder -Confirm

    .EXAMPLE
        Get-ChildItem ./old-logs | Remove-ToTrash -WhatIf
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
        $trashCommand = __PwshConfigMacOS_GetApplication -Name 'trash'

        if ($null -eq $trashCommand) {
            $trashCommand = __PwshConfigMacOS_GetApplication -Name 'osascript'
        }

        if ($null -eq $trashCommand) {
            throw (
                'No supported Trash utility was found. ' +
                'Install the trash command or ensure osascript is available.'
            )
        }

        $processedPaths = [System.Collections.Generic.HashSet[string]]::new(
            [StringComparer]::Ordinal
        )
    }

    process {
        foreach ($itemPath in $Path) {
            if ([string]::IsNullOrWhiteSpace($itemPath)) {
                continue
            }

            try {
                $resolvedPaths = @(
                    Resolve-Path `
                        -LiteralPath $itemPath `
                        -ErrorAction Stop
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
                    'Move directory to Trash'
                }
                else {
                    'Move file to Trash'
                }

                if (-not $PSCmdlet.ShouldProcess($item.FullName, $operation)) {
                    continue
                }

                try {
                    if ($trashCommand.Name -eq 'trash') {
                        # Resolve-Path produces an absolute path, so it
                        # cannot be interpreted as a command-line option.
                        __PwshConfigMacOS_InvokeNative `
                            -FilePath $trashCommand.Source `
                            -ArgumentList @($item.FullName)
                    }
                    else {
                        # Pass the path as an AppleScript argument rather
                        # than embedding it in the AppleScript source.
                        $appleScript = @'
on run argv
    tell application "Finder"
        delete POSIX file (item 1 of argv)
    end tell
end run
'@

                        __PwshConfigMacOS_InvokeNative `
                            -FilePath $trashCommand.Source `
                            -ArgumentList @('-e', $appleScript, $item.FullName)
                    }

                    Write-Verbose "Moved to Trash: $($item.FullName)"
                }
                catch {
                    Write-Error -Message (
                        "Could not move '$($item.FullName)' to Trash: $($_.Exception.Message)"
                    ) -ErrorAction Continue
                }
            }
        }
    }
}

# ============================================================================
# macOS System Utilities
# ============================================================================

function Get-Uptime {
    <#
    .SYNOPSIS
        Returns macOS system uptime.

    .DESCRIPTION
        Reads the system boot timestamp through sysctl and calculates
        the elapsed time since boot.

        Returns $null with a warning when the boot timestamp cannot
        be retrieved or contains invalid data.

    .OUTPUTS
        PSCustomObject containing ComputerName, LastBoot, Uptime,
        Days, Hours, Minutes, and TotalHours.

    .EXAMPLE
        Get-Uptime

    .EXAMPLE
        Get-Uptime | Format-List
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param()

    try {
        $sysctl = __PwshConfigMacOS_GetApplication -Name 'sysctl'

        if ($null -eq $sysctl) {
            throw 'The sysctl executable was not found.'
        }

        $bootInformation = @(
            __PwshConfigMacOS_InvokeNative `
                -FilePath $sysctl.Source `
                -ArgumentList @('-n', 'kern.boottime')
        ) -join ''

        $bootMatch = [regex]::Match(
            $bootInformation,
            '\bsec\s*=\s*(\d+)\b'
        )

        if (-not $bootMatch.Success) {
            throw 'Could not parse the system boot timestamp.'
        }

        $bootTimestamp = [long]0

        $parsedTimestamp = [long]::TryParse(
            $bootMatch.Groups[1].Value,
            [Globalization.NumberStyles]::None,
            [Globalization.CultureInfo]::InvariantCulture,
            [ref]$bootTimestamp
        )

        if (-not $parsedTimestamp) {
            throw 'The system boot timestamp is invalid.'
        }

        $bootTime = [DateTimeOffset]::FromUnixTimeSeconds(
            $bootTimestamp
        )

        $lastBoot = $bootTime.LocalDateTime
        $uptime = [DateTimeOffset]::Now - $bootTime

        if ($uptime.TotalSeconds -lt 0) {
            throw 'The calculated system uptime is negative.'
        }

        [PSCustomObject]@{
            ComputerName = [Environment]::MachineName
            LastBoot     = $lastBoot
            Uptime       = $uptime
            Days         = [int][math]::Floor($uptime.TotalDays)
            Hours        = $uptime.Hours
            Minutes      = $uptime.Minutes
            TotalHours   = [math]::Round($uptime.TotalHours, 2)
        }
    }
    catch {
        Write-Warning "Could not retrieve macOS system uptime: $($_.Exception.Message)"
        return $null
    }
}

function Get-SystemInfo {
    <#
    .SYNOPSIS
        Returns macOS system information.

    .DESCRIPTION
        Retrieves operating system information through sw_vers
        and kernel information through uname.

        Returns $null with a warning when required system information
        cannot be retrieved.

    .OUTPUTS
        PSCustomObject containing ComputerName, OperatingSystem,
        Version, Build, Kernel, Architecture, PowerShell, and UserName.

    .EXAMPLE
        Get-SystemInfo

    .EXAMPLE
        Get-SystemInfo | Format-List
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param()

    try {
        $swVers = __PwshConfigMacOS_GetApplication -Name 'sw_vers'
        $uname = __PwshConfigMacOS_GetApplication -Name 'uname'

        if ($null -eq $swVers) {
            throw 'The sw_vers executable was not found.'
        }

        if ($null -eq $uname) {
            throw 'The uname executable was not found.'
        }

        $productName = @(
            __PwshConfigMacOS_InvokeNative `
                -FilePath $swVers.Source `
                -ArgumentList @('-productName')
        ) -join ''

        $productVersion = @(
            __PwshConfigMacOS_InvokeNative `
                -FilePath $swVers.Source `
                -ArgumentList @('-productVersion')
        ) -join ''

        $buildVersion = @(
            __PwshConfigMacOS_InvokeNative `
                -FilePath $swVers.Source `
                -ArgumentList @('-buildVersion')
        ) -join ''

        $kernelName = @(
            __PwshConfigMacOS_InvokeNative `
                -FilePath $uname.Source `
                -ArgumentList @('-s')
        ) -join ''

        $kernelRelease = @(
            __PwshConfigMacOS_InvokeNative `
                -FilePath $uname.Source `
                -ArgumentList @('-r')
        ) -join ''

        $machine = @(
            __PwshConfigMacOS_InvokeNative `
                -FilePath $uname.Source `
                -ArgumentList @('-m')
        ) -join ''

        [PSCustomObject]@{
            ComputerName    = [Environment]::MachineName
            OperatingSystem = $productName
            Version         = $productVersion
            Build           = $buildVersion
            Kernel          = "$kernelName $kernelRelease"
            Architecture    = $machine
            PowerShell      = $PSVersionTable.PSVersion.ToString()
            UserName        = [Environment]::UserName
        }
    }
    catch {
        Write-Warning "Could not retrieve macOS system information: $($_.Exception.Message)"
        return $null
    }
}

# ============================================================================
# Network Utilities
# ============================================================================

function Clear-DnsCache {
    <#
    .SYNOPSIS
        Clears the macOS DNS resolver cache.

    .DESCRIPTION
        Uses dscacheutil to flush the directory service cache and
        sends a hang-up signal to mDNSResponder to refresh its cache.

        macOS does not provide one universal DNS cache command.
        Both operations are attempted.

        The mDNSResponder signal may require administrator privileges.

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
            [Environment]::MachineName,
            'Clear macOS DNS resolver caches'
        )) {
        return
    }

    $failures = [System.Collections.Generic.List[string]]::new()

    $dscacheutil = __PwshConfigMacOS_GetApplication -Name 'dscacheutil'
    $killall = __PwshConfigMacOS_GetApplication -Name 'killall'
    $sudo = __PwshConfigMacOS_GetApplication -Name 'sudo'

    if ($null -eq $dscacheutil) {
        $failures.Add('The dscacheutil executable was not found.')
    }
    else {
        try {
            __PwshConfigMacOS_InvokeNative `
                -FilePath $dscacheutil.Source `
                -ArgumentList @('-flushcache')
        }
        catch {
            $failures.Add(
                "dscacheutil failed: $($_.Exception.Message)"
            )
        }
    }

    if ($null -eq $killall) {
        $failures.Add('The killall executable was not found.')
    }
    else {
        try {
            if ($null -ne $sudo) {
                __PwshConfigMacOS_InvokeNative `
                    -FilePath $sudo.Source `
                    -ArgumentList @(
                        '--'
                        $killall.Source
                        '-HUP'
                        'mDNSResponder'
                    )
            }
            else {
                __PwshConfigMacOS_InvokeNative `
                    -FilePath $killall.Source `
                    -ArgumentList @('-HUP', 'mDNSResponder')
            }
        }
        catch {
            $failures.Add(
                "mDNSResponder cache refresh failed: $($_.Exception.Message)"
            )
        }
    }

    if ($failures.Count -gt 0) {
        Write-Error -Message (
            'One or more DNS cache operations failed: ' +
            ($failures -join ' ')
        ) -ErrorAction Continue

        return
    }

    Write-Verbose 'Flushed macOS DNS resolver caches.'
}

# ============================================================================
# Administrative Utilities
# ============================================================================

function Start-AdminPowerShell {
    <#
    .SYNOPSIS
        Opens an elevated PowerShell 7 session.

    .DESCRIPTION
        Starts a new PowerShell 7 process through sudo in the current
        filesystem working directory.

        sudo handles authentication through its normal terminal
        interaction. The function does not read, store, or forward
        passwords.

        When -Command is supplied, the command runs in the elevated
        PowerShell session. The command is encoded to preserve quoting
        and argument boundaries.

        When -Command is omitted, an interactive elevated session opens.

    .PARAMETER Command
        Optional PowerShell command to execute in the elevated session.

    .EXAMPLE
        Start-AdminPowerShell

    .EXAMPLE
        Start-AdminPowerShell -Command 'Get-Process'

    .EXAMPLE
        Start-AdminPowerShell -Command 'Get-SystemInfo'
    #>

    [CmdletBinding()]
    param(
        [Parameter()]
        [AllowEmptyString()]
        [string]$Command
    )

    $powerShell = __PwshConfigMacOS_GetApplication -Name 'pwsh'

    if ($null -eq $powerShell) {
        throw 'PowerShell 7 (pwsh) was not found.'
    }

    $sudo = __PwshConfigMacOS_GetApplication -Name 'sudo'

    if ($null -eq $sudo) {
        throw 'sudo was not found.'
    }

    $currentLocation = Get-Location

    if ($currentLocation.Provider.Name -ne 'FileSystem') {
        throw 'Start-AdminPowerShell requires a filesystem working directory.'
    }

    $workingDirectory = $currentLocation.ProviderPath.Replace("'", "''")

    $innerCommand = "Set-Location -LiteralPath '$workingDirectory'"

    if (-not [string]::IsNullOrWhiteSpace($Command)) {
        $innerCommand += "; $Command"
    }

    $encodedCommand = [Convert]::ToBase64String(
        [Text.Encoding]::Unicode.GetBytes($innerCommand)
    )

    $arguments = @(
        '--'
        $powerShell.Source
        '-NoExit'
        '-EncodedCommand'
        $encodedCommand
    )

    # Invoke sudo directly so it can interact with the user's terminal.
    # Do not use -S automatically: it reads the password from stdin.
    & $sudo.Source @arguments

    $exitCode = $LASTEXITCODE

    if ($null -ne $exitCode -and $exitCode -ne 0) {
        Write-Warning "The elevated PowerShell process exited with code $exitCode."
    }
}

# ============================================================================
# Backward Compatibility
# ============================================================================

# Register the old command name only when it is not already owned
# by the user or another module.

$existingAdminShellCommand = Get-Command `
    -Name 'Start-AdminShell' `
    -ErrorAction SilentlyContinue

if ($null -eq $existingAdminShellCommand) {
    Set-Alias `
        -Name 'Start-AdminShell' `
        -Value 'Start-AdminPowerShell' `
        -Scope Global `
        -ErrorAction Stop

    Write-Verbose 'Registered backward-compatible alias: Start-AdminShell.'
}
elseif (
    $existingAdminShellCommand.CommandType -eq [System.Management.Automation.CommandTypes]::Alias -and
    $existingAdminShellCommand.Definition -eq 'Start-AdminPowerShell'
) {
    Write-Verbose 'Backward-compatible alias Start-AdminShell is already registered.'
}
else {
    Write-Verbose 'Preserved the existing Start-AdminShell command.'
}

Write-Verbose 'macOS-specific profile functions loaded.'
