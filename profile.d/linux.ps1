#Requires -Version 7.0

<#
.SYNOPSIS
    Defines Linux-specific PowerShell profile functions.

.DESCRIPTION
    Provides Linux system information, desktop trash operations,
    DNS cache management, and elevated PowerShell access.

    This extension is loaded only on Linux, after the shared
    profile modules.

    Design principles:
      - Register no functions on non-Linux hosts.
      - Keep diagnostic functions pipeline-friendly.
      - Support -WhatIf and -Confirm for destructive operations.
      - Prefer gio for desktop trash integration, with trash-put fallback.
      - Prefer resolvectl for systemd-resolved cache management.
      - Capture native process exit codes immediately.
      - Avoid modifying persistent user or machine configuration.
      - Preserve existing commands when registering compatibility aliases.

.NOTES
    Project: https://github.com/hetfs/pwsh-config
    Module:  profile.d/linux.ps1
    Requires: PowerShell 7.0+
#>

# Do not enable strict mode in a dot-sourced interactive profile module.

if (-not $IsLinux) {
    Write-Verbose 'Skipping Linux-specific profile functions on non-Linux host.'
    return
}

# ---------------------------------------------------------------------------
# Internal Helpers
# ---------------------------------------------------------------------------

function __PwshConfigLinux_GetApplication {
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

function __PwshConfigLinux_InvokeNative {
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

    # Handle native failures explicitly rather than relying on the
    # PowerShell native-command error preference.
    $PSNativeCommandUseErrorActionPreference = $false

    & $FilePath @ArgumentList

    # Capture the native exit code immediately.
    $exitCode = $LASTEXITCODE

    if ($null -eq $exitCode -or $exitCode -ne 0) {
        throw "Command '$FilePath' failed with exit code '$exitCode'."
    }
}

# ---------------------------------------------------------------------------
# File Utilities
# ---------------------------------------------------------------------------

function Remove-ToTrash {
    <#
    .SYNOPSIS
        Moves files and directories to the user's trash.

    .DESCRIPTION
        Uses gio trash when available, falling back to trash-put.

        Items are moved to the desktop trash rather than permanently
        deleted. Supports pipeline input, -WhatIf, and -Confirm.

        Individual failures are reported without stopping the
        remaining pipeline items.

    .PARAMETER Path
        One or more filesystem paths to move to the trash.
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
        # Prefer gio because it integrates with the desktop environment.
        $trashCommand = __PwshConfigLinux_GetApplication -Name 'gio'

        if ($null -eq $trashCommand) {
            $trashCommand = __PwshConfigLinux_GetApplication -Name 'trash-put'
        }

        if ($null -eq $trashCommand) {
            throw (
                'No supported trash utility was found. ' +
                'Install gio or trash-cli.'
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
                    if ($trashCommand.Name -eq 'gio') {
                        __PwshConfigLinux_InvokeNative `
                            -FilePath $trashCommand.Source `
                            -ArgumentList @('trash', '--', $item.FullName)
                    }
                    else {
                        __PwshConfigLinux_InvokeNative `
                            -FilePath $trashCommand.Source `
                            -ArgumentList @('--', $item.FullName)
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

# ---------------------------------------------------------------------------
# Linux System Utilities
# ---------------------------------------------------------------------------

function Get-Uptime {
    <#
    .SYNOPSIS
        Returns Linux system uptime.

    .DESCRIPTION
        Reads /proc/uptime and calculates the elapsed time since boot.

        Returns $null with a warning when the uptime file cannot
        be read or contains invalid data.

    .OUTPUTS
        PSCustomObject containing ComputerName, Uptime, Days,
        Hours, Minutes, and TotalHours.

    .EXAMPLE
        Get-Uptime

    .EXAMPLE
        Get-Uptime | Format-List
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param()

    try {
        $uptimeFile = '/proc/uptime'

        if (-not (Test-Path -LiteralPath $uptimeFile -PathType Leaf)) {
            throw 'The /proc/uptime file is unavailable.'
        }

        $uptimeText = Get-Content `
            -LiteralPath $uptimeFile `
            -Raw `
            -ErrorAction Stop

        $uptimeFields = $uptimeText.Trim() -split '\s+'

        if ($uptimeFields.Count -lt 1 -or [string]::IsNullOrWhiteSpace($uptimeFields[0])) {
            throw 'The /proc/uptime file contains no uptime value.'
        }

        $uptimeSeconds = [double]::Parse(
            $uptimeFields[0],
            [Globalization.NumberStyles]::Float,
            [Globalization.CultureInfo]::InvariantCulture
        )

        if (
            [double]::IsNaN($uptimeSeconds) -or
            [double]::IsInfinity($uptimeSeconds) -or
            $uptimeSeconds -lt 0
        ) {
            throw 'The uptime value is invalid.'
        }

        $uptime = [TimeSpan]::FromSeconds($uptimeSeconds)

        [PSCustomObject]@{
            ComputerName = [Environment]::MachineName
            Uptime       = $uptime
            Days         = [int][math]::Floor($uptime.TotalDays)
            Hours        = $uptime.Hours
            Minutes      = $uptime.Minutes
            TotalHours   = [math]::Round($uptime.TotalHours, 2)
        }
    }
    catch {
        Write-Warning "Could not retrieve Linux system uptime: $($_.Exception.Message)"
        return $null
    }
}

function Get-SystemInfo {
    <#
    .SYNOPSIS
        Returns Linux system information.

    .DESCRIPTION
        Reads distribution information from /etc/os-release and
        retrieves kernel information using uname.

        Returns $null with a warning when required system information
        cannot be retrieved.

    .OUTPUTS
        PSCustomObject containing ComputerName, Distribution,
        DistributionId, Version, PrettyName, Kernel, Architecture,
        PowerShell, and UserName.

    .EXAMPLE
        Get-SystemInfo

    .EXAMPLE
        Get-SystemInfo | Format-List
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param()

    try {
        $osReleasePath = '/etc/os-release'
        $osRelease = @{}

        if (Test-Path -LiteralPath $osReleasePath -PathType Leaf) {
            foreach (
                $line in Get-Content `
                    -LiteralPath $osReleasePath `
                    -ErrorAction Stop
            ) {
                if ($line -match '^\s*([A-Z][A-Z0-9_]*)=(.*)$') {
                    $key = $Matches[1]
                    $value = $Matches[2].Trim()

                    # os-release values may be unquoted, single-quoted,
                    # or double-quoted. Decode supported escapes without
                    # evaluating shell expressions.
                    if (
                        $value.Length -ge 2 -and
                        $value.StartsWith('"') -and
                        $value.EndsWith('"')
                    ) {
                        $value = $value.Substring(1, $value.Length - 2)
                        $value = $value -replace '\\(["\\$`])', '$1'
                    }
                    elseif (
                        $value.Length -ge 2 -and
                        $value.StartsWith("'") -and
                        $value.EndsWith("'")
                    ) {
                        $value = $value.Substring(1, $value.Length - 2)
                    }

                    $osRelease[$key] = $value
                }
            }
        }
        else {
            Write-Warning '/etc/os-release is unavailable; distribution information may be incomplete.'
        }

        $uname = __PwshConfigLinux_GetApplication -Name 'uname'

        if ($null -eq $uname) {
            throw 'The uname executable was not found.'
        }

        $kernelName = @(
            & $uname.Source -s 2>$null
        ) -join ''

        $exitCode = $LASTEXITCODE

        if ($null -eq $exitCode -or $exitCode -ne 0) {
            throw 'uname could not retrieve the kernel name.'
        }

        $kernelRelease = @(
            & $uname.Source -r 2>$null
        ) -join ''

        $exitCode = $LASTEXITCODE

        if ($null -eq $exitCode -or $exitCode -ne 0) {
            throw 'uname could not retrieve the kernel release.'
        }

        $machine = @(
            & $uname.Source -m 2>$null
        ) -join ''

        $exitCode = $LASTEXITCODE

        if ($null -eq $exitCode -or $exitCode -ne 0) {
            throw 'uname could not retrieve the machine architecture.'
        }

        [PSCustomObject]@{
            ComputerName   = [Environment]::MachineName
            Distribution   = $osRelease['NAME']
            DistributionId = $osRelease['ID']
            Version        = $osRelease['VERSION_ID']
            PrettyName     = $osRelease['PRETTY_NAME']
            Kernel         = "$kernelName $kernelRelease"
            Architecture   = $machine
            PowerShell     = $PSVersionTable.PSVersion.ToString()
            UserName       = [Environment]::UserName
        }
    }
    catch {
        Write-Warning "Could not retrieve Linux system information: $($_.Exception.Message)"
        return $null
    }
}

