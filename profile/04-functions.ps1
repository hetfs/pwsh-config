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
      - Replace only functions owned by this module when re-sourcing.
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
# Module identity and diagnostics
# ============================================================

$Module04Marker = 'pwsh-config:04-functions:v3'
$DiagnosticFunctionName = '__PwshConfig04V3_WriteDiagnostic'

$ExistingDiagnostic = Get-Command `
    -Name $DiagnosticFunctionName `
    -ErrorAction SilentlyContinue

$CanRegisterDiagnostic = $null -eq $ExistingDiagnostic

if (
    $null -ne $ExistingDiagnostic -and
    $ExistingDiagnostic.CommandType -eq [System.Management.Automation.CommandTypes]::Function
) {
    $CanRegisterDiagnostic = $ExistingDiagnostic.ScriptBlock.ToString().Contains(
        $Module04Marker
    )
}

if ($CanRegisterDiagnostic) {
    function __PwshConfig04V3_WriteDiagnostic {
        param(
            [Parameter(Mandatory)]
            [ValidateSet('Loaded', 'Skipped', 'Warning', 'Error', 'Info')]
            [string]$Status,

            [Parameter(Mandatory)]
            [ValidateNotNullOrEmpty()]
            [string]$Message
        )

        if ($false) {
            'pwsh-config:04-functions:v3'
        }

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
}
else {
    Write-Warning (
        "Module 04 could not register its internal diagnostic helper because " +
        "the name '$DiagnosticFunctionName' is already in use."
    )
}

# Retain the existing diagnostic function name for compatibility.
$ExistingCommand = Get-Command `
    -Name Write-ProfileFunctionsDiagnostic `
    -ErrorAction SilentlyContinue

$CanRegisterFunction = $null -eq $ExistingCommand

if (
    $null -ne $ExistingCommand -and
    $ExistingCommand.CommandType -eq [System.Management.Automation.CommandTypes]::Function
) {
    $CanRegisterFunction = $ExistingCommand.ScriptBlock.ToString().Contains(
        $Module04Marker
    )
}

if ($CanRegisterFunction) {
    function Write-ProfileFunctionsDiagnostic {
        <#
        .SYNOPSIS
            Writes a diagnostic message for Module 04.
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

        if ($false) {
            'pwsh-config:04-functions:v3'
        }

        __PwshConfig04V3_WriteDiagnostic `
            -Status $Status `
            -Message $Message
    }
}
else {
    __PwshConfig04V3_WriteDiagnostic `
        -Status Warning `
        -Message 'Preserving the existing Write-ProfileFunctionsDiagnostic command.'
}

# ============================================================
# Profile Management
# ============================================================

$ExistingCommand = Get-Command `
    -Name Edit-Profile `
    -ErrorAction SilentlyContinue

$CanRegisterFunction = $null -eq $ExistingCommand

if (
    $null -ne $ExistingCommand -and
    $ExistingCommand.CommandType -eq [System.Management.Automation.CommandTypes]::Function
) {
    $CanRegisterFunction = $ExistingCommand.ScriptBlock.ToString().Contains(
        $Module04Marker
    )
}

if ($CanRegisterFunction) {
    function Edit-Profile {
        <#
        .SYNOPSIS
            Opens the managed PowerShell profile.

        .DESCRIPTION
            Uses Get-ProfileEditor from 02-editor.ps1 to resolve the
            configured editor. Does not implement separate editor
            discovery or fallback behavior.

        .EXAMPLE
            Edit-Profile
        #>

        [CmdletBinding()]
        param()

        if ($false) {
            'pwsh-config:04-functions:v3'
        }

        $ProfilePath = [string]$PROFILE

        $ProfilePathResolver = Get-Command `
            -Name Get-ProfilePath `
            -CommandType Function `
            -ErrorAction SilentlyContinue

        if ($null -ne $ProfilePathResolver) {
            try {
                $ResolvedProfilePath = Get-ProfilePath `
                    -RelativePath 'Microsoft.PowerShell_profile.ps1'

                if (
                    -not [string]::IsNullOrWhiteSpace(
                        [string]$ResolvedProfilePath
                    )
                ) {
                    $ProfilePath = [string]$ResolvedProfilePath
                }
            }
            catch {
                __PwshConfig04V3_WriteDiagnostic `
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

        $EditorPath = if (
            -not [string]::IsNullOrWhiteSpace([string]$Editor.Path)
        ) {
            [string]$Editor.Path
        }
        elseif (
            -not [string]::IsNullOrWhiteSpace([string]$Editor.Source)
        ) {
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

        __PwshConfig04V3_WriteDiagnostic `
            -Status Info `
            -Message "Opening the PowerShell profile with $EditorPath."

        & $EditorPath $ProfilePath
    }
}
else {
    __PwshConfig04V3_WriteDiagnostic `
        -Status Skipped `
        -Message 'Preserving the existing Edit-Profile command.'
}

# ============================================================
# File Utilities
# ============================================================

# Preserve an existing touch command unless it belongs to Module 04.

$ExistingCommand = Get-Command `
    -Name touch `
    -ErrorAction SilentlyContinue

$CanRegisterFunction = $null -eq $ExistingCommand

if (
    $null -ne $ExistingCommand -and
    $ExistingCommand.CommandType -eq [System.Management.Automation.CommandTypes]::Function
) {
    $CanRegisterFunction = $ExistingCommand.ScriptBlock.ToString().Contains(
        $Module04Marker
    )
}

if ($CanRegisterFunction) {
    function touch {
        <#
        .SYNOPSIS
            Creates a file or updates an existing file's timestamp.

        .DESCRIPTION
            Creates a new empty file when the specified path does not exist.
            Existing files are never overwritten; only their LastWriteTime
            is updated.

            Directories are never modified.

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
            # Keep the ownership marker inside the process block.
            # Advanced functions require named blocks to precede
            # ordinary executable statements.
            if ($false) {
                'pwsh-config:04-functions:v3'
            }

            foreach ($FilePath in $Path) {
                if ([string]::IsNullOrWhiteSpace($FilePath)) {
                    __PwshConfig04V3_WriteDiagnostic `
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
                            __PwshConfig04V3_WriteDiagnostic `
                                -Status Warning `
                                -Message "Skipping directory: $FilePath"

                            continue
                        }

                        if (
                            $PSCmdlet.ShouldProcess(
                                $Item.FullName,
                                'Update file timestamp'
                            )
                        ) {
                            [System.IO.File]::SetLastWriteTime(
                                $Item.FullName,
                                [DateTime]::Now
                            )

                            Get-Item -LiteralPath $Item.FullName
                        }
                    }
                    else {
                        if (
                            $PSCmdlet.ShouldProcess(
                                $ResolvedPath,
                                'Create empty file'
                            )
                        ) {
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

                            # CreateNew provides atomic protection against
                            # overwriting a file created by another process
                            # after the initial existence check.
                            $Stream = [System.IO.File]::Open(
                                $ResolvedPath,
                                [System.IO.FileMode]::CreateNew,
                                [System.IO.FileAccess]::Write,
                                [System.IO.FileShare]::None
                            )

                            try {
                                # The new file is intentionally empty.
                            }
                            finally {
                                $Stream.Dispose()
                            }

                            Get-Item -LiteralPath $ResolvedPath
                        }
                    }
                }
                catch {
                    __PwshConfig04V3_WriteDiagnostic `
                        -Status Error `
                        -Message "Could not process '$FilePath': $($_.Exception.Message)"
                }
            }
        }
    }
}
else {
    __PwshConfig04V3_WriteDiagnostic `
        -Status Skipped `
        -Message 'Preserving the existing touch command.'
}

