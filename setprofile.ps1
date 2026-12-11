#Requires -Version 7.0

<#
.SYNOPSIS
Installs or updates the modular PowerShell profile runtime.

.DESCRIPTION
Deploys the managed runtime to the current-host profile directory.
Installs a stable loader and tracks managed files with a SHA-256 manifest.

Modified or untracked managed destinations are never overwritten.
Existing loader customizations appended after a recognized stable loader
are preserved.

Deployment is staged, backed up, verified, and rolled back on commit failure.
An exclusive lock prevents concurrent installer instances.

Profile startup never installs or updates files.

.NOTES
Project: https://github.com/hetfs/pwsh-config
Requires: PowerShell 7.0 or later

Migration:
An existing manifest must contain only paths recognized by this version.
Review and migrate existing installations before changing the managed inventory.

Recovery:
Verified backups are retained after successful deployment.
A failed rollback leaves the backup directory available for recovery.
A stale lock must be inspected and removed manually before retrying.
#>

[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param(
    [ValidateRange(0, 100)]
    [int]$KeepBackups = 5
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------

try {
    $ProjectRoot = [System.IO.Path]::GetFullPath($PSScriptRoot)
}
catch {
    throw "Unable to resolve the project root '$PSScriptRoot': $($_.Exception.Message)"
}

if ([string]::IsNullOrWhiteSpace([string]$PROFILE)) {
    throw 'The current-host PowerShell profile path is unavailable.'
}

try {
    $ProfilePath = [System.IO.Path]::GetFullPath([string]$PROFILE)
    $ProfileDirectory = [System.IO.Path]::GetFullPath(
        (Split-Path -Path $ProfilePath -Parent)
    )
}
catch {
    throw "Unable to resolve the current-host profile directory: $($_.Exception.Message)"
}

if ([string]::IsNullOrWhiteSpace($ProfileDirectory)) {
    throw 'Unable to determine the current-host profile directory.'
}

$RuntimeDirectory = Join-Path $ProfileDirectory 'pwsh-config'
$ManifestPath = Join-Path $RuntimeDirectory '.pwsh-config-manifest.json'
$LockPath = Join-Path $ProfileDirectory '.pwsh-config-install.lock'

$LoaderTemplatePath = Join-Path `
    -Path $ProjectRoot `
    -ChildPath 'scripts/shared/pwsh-config-loader.ps1'

$ManifestProject = 'hetfs/pwsh-config'
$ManifestVersion = 1

$ManagedRelativePaths = @(
    'Microsoft.PowerShell_profile.ps1'
    'profile/00-core.ps1'
    'profile/01-environment.ps1'
    'profile/02-editor.ps1'
    'profile/03-aliases.ps1'
    'profile/04-functions.ps1'
    'profile/05-navigation.ps1'
    'profile/06-git.ps1'
    'profile/07-psreadline.ps1'
    'profile/08-completions.ps1'
    'profile/09-prompt.ps1'
    'profile/10-docker.ps1'
    'profile/11-eza.ps1'
    'profile/12-bat.ps1'
    'profile/13-ripgrep.ps1'
    'profile/14-delta.ps1'
    'profile/15-fzf.ps1'
    'profile/16-zoxide.ps1'
    'profile/17-help.ps1'
    'profile.d/windows.ps1'
    'profile.d/linux.ps1'
    'profile.d/macos.ps1'
)

$PathComparison = if ($IsWindows) {
    [System.StringComparison]::OrdinalIgnoreCase
}
else {
    [System.StringComparison]::Ordinal
}

$LockStream = $null
$LockAcquired = $false
$BackupDirectory = $null
$StagingDirectory = $null

# ---------------------------------------------------------------------------
# Filesystem helpers
# ---------------------------------------------------------------------------

function Get-PathEntry {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    $Item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue

    if ($null -ne $Item) {
        return $Item
    }

    try {
        $FileInfo = [System.IO.FileInfo]::new($Path)

        if (-not [string]::IsNullOrEmpty($FileInfo.LinkTarget)) {
            return $FileInfo
        }
    }
    catch {
        # Continue with directory metadata.
    }

    try {
        $DirectoryInfo = [System.IO.DirectoryInfo]::new($Path)

        if (-not [string]::IsNullOrEmpty($DirectoryInfo.LinkTarget)) {
            return $DirectoryInfo
        }
    }
    catch {
        # Treat unavailable metadata as absent.
    }

    return $null
}

function Test-PathEntryExists {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    return ($null -ne (Get-PathEntry -Path $Path))
}

function Test-PathWithinBoundary {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [string]$Boundary
    )

    try {
        $FullPath = [System.IO.Path]::GetFullPath($Path)
        $FullBoundary = [System.IO.Path]::GetFullPath($Boundary)
    }
    catch {
        throw "Unable to resolve path boundary. Path: '$Path'. Boundary: '$Boundary'. Error: $($_.Exception.Message)"
    }

    if ([string]::Equals($FullPath, $FullBoundary, $PathComparison)) {
        return $true
    }

    $BoundaryPrefix = $FullBoundary.TrimEnd(
        [System.IO.Path]::DirectorySeparatorChar,
        [System.IO.Path]::AltDirectorySeparatorChar
    ) + [System.IO.Path]::DirectorySeparatorChar

    return $FullPath.StartsWith($BoundaryPrefix, $PathComparison)
}

function Test-NoReparsePointInPath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [string]$Boundary
    )

    try {
        $FullPath = [System.IO.Path]::GetFullPath($Path)
        $FullBoundary = [System.IO.Path]::GetFullPath($Boundary)
    }
    catch {
        throw "Unable to resolve path for reparse-point validation: $Path. $($_.Exception.Message)"
    }

    if (-not (Test-PathWithinBoundary -Path $FullPath -Boundary $FullBoundary)) {
        throw "Path is outside the expected boundary: $FullPath"
    }

    $Current = $FullBoundary
    $BoundaryItem = Get-PathEntry -Path $Current

    if (
        $null -ne $BoundaryItem -and
        ($BoundaryItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint)
    ) {
        throw "Refusing to use a reparse-point boundary: $Current"
    }

    $Relative = [System.IO.Path]::GetRelativePath($FullBoundary, $FullPath)

    if ($Relative -eq '.') {
        return
    }

    foreach ($Segment in ($Relative -split '[\\/]')) {
        if ([string]::IsNullOrWhiteSpace($Segment) -or $Segment -eq '.') {
            continue
        }

        $Current = Join-Path $Current $Segment
        $Item = Get-PathEntry -Path $Current

        if (
            $null -ne $Item -and
            ($Item.Attributes -band [System.IO.FileAttributes]::ReparsePoint)
        ) {
            throw "Refusing to traverse a reparse point: $Current"
        }
    }
}