# ---------------------------------------------------------------------------
# Network Utilities
# ---------------------------------------------------------------------------

function Clear-DnsCache {
    <#
    .SYNOPSIS
        Clears a supported Linux DNS resolver cache.

    .DESCRIPTION
        Supports the following resolver cache utilities:

          - resolvectl: systemd-resolved
          - systemd-resolve: older systemd-resolved installations
          - nscd: Name Service Cache Daemon

        The first available supported utility is selected in that order.

        Linux does not have one universal DNS cache. The command only
        affects the cache managed by the selected service.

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
        'Clear Linux DNS resolver cache'
    )) {
        return
    }

    try {
        $resolverCommand = $null
        $arguments = @()

        foreach ($candidate in @(
            @{ Name = 'resolvectl'; Arguments = @('flush-caches') }
            @{ Name = 'systemd-resolve'; Arguments = @('--flush-caches') }
            @{ Name = 'nscd'; Arguments = @('-i', 'hosts') }
        )) {
            $resolverCommand = __PwshConfigLinux_GetApplication `
                -Name $candidate.Name

            if ($null -ne $resolverCommand) {
                $arguments = $candidate.Arguments
                break
            }
        }

        if ($null -eq $resolverCommand) {
            throw (
                'No supported DNS cache utility was found. ' +
                'Supported utilities: resolvectl, systemd-resolve, nscd.'
            )
        }

        __PwshConfigLinux_InvokeNative `
            -FilePath $resolverCommand.Source `
            -ArgumentList $arguments

        if ($resolverCommand.Name -eq 'nscd') {
            Write-Verbose 'Invalidated the nscd hosts cache.'
        }
        else {
            Write-Verbose 'Flushed the systemd-resolved DNS cache.'
        }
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
        Start-AdminPowerShell -Command 'systemctl status --no-pager'
    #>

    [CmdletBinding()]
    param(
        [Parameter()]
        [AllowEmptyString()]
        [string]$Command
    )

    $powerShell = __PwshConfigLinux_GetApplication -Name 'pwsh'

    if ($null -eq $powerShell) {
        throw 'PowerShell 7 (pwsh) was not found.'
    }

    $sudo = __PwshConfigLinux_GetApplication -Name 'sudo'

    if ($null -eq $sudo) {
        throw 'sudo was not found. Install sudo or use your distribution administrative shell.'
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

# ---------------------------------------------------------------------------
# Backward Compatibility
# ---------------------------------------------------------------------------

# Register the old command name only when it is not already owned
# by the user or another module.

$existingAdminShellCommand = Get-Command `
    -Name Start-AdminShell `
    -ErrorAction SilentlyContinue

if ($null -eq $existingAdminShellCommand) {
    Set-Alias `
        -Name Start-AdminShell `
        -Value Start-AdminPowerShell `
        -Scope Global `
        -ErrorAction Stop

    Write-Verbose 'Registered backward-compatible alias: Start-AdminShell.'
}
elseif (
    $existingAdminShellCommand.CommandType -eq 'Alias' -and
    $existingAdminShellCommand.Definition -eq 'Start-AdminPowerShell'
) {
    Write-Verbose 'Backward-compatible alias Start-AdminShell is already registered.'
}
else {
    Write-Verbose 'Preserved the existing Start-AdminShell command.'
}

Write-Verbose 'Linux-specific profile functions loaded.'