# ============================================================
# Clipboard Utilities
# ============================================================

$ClipboardSetter = Get-Command `
    -Name Set-Clipboard `
    -ErrorAction SilentlyContinue

$ExistingCommand = Get-Command `
    -Name cpy `
    -ErrorAction SilentlyContinue

$CanRegisterFunction = (
    $null -ne $ClipboardSetter -and
    $null -eq $ExistingCommand
)

if (
    $null -ne $ClipboardSetter -and
    $null -ne $ExistingCommand -and
    $ExistingCommand.CommandType -eq [System.Management.Automation.CommandTypes]::Function
) {
    $CanRegisterFunction = $ExistingCommand.ScriptBlock.ToString().Contains(
        $Module04Marker
    )
}

if ($CanRegisterFunction) {
    function cpy {
        <#
        .SYNOPSIS
            Copies text to the system clipboard.

        .DESCRIPTION
            Joins supplied arguments with spaces and copies the
            resulting string to the system clipboard.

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

        if ($false) {
            'pwsh-config:04-functions:v3'
        }

        Set-Clipboard -Value ($Text -join ' ')
    }
}
elseif ($null -eq $ClipboardSetter) {
    __PwshConfig04V3_WriteDiagnostic `
        -Status Skipped `
        -Message 'The cpy helper was not registered because Set-Clipboard is unavailable.'
}
else {
    __PwshConfig04V3_WriteDiagnostic `
        -Status Skipped `
        -Message 'Preserving the existing cpy command.'
}

