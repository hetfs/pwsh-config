
#Requires -Version 7.0

<#
.SYNOPSIS
    Installs or updates the modular PowerShell profile runtime.

.DESCRIPTION
    Deploys the managed runtime to the current-host profile directory.
    Installs a stable loader and tracks managed files with a SHA-256 manifest.

    Modified or untracked managed destinations are never overwritten.
    Existing loader customizations appended after the stable loader are preserved.

    Deployment is staged, backed up, verified, and rolled back on commit failure.

    Run this script explicitly. Profile startup never installs or updates files.

.NOTES
    Project: https://github.com/hetfs/pwsh-config
    Requires: PowerShell 7.0 or later

    Path security:
      - Rejects reparse points within the managed profile boundary.
      - Does not resolve or reject reparse points in ancestors of that boundary.
      - Concurrent filesystem changes cannot be eliminated completely.

    Migration:
      - An existing manifest must contain only paths recognized by this version.
      - If the managed file inventory changes, review and migrate the existing
        installation before running this version.
#>

[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param()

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
}
catch {
    throw "Unable to resolve the current-host profile path: $($_.Exception.Message)"
}

$ProfileDirectory = Split-Path -Path $ProfilePath -Parent

if ([string]::IsNullOrWhiteSpace($ProfileDirectory)) {
    throw 'Unable to determine the current-host profile directory.'
}

try {
    $ProfileDirectory = [System.IO.Path]::GetFullPath($ProfileDirectory)
}
catch {
    throw "Unable to resolve the profile directory '$ProfileDirectory': $($_.Exception.Message)"
}

$RuntimeDirectory = Join-Path $ProfileDirectory 'pwsh-config'
$ManifestPath = Join-Path $RuntimeDirectory '.pwsh-config-manifest.json'

$ManifestProject = 'hetfs/pwsh-config'
$ManifestVersion = 1

# Forward slashes keep the manifest inventory portable across platforms.
# Docker is deliberately the first optional integration after core modules.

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
    'profile/11-zoxide.ps1'
    'profile/12-fzf.ps1'
    'profile/13-eza.ps1'
    'profile/14-bat.ps1'
    'profile/15-ripgrep.ps1'
    'profile/16-delta.ps1'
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

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

function Get-FileSha256 {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToUpperInvariant()
}

function ConvertTo-LoaderComparableText {
    <#
    .SYNOPSIS
        Normalizes line endings and trailing line-feed characters.

    .DESCRIPTION
        This is used only when comparing the stable loader prefix.
        It does not modify files on disk.
    #>
    [CmdletBinding()]
    param(
        [AllowNull()]
        [string]$Text
    )

    if ($null -eq $Text) {
        return ''
    }

    ($Text -replace "\`r\`n?", "\`n").TrimEnd([char]10)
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

    if ([string]::Equals(
        $FullPath,
        $FullBoundary,
        $PathComparison
    )) {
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
        throw "Unable to resolve path for reparse-point validation. Path: '$Path'. Error: $($_.Exception.Message)"
    }

    if (-not (Test-PathWithinBoundary -Path $FullPath -Boundary $FullBoundary)) {
        throw "Path is outside the expected boundary: $FullPath"
    }

    $Current = $FullBoundary

    if (Test-Path -LiteralPath $Current) {
        $BoundaryItem = Get-Item -LiteralPath $Current -Force

        if ($BoundaryItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
            throw "Refusing to use a reparse-point boundary: $Current"
        }
    }

    $Relative = [System.IO.Path]::GetRelativePath(
        $FullBoundary,
        $FullPath
    )

    if ($Relative -eq '.') {
        return
    }

    foreach ($Segment in ($Relative -split '[\\/]')) {
        if ([string]::IsNullOrWhiteSpace($Segment) -or $Segment -eq '.') {
            continue
        }

        $Current = Join-Path $Current $Segment

        if (Test-Path -LiteralPath $Current) {
            $Item = Get-Item -LiteralPath $Current -Force

            if ($Item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
                throw "Refusing to traverse a reparse point: $Current"
            }
        }
    }
}

