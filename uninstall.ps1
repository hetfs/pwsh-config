#Requires -Version 7.0
#Requires -PSEdition Core

<#
.SYNOPSIS
    Removes the managed modular PowerShell profile loader.

.DESCRIPTION
    Removes only the current user's current-host PowerShell profile
    loader installed by setprofile.ps1.

    The expected managed loader is read from the canonical project
    template at scripts/shared/pwsh-config-loader.ps1.

    By default, removal is permitted only when the current profile
    exactly matches the canonical managed loader.

    If the profile is modified, empty, or unrecognized, removal is
    refused unless -Force is specified.

    The profile is read into a byte snapshot before classification.
    That same snapshot is used to calculate the original SHA-256 hash
    and create the backup.

    Before removal, the script verifies that the profile on disk still
    matches the original snapshot. It verifies again after creating
    the backup. The backup is retained if removal fails or verification
    detects a change.

    Symbolic links to existing files are supported. The backup contains
    the target file's content, while removal deletes only the symbolic
    link. The target file is preserved.

    Dangling symbolic links and links that do not resolve to files are
    rejected because their contents cannot be backed up and verified.

    The following are deliberately preserved:
      - The installed pwsh-config runtime directory
      - The pwsh-config repository and its files
      - HETFSCustom.ps1
      - Existing PowerShell profile backups
      - Other PowerShell profile files
      - Installed developer tools
      - PowerShell modules
      - Scripts and other user data

    This script does not uninstall developer tools, remove modules,
    delete the repository, or remove the installed runtime.

.PARAMETER Force
    Allows removal of a modified, empty, or unrecognized profile
    after creating and verifying a complete content backup.

    This option does not bypass ShouldProcess.

.PARAMETER WhatIf
    Shows what would happen without making changes.

.PARAMETER Confirm
    Requests confirmation before performing the removal.

.EXAMPLE
    ./uninstall.ps1

    Removes an unmodified managed loader after creating a backup.

.EXAMPLE
    ./uninstall.ps1 -WhatIf

    Previews the removal without creating a backup or changing files.

.EXAMPLE
    ./uninstall.ps1 -Confirm

    Requests confirmation before removing the managed loader.

.EXAMPLE
    ./uninstall.ps1 -Force -Confirm

    Requests confirmation before backing up and removing a modified
    PowerShell profile.

.NOTES
    Project: https://github.com/hetfs/pwsh-config
    Requires: PowerShell 7.0 or later

    Canonical loader template:
      scripts/shared/pwsh-config-loader.ps1

    Backups are written beside the current-host profile.

    Removal is limited to the current-host profile referenced by
    $PROFILE. Other profile scopes are not modified.

    The profile is backed up from a single captured byte snapshot.
    Concurrent filesystem changes cannot be eliminated completely,
    particularly between the final verification and file removal.
#>

[CmdletBinding(
    SupportsShouldProcess,
    ConfirmImpact = 'Medium'
)]
param(
    [Parameter()]
    [switch]$Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

function New-ScriptException {
    <#
    .SYNOPSIS
        Creates a contextual terminating exception.
    #>
    [CmdletBinding()]
    [OutputType([System.InvalidOperationException])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Message,

        [Parameter()]
        [AllowNull()]
        [System.Exception]$InnerException
    )

    return [System.InvalidOperationException]::new(
        $Message,
        $InnerException
    )
}

function ConvertTo-ComparableProfileContent {
    <#
    .SYNOPSIS
        Normalizes profile content for comparison.

    .DESCRIPTION
        Treats CRLF and LF line endings as equivalent and ignores
        trailing line-feed characters. Other content is unchanged.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter()]
        [AllowNull()]
        [string]$Content
    )

    if ([string]::IsNullOrEmpty($Content)) {
        return ''
    }

    return ($Content -replace "`r`n?", "`n").TrimEnd([char]10)
}

function ConvertFrom-ProfileBytes {
    <#
    .SYNOPSIS
        Decodes a captured profile byte array.

    .DESCRIPTION
        Detects a supported byte-order mark when present. UTF-8 is
        used as the default encoding when no byte-order mark exists.

        The original byte array remains unchanged and is used for
        backup and SHA-256 verification.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [byte[]]$Bytes
    )

    $MemoryStream = $null
    $Reader = $null

    try {
        $MemoryStream = [System.IO.MemoryStream]::new(
            $Bytes,
            $false
        )

        $Reader = [System.IO.StreamReader]::new(
            $MemoryStream,
            [System.Text.Encoding]::UTF8,
            $true
        )

        return $Reader.ReadToEnd()
    }
    finally {
        if ($null -ne $Reader) {
            $Reader.Dispose()
        }
        elseif ($null -ne $MemoryStream) {
            $MemoryStream.Dispose()
        }
    }
}