$ClipboardGetter = Get-Command `
    -Name Get-Clipboard `
    -ErrorAction SilentlyContinue

$ExistingCommand = Get-Command `
    -Name pst `
    -ErrorAction SilentlyContinue

$CanRegisterFunction = (
    $null -ne $ClipboardGetter -and
    $null -eq $ExistingCommand
)

if (
    $null -ne $ClipboardGetter -and
    $null -ne $ExistingCommand -and
    $ExistingCommand.CommandType -eq [System.Management.Automation.CommandTypes]::Function
) {
    $CanRegisterFunction = $ExistingCommand.ScriptBlock.ToString().Contains(
        $Module04Marker
    )
}

if ($CanRegisterFunction) {
    function pst {
        <#
        .SYNOPSIS
            Retrieves text from the system clipboard.

        .EXAMPLE
            pst
        #>

        [CmdletBinding()]
        param()

        if ($false) {
            'pwsh-config:04-functions:v3'
        }

        Get-Clipboard
    }
}
elseif ($null -eq $ClipboardGetter) {
    __PwshConfig04V3_WriteDiagnostic `
        -Status Skipped `
        -Message 'The pst helper was not registered because Get-Clipboard is unavailable.'
}
else {
    __PwshConfig04V3_WriteDiagnostic `
        -Status Skipped `
        -Message 'Preserving the existing pst command.'
}

# ============================================================
# Archive Utilities
# ============================================================

$ExistingCommand = Get-Command `
    -Name unzip `
    -ErrorAction SilentlyContinue

$CanRegisterFunction = $null -eq $ExistingCommand

if (
    $null -ne $ExistingCommand -and
    $ExistingCommand.CommandType -eq [System.Management.Automation.CommandTypes]::Function
) {
    $CanRegisterFunction = $ExistingCommand.ScriptBlock.ToString().Contains(
        $Module04Marker
    )
}