function Get-FileSha256 {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToUpperInvariant()
}

function Get-FileSnapshot {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [string]$Boundary
    )

    Test-NoReparsePointInPath -Path $Path -Boundary $Boundary

    $Item = Get-PathEntry -Path $Path

    if ($null -eq $Item) {
        return [pscustomobject]@{
            Exists = $false
            Hash   = $null
        }
    }

    if ($Item.PSIsContainer) {
        throw "Expected a file but found a directory: $Path"
    }

    if ($Item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
        throw "Refusing to snapshot a reparse point: $Path"
    }

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "A filesystem entry exists but is not a readable regular file: $Path"
    }

    return [pscustomobject]@{
        Exists = $true
        Hash   = Get-FileSha256 -Path $Path
    }
}

function Test-SnapshotUnchanged {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [psobject]$Snapshot,

        [Parameter(Mandatory)]
        [string]$Boundary
    )

    $Current = Get-FileSnapshot -Path $Path -Boundary $Boundary

    if ($Current.Exists -ne $Snapshot.Exists) {
        return $false
    }

    if (-not $Snapshot.Exists) {
        return $true
    }

    return [string]::Equals(
        [string]$Current.Hash,
        [string]$Snapshot.Hash,
        [System.StringComparison]::OrdinalIgnoreCase
    )
}

# ---------------------------------------------------------------------------
# Manifest and loader helpers
# ---------------------------------------------------------------------------

function Test-ManagedRelativePath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$RelativePath
    )

    if (
        [string]::IsNullOrWhiteSpace($RelativePath) -or
        [System.IO.Path]::IsPathRooted($RelativePath) -or
        $RelativePath -match '(^|[\\/])\.{2}([\\/]|$)' -or
        $RelativePath -match '^[\\/]' -or
        $RelativePath -match '^[A-Za-z]:'
    ) {
        return $false
    }

    $NormalizedPath = $RelativePath -replace '\\', '/'

    foreach ($ManagedPath in $ManagedRelativePaths) {
        if ([string]::Equals($NormalizedPath, $ManagedPath, $PathComparison)) {
            return $true
        }
    }

    return $false
}

function Test-ManifestHash {
    [CmdletBinding()]
    param(
        [AllowNull()]
        [string]$Hash
    )

    return (
        -not [string]::IsNullOrWhiteSpace($Hash) -and
        $Hash -match '^[A-Fa-f0-9]{64}$'
    )
}

function ConvertTo-LoaderComparableText {
    [CmdletBinding()]
    param(
        [AllowNull()]
        [string]$Text
    )

    if ($null -eq $Text) {
        return ''
    }

    return ($Text -replace "\`r\`n?", "\`n").TrimEnd([char]10)
}

function Get-LegacyStableLoaderContent {
    [CmdletBinding()]
    param()

    $Lines = @(
        '#Requires -Version 7.0'
        ''
        '# Managed by hetfs/pwsh-config.'
        '# https://github.com/hetfs/pwsh-config'
        ''
        '$ProfileRuntimeRoot = Join-Path -Path $PSScriptRoot -ChildPath ''pwsh-config'''
        '$ProfileEntryPoint = Join-Path -Path $ProfileRuntimeRoot -ChildPath ''Microsoft.PowerShell_profile.ps1'''
        ''
        'if (-not (Test-Path -LiteralPath $ProfileEntryPoint -PathType Leaf)) {'
        '    Write-Warning "Installed PowerShell profile runtime not found: $ProfileEntryPoint"'
        '    return'
        '}'
        ''
        '. $ProfileEntryPoint'
    )

    return ($Lines -join "`n")
}

function Get-ProfileLoaderMatch {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Content,

        [Parameter(Mandatory)]
        [string]$StableLoader,

        [switch]$AllowLeadingLineFeed
    )

    # Normalize line endings, but do not generally trim leading whitespace.
    $NormalizedContent = $Content -replace "\`r\`n?", "\`n"
    $NormalizedLoader = ConvertTo-LoaderComparableText $StableLoader

    # The known deployed legacy profile has exactly one leading LF.
    # Permit that byte only when explicitly checking the legacy loader.
    if ($AllowLeadingLineFeed) {
        if ($NormalizedContent.StartsWith(
            "`n",
            [System.StringComparison]::Ordinal
        )) {
            $NormalizedContent = $NormalizedContent.Substring(1)
        }
    }

    # Exact managed loader match.
    if ([string]::Equals(
        (ConvertTo-LoaderComparableText $NormalizedContent),
        $NormalizedLoader,
        [System.StringComparison]::Ordinal
    )) {
        return [pscustomobject]@{
            IsMatch = $true
            HasTail = $false
            Tail    = ''
        }
    }

    # Managed loader followed by appended user content.
    $LoaderPrefix = $NormalizedLoader + "`n"

    if ($NormalizedContent.StartsWith(
        $LoaderPrefix,
        [System.StringComparison]::Ordinal
    )) {
        $Tail = $NormalizedContent.Substring($LoaderPrefix.Length)

        return [pscustomobject]@{
            IsMatch = $true
            HasTail = -not [string]::IsNullOrEmpty($Tail)
            Tail    = $Tail
        }
    }

    return [pscustomobject]@{
        IsMatch = $false
        HasTail = $false
        Tail    = ''
    }
}

