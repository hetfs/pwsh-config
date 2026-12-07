#Requires -Version 7.0

<#
.SYNOPSIS
    Defines general-purpose, cross-platform functions for the PowerShell profile.

.DESCRIPTION
    Provides profile editing, file utilities, optional clipboard helpers,
    ZIP extraction, portable system information, and an explicit network
    utility.

    Design principles:
      - Keep this module shared across Windows, Linux, and macOS.
      - Preserve existing PowerShell commands and aliases.
      - Avoid automatic installation, updates, and maintenance.
      - Require explicit invocation for network operations.
      - Protect existing files from accidental overwrites.
      - Support ShouldProcess for operations that modify files.
      - Keep navigation, Git, optional-tool, and platform-specific
        functions in separate modules.

.NOTES
    Project:  https://github.com/hetfs/pwsh-config
    Module:   04-functions.ps1
    Requires: PowerShell 7.0+
#>

# Do not enable strict mode in a dot-sourced interactive profile module.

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

        Supports -WhatIf and -Confirm.

    .EXAMPLE
        touch notes.txt

    .EXAMPLE
        touch file1.txt, file2.txt

    .EXAMPLE
        touch notes.txt -WhatIf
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

    .DESCRIPTION
        Searches the specified directory recursively.
        Hidden files and directories are included.

    .EXAMPLE
        Find-File -Name '*.ps1'

    .EXAMPLE
        Find-File -Name 'README.md' -Path ./Projects
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0)]
        [ValidateNotNullOrEmpty()]
        [string]$Name,

        [Parameter(Position = 1)]
        [ValidateNotNullOrEmpty()]
        [string]$Path = '.'
    )

    Get-ChildItem `
        -LiteralPath $Path `
        -Filter $Name `
        -File `
        -Recurse `
        -Force `
        -ErrorAction SilentlyContinue
}

# ============================================================
# Clipboard Utilities
# ============================================================

# Clipboard commands are optional. Register helpers only when the
# corresponding PowerShell command is available and the helper name
# is not already in use.

if (
    (Get-Command Set-Clipboard -ErrorAction SilentlyContinue) -and
    -not (Get-Command cpy -ErrorAction SilentlyContinue)
) {
    function global:cpy {
        <#
        .SYNOPSIS
            Copies text to the system clipboard.

        .EXAMPLE
            cpy some text to copy
        #>

        [CmdletBinding()]
        param(
            [Parameter(
                Mandatory,
                Position = 0,
                ValueFromRemainingArguments
            )]
            [string[]]$Text
        )

        Set-Clipboard -Value ($Text -join ' ')
    }
}

if (
    (Get-Command Get-Clipboard -ErrorAction SilentlyContinue) -and
    -not (Get-Command pst -ErrorAction SilentlyContinue)
) {
    function global:pst {
        <#
        .SYNOPSIS
            Retrieves text from the system clipboard.
        #>

        [CmdletBinding()]
        param()

        Get-Clipboard
    }
}

# ============================================================
# Archive Utilities
# ============================================================

# Preserve an existing external, alias, or user-defined unzip command.
# Define this helper only when the name is currently unused.

if (-not (Get-Command unzip -ErrorAction SilentlyContinue)) {
    function global:unzip {
        <#
        .SYNOPSIS
            Extracts a ZIP archive to a destination directory.

        .DESCRIPTION
            Uses Expand-Archive.

            Existing destination contents are protected unless -Force
            is explicitly supplied.

            Supports -WhatIf and -Confirm.

        .EXAMPLE
            unzip ./archive.zip

        .EXAMPLE
            unzip ./archive.zip ./output

        .EXAMPLE
            unzip ./archive.zip ./output -Force

        .EXAMPLE
            unzip ./archive.zip ./output -WhatIf
        #>

        [CmdletBinding(
            SupportsShouldProcess,
            ConfirmImpact = 'Medium'
        )]
        param(
            [Parameter(Mandatory, Position = 0)]
            [ValidateNotNullOrEmpty()]
            [string]$Path,

            [Parameter(Position = 1)]
            [ValidateNotNullOrEmpty()]
            [string]$DestinationPath = '.',

            [switch]$Force
        )

        $Archive = Get-Item -LiteralPath $Path -ErrorAction Stop

        if ($Archive.PSIsContainer) {
            throw "The archive path is a directory: $Path"
        }

        if ($Archive.Extension -ine '.zip') {
            throw "Expected a .zip archive: $Path"
        }

        $Destination = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath(
            $DestinationPath
        )

        $DestinationExists = Test-Path `
            -LiteralPath $Destination `
            -PathType Container

        if (
            (Test-Path -LiteralPath $Destination) -and
            -not $DestinationExists
        ) {
            throw "The destination exists but is not a directory: $Destination"
        }

        if ($DestinationExists -and -not $Force) {
            $ExistingItems = @(
                Get-ChildItem `
                    -LiteralPath $Destination `
                    -Force `
                    -ErrorAction Stop
            )

            if ($ExistingItems.Count -gt 0) {
                throw "Destination contains existing items. Use -Force to allow extraction: $Destination"
            }
        }

        $Action = if ($Force) {
            'Extract ZIP archive and overwrite existing files'
        }
        else {
            'Extract ZIP archive without overwriting existing files'
        }

        if ($PSCmdlet.ShouldProcess(
            $Destination,
            "$Action ($($Archive.FullName))"
        )) {
            if (-not $DestinationExists) {
                New-Item `
                    -ItemType Directory `
                    -Path $Destination `
                    -Force `
                    -ErrorAction Stop |
                    Out-Null
            }

            $ExpandParameters = @{
                LiteralPath     = $Archive.FullName
                DestinationPath = $Destination
                ErrorAction     = 'Stop'
            }

            if ($Force) {
                $ExpandParameters.Force = $true
            }

            Expand-Archive @ExpandParameters
        }
    }
}

# ============================================================
# Network Utilities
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

# ============================================================
# Portable System Utilities
# ============================================================

function Get-Uptime {
    <#
    .SYNOPSIS
        Displays the current system uptime.

    .DESCRIPTION
        Uses the .NET system tick count.
        Does not rely on operating-system-specific commands.

    .EXAMPLE
        Get-Uptime
    #>

    [CmdletBinding()]
    param()

    try {
        $Uptime = [TimeSpan]::FromMilliseconds(
            [Environment]::TickCount64
        )

        [PSCustomObject]@{
            ComputerName = [Environment]::MachineName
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
        Displays basic cross-platform system information.

    .DESCRIPTION
        Uses .NET runtime and environment information.
        Does not use operating-system-specific management APIs.

    .EXAMPLE
        Get-SystemInfo
    #>

    [CmdletBinding()]
    param()

    try {
        [PSCustomObject]@{
            ComputerName    = [Environment]::MachineName
            UserName        = [Environment]::UserName
            OperatingSystem = [Environment]::OSVersion.Platform.ToString()
            OSVersion       = [Environment]::OSVersion.Version.ToString()
            Architecture    = [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString()
            PowerShell      = $PSVersionTable.PSVersion.ToString()
            DotNetVersion   = [System.Runtime.InteropServices.RuntimeInformation]::FrameworkDescription
        }
    }
    catch {
        Write-Error "Could not retrieve system information: $($_.Exception.Message)"
    }
}
