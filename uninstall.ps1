
#Requires -Version 7.0

<#
.SYNOPSIS
    Removes the managed modular PowerShell profile loader.

.DESCRIPTION
    Removes only the current user's current-host PowerShell profile
    loader installed by setprofile.ps1.

    The expected stable loader is read from the canonical project
    template at scripts/shared/pwsh-config-loader.ps1.

    By default, removal is permitted only when the current profile
    exactly matches the canonical managed loader.

    If the profile has been modified, removal is refused unless
    -Force is specified. When -Force is used, the complete existing
    profile is backed up and verified before removal.

    The backup is retained even if removal subsequently fails.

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

    If the current-host profile is a symbolic link, the link itself
    is removed. Its target is not deleted.

.PARAMETER Force
    Allows removal of a modified or empty profile after creating
    and verifying a complete backup.

    This option does not bypass ShouldProcess. Use -Confirm when
    explicit confirmation is required.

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

    The canonical loader template is:
      scripts/shared/pwsh-config-loader.ps1

    Backup files are written beside the current-host profile.

    Removal is limited to the current-host profile referenced by
    $PROFILE. Other profile scopes are not modified.

    Filesystem changes made concurrently by another process cannot
    be eliminated completely.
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

function ConvertTo-ComparableProfileContent {
    <#
    .SYNOPSIS
        Normalizes profile content for comparison.

    .DESCRIPTION
        Treats CRLF and LF line endings as equivalent and ignores
        trailing line-feed characters.

        Other content remains unchanged.
    #>

    [CmdletBinding()]
    param(
        [Parameter()]
        [AllowNull()]
        [string]$Content
    )

    if ($null -eq $Content) {
        return ''
    }

    return ($Content -replace "`r`n?", "`n").TrimEnd([char]10)
}