function Get-ProfileInspection {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [string]$Boundary,

        [Parameter(Mandatory)]
        [string]$StableLoader
    )

    $Snapshot = Get-FileSnapshot -Path $Path -Boundary $Boundary

    if (-not $Snapshot.Exists) {
        return [pscustomobject]@{
            Snapshot               = $Snapshot
            Exists                 = $false
            PreserveExistingLoader = $false
            ReplaceLegacyLoader    = $false
            LoaderIsExact          = $false
            ContentToInstall       = $StableLoader
        }
    }

    $Content = [System.IO.File]::ReadAllText($Path)

    # First recognize the canonical loader without allowing a leading LF.
    $CanonicalMatch = Get-ProfileLoaderMatch `
        -Content $Content `
        -StableLoader $StableLoader

    if ($CanonicalMatch.IsMatch) {
        return [pscustomobject]@{
            Snapshot               = $Snapshot
            Exists                 = $true
            PreserveExistingLoader = $CanonicalMatch.HasTail
            ReplaceLegacyLoader    = $false
            LoaderIsExact          = $true
            ContentToInstall       = $StableLoader
        }
    }

    # Recognize only the exact known legacy loader, allowing its one
    # confirmed leading LF.
    $LegacyMatch = Get-ProfileLoaderMatch `
        -Content $Content `
        -StableLoader (Get-LegacyStableLoaderContent) `
        -AllowLeadingLineFeed

    if ($LegacyMatch.IsMatch) {
        $ContentToInstall = ConvertTo-LoaderComparableText $StableLoader

        if ($LegacyMatch.HasTail) {
            $ContentToInstall += "`n" + $LegacyMatch.Tail
        }

        return [pscustomobject]@{
            Snapshot               = $Snapshot
            Exists                 = $true
            PreserveExistingLoader = $false
            ReplaceLegacyLoader    = $true
            LoaderIsExact          = $false
            ContentToInstall       = $ContentToInstall
        }
    }

    throw (
        "Existing current-host profile is not a recognized canonical or legacy loader. " +
        "Refusing to replace it: $Path"
    )
}

# ---------------------------------------------------------------------------
# Deployment helpers
# ---------------------------------------------------------------------------

function Get-UniqueBackupDirectory {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$ParentPath
    )

    $Timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $Candidate = Join-Path $ParentPath "pwsh-config.backup.$Timestamp"

    while (Test-PathEntryExists -Path $Candidate) {
        $Candidate = Join-Path $ParentPath (
            'pwsh-config.backup.{0}.{1}' -f
            $Timestamp,
            [guid]::NewGuid().ToString('N')
        )
    }

    return $Candidate
}

function Write-AtomicFileFromSource {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$SourcePath,

        [Parameter(Mandatory)]
        [string]$DestinationPath,

        [Parameter(Mandatory)]
        [string]$Boundary
    )

    Test-NoReparsePointInPath -Path $DestinationPath -Boundary $Boundary

    $Parent = Split-Path -Path $DestinationPath -Parent

    if (-not (Test-Path -LiteralPath $Parent -PathType Container)) {
        New-Item -Path $Parent -ItemType Directory -Force | Out-Null
    }

    Test-NoReparsePointInPath -Path $DestinationPath -Boundary $Boundary

    $TemporaryPath = Join-Path $Parent (
        '.{0}.{1}.tmp' -f
        [System.IO.Path]::GetFileName($DestinationPath),
        [guid]::NewGuid().ToString('N')
    )

    try {
        [System.IO.File]::Copy($SourcePath, $TemporaryPath, $false)

        Test-NoReparsePointInPath -Path $DestinationPath -Boundary $Boundary

        $ExistingEntry = Get-PathEntry -Path $DestinationPath

        if ($null -ne $ExistingEntry) {
            if (
                $ExistingEntry.PSIsContainer -or
                ($ExistingEntry.Attributes -band [System.IO.FileAttributes]::ReparsePoint)
            ) {
                throw "Destination is not a regular file: $DestinationPath"
            }

            [System.IO.File]::Move($TemporaryPath, $DestinationPath, $true)
        }
        else {
            [System.IO.File]::Move($TemporaryPath, $DestinationPath)
        }
    }
    finally {
        if (Test-Path -LiteralPath $TemporaryPath -PathType Leaf) {
            Remove-Item -LiteralPath $TemporaryPath -Force -ErrorAction SilentlyContinue
        }
    }
}

function Write-AtomicTextFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [string]$Content,

        [Parameter(Mandatory)]
        [string]$Boundary
    )

    Test-NoReparsePointInPath -Path $Path -Boundary $Boundary

    $Parent = Split-Path -Path $Path -Parent

    if (-not (Test-Path -LiteralPath $Parent -PathType Container)) {
        New-Item -Path $Parent -ItemType Directory -Force | Out-Null
    }

    Test-NoReparsePointInPath -Path $Path -Boundary $Boundary

    $TemporaryPath = Join-Path $Parent (
        '.{0}.{1}.tmp' -f
        [System.IO.Path]::GetFileName($Path),
        [guid]::NewGuid().ToString('N')
    )

    try {
        [System.IO.File]::WriteAllText(
            $TemporaryPath,
            $Content,
            [System.Text.UTF8Encoding]::new($false)
        )

        Test-NoReparsePointInPath -Path $Path -Boundary $Boundary

        $ExistingEntry = Get-PathEntry -Path $Path

        if ($null -ne $ExistingEntry) {
            if (
                $ExistingEntry.PSIsContainer -or
                ($ExistingEntry.Attributes -band [System.IO.FileAttributes]::ReparsePoint)
            ) {
                throw "Destination is not a regular file: $Path"
            }

            [System.IO.File]::Move($TemporaryPath, $Path, $true)
        }
        else {
            [System.IO.File]::Move($TemporaryPath, $Path)
        }
    }
    finally {
        if (Test-Path -LiteralPath $TemporaryPath -PathType Leaf) {
            Remove-Item -LiteralPath $TemporaryPath -Force -ErrorAction SilentlyContinue
        }
    }
}

