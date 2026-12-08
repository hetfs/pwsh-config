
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
# Diagnostics
# ============================================================

function Write-ProfileFunctionsDiagnostic {
    <#
    .SYNOPSIS
        Writes a diagnostic message for this profile module.

    .DESCRIPTION
        Delegates to the shared diagnostic function when available.
        Provides a fallback for isolated module loading and testing.
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Loaded', 'Skipped', 'Warning', 'Error', 'Info')]
        [string]$Status,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Message
    )

    $DiagnosticCommand = Get-Command `
        -Name Write-PwshConfigDiagnostic `
        -CommandType Function `
        -ErrorAction SilentlyContinue

    if ($null -ne $DiagnosticCommand) {
        Write-PwshConfigDiagnostic `
            -Module '04-functions.ps1' `
            -Status $Status `
            -Message $Message

        return
    }

    switch ($Status) {
        'Error' {
            Write-Error $Message -ErrorAction Continue
        }

        'Warning' {
            Write-Warning $Message -WarningAction Continue
        }

        default {
            Write-Verbose $Message
        }
    }
}

# ============================================================
# Profile Management
# ============================================================

function Edit-Profile {
    <#
    .SYNOPSIS
        Opens the main PowerShell profile configuration.

    .DESCRIPTION
        Uses Get-ProfileEditor from 02-editor.ps1 to resolve the
        configured editor. Does not implement a separate editor
        discovery or fallback mechanism.

    .OUTPUTS
        System.Object

    .EXAMPLE
        Edit-Profile
    #>

    [CmdletBinding()]
    param()

    $ProfilePath = [string]$PROFILE

    if (Get-Command -Name Get-ProfilePath -CommandType Function -ErrorAction SilentlyContinue) {
        try {
            $ResolvedProfilePath = Get-ProfilePath `
                -RelativePath 'Microsoft.PowerShell_profile.ps1'

            if (-not [string]::IsNullOrWhiteSpace([string]$ResolvedProfilePath)) {
                $ProfilePath = [string]$ResolvedProfilePath
            }
        }
        catch {
            Write-ProfileFunctionsDiagnostic `
                -Status Warning `
                -Message (
                    'Could not resolve the managed profile path. ' +
                    "Using the active profile path instead. $($_.Exception.Message)"
                )
        }
    }

    if ([string]::IsNullOrWhiteSpace($ProfilePath)) {
        throw 'The active PowerShell profile path is unavailable.'
    }

    if (-not (Test-Path -LiteralPath $ProfilePath -PathType Leaf)) {
        throw "Profile entry point was not found: $ProfilePath"
    }

    $EditorResolver = Get-Command `
        -Name Get-ProfileEditor `
        -CommandType Function `
        -ErrorAction SilentlyContinue

    if ($null -eq $EditorResolver) {
        throw (
            'Get-ProfileEditor is unavailable. Ensure 02-editor.ps1 ' +
            'is loaded before invoking Edit-Profile.'
        )
    }

    try {
        $Editor = Get-ProfileEditor
    }
    catch {
        throw "Could not resolve the configured profile editor: $($_.Exception.Message)"
    }

    if (
        $null -eq $Editor -or
        $Editor -isnot [System.Management.Automation.CommandInfo] -or
        $Editor.CommandType -ne [System.Management.Automation.CommandTypes]::Application
    ) {
        throw 'Get-ProfileEditor did not return a valid executable application.'
    }

    $EditorPath = if (-not [string]::IsNullOrWhiteSpace([string]$Editor.Path)) {
        [string]$Editor.Path
    }
    elseif (-not [string]::IsNullOrWhiteSpace([string]$Editor.Source)) {
        [string]$Editor.Source
    }
    else {
        $null
    }

    if (
        [string]::IsNullOrWhiteSpace($EditorPath) -or
        -not (Test-Path -LiteralPath $EditorPath -PathType Leaf)
    ) {
        throw 'The configured profile editor does not resolve to an existing executable.'
    }

    Write-ProfileFunctionsDiagnostic `
        -Status Info `
        -Message "Opening the PowerShell profile with $EditorPath."

    & $EditorPath $ProfilePath
}

# ============================================================
# File Utilities
# ============================================================

# Preserve an existing alias, function, cmdlet, or application
# named touch. Define the profile helper only when the name is free.

if (-not (Get-Command -Name touch -ErrorAction SilentlyContinue)) {
    function touch {
        <#
        .SYNOPSIS
            Creates a file or updates an existing file's timestamp.

        .DESCRIPTION
            Creates a new empty file when the specified path does not exist.
            Existing files are never overwritten; only their LastWriteTime
            is updated.

            A directory is never modified.

            Supports -WhatIf and -Confirm.

        .OUTPUTS
            System.IO.FileInfo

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
            [ValidateNotNullOrEmpty()]
            [string[]]$Path
        )

        process {
            foreach ($FilePath in $Path) {
                if ([string]::IsNullOrWhiteSpace($FilePath)) {
                    Write-ProfileFunctionsDiagnostic `
                        -Status Warning `
                        -Message 'Skipping an empty file path.'

                    continue
                }

                try {
                    if ((Get-Location).Provider.Name -ne 'FileSystem') {
                        throw 'touch requires a FileSystem location.'
                    }

                    $ResolvedPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath(
                        $FilePath
                    )

                    if (Test-Path -LiteralPath $ResolvedPath) {
                        $Item = Get-Item `
                            -LiteralPath $ResolvedPath `
                            -ErrorAction Stop

                        if ($Item.PSIsContainer) {
                            Write-ProfileFunctionsDiagnostic `
                                -Status Warning `
                                -Message "Skipping directory: $FilePath"

                            continue
                        }

                        if ($PSCmdlet.ShouldProcess(
                            $Item.FullName,
                            'Update file timestamp'
                        )) {
                            [System.IO.File]::SetLastWriteTime(
                                $Item.FullName,
                                [DateTime]::Now
                            )

                            Get-Item -LiteralPath $Item.FullName
                        }
                    }
                    else {
                        if ($PSCmdlet.ShouldProcess(
                            $ResolvedPath,
                            'Create empty file'
                        )) {
                            $ParentPath = [System.IO.Path]::GetDirectoryName(
                                $ResolvedPath
                            )

                            if (
                                -not [string]::IsNullOrWhiteSpace($ParentPath) -and
                                -not (
                                    Test-Path `
                                        -LiteralPath $ParentPath `
                                        -PathType Container
                                )
                            ) {
                                throw "Parent directory does not exist: $ParentPath"
                            }

                            # The initial existence check is subject to a
                            # race with other processes. CreateNew provides
                            # the final atomic protection against overwrites.
                            $Stream = [System.IO.File]::Open(
                                $ResolvedPath,
                                [System.IO.FileMode]::CreateNew,
                                [System.IO.FileAccess]::Write,
                                [System.IO.FileShare]::None
                            )

                            try {
                                # The file is intentionally empty.
                            }
                            finally {
                                $Stream.Dispose()
                            }

                            Get-Item -LiteralPath $ResolvedPath
                        }
                    }
                }
                catch {
                    Write-ProfileFunctionsDiagnostic `
                        -Status Error `
                        -Message "Could not process '$FilePath': $($_.Exception.Message)"
                }
            }
        }
    }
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

        .DESCRIPTION
            Joins the supplied arguments with spaces and copies the
            resulting string to the system clipboard.

        .OUTPUTS
            None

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
            [ValidateNotNullOrEmpty()]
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

        .OUTPUTS
            System.String

        .EXAMPLE
            pst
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
            Uses the .NET ZIP extraction API.

            Without -Force, extraction is rejected when the destination
            directory contains existing items.

            With -Force, existing files with matching archive paths can
            be overwritten. Unrelated destination files are not deleted.

            ZIP entry paths are handled by the .NET extraction API, which
            validates extraction paths against directory traversal.

            Supports -WhatIf and -Confirm.

        .OUTPUTS
            None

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

        if ((Get-Location).Provider.Name -ne 'FileSystem') {
            throw 'ZIP extraction requires a FileSystem location.'
        }

        $Archive = Get-Item -LiteralPath $Path -ErrorAction Stop

        if ($Archive.PSIsContainer) {
            throw "The archive path is a directory: $Path"
        }

        if ($Archive.Extension -ine '.zip') {
            throw "Expected a .zip archive: $Path"
        }

        $ArchivePath = $Archive.FullName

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
                throw (
                    'Destination contains existing items. Use -Force to ' +
                    "allow extraction without deleting unrelated files: $Destination"
                )
            }
        }

        $Action = if ($Force) {
            'Extract ZIP archive and overwrite matching files'
        }
        else {
            'Extract ZIP archive without overwriting existing files'
        }

        if ($PSCmdlet.ShouldProcess(
            $Destination,
            "$Action ($ArchivePath)"
        )) {
            if (-not $DestinationExists) {
                New-Item `
                    -ItemType Directory `
                    -Path $Destination `
                    -Force `
                    -ErrorAction Stop |
                    Out-Null
            }

            try {
                # The overload with overwriteFiles is available in the
                # .NET runtime used by PowerShell 7.
                Add-Type `
                    -AssemblyName System.IO.Compression.ZipFile `
                    -ErrorAction Stop

                [System.IO.Compression.ZipFile]::ExtractToDirectory(
                    $ArchivePath,
                    $Destination,
                    [bool]$Force
                )

                Write-ProfileFunctionsDiagnostic `
                    -Status Info `
                    -Message "Extracted '$ArchivePath' to '$Destination'."
            }
            catch {
                Write-ProfileFunctionsDiagnostic `
                    -Status Error `
                    -Message "Could not extract '$ArchivePath': $($_.Exception.Message)"

                throw
            }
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
        Makes HTTPS requests only when explicitly invoked.

        Tries multiple public IP lookup services in sequence. Returns
        the first valid IPv4 or IPv6 address.

        Returns $null and writes a warning if all services fail.

    .OUTPUTS
        System.String
        System.String[]
        $null

    .EXAMPLE
        Get-PublicIP
    #>

    [CmdletBinding()]
    param()

    $Providers = @(
        'https://api.ipify.org'
        'https://icanhazip.com'
        'https://checkip.amazonaws.com'
    )

    foreach ($Provider in $Providers) {
        try {
            $Response = Invoke-RestMethod `
                -Uri $Provider `
                -Method Get `
                -TimeoutSec 10 `
                -ErrorAction Stop

            $Address = ([string]$Response).Trim()

            if ([string]::IsNullOrWhiteSpace($Address)) {
                throw 'The lookup service returned an empty response.'
            }

            $ParsedAddress = $null

            if (
                -not [System.Net.IPAddress]::TryParse(
                    $Address,
                    [ref]$ParsedAddress
                )
            ) {
                throw 'The lookup service returned an invalid IP address.'
            }

            return $Address
        }
        catch {
            Write-Verbose (
                "Public IP provider '$Provider' failed: " +
                $_.Exception.Message
            )
        }
    }

    Write-ProfileFunctionsDiagnostic `
        -Status Warning `
        -Message 'Could not retrieve a valid public IP address from the available providers.'

    return $null
}

# ============================================================
# Portable System Utilities
# ============================================================

function Get-PortableSystemInfo {
    <#
    .SYNOPSIS
        Retrieves basic cross-platform system information.

    .DESCRIPTION
        Uses .NET runtime and environment information.

        This shared function does not use operating-system-specific
        management APIs. Platform-specific system information remains
        the responsibility of the corresponding platform module.

    .OUTPUTS
        System.Management.Automation.PSCustomObject

    .EXAMPLE
        Get-PortableSystemInfo
    #>

    [CmdletBinding()]
    param()

    try {
        [PSCustomObject]@{
            ComputerName    = [Environment]::MachineName
            UserName        = [Environment]::UserName
            OperatingSystem = [System.Runtime.InteropServices.RuntimeInformation]::OSDescription
            OSVersion       = [Environment]::OSVersion.Version.ToString()
            Architecture    = [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString()
            PowerShell      = $PSVersionTable.PSVersion.ToString()
            DotNetVersion   = [System.Runtime.InteropServices.RuntimeInformation]::FrameworkDescription
        }
    }
    catch {
        Write-ProfileFunctionsDiagnostic `
            -Status Warning `
            -Message "Could not retrieve portable system information: $($_.Exception.Message)"

        return $null
    }
}