function Get-BytesSha256 {
    <#
    .SYNOPSIS
        Calculates the SHA-256 hash of a byte array.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [byte[]]$Bytes
    )

    $Sha256 = [System.Security.Cryptography.SHA256]::Create()

    try {
        $HashBytes = $Sha256.ComputeHash($Bytes)

        return [System.Convert]::ToHexString($HashBytes)
    }
    finally {
        $Sha256.Dispose()
    }
}

function Get-PathEntry {
    <#
    .SYNOPSIS
        Retrieves filesystem metadata without relying solely on Test-Path.

    .DESCRIPTION
        Attempts to identify normal filesystem entries and symbolic links,
        including dangling links where the filesystem provider or .NET
        exposes their metadata.
    #>
    [CmdletBinding()]
    [OutputType([System.Object])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path
    )

    $Item = Get-Item `
        -LiteralPath $Path `
        -Force `
        -ErrorAction SilentlyContinue

    if ($null -ne $Item) {
        return $Item
    }

    try {
        $FileInfo = [System.IO.FileInfo]::new($Path)
        $FileInfo.Refresh()

        if (-not [string]::IsNullOrEmpty($FileInfo.LinkTarget)) {
            return $FileInfo
        }
    }
    catch {
        # Continue with directory metadata inspection.
    }

    try {
        $DirectoryInfo = [System.IO.DirectoryInfo]::new($Path)
        $DirectoryInfo.Refresh()

        if (-not [string]::IsNullOrEmpty($DirectoryInfo.LinkTarget)) {
            return $DirectoryInfo
        }
    }
    catch {
        # No additional filesystem metadata is available.
    }

    return $null
}

function Get-FileSha256 {
    <#
    .SYNOPSIS
        Returns the SHA-256 hash of a file.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path
    )

    $FileHash = Get-FileHash `
        -LiteralPath $Path `
        -Algorithm SHA256 `
        -ErrorAction Stop

    if (
        $null -eq $FileHash -or
        [string]::IsNullOrWhiteSpace($FileHash.Hash)
    ) {
        throw (
            New-ScriptException `
                -Message "Unable to compute the SHA-256 hash for '$Path'."
        )
    }

    return $FileHash.Hash.ToUpperInvariant()
}

function Get-UniqueBackupPath {
    <#
    .SYNOPSIS
        Generates a unique backup path beside the profile.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ProfilePath
    )

    $Directory = Split-Path -Path $ProfilePath -Parent
    $FileName = [System.IO.Path]::GetFileName($ProfilePath)
    $Timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'

    do {
        $Suffix = [guid]::NewGuid().ToString('N')

        $Candidate = Join-Path `
            -Path $Directory `
            -ChildPath "$FileName.uninstalled.$Timestamp.$Suffix.bak"
    }
    while ($null -ne (Get-PathEntry -Path $Candidate))

    return $Candidate
}

function New-VerifiedProfileBackup {
    <#
    .SYNOPSIS
        Creates and verifies a backup from the original profile snapshot.

    .DESCRIPTION
        Writes the exact bytes captured during the initial profile read.

        It does not reread the source profile to create the backup.

        CreateNew prevents an existing filesystem entry from being
        overwritten, including a path occupied by another process.

        The backup is verified against the original snapshot's SHA-256 hash.

        An incomplete backup is retained if backup creation or verification
        fails, allowing manual inspection or recovery.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ProfilePath,

        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [byte[]]$ProfileBytes,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ExpectedHash
    )

    $BackupPath = Get-UniqueBackupPath -ProfilePath $ProfilePath
    $BackupStream = $null

    try {
        $BackupStream = [System.IO.File]::Open(
            $BackupPath,
            [System.IO.FileMode]::CreateNew,
            [System.IO.FileAccess]::Write,
            [System.IO.FileShare]::None
        )

        $BackupStream.Write(
            $ProfileBytes,
            0,
            $ProfileBytes.Length
        )

        $BackupStream.Flush()
        $BackupStream.Dispose()
        $BackupStream = $null

        if (-not (Test-Path -LiteralPath $BackupPath -PathType Leaf)) {
            throw 'The backup file was not created.'
        }

        $BackupHash = Get-FileSha256 -Path $BackupPath

        if (-not [string]::Equals(
            $BackupHash,
            $ExpectedHash,
            [System.StringComparison]::OrdinalIgnoreCase
        )) {
            throw 'The backup SHA-256 hash does not match the original snapshot.'
        }

        return $BackupPath
    }
    catch {
        if ($null -ne $BackupStream) {
            $BackupStream.Dispose()
            $BackupStream = $null
        }

        $Message = (
            "Unable to create or verify the profile backup. " +
            "Profile: '$ProfilePath'. Backup: '$BackupPath'."
        )

        if ($null -ne (Get-PathEntry -Path $BackupPath)) {
            Write-Warning "An incomplete backup may remain at: $BackupPath"
        }

        throw (
            New-ScriptException `
                -Message $Message `
                -InnerException $_.Exception
        )
    }
}

# ---------------------------------------------------------------------------
# Resolve project root
# ---------------------------------------------------------------------------

if ([string]::IsNullOrWhiteSpace($PSScriptRoot)) {
    throw (
        New-ScriptException -Message (
            'The project root is unavailable. ' +
            'Run uninstall.ps1 from the repository.'
        )
    )
}

try {
    $ProjectRoot = [System.IO.Path]::GetFullPath($PSScriptRoot)
}
catch {
    throw (
        New-ScriptException `
            -Message "Unable to resolve the project root '$PSScriptRoot'." `
            -InnerException $_.Exception
    )
}

if (-not (Test-Path -LiteralPath $ProjectRoot -PathType Container)) {
    throw (
        New-ScriptException `
            -Message "The project root does not exist: $ProjectRoot"
    )
}

# ---------------------------------------------------------------------------
# Resolve current-host profile path
# ---------------------------------------------------------------------------

if ([string]::IsNullOrWhiteSpace([string]$PROFILE)) {
    throw (
        New-ScriptException `
            -Message 'The current-host PowerShell profile path is unavailable.'
    )
}

try {
    $ProfilePath = [System.IO.Path]::GetFullPath([string]$PROFILE)
}
catch {
    throw (
        New-ScriptException `
            -Message 'Unable to resolve the current-host profile path.' `
            -InnerException $_.Exception
    )
}

$ProfileDirectory = Split-Path -Path $ProfilePath -Parent

if ([string]::IsNullOrWhiteSpace($ProfileDirectory)) {
    throw (
        New-ScriptException `
            -Message 'Unable to determine the current-host profile directory.'
    )
}

$RuntimeDirectory = Join-Path `
    -Path $ProfileDirectory `
    -ChildPath 'pwsh-config'

# ---------------------------------------------------------------------------
# Load canonical managed loader
# ---------------------------------------------------------------------------

$LoaderTemplatePath = Join-Path `
    -Path $ProjectRoot `
    -ChildPath 'scripts/shared/pwsh-config-loader.ps1'

if (-not (Test-Path -LiteralPath $LoaderTemplatePath -PathType Leaf)) {
    throw (
        New-ScriptException -Message (
            "The canonical managed loader template was not found: " +
            "$LoaderTemplatePath. Run uninstall.ps1 from the " +
            'pwsh-config repository.'
        )
    )
}

try {
    $ExpectedLoaderContent = [System.IO.File]::ReadAllText(
        $LoaderTemplatePath
    )
}
catch {
    throw (
        New-ScriptException `
            -Message "Unable to read the canonical loader template '$LoaderTemplatePath'." `
            -InnerException $_.Exception
    )
}

if ([string]::IsNullOrWhiteSpace($ExpectedLoaderContent)) {
    throw (
        New-ScriptException `
            -Message "The canonical loader template is empty: $LoaderTemplatePath"
    )
}

$ExpectedNormalized = ConvertTo-ComparableProfileContent `
    -Content $ExpectedLoaderContent

# ---------------------------------------------------------------------------
# Inspect existing profile
# ---------------------------------------------------------------------------

$ProfileItem = Get-PathEntry -Path $ProfilePath

if ($null -eq $ProfileItem) {
    Write-Host 'No current-host PowerShell profile was found.' -ForegroundColor Yellow
    Write-Host "Checked: $ProfilePath"
    return
}

$ProfileLinkTarget = $ProfileItem.LinkTarget

$IsSymbolicLink = -not [string]::IsNullOrEmpty(
    [string]$ProfileLinkTarget
)

if ($IsSymbolicLink) {
    Write-Verbose "Profile is a symbolic link: $ProfileLinkTarget"

    if (-not (Test-Path -LiteralPath $ProfilePath -PathType Leaf)) {
        if (Test-Path -LiteralPath $ProfilePath -PathType Container) {
            throw (
                New-ScriptException -Message (
                    "The current-host profile symbolic link resolves to a " +
                    "directory, not a file: $ProfilePath. No files were changed."
                )
            )
        }

        throw (
            New-ScriptException -Message (
                "The current-host profile symbolic link is dangling or does " +
                "not resolve to a readable file: $ProfilePath. " +
                'No files were changed.'
            )
        )
    }
}
elseif ($ProfileItem -is [System.IO.DirectoryInfo]) {
    throw (
        New-ScriptException `
            -Message "The current-host profile path is a directory: $ProfilePath"
    )
}

if (-not (Test-Path -LiteralPath $ProfilePath -PathType Leaf)) {
    throw (
        New-ScriptException `
            -Message "The current-host profile is not a readable file: $ProfilePath"
    )
}

# ---------------------------------------------------------------------------
# Capture the original profile snapshot
# ---------------------------------------------------------------------------

try {
    $ProfileBytes = [System.IO.File]::ReadAllBytes($ProfilePath)
}
catch {
    throw (
        New-ScriptException `
            -Message "Unable to read the current-host profile '$ProfilePath'." `
            -InnerException $_.Exception
    )
}

try {
    $ExistingContent = ConvertFrom-ProfileBytes -Bytes $ProfileBytes

    $OriginalHash = Get-BytesSha256 -Bytes $ProfileBytes
}
catch {
    throw (
        New-ScriptException `
            -Message 'Unable to decode or calculate the hash of the original profile snapshot.' `
            -InnerException $_.Exception
    )
}

$ExistingNormalized = ConvertTo-ComparableProfileContent `
    -Content $ExistingContent

# ---------------------------------------------------------------------------
# Classify the captured profile snapshot
# ---------------------------------------------------------------------------

if ([string]::IsNullOrWhiteSpace($ExistingNormalized)) {
    $IsManagedLoader = $false
    $ProfileDescription = 'empty profile'
}
else {
    $IsManagedLoader = [string]::Equals(
        $ExistingNormalized,
        $ExpectedNormalized,
        [System.StringComparison]::Ordinal
    )

    if ($IsManagedLoader) {
        $ProfileDescription = 'unmodified managed loader'
    }
    else {
        $ProfileDescription = 'modified or unrecognized profile'
    }
}

Write-Verbose "Profile classification: $ProfileDescription"
Write-Verbose "Original profile snapshot SHA-256: $OriginalHash"

if ($IsSymbolicLink) {
    Write-Verbose 'The symbolic link itself will be removed. Its target will be preserved.'
}

# ---------------------------------------------------------------------------
# Refuse to remove a non-managed profile without -Force
# ---------------------------------------------------------------------------

if (-not $IsManagedLoader -and -not $Force) {
    Write-Warning (
        'The current-host profile is not an exact match for ' +
        'the canonical managed loader.'
    )

    if ($ProfileDescription -eq 'empty profile') {
        Write-Warning 'The profile is empty. No files were changed.'
    }
    else {
        Write-Warning (
            'The profile may contain personal commands or other ' +
            'user-owned content.'
        )
    }

    Write-Host "Profile: $ProfilePath"
    Write-Host "Runtime: $RuntimeDirectory"
    Write-Host ''
    Write-Host 'No files were changed.'
    Write-Host 'Use -Force only when you intend to remove the entire profile file.'
    Write-Host 'A verified content backup will be created before removal.'

    return
}

# ---------------------------------------------------------------------------
# Plan and confirm removal
# ---------------------------------------------------------------------------

if ($IsManagedLoader) {
    $ActionDescription = 'Back up and remove managed PowerShell profile loader'
}
else {
    $ActionDescription = 'Back up and force-remove modified PowerShell profile'
}

if (-not $PSCmdlet.ShouldProcess($ProfilePath, $ActionDescription)) {
    return
}

if (-not $IsManagedLoader -and $Force) {
    Write-Warning (
        'Force removal was requested for a modified, empty, ' +
        'or unrecognized profile.'
    )

    Write-Warning (
        'The complete profile content will be backed up before removal.'
    )
}

# ---------------------------------------------------------------------------
# Verify the profile still matches the captured snapshot
# ---------------------------------------------------------------------------

try {
    $CurrentHash = Get-FileSha256 -Path $ProfilePath
}
catch {
    throw (
        New-ScriptException `
            -Message 'Unable to verify the current profile before creating its backup.' `
            -InnerException $_.Exception
    )
}

if (-not [string]::Equals(
    $CurrentHash,
    $OriginalHash,
    [System.StringComparison]::OrdinalIgnoreCase
)) {
    throw (
        New-ScriptException -Message (
            'The profile changed after the original snapshot was captured. ' +
            'Removal was cancelled. No backup was created and no files were removed.'
        )
    )
}

# ---------------------------------------------------------------------------
# Create and verify backup from the captured snapshot
# ---------------------------------------------------------------------------

$BackupPath = New-VerifiedProfileBackup `
    -ProfilePath $ProfilePath `
    -ProfileBytes $ProfileBytes `
    -ExpectedHash $OriginalHash

Write-Host "Verified backup: $BackupPath" -ForegroundColor Cyan

# ---------------------------------------------------------------------------
# Verify profile has not changed since the backup
# ---------------------------------------------------------------------------

try {
    $CurrentHash = Get-FileSha256 -Path $ProfilePath
}
catch {
    throw (
        New-ScriptException `
            -Message 'Unable to recheck the current profile before removal.' `
            -InnerException $_.Exception
    )
}

if (-not [string]::Equals(
    $CurrentHash,
    $OriginalHash,
    [System.StringComparison]::OrdinalIgnoreCase
)) {
    throw (
        New-ScriptException -Message (
            'The profile changed after the backup was created. ' +
            'Removal was cancelled. The verified snapshot backup was retained at: ' +
            $BackupPath
        )
    )
}

# ---------------------------------------------------------------------------
# Remove profile loader
# ---------------------------------------------------------------------------

try {
    # Remove-Item deletes the symbolic link itself, not its target.
    Remove-Item `
        -LiteralPath $ProfilePath `
        -Force `
        -ErrorAction Stop
}
catch {
    throw (
        New-ScriptException -Message (
            "Unable to remove the PowerShell profile '$ProfilePath'. " +
            "The verified backup was retained at '$BackupPath'."
        ) -InnerException $_.Exception
    )
}

# ---------------------------------------------------------------------------
# Verify removal
# ---------------------------------------------------------------------------

$RemainingProfileEntry = Get-PathEntry -Path $ProfilePath

if ($null -ne $RemainingProfileEntry) {
    throw (
        New-ScriptException -Message (
            "The PowerShell profile filesystem entry still exists: " +
            "$ProfilePath. The verified backup is available at: $BackupPath"
        )
    )
}

# ---------------------------------------------------------------------------
# Completion
# ---------------------------------------------------------------------------

$RuntimeExists = Test-Path `
    -LiteralPath $RuntimeDirectory `
    -PathType Container

Write-Host ''
Write-Host 'PowerShell profile loader removed successfully.' -ForegroundColor Green
Write-Host "Removed: $ProfilePath"
Write-Host "Backup:  $BackupPath"

if ($IsSymbolicLink) {
    Write-Host "Preserved symbolic-link target: $ProfileLinkTarget"
}

Write-Host ''
Write-Host 'Preserved:'

if ($RuntimeExists) {
    Write-Host "  - Installed runtime: $RuntimeDirectory"
}
else {
    Write-Host "  - Installed runtime: $RuntimeDirectory (already absent)"
}

Write-Host '  - pwsh-config repository'
Write-Host '  - HETFSCustom.ps1'
Write-Host '  - Existing profile backups'
Write-Host '  - Other PowerShell profile files'
Write-Host '  - Installed developer tools and PowerShell modules'
Write-Host '  - Scripts and other user data'

Write-Host ''
Write-Host 'To restore the managed loader, run setprofile.ps1 from the repository.'
Write-Host 'Restart PowerShell to apply the change.'
Write-Host 'The current session still has profile functions loaded in memory.'
Write-Host ''