function Copy-AndVerifyBackup {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$SourcePath,

        [Parameter(Mandatory)]
        [string]$BackupPath,

        [Parameter(Mandatory)]
        [string]$ExpectedHash
    )

    $BackupParent = Split-Path -Path $BackupPath -Parent

    if (-not (Test-Path -LiteralPath $BackupParent -PathType Container)) {
        New-Item -Path $BackupParent -ItemType Directory -Force | Out-Null
    }

    if (Test-PathEntryExists -Path $BackupPath) {
        throw "Backup destination already exists: $BackupPath"
    }

    [System.IO.File]::Copy($SourcePath, $BackupPath, $false)

    $BackupHash = Get-FileSha256 -Path $BackupPath

    if (-not [string]::Equals(
        $BackupHash,
        $ExpectedHash,
        [System.StringComparison]::OrdinalIgnoreCase
    )) {
        throw "Backup verification failed: $SourcePath"
    }
}

function Restore-FileFromBackup {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$BackupPath,

        [Parameter(Mandatory)]
        [string]$DestinationPath,

        [Parameter(Mandatory)]
        [string]$Boundary
    )

    Write-AtomicFileFromSource `
        -SourcePath $BackupPath `
        -DestinationPath $DestinationPath `
        -Boundary $Boundary
}

function Remove-VerifiedOldBackups {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$ParentPath,

        [Parameter(Mandatory)]
        [string]$CurrentBackupPath,

        [Parameter(Mandatory)]
        [int]$RetentionCount
    )

    $Backups = @(
        Get-ChildItem -LiteralPath $ParentPath -Directory -Force |
            Where-Object {
                $_.Name -like 'pwsh-config.backup.*' -and
                -not [string]::Equals(
                    $_.FullName,
                    $CurrentBackupPath,
                    $PathComparison
                ) -and
                -not ($_.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -and
                (Test-Path -LiteralPath (Join-Path $_.FullName 'BACKUP-VERIFIED.txt') -PathType Leaf)
            } |
            Sort-Object Name -Descending
    )

    # RetentionCount is the number of previous verified backups to keep.
    # Zero means remove all eligible previous verified backups.
    $BackupsToRemove = @(
        $Backups | Select-Object -Skip $RetentionCount
    )

    foreach ($Backup in $BackupsToRemove) {
        try {
            Test-NoReparsePointInPath -Path $Backup.FullName -Boundary $ParentPath

            $Entries = Get-ChildItem -LiteralPath $Backup.FullName -Force -Recurse

            foreach ($Entry in $Entries) {
                if ($Entry.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
                    throw "Backup contains a reparse point: $($Entry.FullName)"
                }
            }

            Remove-Item -LiteralPath $Backup.FullName -Recurse -Force
        }
        catch {
            Write-Warning (
                "Could not remove old backup '{0}': {1}" -f
                $Backup.FullName,
                $_.Exception.Message
            )
        }
    }
}

# ---------------------------------------------------------------------------
# Validate canonical loader
# ---------------------------------------------------------------------------

Test-NoReparsePointInPath `
    -Path $LoaderTemplatePath `
    -Boundary $ProjectRoot

if (-not (Test-Path -LiteralPath $LoaderTemplatePath -PathType Leaf)) {
    throw "Canonical profile loader template not found: $LoaderTemplatePath"
}

$LoaderTemplateItem = Get-Item -LiteralPath $LoaderTemplatePath -Force

if (
    $LoaderTemplateItem.PSIsContainer -or
    ($LoaderTemplateItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint)
) {
    throw "Canonical profile loader is not a regular file: $LoaderTemplatePath"
}

$LoaderContent = [System.IO.File]::ReadAllText($LoaderTemplatePath)

if ([string]::IsNullOrWhiteSpace($LoaderContent)) {
    throw "Canonical profile loader template is empty: $LoaderTemplatePath"
}

$LoaderTemplateHash = Get-FileSha256 -Path $LoaderTemplatePath

$LoaderTokens = $null
$LoaderErrors = $null

[System.Management.Automation.Language.Parser]::ParseInput(
    $LoaderContent,
    [ref]$LoaderTokens,
    [ref]$LoaderErrors
) | Out-Null

if ($LoaderErrors.Count -gt 0) {
    $Details = $LoaderErrors | ForEach-Object {
        '{0} (line {1}, column {2})' -f
        $_.Message,
        $_.Extent.StartLineNumber,
        $_.Extent.StartColumnNumber
    }

    throw (
        "The canonical profile loader contains syntax errors:`n{0}" -f
        ($Details -join "`n")
    )
}

# ---------------------------------------------------------------------------
# Validate managed source files and PowerShell syntax
# ---------------------------------------------------------------------------

$SourceHashes = @{}

foreach ($RelativePath in $ManagedRelativePaths) {
    $SourceFile = Join-Path $ProjectRoot $RelativePath

    Test-NoReparsePointInPath -Path $SourceFile -Boundary $ProjectRoot

    if (-not (Test-Path -LiteralPath $SourceFile -PathType Leaf)) {
        throw "Required managed source file is missing: $SourceFile"
    }

    $SourceItem = Get-Item -LiteralPath $SourceFile -Force

    if (
        $SourceItem.PSIsContainer -or
        ($SourceItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint)
    ) {
        throw "Managed source is not a regular file: $SourceFile"
    }

    $Tokens = $null
    $ParseErrors = $null

    [System.Management.Automation.Language.Parser]::ParseFile(
        $SourceFile,
        [ref]$Tokens,
        [ref]$ParseErrors
    ) | Out-Null

    if ($ParseErrors.Count -gt 0) {
        $Details = $ParseErrors | ForEach-Object {
            '{0} (line {1}, column {2})' -f
            $_.Message,
            $_.Extent.StartLineNumber,
            $_.Extent.StartColumnNumber
        }

        throw (
            "Syntax errors in managed source file:`n{0}`n{1}" -f
            $SourceFile,
            ($Details -join [Environment]::NewLine)
        )
    }

    $SourceHashes[$RelativePath] = Get-FileSha256 -Path $SourceFile
}

# ---------------------------------------------------------------------------
# Inspect runtime and manifest
# ---------------------------------------------------------------------------

Test-NoReparsePointInPath -Path $RuntimeDirectory -Boundary $ProfileDirectory

$RuntimeEntry = Get-PathEntry -Path $RuntimeDirectory
$RuntimeExists = $null -ne $RuntimeEntry

if ($RuntimeExists) {
    if (
        -not $RuntimeEntry.PSIsContainer -or
        ($RuntimeEntry.Attributes -band [System.IO.FileAttributes]::ReparsePoint)
    ) {
        throw "The runtime path is not a regular directory: $RuntimeDirectory"
    }
}

