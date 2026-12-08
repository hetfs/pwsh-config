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

    Backup files are written beside the current-host profile and are
    retained even if removal fails. This ensures a recovery path if
    the removal is interrupted or errors.

    Removal is limited to the current-host profile referenced by
    $PROFILE. Other profile scopes are not modified.

    $PROFILE is a PowerShell automatic variable. This script trusts
    that $PROFILE has been set by the PowerShell host to a valid
    current-host profile path.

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

function New-ScriptException {
    <#
    .SYNOPSIS
        Creates a terminating exception with context.

    .DESCRIPTION
        Wraps an optional inner exception so the original stack trace
        and error details are preserved while presenting a clear,
        contextual message to the user.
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

    return [System.InvalidOperationException]::new($Message, $InnerException)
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

function Get-FileSha256 {
    <#
    .SYNOPSIS
        Returns the SHA-256 hash of a file, or throws.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path
    )

    $FileHash = Get-FileHash -LiteralPath $Path -Algorithm SHA256 -ErrorAction Stop

    if ($null -eq $FileHash -or [string]::IsNullOrWhiteSpace($FileHash.Hash)) {
        throw (New-ScriptException -Message "Unable to compute the SHA-256 hash for '$Path'.")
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

    $Candidate = Join-Path -Path $Directory -ChildPath "$FileName.uninstalled.$Timestamp.bak"

    if (-not (Test-Path -LiteralPath $Candidate)) {
        return $Candidate
    }

    do {
        $Suffix = [guid]::NewGuid().ToString('N')
        $Candidate = Join-Path -Path $Directory -ChildPath "$FileName.uninstalled.$Timestamp.$Suffix.bak"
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

    .OUTPUTS
        System.String — the path to the verified backup file.
    #>
    [CmdletBinding()]
    [OutputType([string])]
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
        [System.IO.File]::Copy($ProfilePath, $BackupPath, $false)

        if (-not (Test-Path -LiteralPath $BackupPath -PathType Leaf)) {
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
        $Message = "Unable to create or verify the profile backup. Profile: '$ProfilePath'. Backup: '$BackupPath'."

        # Attempt to preserve the incomplete backup so the user can inspect it.
        if (Test-Path -LiteralPath $BackupPath -PathType Leaf) {
            Write-Verbose "Incomplete backup retained for inspection: $BackupPath"
        }

        throw (New-ScriptException -Message $Message -InnerException $_.Exception)
    }
}

# ---------------------------------------------------------------------------
# Resolve project root
# ---------------------------------------------------------------------------

if ([string]::IsNullOrWhiteSpace($PSScriptRoot)) {
    throw (New-ScriptException -Message 'The project root is unavailable. Run uninstall.ps1 from the repository root.')
}

try {
    $ProjectRoot = [System.IO.Path]::GetFullPath($PSScriptRoot)
}
catch {
    throw (New-ScriptException -Message "Unable to resolve the project root '$PSScriptRoot'." -InnerException $_.Exception)
}

if (-not (Test-Path -LiteralPath $ProjectRoot -PathType Container)) {
    throw (New-ScriptException -Message "The project root does not exist: $ProjectRoot")
}

# ---------------------------------------------------------------------------
# Resolve current-host profile path
# ---------------------------------------------------------------------------

if ([string]::IsNullOrWhiteSpace([string]$PROFILE)) {
    throw (New-ScriptException -Message 'The current-host PowerShell profile path is unavailable.')
}

try {
    $ProfilePath = [System.IO.Path]::GetFullPath([string]$PROFILE)
}
catch {
    throw (New-ScriptException -Message 'Unable to resolve the current-host profile path.' -InnerException $_.Exception)
}

$ProfileDirectory = Split-Path -Path $ProfilePath -Parent

if ([string]::IsNullOrWhiteSpace($ProfileDirectory)) {
    throw (New-ScriptException -Message 'Unable to determine the current-host profile directory.')
}

$RuntimeDirectory = Join-Path -Path $ProfileDirectory -ChildPath 'pwsh-config'

# ---------------------------------------------------------------------------
# Load canonical managed loader
# ---------------------------------------------------------------------------

$LoaderTemplatePath = Join-Path -Path $ProjectRoot -ChildPath 'scripts/shared/pwsh-config-loader.ps1'

if (-not (Test-Path -LiteralPath $LoaderTemplatePath -PathType Leaf)) {
    throw (New-ScriptException -Message (
        "The canonical managed loader template was not found: {0}. " +
        "uninstall.ps1 must be run from the pwsh-config repository root." -f
        $LoaderTemplatePath
    ))
}

try {
    $ExpectedLoaderContent = [System.IO.File]::ReadAllText($LoaderTemplatePath)
}
catch {
    throw (New-ScriptException -Message "Unable to read the canonical loader template '$LoaderTemplatePath'." -InnerException $_.Exception)
}

if ([string]::IsNullOrWhiteSpace($ExpectedLoaderContent)) {
    throw (New-ScriptException -Message "The canonical loader template is empty: $LoaderTemplatePath")
}

$ExpectedNormalized = ConvertTo-ComparableProfileContent -Content $ExpectedLoaderContent

# ---------------------------------------------------------------------------
# Inspect existing profile
# ---------------------------------------------------------------------------

if (-not (Test-Path -LiteralPath $ProfilePath)) {
    Write-Host 'No current-host PowerShell profile was found.' -ForegroundColor Yellow
    Write-Host "Checked: $ProfilePath"
    return
}

try {
    $ProfileItem = Get-Item -LiteralPath $ProfilePath -Force -ErrorAction Stop
}
catch {
    throw (New-ScriptException -Message "Unable to inspect the current-host profile '$ProfilePath'." -InnerException $_.Exception)
}

if ($ProfileItem.PSIsContainer) {
    throw (New-ScriptException -Message "The current-host profile path is a directory, not a file: $ProfilePath")
}

if (-not (Test-Path -LiteralPath $ProfilePath -PathType Leaf)) {
    throw (New-ScriptException -Message "The current-host profile path exists but is not a readable file: $ProfilePath")
}

# ---------------------------------------------------------------------------
# Read and classify existing profile
# ---------------------------------------------------------------------------

try {
    $ExistingContent = [System.IO.File]::ReadAllText($ProfilePath)
}
catch {
    throw (New-ScriptException -Message "Unable to read the current-host profile '$ProfilePath'." -InnerException $_.Exception)
}

$ExistingNormalized = ConvertTo-ComparableProfileContent -Content $ExistingContent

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
    } else {
        'modified or unrecognized profile'
    }
}