function Get-FileSha256 {
    <#
    .SYNOPSIS
        Returns the SHA-256 hash of a file.
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path
    )

    return (
        Get-FileHash `
            -LiteralPath $Path `
            -Algorithm SHA256 `
            -ErrorAction Stop
    ).Hash.ToUpperInvariant()
}

function Get-UniqueBackupPath {
    <#
    .SYNOPSIS
        Generates a unique backup path beside the profile.
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ProfilePath
    )

    $Directory = Split-Path -Path $ProfilePath -Parent
    $FileName = [System.IO.Path]::GetFileName($ProfilePath)
    $Timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'

    $Candidate = Join-Path `
        -Path $Directory `
        -ChildPath "$FileName.uninstalled.$Timestamp.bak"

    if (-not (Test-Path -LiteralPath $Candidate)) {
        return $Candidate
    }

    do {
        $Suffix = [guid]::NewGuid().ToString('N')

        $Candidate = Join-Path `
            -Path $Directory `
            -ChildPath "$FileName.uninstalled.$Timestamp.$Suffix.bak"
    }
    while (Test-Path -LiteralPath $Candidate)

    return $Candidate
}

function New-VerifiedProfileBackup {
    <#
    .SYNOPSIS
        Creates and verifies a complete profile backup.

    .DESCRIPTION
        Copies the original file without changing its contents.
        Compares the SHA-256 hashes of the source and backup.

        The backup is retained if subsequent removal fails.
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ProfilePath,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ExpectedHash
    )

    $BackupPath = Get-UniqueBackupPath -ProfilePath $ProfilePath

    try {
        [System.IO.File]::Copy(
            $ProfilePath,
            $BackupPath,
            $false
        )

        if (-not (Test-Path `
            -LiteralPath $BackupPath `
            -PathType Leaf)) {
            throw 'The backup file was not created.'
        }

        $BackupHash = Get-FileSha256 -Path $BackupPath

        if (-not [string]::Equals(
            $BackupHash,
            $ExpectedHash,
            [System.StringComparison]::OrdinalIgnoreCase
        )) {
            throw 'The backup SHA-256 hash does not match the original profile.'
        }

        return $BackupPath
    }
    catch {
        throw (
            "Unable to create or verify the profile backup. " +
            "Profile: '{0}'. Backup: '{1}'. Error: {2}" -f
            $ProfilePath,
            $BackupPath,
            $_.Exception.Message
        )
    }
}

# ---------------------------------------------------------------------------
# Validate project root
# ---------------------------------------------------------------------------

if ([string]::IsNullOrWhiteSpace($PSScriptRoot)) {
    throw 'The project root is unavailable. Run uninstall.ps1 from the repository.'
}

try {
    $ProjectRoot = [System.IO.Path]::GetFullPath($PSScriptRoot)
}
catch {
    throw (
        "Unable to resolve the project root '{0}': {1}" -f
        $PSScriptRoot,
        $_.Exception.Message
    )
}

if (-not (Test-Path `
    -LiteralPath $ProjectRoot `
    -PathType Container)) {
    throw "The project root does not exist: $ProjectRoot"
}

# ---------------------------------------------------------------------------
# Validate current-host profile path
# ---------------------------------------------------------------------------

if ([string]::IsNullOrWhiteSpace([string]$PROFILE)) {
    throw 'The current-host PowerShell profile path is unavailable.'
}

try {
    $ProfilePath = [System.IO.Path]::GetFullPath(
        [string]$PROFILE
    )
}
catch {
    throw (
        "Unable to resolve the current-host profile path: {0}" -f
        $_.Exception.Message
    )
}

$ProfileDirectory = Split-Path `
    -Path $ProfilePath `
    -Parent

if ([string]::IsNullOrWhiteSpace($ProfileDirectory)) {
    throw 'Unable to determine the current-host profile directory.'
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

if (-not (Test-Path `
    -LiteralPath $LoaderTemplatePath `
    -PathType Leaf)) {
    throw (
        'The canonical managed loader template was not found: {0}' -f
        $LoaderTemplatePath
    )
}

try {
    $ExpectedLoaderContent = [System.IO.File]::ReadAllText(
        $LoaderTemplatePath
    )
}
catch {
    throw (
        "Unable to read the canonical loader template '{0}': {1}" -f
        $LoaderTemplatePath,
        $_.Exception.Message
    )
}

if ([string]::IsNullOrWhiteSpace($ExpectedLoaderContent)) {
    throw "The canonical loader template is empty: $LoaderTemplatePath"
}

$ExpectedNormalized = ConvertTo-ComparableProfileContent `
    -Content $ExpectedLoaderContent

# ---------------------------------------------------------------------------
# Inspect existing profile
# ---------------------------------------------------------------------------

if (-not (Test-Path -LiteralPath $ProfilePath)) {
    Write-Host 'No current-host PowerShell profile was found.' `
        -ForegroundColor Yellow

    Write-Host "Checked: $ProfilePath"

    return
}

try {
    $ProfileItem = Get-Item `
        -LiteralPath $ProfilePath `
        -Force `
        -ErrorAction Stop
}
catch {
    throw (
        "Unable to inspect the current-host profile '{0}': {1}" -f
        $ProfilePath,
        $_.Exception.Message
    )
}

if ($ProfileItem.PSIsContainer) {
    throw (
        'The current-host profile path is a directory, not a file: {0}' -f
        $ProfilePath
    )
}

if (-not $ProfileItem.PSIsContainer -and
    -not (Test-Path -LiteralPath $ProfilePath -PathType Leaf)) {
    throw (
        'The current-host profile path exists but is not a readable file: {0}' -f
        $ProfilePath
    )
}

# ---------------------------------------------------------------------------
# Read existing profile
# ---------------------------------------------------------------------------

try {
    $ExistingContent = [System.IO.File]::ReadAllText(
        $ProfilePath
    )
}
catch {
    throw (
        "Unable to read the current-host profile '{0}': {1}" -f
        $ProfilePath,
        $_.Exception.Message
    )
}

$ExistingNormalized = ConvertTo-ComparableProfileContent `
    -Content $ExistingContent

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

    $ProfileDescription = if ($IsManagedLoader) {
        'unmodified managed loader'
    }
    else {
        'modified or unrecognized profile'
    }
}

# ---------------------------------------------------------------------------
# Ownership validation
# ---------------------------------------------------------------------------

if (-not $IsManagedLoader -and -not $Force) {
    Write-Warning (
        'The current-host profile is not an exact match for the canonical managed loader.'
    )

    if ($ProfileDescription -eq 'empty profile') {
        Write-Warning (
            'The profile is empty. No files were changed.'
        )
    }
    else {
        Write-Warning (
            'The profile may contain personal commands or other user-owned content.'
        )
    }

    Write-Host "Profile: $ProfilePath"
    Write-Host "Runtime: $RuntimeDirectory"
    Write-Host ''
    Write-Host 'No files were changed.'
    Write-Host 'Use -Force only when you intend to remove the entire profile file.'
    Write-Host 'A verified backup will be created before removal.'

    return
}

if (-not $IsManagedLoader -and $Force) {
    Write-Warning (
        'Force removal was requested for a modified or unrecognized profile.'
    )

    Write-Warning (
        'The complete profile will be backed up before the original file is removed.'
    )
}

# ---------------------------------------------------------------------------
# Plan removal
# ---------------------------------------------------------------------------

$ActionDescription = if ($IsManagedLoader) {
    'Back up and remove managed PowerShell profile loader'
}
else {
    'Back up and force-remove modified PowerShell profile'
}

if (-not $PSCmdlet.ShouldProcess(
    $ProfilePath,
    $ActionDescription
)) {
    return
}

# ---------------------------------------------------------------------------
# Snapshot original profile
# ---------------------------------------------------------------------------

try {
    $OriginalHash = Get-FileSha256 -Path $ProfilePath
}
catch {
    throw (
        "Unable to calculate the profile SHA-256 hash '{0}': {1}" -f
        $ProfilePath,
        $_.Exception.Message
    )
}

# ---------------------------------------------------------------------------
# Create and verify backup
# ---------------------------------------------------------------------------

$BackupPath = New-VerifiedProfileBackup `
    -ProfilePath $ProfilePath `
    -ExpectedHash $OriginalHash

Write-Host "Verified backup: $BackupPath" `
    -ForegroundColor Cyan

# ---------------------------------------------------------------------------
# Verify profile has not changed
# ---------------------------------------------------------------------------

try {
    $CurrentHash = Get-FileSha256 -Path $ProfilePath
}
catch {
    throw (
        "Unable to recheck the current profile before removal: {0}" -f
        $_.Exception.Message
    )
}

if (-not [string]::Equals(
    $CurrentHash,
    $OriginalHash,
    [System.StringComparison]::OrdinalIgnoreCase
)) {
    throw (
        'The profile changed after the backup was created. ' +
        'Removal was cancelled. The verified backup was retained.'
    )
}

# ---------------------------------------------------------------------------
# Remove profile loader
# ---------------------------------------------------------------------------

try {
    # Remove-Item removes a symbolic link itself rather than its target.
    Remove-Item `
        -LiteralPath $ProfilePath `
        -Force `
        -ErrorAction Stop
}
catch {
    throw (
        "Unable to remove the PowerShell profile '{0}'. " +
        "The verified backup was retained at '{1}'. Error: {2}" -f
        $ProfilePath,
        $BackupPath,
        $_.Exception.Message
    )
}

# ---------------------------------------------------------------------------
# Verify removal
# ---------------------------------------------------------------------------

if (Test-Path -LiteralPath $ProfilePath) {
    throw (
        "The PowerShell profile still exists after removal: {0}. " +
        "The verified backup is available at: {1}" -f
        $ProfilePath,
        $BackupPath
    )
}

# ---------------------------------------------------------------------------
# Completion
# ---------------------------------------------------------------------------

$RuntimeExists = Test-Path `
    -LiteralPath $RuntimeDirectory `
    -PathType Container

Write-Host ''
Write-Host 'PowerShell profile loader removed successfully.' `
    -ForegroundColor Green

Write-Host "Removed: $ProfilePath"
Write-Host "Backup:  $BackupPath"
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
Write-Host ''