$ManifestEntry = Get-PathEntry -Path $ManifestPath
$ManifestExists = $null -ne $ManifestEntry

if ($ManifestExists) {
    if (
        $ManifestEntry.PSIsContainer -or
        ($ManifestEntry.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -or
        -not (Test-Path -LiteralPath $ManifestPath -PathType Leaf)
    ) {
        throw "The manifest path is not a regular file: $ManifestPath"
    }
}

if ($RuntimeExists -and -not $ManifestExists) {
    throw (
        "Runtime exists without an ownership manifest. " +
        "Refusing to overwrite unknown files: $RuntimeDirectory"
    )
}

$OldManifestFiles = @{}

if ($ManifestExists) {
    try {
        $OldManifest = Get-Content -LiteralPath $ManifestPath -Raw |
            ConvertFrom-Json -AsHashtable
    }
    catch {
        throw (
            "The installation manifest is unreadable: {0}. {1}" -f
            $ManifestPath,
            $_.Exception.Message
        )
    }

    if (
        $OldManifest -isnot [System.Collections.IDictionary] -or
        $OldManifest.Project -ne $ManifestProject -or
        $OldManifest.Version -ne $ManifestVersion -or
        $OldManifest.Files -isnot [System.Collections.IDictionary]
    ) {
        throw "The installation manifest has an invalid or unsupported structure: $ManifestPath"
    }

    foreach ($Key in $OldManifest.Files.Keys) {
        $RelativePath = [string]$Key
        $NormalizedPath = $RelativePath -replace '\\', '/'
        $RecordedHash = [string]$OldManifest.Files[$Key]

        if (-not (Test-ManagedRelativePath -RelativePath $RelativePath)) {
            throw (
                "The manifest contains a path not managed by this version: " +
                "$RelativePath. Review the existing installation before migrating it."
            )
        }

        if (-not (Test-ManifestHash -Hash $RecordedHash)) {
            throw "The manifest contains an invalid SHA-256 value: $RelativePath"
        }

        if ($OldManifestFiles.ContainsKey($NormalizedPath)) {
            throw "The manifest contains a duplicate managed path: $RelativePath"
        }

        $OldManifestFiles[$NormalizedPath] = $RecordedHash.ToUpperInvariant()
    }

    foreach ($RelativePath in $OldManifestFiles.Keys) {
        $InstalledFile = Join-Path $RuntimeDirectory $RelativePath
        $Snapshot = Get-FileSnapshot -Path $InstalledFile -Boundary $ProfileDirectory

        if (
            $Snapshot.Exists -and
            $Snapshot.Hash -ne $OldManifestFiles[$RelativePath]
        ) {
            throw "Managed runtime file was modified; refusing to overwrite it: $InstalledFile"
        }
    }
}

# ---------------------------------------------------------------------------
# Inspect current-host loader
# ---------------------------------------------------------------------------

$ProfileInspection = Get-ProfileInspection `
    -Path $ProfilePath `
    -Boundary $ProfileDirectory `
    -StableLoader $LoaderContent

$ProfileExists = $ProfileInspection.Exists
$PreserveExistingLoader = $ProfileInspection.PreserveExistingLoader
$ReplaceLegacyLoader = $ProfileInspection.ReplaceLegacyLoader
$LoaderIsExact = $ProfileInspection.LoaderIsExact
$ProfileContentToInstall = $ProfileInspection.ContentToInstall

if ($PreserveExistingLoader) {
    Write-Host (
        'Recognized canonical loader with appended user customizations; preserving profile.'
    ) -ForegroundColor Cyan
}

if ($ReplaceLegacyLoader) {
    Write-Host (
        'Recognized legacy managed loader; it will be migrated to the canonical loader.'
    ) -ForegroundColor Cyan
}

# ---------------------------------------------------------------------------
# Determine whether an update is required
# ---------------------------------------------------------------------------

$RuntimeMatchesSource = $RuntimeExists -and $ManifestExists

if ($RuntimeMatchesSource) {
    foreach ($RelativePath in $ManagedRelativePaths) {
        $InstalledFile = Join-Path $RuntimeDirectory $RelativePath

        if (
            -not (Test-Path -LiteralPath $InstalledFile -PathType Leaf) -or
            -not $OldManifestFiles.ContainsKey($RelativePath) -or
            $OldManifestFiles[$RelativePath] -ne $SourceHashes[$RelativePath] -or
            (Get-FileSha256 -Path $InstalledFile) -ne $SourceHashes[$RelativePath]
        ) {
            $RuntimeMatchesSource = $false
            break
        }
    }

    if (
        $RuntimeMatchesSource -and
        $OldManifestFiles.Count -ne $ManagedRelativePaths.Count
    ) {
        $RuntimeMatchesSource = $false
    }
}

# A legacy loader must be migrated even if the runtime files are current.
if ($LoaderIsExact -and $RuntimeMatchesSource) {
    Write-Host 'The PowerShell profile runtime is already up to date.' -ForegroundColor Green
    Write-Host "Loader:  $ProfilePath"
    Write-Host "Runtime: $RuntimeDirectory"
    return
}

$Operation = if ($ProfileExists) {
    'Back up and install/update the stable PowerShell profile'
}
else {
    'Install the stable PowerShell profile'
}

if (-not $PSCmdlet.ShouldProcess($ProfilePath, $Operation)) {
    return
}

# ---------------------------------------------------------------------------
# Prepare profile directory and acquire exclusive lock
# ---------------------------------------------------------------------------

if (-not (Test-Path -LiteralPath $ProfileDirectory -PathType Container)) {
    New-Item -Path $ProfileDirectory -ItemType Directory -Force | Out-Null
}

Test-NoReparsePointInPath -Path $ProfileDirectory -Boundary $ProfileDirectory

try {
    $LockStream = [System.IO.File]::Open(
        $LockPath,
        [System.IO.FileMode]::CreateNew,
        [System.IO.FileAccess]::ReadWrite,
        [System.IO.FileShare]::None
    )

    $LockAcquired = $true

    $LockContents = @"

ProcessId: $PID
StartedAt: $((Get-Date).ToString('o'))
Project: $ManifestProject
"@

    $LockBytes = [System.Text.UTF8Encoding]::new($false).GetBytes($LockContents)
    $LockStream.Write($LockBytes, 0, $LockBytes.Length)
    $LockStream.Flush()
}
catch {
    if ($null -ne $LockStream) {
        $LockStream.Dispose()
        $LockStream = $null
    }

    throw (
        "Could not acquire the installer lock: $LockPath. " +
        "Another installation may be running, or a stale lock may remain. " +
        "Inspect the lock before removing it. Error: $($_.Exception.Message)"
    )
}

try {
    Test-NoReparsePointInPath -Path $LockPath -Boundary $ProfileDirectory

    # Recheck paths after acquiring the lock.
    $RuntimeEntry = Get-PathEntry -Path $RuntimeDirectory
    $ManifestEntry = Get-PathEntry -Path $ManifestPath
    $ProfileEntry = Get-PathEntry -Path $ProfilePath

    if (
        $null -ne $RuntimeEntry -and
        (
            -not $RuntimeEntry.PSIsContainer -or
            ($RuntimeEntry.Attributes -band [System.IO.FileAttributes]::ReparsePoint)
        )
    ) {
        throw "Runtime directory changed before deployment: $RuntimeDirectory"
    }

    if (
        $null -ne $ManifestEntry -and
        (
            $ManifestEntry.PSIsContainer -or
            ($ManifestEntry.Attributes -band [System.IO.FileAttributes]::ReparsePoint)
        )
    ) {
        throw "Manifest path changed before deployment: $ManifestPath"
    }

    if (
        $null -ne $ProfileEntry -and
        (
            $ProfileEntry.PSIsContainer -or
            ($ProfileEntry.Attributes -band [System.IO.FileAttributes]::ReparsePoint)
        )
    ) {
        throw "Profile path changed before deployment: $ProfilePath"
    }

    # Ensure the inspected profile has not changed since classification.
    if (-not (Test-SnapshotUnchanged `
        -Path $ProfilePath `
        -Snapshot $ProfileInspection.Snapshot `
        -Boundary $ProfileDirectory)) {
        throw (
            "The current-host profile changed after inspection. " +
            "No deployment was performed. Run the installer again: $ProfilePath"
        )
    }

    # Revalidate the loader classification after acquiring the lock.
    $LockedProfileInspection = Get-ProfileInspection `
        -Path $ProfilePath `
        -Boundary $ProfileDirectory `
        -StableLoader $LoaderContent

    if (
        $LockedProfileInspection.PreserveExistingLoader -ne $PreserveExistingLoader -or
        $LockedProfileInspection.ReplaceLegacyLoader -ne $ReplaceLegacyLoader -or
        -not [string]::Equals(
            $LockedProfileInspection.ContentToInstall,
            $ProfileContentToInstall,
            [System.StringComparison]::Ordinal
        )
    ) {
        throw "The current-host profile classification changed before deployment: $ProfilePath"
    }

    # -----------------------------------------------------------------------
    # Snapshot destinations and reject unmanaged collisions
    # -----------------------------------------------------------------------

    $DestinationSnapshots = @{}

    $DestinationSnapshots[$ProfilePath] = Get-FileSnapshot `
        -Path $ProfilePath `
        -Boundary $ProfileDirectory

    $DestinationSnapshots[$ManifestPath] = Get-FileSnapshot `
        -Path $ManifestPath `
        -Boundary $ProfileDirectory

    foreach ($RelativePath in $ManagedRelativePaths) {
        $DestinationFile = Join-Path $RuntimeDirectory $RelativePath

        $Snapshot = Get-FileSnapshot `
            -Path $DestinationFile `
            -Boundary $ProfileDirectory

        $DestinationSnapshots[$DestinationFile] = $Snapshot

        if (
            $Snapshot.Exists -and
            -not $OldManifestFiles.ContainsKey($RelativePath)
        ) {
            throw "Refusing to replace an unmanaged runtime file: $DestinationFile"
        }
    }

    # -----------------------------------------------------------------------
    # Create and verify backups
    # -----------------------------------------------------------------------

    $BackupMap = @{}

    $ExistingDestinationCount = @(
        $DestinationSnapshots.Values |
            Where-Object { $_.Exists }
    ).Count

    if ($ExistingDestinationCount -gt 0) {
        $BackupDirectory = Get-UniqueBackupDirectory -ParentPath $ProfileDirectory

        New-Item -Path $BackupDirectory -ItemType Directory -ErrorAction Stop |
            Out-Null

        Test-NoReparsePointInPath -Path $BackupDirectory -Boundary $ProfileDirectory

        try {
            foreach ($DestinationPath in $DestinationSnapshots.Keys) {
                $Snapshot = $DestinationSnapshots[$DestinationPath]

                if (-not $Snapshot.Exists) {
                    continue
                }

                if ([string]::Equals($DestinationPath, $ProfilePath, $PathComparison)) {
                    $BackupRelativePath = Join-Path 'current-host' 'profile.ps1'
                }
                elseif ([string]::Equals($DestinationPath, $ManifestPath, $PathComparison)) {
                    $BackupRelativePath = Join-Path 'runtime' '.pwsh-config-manifest.json'
                }
                else {
                    $RuntimeRelativePath = [System.IO.Path]::GetRelativePath(
                        $RuntimeDirectory,
                        $DestinationPath
                    )

                    $BackupRelativePath = Join-Path 'runtime' $RuntimeRelativePath
                }

                $BackupPath = Join-Path $BackupDirectory $BackupRelativePath

                Copy-AndVerifyBackup `
                    -SourcePath $DestinationPath `
                    -BackupPath $BackupPath `
                    -ExpectedHash $Snapshot.Hash

                $BackupMap[$DestinationPath] = $BackupPath
            }

            $BackupMarker = Join-Path $BackupDirectory 'BACKUP-VERIFIED.txt'

            $MarkerContent = @"