Write-Verbose "Profile classification: $ProfileDescription"

# ---------------------------------------------------------------------------
# Refuse to remove a non-managed profile without -Force
# ---------------------------------------------------------------------------

if (-not $IsManagedLoader -and -not $Force) {
    Write-Warning 'The current-host profile is not an exact match for the canonical managed loader.'

    if ($ProfileDescription -eq 'empty profile') {
        Write-Warning 'The profile is empty. No files were changed.'
    }
    else {
        Write-Warning 'The profile may contain personal commands or other user-owned content.'
    }

    Write-Host "Profile: $ProfilePath"
    Write-Host "Runtime: $RuntimeDirectory"
    Write-Host ''
    Write-Host 'No files were changed.'
    Write-Host 'Use -Force only when you intend to remove the entire profile file.'
    Write-Host 'A verified backup will be created before removal.'

    return
}

# ---------------------------------------------------------------------------
# Plan and confirm removal
# ---------------------------------------------------------------------------

$ActionDescription = if ($IsManagedLoader) {
    'Back up and remove managed PowerShell profile loader'
} else {
    'Back up and force-remove modified PowerShell profile'
}

if (-not $PSCmdlet.ShouldProcess($ProfilePath, $ActionDescription)) {
    return
}

# Announce force-removal after confirmation so -WhatIf stays silent.
if (-not $IsManagedLoader -and $Force) {
    Write-Warning 'Force removal was requested for a modified or unrecognized profile.'
    Write-Warning 'The complete profile will be backed up before the original file is removed.'
}

# ---------------------------------------------------------------------------
# Snapshot original profile
# ---------------------------------------------------------------------------

try {
    $OriginalHash = Get-FileSha256 -Path $ProfilePath
}
catch {
    throw (New-ScriptException -Message "Unable to calculate the profile SHA-256 hash '$ProfilePath'." -InnerException $_.Exception)
}

Write-Verbose "Original profile hash: $OriginalHash"

# ---------------------------------------------------------------------------
# Create and verify backup
# ---------------------------------------------------------------------------

$BackupPath = New-VerifiedProfileBackup -ProfilePath $ProfilePath -ExpectedHash $OriginalHash

Write-Host "Verified backup: $BackupPath" -ForegroundColor Cyan

# ---------------------------------------------------------------------------
# Verify profile has not changed since the backup
# ---------------------------------------------------------------------------

try {
    $CurrentHash = Get-FileSha256 -Path $ProfilePath
}
catch {
    throw (New-ScriptException -Message 'Unable to recheck the current profile before removal.' -InnerException $_.Exception)
}

if (-not [string]::Equals(
    $CurrentHash,
    $OriginalHash,
    [System.StringComparison]::OrdinalIgnoreCase
)) {
    throw (New-ScriptException -Message (
        'The profile changed after the backup was created. ' +
        'Removal was cancelled. The verified backup was retained at: ' +
        $BackupPath
    ))
}

# ---------------------------------------------------------------------------
# Remove profile loader
# ---------------------------------------------------------------------------

try {
    # Remove-Item removes a symbolic link itself rather than its target.
    Remove-Item -LiteralPath $ProfilePath -Force -ErrorAction Stop
}
catch {
    throw (New-ScriptException -Message (
        "Unable to remove the PowerShell profile '{0}'. " +
        "The verified backup was retained at '{1}'." -f
        $ProfilePath,
        $BackupPath
    ) -InnerException $_.Exception)
}

# ---------------------------------------------------------------------------
# Verify removal
# ---------------------------------------------------------------------------

if (Test-Path -LiteralPath $ProfilePath) {
    throw (New-ScriptException -Message (
        "The PowerShell profile still exists after removal: {0}. " +
        "The verified backup is available at: {1}" -f
        $ProfilePath,
        $BackupPath
    ))
}

# ---------------------------------------------------------------------------
# Completion
# ---------------------------------------------------------------------------

$RuntimeExists = Test-Path -LiteralPath $RuntimeDirectory -PathType Container

Write-Host ''
Write-Host 'PowerShell profile loader removed successfully.' -ForegroundColor Green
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
Write-Host 'The current session still has the profile functions loaded in memory.'
Write-Host ''