if ($CanRegisterFunction) {
    function unzip {
        <#
        .SYNOPSIS
            Extracts a ZIP archive to a destination directory.

        .DESCRIPTION
            Uses the .NET ZIP extraction API.

            Without -Force, extraction is rejected when the destination
            directory contains existing items.

            With -Force, matching archive files can be overwritten.
            Unrelated destination files are not deleted.

            Extraction is not transactional. If extraction fails, files
            already extracted or overwritten are not automatically rolled
            back.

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

        if ($false) {
            'pwsh-config:04-functions:v3'
        }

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

        if (
            $PSCmdlet.ShouldProcess(
                $Destination,
                "$Action ($ArchivePath)"
            )
        ) {
            if (-not $DestinationExists) {
                New-Item `
                    -ItemType Directory `
                    -Path $Destination `
                    -ErrorAction Stop |
                    Out-Null
            }

            try {
                Add-Type `
                    -AssemblyName System.IO.Compression.ZipFile `
                    -ErrorAction Stop

                [System.IO.Compression.ZipFile]::ExtractToDirectory(
                    $ArchivePath,
                    $Destination,
                    [bool]$Force
                )

                __PwshConfig04V3_WriteDiagnostic `
                    -Status Info `
                    -Message "Extracted '$ArchivePath' to '$Destination'."
            }
            catch {
                __PwshConfig04V3_WriteDiagnostic `
                    -Status Error `
                    -Message "Could not extract '$ArchivePath': $($_.Exception.Message)"

                throw
            }
        }
    }
}
else {
    __PwshConfig04V3_WriteDiagnostic `
        -Status Skipped `
        -Message 'Preserving the existing unzip command.'
}

# ============================================================
# Network Utilities
# ============================================================

$ExistingCommand = Get-Command `
    -Name Get-PublicIP `
    -ErrorAction SilentlyContinue

$CanRegisterFunction = $null -eq $ExistingCommand

if (
    $null -ne $ExistingCommand -and
    $ExistingCommand.CommandType -eq [System.Management.Automation.CommandTypes]::Function
) {
    $CanRegisterFunction = $ExistingCommand.ScriptBlock.ToString().Contains(
        $Module04Marker
    )
}

if ($CanRegisterFunction) {
    function Get-PublicIP {
        <#
        .SYNOPSIS
            Retrieves the public IP address.

        .DESCRIPTION
            Makes HTTPS requests only when explicitly invoked.

            Tries multiple public IP lookup services in sequence.
            Returns the first valid IPv4 or IPv6 address.

            Returns $null and writes a warning if all services fail.

        .EXAMPLE
            Get-PublicIP
        #>

        [CmdletBinding()]
        param()

        if ($false) {
            'pwsh-config:04-functions:v3'
        }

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

                return $ParsedAddress.ToString()
            }
            catch {
                Write-Verbose (
                    "Public IP provider '$Provider' failed: " +
                    $_.Exception.Message
                )
            }
        }

        __PwshConfig04V3_WriteDiagnostic `
            -Status Warning `
            -Message 'Could not retrieve a valid public IP address from the available providers.'

        return $null
    }
}
else {
    __PwshConfig04V3_WriteDiagnostic `
        -Status Skipped `
        -Message 'Preserving the existing Get-PublicIP command.'
}

# ============================================================
# Portable System Utilities
# ============================================================

$ExistingCommand = Get-Command `
    -Name Get-PortableSystemInfo `
    -ErrorAction SilentlyContinue

$CanRegisterFunction = $null -eq $ExistingCommand

if (
    $null -ne $ExistingCommand -and
    $ExistingCommand.CommandType -eq [System.Management.Automation.CommandTypes]::Function
) {
    $CanRegisterFunction = $ExistingCommand.ScriptBlock.ToString().Contains(
        $Module04Marker
    )
}

if ($CanRegisterFunction) {
    function Get-PortableSystemInfo {
        <#
        .SYNOPSIS
            Retrieves basic cross-platform system information.

        .DESCRIPTION
            Uses .NET runtime and environment information.

            Does not use operating-system-specific management APIs.

        .OUTPUTS
            System.Management.Automation.PSCustomObject

        .EXAMPLE
            Get-PortableSystemInfo
        #>

        [CmdletBinding()]
        param()

        if ($false) {
            'pwsh-config:04-functions:v3'
        }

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
            __PwshConfig04V3_WriteDiagnostic `
                -Status Warning `
                -Message "Could not retrieve portable system information: $($_.Exception.Message)"

            return $null
        }
    }
}
else {
    __PwshConfig04V3_WriteDiagnostic `
        -Status Skipped `
        -Message 'Preserving the existing Get-PortableSystemInfo command.'
}

# ============================================================
# Module completion
# ============================================================

__PwshConfig04V3_WriteDiagnostic `
    -Status Loaded `
    -Message 'General-purpose profile functions loaded.'

Remove-Variable `
    -Name Module04Marker, DiagnosticFunctionName, ExistingDiagnostic, CanRegisterDiagnostic, ExistingCommand, CanRegisterFunction, ClipboardSetter, ClipboardGetter `
    -ErrorAction SilentlyContinue