Project: $ManifestProject
VerifiedAt: $((Get-Date).ToString('o'))
FileCount: $($BackupMap.Count)
"@

            [System.IO.File]::WriteAllText(
                $BackupMarker,
                $MarkerContent,
                [System.Text.UTF8Encoding]::new($false)
            )

            $VerifiedMarker = Get-Content -LiteralPath $BackupMarker -Raw

            if ($VerifiedMarker -ne $MarkerContent) {
                throw 'Backup verification marker content does not match.'
            }
        }
        catch {
            $BackupError = $_
            $Marker = Join-Path $BackupDirectory 'BACKUP-INCOMPLETE.txt'

            try {
                [System.IO.File]::WriteAllText(
                    $Marker,
                    "Backup incomplete: $((Get-Date).ToString('o'))`n$($BackupError.Exception.Message)`n",
                    [System.Text.UTF8Encoding]::new($false)
                )
            }
            catch {
                Write-Warning "Could not write backup status marker: $($_.Exception.Message)"
            }

            throw (
                "Backup failed before deployment began. No destination files were changed. " +
                "Backup: $BackupDirectory. Error: $($BackupError.Exception.Message)"
            )
        }
    }

    # -----------------------------------------------------------------------
    # Stage, commit, verify, and rollback
    # -----------------------------------------------------------------------

    $StagingDirectory = Join-Path $ProfileDirectory (
        '.pwsh-config-stage.{0}' -f [guid]::NewGuid().ToString('N')
    )

    $TransactionSucceeded = $false
    $CommitRecords = [System.Collections.Generic.List[string]]::new()

    try {
        New-Item -Path $StagingDirectory -ItemType Directory -ErrorAction Stop |
            Out-Null

        Test-NoReparsePointInPath -Path $StagingDirectory -Boundary $ProfileDirectory

        $NewManifestFiles = @{}

        foreach ($RelativePath in $ManagedRelativePaths) {
            $SourceFile = Join-Path $ProjectRoot $RelativePath
            $StagedFile = Join-Path $StagingDirectory $RelativePath
            $StagedParent = Split-Path -Path $StagedFile -Parent

            New-Item -Path $StagedParent -ItemType Directory -Force |
                Out-Null

            [System.IO.File]::Copy($SourceFile, $StagedFile, $false)

            $NewManifestFiles[$RelativePath] = Get-FileSha256 -Path $StagedFile
        }

        $Manifest = @{
            Project          = $ManifestProject
            Version          = $ManifestVersion
            InstalledAt      = (Get-Date).ToString('o')
            SourceRepository = 'https://github.com/hetfs/pwsh-config'
            Files            = $NewManifestFiles
        }

        $StagedManifestPath = Join-Path $StagingDirectory '.pwsh-config-manifest.json'

        [System.IO.File]::WriteAllText(
            $StagedManifestPath,
            ($Manifest | ConvertTo-Json -Depth 5),
            [System.Text.UTF8Encoding]::new($false)
        )

        # Verify staged content against the source and manifest.
        foreach ($RelativePath in $ManagedRelativePaths) {
            $SourceFile = Join-Path $ProjectRoot $RelativePath
            $StagedFile = Join-Path $StagingDirectory $RelativePath

            $SourceHash = Get-FileSha256 -Path $SourceFile
            $StagedHash = Get-FileSha256 -Path $StagedFile

            if (
                $SourceHash -ne $StagedHash -or
                $NewManifestFiles[$RelativePath] -ne $StagedHash
            ) {
                throw "Staged file verification failed: $RelativePath"
            }
        }

        try {
            # Recheck all destinations immediately before commit.
            foreach ($DestinationPath in $DestinationSnapshots.Keys) {
                if (-not (Test-SnapshotUnchanged `
                    -Path $DestinationPath `
                    -Snapshot $DestinationSnapshots[$DestinationPath] `
                    -Boundary $ProfileDirectory)) {
                    throw "Destination changed during installation: $DestinationPath"
                }
            }

            # Verify source and staged content again before the first change.
            foreach ($RelativePath in $ManagedRelativePaths) {
                $SourceFile = Join-Path $ProjectRoot $RelativePath
                $StagedFile = Join-Path $StagingDirectory $RelativePath

                if (
                    (Get-FileSha256 -Path $SourceFile) -ne
                    (Get-FileSha256 -Path $StagedFile)
                ) {
                    throw "Source changed immediately before commit: $RelativePath"
                }
            }

            # Verify the canonical loader template has not changed.
            if ((Get-FileSha256 -Path $LoaderTemplatePath) -ne $LoaderTemplateHash) {
                throw "Canonical loader template changed during installation: $LoaderTemplatePath"
            }

            # Commit managed runtime files.
            foreach ($RelativePath in $ManagedRelativePaths) {
                $StagedFile = Join-Path $StagingDirectory $RelativePath
                $DestinationFile = Join-Path $RuntimeDirectory $RelativePath

                $CommitRecords.Add($DestinationFile)

                Write-AtomicFileFromSource `
                    -SourcePath $StagedFile `
                    -DestinationPath $DestinationFile `
                    -Boundary $ProfileDirectory
            }

            # Commit the manifest after the runtime files.
            $CommitRecords.Add($ManifestPath)

            Write-AtomicFileFromSource `
                -SourcePath $StagedManifestPath `
                -DestinationPath $ManifestPath `
                -Boundary $ProfileDirectory

            # Install the canonical loader last.
            if (-not $PreserveExistingLoader) {
                $CommitRecords.Add($ProfilePath)

                Write-AtomicTextFile `
                    -Path $ProfilePath `
                    -Content $ProfileContentToInstall `
                    -Boundary $ProfileDirectory
            }

            # Verify the installed loader.
            $InstalledLoader = [System.IO.File]::ReadAllText($ProfilePath)

            if ($PreserveExistingLoader) {
                $InstalledLoaderMatch = Get-ProfileLoaderMatch `
                    -Content $InstalledLoader `
                    -StableLoader $LoaderContent

                $LoaderVerified = $InstalledLoaderMatch.IsMatch
            }
            else {
                $LoaderVerified = [string]::Equals(
                    (ConvertTo-LoaderComparableText $InstalledLoader),
                    (ConvertTo-LoaderComparableText $ProfileContentToInstall),
                    [System.StringComparison]::Ordinal
                )
            }

            if (-not $LoaderVerified) {
                throw "Stable loader verification failed: $ProfilePath"
            }

            # Verify every installed managed file.
            foreach ($RelativePath in $ManagedRelativePaths) {
                $InstalledFile = Join-Path $RuntimeDirectory $RelativePath

                if (
                    -not (Test-Path -LiteralPath $InstalledFile -PathType Leaf) -or
                    (Get-FileSha256 -Path $InstalledFile) -ne $NewManifestFiles[$RelativePath]
                ) {
                    throw "Installed runtime verification failed: $InstalledFile"
                }
            }

            # Verify installed manifest structure and contents.
            $InstalledManifest = Get-Content -LiteralPath $ManifestPath -Raw |
                ConvertFrom-Json -AsHashtable

            if (
                $InstalledManifest -isnot [System.Collections.IDictionary] -or
                $InstalledManifest.Project -ne $ManifestProject -or
                $InstalledManifest.Version -ne $ManifestVersion -or
                $InstalledManifest.Files -isnot [System.Collections.IDictionary]
            ) {
                throw "Installed manifest verification failed: $ManifestPath"
            }

            foreach ($RelativePath in $ManagedRelativePaths) {
                if (
                    -not $InstalledManifest.Files.Contains($RelativePath) -or
                    [string]$InstalledManifest.Files[$RelativePath] -ne
                    [string]$NewManifestFiles[$RelativePath]
                ) {
                    throw "Installed manifest entry verification failed: $RelativePath"
                }
            }

            if ($InstalledManifest.Files.Count -ne $ManagedRelativePaths.Count) {
                throw "Installed manifest contains an unexpected number of managed files: $ManifestPath"
            }

            $TransactionSucceeded = $true
        }
        catch {
            $CommitError = $_
            $RollbackErrors = [System.Collections.Generic.List[string]]::new()

            $CommitRecords.Reverse()

            foreach ($DestinationPath in $CommitRecords) {
                try {
                    if ($BackupMap.ContainsKey($DestinationPath)) {
                        Restore-FileFromBackup `
                            -BackupPath $BackupMap[$DestinationPath] `
                            -DestinationPath $DestinationPath `
                            -Boundary $ProfileDirectory
                    }
                    else {
                        $CurrentEntry = Get-PathEntry -Path $DestinationPath

                        if ($null -ne $CurrentEntry) {
                            Test-NoReparsePointInPath `
                                -Path $DestinationPath `
                                -Boundary $ProfileDirectory

                            if ($CurrentEntry.PSIsContainer) {
                                throw "Unexpected directory encountered during rollback: $DestinationPath"
                            }

                            Remove-Item -LiteralPath $DestinationPath -Force
                        }
                    }
                }
                catch {
                    $RollbackErrors.Add(
                        '{0}: {1}' -f
                        $DestinationPath,
                        $_.Exception.Message
                    )
                }
            }

            if ($RollbackErrors.Count -gt 0) {
                throw (
                    "Deployment failed and rollback had errors.`n" +
                    "The installed runtime may be in a mixed state.`n" +
                    "Original error: $($CommitError.Exception.Message)`n" +
                    "Files not restored:`n" +
                    "$($RollbackErrors -join [Environment]::NewLine)`n" +
                    "Backup: $BackupDirectory"
                )
            }

            throw (
                "Deployment failed; rollback completed successfully.`n" +
                "Error: $($CommitError.Exception.Message)`n" +
                "Backup: $BackupDirectory"
            )
        }
    }
    finally {
        if (
            $null -ne $StagingDirectory -and
            (Test-Path -LiteralPath $StagingDirectory -PathType Container)
        ) {
            try {
                Test-NoReparsePointInPath `
                    -Path $StagingDirectory `
                    -Boundary $ProfileDirectory

                $StagingEntries = Get-ChildItem -LiteralPath $StagingDirectory -Force -Recurse

                foreach ($Entry in $StagingEntries) {
                    if ($Entry.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
                        throw "Staging directory contains a reparse point: $($Entry.FullName)"
                    }
                }

                Remove-Item -LiteralPath $StagingDirectory -Recurse -Force
            }
            catch {
                Write-Warning (
                    "Could not safely remove staging directory '{0}': {1}" -f
                    $StagingDirectory,
                    $_.Exception.Message
                )
            }
        }
    }

    if (-not $TransactionSucceeded) {
        throw 'Deployment did not complete successfully.'
    }

    # -----------------------------------------------------------------------
    # Result and backup retention
    # -----------------------------------------------------------------------

    Write-Host ''
    Write-Host 'PowerShell profile runtime installed successfully.' -ForegroundColor Green
    Write-Host "Loader:  $ProfilePath"
    Write-Host "Runtime: $RuntimeDirectory"

    if ($PreserveExistingLoader) {
        Write-Host 'Profile: canonical loader and appended customizations preserved.' -ForegroundColor Cyan
    }

    if ($ReplaceLegacyLoader) {
        Write-Host 'Profile: legacy loader migrated to the canonical template.' -ForegroundColor Cyan
    }

    if ($BackupDirectory) {
        Write-Host "Backup:  $BackupDirectory"

        Remove-VerifiedOldBackups `
            -ParentPath $ProfileDirectory `
            -CurrentBackupPath $BackupDirectory `
            -RetentionCount $KeepBackups
    }

    Write-Host ''
    Write-Host 'Preserved: HETFSCustom.ps1, Modules, Scripts, and unrelated files.'
    Write-Host 'Restart PowerShell to load the installed profile.'
}
finally {
    if ($null -ne $LockStream) {
        $LockStream.Dispose()
        $LockStream = $null
    }

    if ($LockAcquired) {
        try {
            $LockEntry = Get-PathEntry -Path $LockPath

            if ($null -ne $LockEntry) {
                if (
                    $LockEntry.PSIsContainer -or
                    ($LockEntry.Attributes -band [System.IO.FileAttributes]::ReparsePoint)
                ) {
                    Write-Warning "Installer lock was replaced by an unexpected filesystem entry: $LockPath"
                }
                else {
                    Remove-Item -LiteralPath $LockPath -Force
                }
            }
        }
        catch {
            Write-Warning "Could not remove installer lock '$LockPath': $($_.Exception.Message)"
        }
    }
}