function Test-ManagedRelativePath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$RelativePath
    )

    if ([string]::IsNullOrWhiteSpace($RelativePath) -or
        [System.IO.Path]::IsPathRooted($RelativePath) -or
        $RelativePath -match '(^|[\\/])\.{2}([\\/]|$)' -or
        $RelativePath -match '^[\\/]' -or
        $RelativePath -match '^[A-Za-z]:') {
        return $false
    }

    # Accept either separator in existing manifests. New manifests always
    # use the forward-slash inventory declared above.
    $NormalizedPath = $RelativePath -replace '\\', '/'

    foreach ($ManagedPath in $ManagedRelativePaths) {
        if ([string]::Equals(
            $NormalizedPath,
            $ManagedPath,
            $PathComparison
        )) {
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

function Get-StableLoaderContent {
    [CmdletBinding()]
    param()

    @'
#Requires -Version 7.0

# Managed by hetfs/pwsh-config
# https://github.com/hetfs/pwsh-config

$ProfileRuntimeRoot = Join-Path -Path $PSScriptRoot -ChildPath 'pwsh-config'
$ProfileEntryPoint = Join-Path -Path $ProfileRuntimeRoot -ChildPath 'Microsoft.PowerShell_profile.ps1'

if (-not (Test-Path -LiteralPath $ProfileEntryPoint -PathType Leaf)) {
    Write-Warning "Installed PowerShell profile runtime not found: $ProfileEntryPoint"
    return
}

. $ProfileEntryPoint
'@
}

function Test-ProfileHasStableLoaderPrefix {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Content,

        [Parameter(Mandatory)]
        [string]$StableLoader
    )

    $NormalizedContent = ConvertTo-LoaderComparableText $Content
    $NormalizedLoader = ConvertTo-LoaderComparableText $StableLoader

    if ([string]::Equals(
        $NormalizedContent,
        $NormalizedLoader,
        [System.StringComparison]::Ordinal
    )) {
        return $true
    }

    return $NormalizedContent.StartsWith(
        $NormalizedLoader + "`n",
        [System.StringComparison]::Ordinal
    )
}

function Get-UniqueBackupDirectory {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$ParentPath
    )

    $Timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $Candidate = Join-Path $ParentPath "pwsh-config.backup.$Timestamp"

    while (Test-Path -LiteralPath $Candidate) {
        $Candidate = Join-Path $ParentPath (
            'pwsh-config.backup.{0}.{1}' -f
            $Timestamp,
            [guid]::NewGuid().ToString('N')
        )
    }

    return $Candidate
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

    if (Test-Path -LiteralPath $Path) {
        $Item = Get-Item -LiteralPath $Path -Force

        if ($Item.PSIsContainer) {
            throw "Expected a file but found a directory: $Path"
        }

        return [pscustomobject]@{
            Exists = $true
            Hash   = Get-FileSha256 $Path
        }
    }

    return [pscustomobject]@{
        Exists = $false
        Hash   = $null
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

        if (Test-Path -LiteralPath $DestinationPath -PathType Leaf) {
            [System.IO.File]::Move(
                $TemporaryPath,
                $DestinationPath,
                $true
            )
        }
        else {
            [System.IO.File]::Move(
                $TemporaryPath,
                $DestinationPath
            )
        }
    }
    finally {
        if (Test-Path -LiteralPath $TemporaryPath -PathType Leaf) {
            Remove-Item -LiteralPath $TemporaryPath -Force `
                -ErrorAction SilentlyContinue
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

        if (Test-Path -LiteralPath $Path -PathType Leaf) {
            [System.IO.File]::Move($TemporaryPath, $Path, $true)
        }
        else {
            [System.IO.File]::Move($TemporaryPath, $Path)
        }
    }
    finally {
        if (Test-Path -LiteralPath $TemporaryPath -PathType Leaf) {
            Remove-Item -LiteralPath $TemporaryPath -Force `
                -ErrorAction SilentlyContinue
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
        New-Item -Path $BackupParent -ItemType Directory -Force |
            Out-Null
    }

    [System.IO.File]::Copy($SourcePath, $BackupPath, $false)

    $BackupHash = Get-FileSha256 $BackupPath

    if (-not [string]::Equals(
        $BackupHash,
        $ExpectedHash,
        [System.StringComparison]::OrdinalIgnoreCase
    )) {
        throw "Backup verification failed. The backup does not match the destination snapshot: $SourcePath"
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

# ---------------------------------------------------------------------------
# Validate source files
# ---------------------------------------------------------------------------

$SourceHashes = @{}

foreach ($RelativePath in $ManagedRelativePaths) {
    $SourceFile = Join-Path $ProjectRoot $RelativePath

    Test-NoReparsePointInPath `
        -Path $SourceFile `
        -Boundary $ProjectRoot

    if (-not (Test-Path -LiteralPath $SourceFile -PathType Leaf)) {
        throw "Required managed source file is missing: $SourceFile"
    }

    $SourceItem = Get-Item -LiteralPath $SourceFile -Force

    if ($SourceItem.PSIsContainer) {
        throw "Expected a source file but found a directory: $SourceFile"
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

    $SourceHashes[$RelativePath] = Get-FileSha256 $SourceFile
}

$LoaderContent = Get-StableLoaderContent

$LoaderTokens = $null
$LoaderErrors = $null

[System.Management.Automation.Language.Parser]::ParseInput(
    $LoaderContent,
    [ref]$LoaderTokens,
    [ref]$LoaderErrors
) | Out-Null

if ($LoaderErrors.Count -gt 0) {
    throw 'The generated stable profile loader contains syntax errors.'
}

# ---------------------------------------------------------------------------
# Inspect runtime and manifest
# ---------------------------------------------------------------------------

Test-NoReparsePointInPath `
    -Path $RuntimeDirectory `
    -Boundary $ProfileDirectory

$RuntimePathExists = Test-Path -LiteralPath $RuntimeDirectory
$RuntimeExists = Test-Path -LiteralPath $RuntimeDirectory -PathType Container

if ($RuntimePathExists -and -not $RuntimeExists) {
    throw "The runtime path exists but is not a directory: $RuntimeDirectory"
}

$ManifestExists = Test-Path -LiteralPath $ManifestPath -PathType Leaf

if ($RuntimeExists -and -not $ManifestExists) {
    throw (
        "Runtime exists without an ownership manifest. " +
        "Refusing to overwrite unknown files: $RuntimeDirectory"
    )
}

$OldManifestFiles = @{}

if ($ManifestExists) {
    Test-NoReparsePointInPath `
        -Path $ManifestPath `
        -Boundary $ProfileDirectory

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

    if ($OldManifest -isnot [System.Collections.IDictionary] -or
        $OldManifest.Project -ne $ManifestProject -or
        $OldManifest.Version -ne $ManifestVersion -or
        $OldManifest.Files -isnot [System.Collections.IDictionary]) {
        throw "The installation manifest has an invalid or unsupported structure: $ManifestPath"
    }

    foreach ($Key in $OldManifest.Files.Keys) {
        $RelativePath = [string]$Key
        $NormalizedPath = $RelativePath -replace '\\', '/'
        $RecordedHash = [string]$OldManifest.Files[$Key]

        if (-not (Test-ManagedRelativePath $RelativePath)) {
            throw (
                "The manifest contains a path not managed by this version: " +
                "$RelativePath. Review the existing installation before migrating it."
            )
        }

        if (-not (Test-ManifestHash $RecordedHash)) {
            throw "The manifest contains an invalid SHA-256 value: $RelativePath"
        }

        if ($OldManifestFiles.ContainsKey($NormalizedPath)) {
            throw "The manifest contains a duplicate managed path: $RelativePath"
        }

        $OldManifestFiles[$NormalizedPath] = $RecordedHash.ToUpperInvariant()
    }

    foreach ($RelativePath in $OldManifestFiles.Keys) {
        $InstalledFile = Join-Path $RuntimeDirectory $RelativePath

        $Snapshot = Get-FileSnapshot `
            -Path $InstalledFile `
            -Boundary $ProfileDirectory

        if (-not $Snapshot.Exists) {
            continue
        }

        if ($Snapshot.Hash -ne $OldManifestFiles[$RelativePath]) {
            throw "Managed runtime file was modified; refusing to overwrite it: $InstalledFile"
        }
    }
}

# ---------------------------------------------------------------------------
# Inspect current-host loader
# ---------------------------------------------------------------------------

$ProfileExists = Test-Path -LiteralPath $ProfilePath -PathType Leaf
$PreserveExistingLoader = $false
$LoaderIsExact = $false

if (Test-Path -LiteralPath $ProfilePath) {
    Test-NoReparsePointInPath `
        -Path $ProfilePath `
        -Boundary $ProfileDirectory

    $ProfileItem = Get-Item -LiteralPath $ProfilePath -Force

    if ($ProfileItem.PSIsContainer) {
        throw "The current-host profile path is a directory: $ProfilePath"
    }

    $ExistingProfileContent = Get-Content -LiteralPath $ProfilePath -Raw

    if ([string]::Equals(
        (ConvertTo-LoaderComparableText $ExistingProfileContent),
        (ConvertTo-LoaderComparableText $LoaderContent),
        [System.StringComparison]::Ordinal
    )) {
        $LoaderIsExact = $true
    }
    elseif (
        Test-ProfileHasStableLoaderPrefix `
            -Content $ExistingProfileContent `
            -StableLoader $LoaderContent
    ) {
        $LoaderIsExact = $true
        $PreserveExistingLoader = $true

        Write-Host (
            'Recognized stable loader with appended user customizations; ' +
            'preserving profile.'
        ) -ForegroundColor Cyan
    }
    else {
        throw (
            "Existing current-host profile is not the recognized stable loader. " +
            "Refusing to replace it: $ProfilePath"
        )
    }
}

# ---------------------------------------------------------------------------
# Determine whether an update is required
# ---------------------------------------------------------------------------

$RuntimeMatchesSource = $RuntimeExists -and $ManifestExists

if ($RuntimeMatchesSource) {
    foreach ($RelativePath in $ManagedRelativePaths) {
        $InstalledFile = Join-Path $RuntimeDirectory $RelativePath

        if (-not (Test-Path -LiteralPath $InstalledFile -PathType Leaf) -or
            -not $OldManifestFiles.ContainsKey($RelativePath) -or
            $OldManifestFiles[$RelativePath] -ne $SourceHashes[$RelativePath] -or
            (Get-FileSha256 $InstalledFile) -ne $SourceHashes[$RelativePath]) {
            $RuntimeMatchesSource = $false
            break
        }
    }

    # An old manifest can contain managed files no longer present in the
    # current inventory. Do not silently treat that installation as current.
    if ($RuntimeMatchesSource -and
        $OldManifestFiles.Count -ne $ManagedRelativePaths.Count) {
        $RuntimeMatchesSource = $false
    }
}

if ($LoaderIsExact -and $RuntimeMatchesSource) {
    Write-Host 'The PowerShell profile runtime is already up to date.' `
        -ForegroundColor Green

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
# Prepare profile directory
# ---------------------------------------------------------------------------

if (-not (Test-Path -LiteralPath $ProfileDirectory -PathType Container)) {
    New-Item -Path $ProfileDirectory -ItemType Directory -Force |
        Out-Null
}

Test-NoReparsePointInPath `
    -Path $ProfileDirectory `
    -Boundary $ProfileDirectory

# ---------------------------------------------------------------------------
# Snapshot destinations and reject unmanaged collisions
# ---------------------------------------------------------------------------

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

    if ($Snapshot.Exists -and
        -not $OldManifestFiles.ContainsKey($RelativePath)) {
        throw "Refusing to replace an unmanaged runtime file: $DestinationFile"
    }
}

# ---------------------------------------------------------------------------
# Create and verify backups before committing
# ---------------------------------------------------------------------------

$BackupDirectory = $null
$BackupMap = @{}

$ExistingDestinationCount = @(
    $DestinationSnapshots.Values |
        Where-Object { $_.Exists }
).Count

if ($ExistingDestinationCount -gt 0) {
    $BackupDirectory = Get-UniqueBackupDirectory $ProfileDirectory

    New-Item -Path $BackupDirectory -ItemType Directory |
        Out-Null

    try {
        foreach ($DestinationPath in $DestinationSnapshots.Keys) {
            $Snapshot = $DestinationSnapshots[$DestinationPath]

            if (-not $Snapshot.Exists) {
                continue
            }

            if ([string]::Equals(
                $DestinationPath,
                $ProfilePath,
                $PathComparison
            )) {
                $BackupRelativePath = Join-Path 'current-host' 'profile.ps1'
            }
            elseif ([string]::Equals(
                $DestinationPath,
                $ManifestPath,
                $PathComparison
            )) {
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

        [System.IO.File]::WriteAllText(
            $BackupMarker,
            "Backup verification completed: $((Get-Date).ToString('o'))`n",
            [System.Text.UTF8Encoding]::new($false)
        )

        if (-not (Test-Path -LiteralPath $BackupMarker -PathType Leaf)) {
            throw 'Backup verification marker was not created.'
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
            Write-Warning (
                "Could not write backup status marker: {0}" -f
                $_.Exception.Message
            )
        }

        throw (
            "Backup failed before deployment began. " +
            "No destination files were changed. " +
            "Backup: $BackupDirectory. " +
            "Error: $($BackupError.Exception.Message)"
        )
    }
}

# ---------------------------------------------------------------------------
# Stage, commit, verify, and rollback
# ---------------------------------------------------------------------------

$StagingDirectory = Join-Path $ProfileDirectory (
    '.pwsh-config-stage.{0}' -f [guid]::NewGuid().ToString('N')
)

$TransactionSucceeded = $false
$CommitRecords = [System.Collections.Generic.List[string]]::new()

try {
    New-Item -Path $StagingDirectory -ItemType Directory |
        Out-Null

    Test-NoReparsePointInPath `
        -Path $StagingDirectory `
        -Boundary $ProfileDirectory

    $NewManifestFiles = @{}

    foreach ($RelativePath in $ManagedRelativePaths) {
        $SourceFile = Join-Path $ProjectRoot $RelativePath
        $StagedFile = Join-Path $StagingDirectory $RelativePath
        $StagedParent = Split-Path -Path $StagedFile -Parent

        New-Item -Path $StagedParent -ItemType Directory -Force |
            Out-Null

        [System.IO.File]::Copy($SourceFile, $StagedFile, $false)

        $NewManifestFiles[$RelativePath] = Get-FileSha256 $StagedFile
    }

    $Manifest = @{
        Project          = $ManifestProject
        Version          = $ManifestVersion
        InstalledAt      = (Get-Date).ToString('o')
        SourceRepository = 'https://github.com/hetfs/pwsh-config'
        Files            = $NewManifestFiles
    }

    $StagedManifestPath = Join-Path `
        $StagingDirectory `
        '.pwsh-config-manifest.json'

    [System.IO.File]::WriteAllText(
        $StagedManifestPath,
        ($Manifest | ConvertTo-Json -Depth 5),
        [System.Text.UTF8Encoding]::new($false)
    )

    # Verify staged content against the source and manifest.
    foreach ($RelativePath in $ManagedRelativePaths) {
        $SourceFile = Join-Path $ProjectRoot $RelativePath
        $StagedFile = Join-Path $StagingDirectory $RelativePath

        $SourceHash = Get-FileSha256 $SourceFile
        $StagedHash = Get-FileSha256 $StagedFile

        if ($SourceHash -ne $StagedHash -or
            $NewManifestFiles[$RelativePath] -ne $StagedHash) {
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

        # Verify source/staged content again before the first destination change.
        foreach ($RelativePath in $ManagedRelativePaths) {
            $SourceFile = Join-Path $ProjectRoot $RelativePath
            $StagedFile = Join-Path $StagingDirectory $RelativePath

            if ((Get-FileSha256 $SourceFile) -ne
                (Get-FileSha256 $StagedFile)) {
                throw "Source changed immediately before commit: $RelativePath"
            }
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

        # Commit manifest after the runtime files.
        $CommitRecords.Add($ManifestPath)

        Write-AtomicFileFromSource `
            -SourcePath $StagedManifestPath `
            -DestinationPath $ManifestPath `
            -Boundary $ProfileDirectory

        # Install the stable loader last.
        if (-not $PreserveExistingLoader) {
            $CommitRecords.Add($ProfilePath)

            Write-AtomicTextFile `
                -Path $ProfilePath `
                -Content $LoaderContent `
                -Boundary $ProfileDirectory
        }

        # Verify loader and preserved customization tail.
        $InstalledLoader = Get-Content -LiteralPath $ProfilePath -Raw

        if ($PreserveExistingLoader) {
            $LoaderVerified = Test-ProfileHasStableLoaderPrefix `
                -Content $InstalledLoader `
                -StableLoader $LoaderContent
        }
        else {
            $LoaderVerified = [string]::Equals(
                (ConvertTo-LoaderComparableText $InstalledLoader),
                (ConvertTo-LoaderComparableText $LoaderContent),
                [System.StringComparison]::Ordinal
            )
        }

        if (-not $LoaderVerified) {
            throw "Stable loader verification failed: $ProfilePath"
        }

        # Verify every installed managed file.
        foreach ($RelativePath in $ManagedRelativePaths) {
            $InstalledFile = Join-Path $RuntimeDirectory $RelativePath

            if (-not (Test-Path -LiteralPath $InstalledFile -PathType Leaf) -or
                (Get-FileSha256 $InstalledFile) -ne
                $NewManifestFiles[$RelativePath]) {
                throw "Installed runtime verification failed: $InstalledFile"
            }
        }

        # Verify installed manifest structure and contents.
        $InstalledManifest = Get-Content -LiteralPath $ManifestPath -Raw |
            ConvertFrom-Json -AsHashtable

        if ($InstalledManifest -isnot [System.Collections.IDictionary] -or
            $InstalledManifest.Project -ne $ManifestProject -or
            $InstalledManifest.Version -ne $ManifestVersion -or
            $InstalledManifest.Files -isnot [System.Collections.IDictionary]) {
            throw "Installed manifest verification failed: $ManifestPath"
        }

        foreach ($RelativePath in $ManagedRelativePaths) {
            if (-not $InstalledManifest.Files.Contains($RelativePath) -or
                [string]$InstalledManifest.Files[$RelativePath] -ne
                [string]$NewManifestFiles[$RelativePath]) {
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
                elseif (Test-Path -LiteralPath $DestinationPath -PathType Leaf) {
                    Test-NoReparsePointInPath `
                        -Path $DestinationPath `
                        -Boundary $ProfileDirectory

                    Remove-Item -LiteralPath $DestinationPath -Force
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
    if (Test-Path -LiteralPath $StagingDirectory -PathType Container) {
        try {
            Test-NoReparsePointInPath `
                -Path $StagingDirectory `
                -Boundary $ProfileDirectory

            Remove-Item -LiteralPath $StagingDirectory -Recurse -Force
        }
        catch {
            Write-Warning (
                "Could not remove staging directory '{0}': {1}" -f
                $StagingDirectory,
                $_.Exception.Message
            )
        }
    }
}

if (-not $TransactionSucceeded) {
    throw 'Deployment did not complete successfully.'
}

# ---------------------------------------------------------------------------
# Result
# ---------------------------------------------------------------------------

Write-Host ''
Write-Host 'PowerShell profile runtime installed successfully.' `
    -ForegroundColor Green

Write-Host "Loader:  $ProfilePath"
Write-Host "Runtime: $RuntimeDirectory"

if ($PreserveExistingLoader) {
    Write-Host (
        'Profile: stable loader and appended customizations preserved.'
    ) -ForegroundColor Cyan
}

if ($BackupDirectory) {
    Write-Host "Backup:  $BackupDirectory"
}

Write-Host ''
Write-Host 'Preserved: HETFSCustom.ps1, Modules, Scripts, and unrelated files.'
Write-Host 'Restart PowerShell to load the installed profile.'
