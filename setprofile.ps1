#Requires -Version 7.0

<#
.SYNOPSIS
    Installs or updates the modular PowerShell profile runtime.

.DESCRIPTION
    Deploys the managed profile runtime to:

        <current-host profile directory>\pwsh-config

    Installs a stable loader at the current-host $PROFILE path.

    The installer:
      - Parser-checks managed PowerShell source files.
      - Deploys shared profile modules and platform extensions.
      - Tracks managed files with a SHA-256 manifest.
      - Refuses to overwrite modified or untracked managed files.
      - Backs up existing managed files and the current-host profile.
      - Preserves user customizations appended to the stable loader.
      - Rolls back committed files if deployment verification fails.
      - Preserves HETFSCustom.ps1, Modules, Scripts, and unrelated files.

    This script must be run explicitly. Profile startup does not install
    or update anything.

.NOTES
    Project: https://github.com/hetfs/pwsh-config
    Requires: PowerShell 7.0 or later
#>

[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ============================================================
# Paths and Managed File Inventory
# ============================================================

$ProjectRoot = [System.IO.Path]::GetFullPath($PSScriptRoot)

if ([string]::IsNullOrWhiteSpace([string]$PROFILE)) {
    throw 'The current-host PowerShell profile path is not available.'
}

$ProfilePath = [System.IO.Path]::GetFullPath([string]$PROFILE)
$ProfileDirectory = Split-Path -Path $ProfilePath -Parent

if ([string]::IsNullOrWhiteSpace($ProfileDirectory)) {
    throw 'Unable to determine the current-host profile directory.'
}

$RuntimeDirectory = Join-Path $ProfileDirectory 'pwsh-config'
$ManifestPath = Join-Path $RuntimeDirectory '.pwsh-config-manifest.json'

# Keep this inventory synchronized with the repository structure.
$ManagedRelativePaths = @(
    'Microsoft.PowerShell_profile.ps1'

    'profile\00-core.ps1'
    'profile\01-environment.ps1'
    'profile\02-editor.ps1'
    'profile\03-aliases.ps1'
    'profile\04-functions.ps1'
    'profile\05-navigation.ps1'
    'profile\06-git.ps1'
    'profile\07-psreadline.ps1'
    'profile\08-completions.ps1'
    'profile\09-prompt.ps1'
    'profile\10-eza.ps1'
    'profile\11-docker.ps1'
    'profile\12-bat.ps1'
    'profile\13-ripgrep.ps1'
    'profile\14-delta.ps1'
    'profile\15-fzf.ps1'
    'profile\16-zoxide.ps1'
    'profile\17-help.ps1'

    'profile.d\windows.ps1'
    'profile.d\linux.ps1'
    'profile.d\macOS.ps1'
)

$PathComparison = if ($IsWindows) {
    [System.StringComparison]::OrdinalIgnoreCase
}
else {
    [System.StringComparison]::Ordinal
}

# ============================================================
# Helper Functions
# ============================================================

function Get-FileSha256 {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToUpperInvariant()
}

function ConvertTo-NormalizedText {
    [CmdletBinding()]
    param(
        [AllowNull()]
        [string]$Text
    )

    if ($null -eq $Text) {
        return ''
    }

    ($Text -replace "`r`n?", "`n").TrimEnd([char]10)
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

    $NormalizedContent = ConvertTo-NormalizedText $Content
    $NormalizedLoader = ConvertTo-NormalizedText $StableLoader

    if ([string]::Equals(
        $NormalizedContent,
        $NormalizedLoader,
        [System.StringComparison]::Ordinal
    )) {
        return $true
    }

    $ExpectedPrefix = $NormalizedLoader + "`n"

    $NormalizedContent.StartsWith(
        $ExpectedPrefix,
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

    $Candidate
}

function Write-AtomicTextFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [string]$Content
    )

    $Parent = Split-Path -Path $Path -Parent
    New-Item -Path $Parent -ItemType Directory -Force | Out-Null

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

        if (Test-Path -LiteralPath $Path -PathType Leaf) {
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

function Write-AtomicFileFromSource {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$SourcePath,

        [Parameter(Mandatory)]
        [string]$DestinationPath
    )

    $Parent = Split-Path -Path $DestinationPath -Parent
    New-Item -Path $Parent -ItemType Directory -Force | Out-Null

    $TemporaryPath = Join-Path $Parent (
        '.{0}.{1}.tmp' -f
        [System.IO.Path]::GetFileName($DestinationPath),
        [guid]::NewGuid().ToString('N')
    )

    try {
        [System.IO.File]::Copy($SourcePath, $TemporaryPath, $true)

        if (Test-Path -LiteralPath $DestinationPath -PathType Leaf) {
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

function Test-ManagedRelativePath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$RelativePath
    )

    if ([string]::IsNullOrWhiteSpace($RelativePath)) {
        return $false
    }

    if ([System.IO.Path]::IsPathRooted($RelativePath)) {
        return $false
    }

    if ($RelativePath -match '(^|[\\/])\.\.([\\/]|$)') {
        return $false
    }

    if ($RelativePath -match '^[\\/]' -or $RelativePath -match '^[A-Za-z]:') {
        return $false
    }

    return $RelativePath -in $ManagedRelativePaths
}

function Test-ManifestHash {
    [CmdletBinding()]
    param(
        [AllowNull()]
        [string]$Hash
    )

    if ([string]::IsNullOrWhiteSpace($Hash)) {
        return $false
    }

    return $Hash -match '^[A-Fa-f0-9]{64}$'
}

function Get-FileSnapshot {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if (Test-Path -LiteralPath $Path) {
        $Item = Get-Item -LiteralPath $Path -Force

        if ($Item.PSIsContainer) {
            throw "Expected a file but found a directory: $Path"
        }

        if ($Item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
            throw "Refusing to manage a reparse-point destination: $Path"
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
        [psobject]$Snapshot
    )

    $Current = Get-FileSnapshot $Path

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

function Restore-FileFromBackup {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$BackupPath,

        [Parameter(Mandatory)]
        [string]$DestinationPath
    )

    $Parent = Split-Path -Path $DestinationPath -Parent
    New-Item -Path $Parent -ItemType Directory -Force | Out-Null

    $TemporaryPath = Join-Path $Parent (
        '.{0}.{1}.rollback' -f
        [System.IO.Path]::GetFileName($DestinationPath),
        [guid]::NewGuid().ToString('N')
    )

    try {
        [System.IO.File]::Copy($BackupPath, $TemporaryPath, $true)

        if (Test-Path -LiteralPath $DestinationPath -PathType Leaf) {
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

# ============================================================
# Validate Source Files
# ============================================================

$SourceHashes = @{}

foreach ($RelativePath in $ManagedRelativePaths) {
    $SourceFile = Join-Path $ProjectRoot $RelativePath

    if (-not (Test-Path -LiteralPath $SourceFile -PathType Leaf)) {
        throw "Required managed source file is missing: $SourceFile"
    }

    $SourceItem = Get-Item -LiteralPath $SourceFile -Force

    if ($SourceItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
        throw "Refusing to deploy a source reparse point: $SourceFile"
    }

    $ParseTokens = $null
    $ParseErrors = $null

    [System.Management.Automation.Language.Parser]::ParseFile(
        $SourceFile,
        [ref]$ParseTokens,
        [ref]$ParseErrors
    ) | Out-Null

    if ($ParseErrors.Count -gt 0) {
        $ErrorText = $ParseErrors | ForEach-Object {
            '{0} (line {1}, column {2})' -f
            $_.Message,
            $_.Extent.StartLineNumber,
            $_.Extent.StartColumnNumber
        }

        throw @"
A managed source file contains PowerShell syntax errors.

File: $SourceFile

$($ErrorText -join [Environment]::NewLine)
"@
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

# ============================================================
# Inspect Existing Runtime and Manifest
# ============================================================

$RuntimeExists = Test-Path -LiteralPath $RuntimeDirectory -PathType Container
$ManifestExists = Test-Path -LiteralPath $ManifestPath -PathType Leaf

$OldManifest = $null
$OldManifestFiles = @{}

if ($RuntimeExists -and -not $ManifestExists) {
    throw @"
The runtime directory exists but has no ownership manifest.

To avoid overwriting unknown files, installation stopped.

Runtime: $RuntimeDirectory
"@
}

if ($ManifestExists) {
    try {
        $OldManifest = Get-Content -LiteralPath $ManifestPath -Raw |
            ConvertFrom-Json -AsHashtable
    }
    catch {
        throw "The installation manifest is unreadable: $ManifestPath"
    }

    if ($OldManifest -isnot [System.Collections.IDictionary]) {
        throw "The installation manifest root is invalid: $ManifestPath"
    }

    if ($OldManifest.Project -ne 'hetfs/pwsh-config') {
        throw "The installation manifest is not recognized: $ManifestPath"
    }

    if ($OldManifest.Version -ne 1) {
        throw "Unsupported manifest version: $($OldManifest.Version)"
    }

    if ($OldManifest.Files -isnot [System.Collections.IDictionary]) {
        throw "The manifest Files entry is invalid: $ManifestPath"
    }

    foreach ($ManifestKey in $OldManifest.Files.Keys) {
        $RelativePath = [string]$ManifestKey
        $RecordedHash = [string]$OldManifest.Files[$RelativePath]

     if (-not (Test-ManagedRelativePath $RelativePath)) {
     throw "The manifest contains an unexpected path: $RelativePath"
     }
        if (-not (Test-ManifestHash $RecordedHash)) {
            throw "The manifest contains an invalid SHA-256 value: $RelativePath"
        }

        $OldManifestFiles[$RelativePath] = $RecordedHash.ToUpperInvariant()

        $InstalledFile = Join-Path $RuntimeDirectory $RelativePath

        if (-not (Test-Path -LiteralPath $InstalledFile)) {
            continue
        }

        $InstalledItem = Get-Item -LiteralPath $InstalledFile -Force

        if ($InstalledItem.PSIsContainer) {
            throw "A managed file path is occupied by a directory: $InstalledFile"
        }

        if ($InstalledItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
            throw "Refusing to manage a reparse-point runtime file: $InstalledFile"
        }

        $ActualHash = Get-FileSha256 $InstalledFile

        if ($ActualHash -ne $RecordedHash.ToUpperInvariant()) {
            throw @"
A managed runtime file has changed since the previous installation.

The installer will not overwrite it automatically.

File: $InstalledFile

Save your changes elsewhere or restore the managed file, then run
the installer again.
"@
        }
    }
}

# ============================================================
# Inspect Existing Current-Host Profile
# ============================================================

$ProfileExists = Test-Path -LiteralPath $ProfilePath -PathType Leaf
$PreserveExistingLoader = $false
$LoaderIsExact = $false

if ($ProfileExists) {
    $ProfileItem = Get-Item -LiteralPath $ProfilePath -Force

    if ($ProfileItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
        throw "Refusing to replace a reparse-point profile: $ProfilePath"
    }

    $ExistingProfileContent = Get-Content -LiteralPath $ProfilePath -Raw
    $NormalizedExisting = ConvertTo-NormalizedText $ExistingProfileContent
    $NormalizedLoader = ConvertTo-NormalizedText $LoaderContent

    if ([string]::Equals(
        $NormalizedExisting,
        $NormalizedLoader,
        [System.StringComparison]::Ordinal
    )) {
        $LoaderIsExact = $true
    }
    elseif (Test-ProfileHasStableLoaderPrefix `
        -Content $ExistingProfileContent `
        -StableLoader $LoaderContent
    ) {
        $LoaderIsExact = $true
        $PreserveExistingLoader = $true

        Write-Host 'Recognized stable loader with user customizations; preserving profile.' `
            -ForegroundColor Cyan
    }
    else {
        throw @"
The current-host profile already exists but is not the recognized
pwsh-config stable loader.

To protect your existing profile, the installer will not replace it.

Profile: $ProfilePath
"@
    }
}

# ============================================================
# Determine Whether an Update Is Required
# ============================================================

$RuntimeMatchesSource = $RuntimeExists -and $ManifestExists

if ($RuntimeMatchesSource) {
    foreach ($RelativePath in $ManagedRelativePaths) {
        $InstalledFile = Join-Path $RuntimeDirectory $RelativePath

        if (-not (Test-Path -LiteralPath $InstalledFile -PathType Leaf)) {
            $RuntimeMatchesSource = $false
            break
        }

        if (-not $OldManifestFiles.ContainsKey($RelativePath)) {
            $RuntimeMatchesSource = $false
            break
        }

        if ($OldManifestFiles[$RelativePath] -ne $SourceHashes[$RelativePath]) {
            $RuntimeMatchesSource = $false
            break
        }

        if ((Get-FileSha256 $InstalledFile) -ne $SourceHashes[$RelativePath]) {
            $RuntimeMatchesSource = $false
            break
        }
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

# ============================================================
# Snapshot Destinations
# ============================================================

$DestinationSnapshots = @{}

$DestinationSnapshots[$ProfilePath] = Get-FileSnapshot $ProfilePath
$DestinationSnapshots[$ManifestPath] = Get-FileSnapshot $ManifestPath

foreach ($RelativePath in $ManagedRelativePaths) {
    $DestinationFile = Join-Path $RuntimeDirectory $RelativePath
    $DestinationSnapshots[$DestinationFile] = Get-FileSnapshot $DestinationFile
}

# Existing runtime files must be owned by the previous manifest.
foreach ($RelativePath in $ManagedRelativePaths) {
    $DestinationFile = Join-Path $RuntimeDirectory $RelativePath

    if (-not (Test-Path -LiteralPath $DestinationFile)) {
        continue
    }

    if (-not $OldManifestFiles.ContainsKey($RelativePath)) {
        throw "Refusing to replace an unmanaged runtime file: $DestinationFile"
    }
}

# ============================================================
# Create and Verify Backup
# ============================================================

$BackupDirectory = $null
$BackupMap = @{}

$ExistingDestinationCount = @(
    $DestinationSnapshots.Values |
        Where-Object { $_.Exists }
).Count

if ($ExistingDestinationCount -gt 0) {
    $BackupDirectory = Get-UniqueBackupDirectory $ProfileDirectory
    New-Item -Path $BackupDirectory -ItemType Directory | Out-Null
}

foreach ($DestinationPath in $DestinationSnapshots.Keys) {
    $Snapshot = $DestinationSnapshots[$DestinationPath]

    if (-not $Snapshot.Exists) {
        continue
    }

    if ($DestinationPath -eq $ProfilePath) {
        $BackupRelativePath = 'Microsoft.PowerShell_profile.ps1'
    }
    elseif ($DestinationPath -eq $ManifestPath) {
        $BackupRelativePath = '.pwsh-config-manifest.json'
    }
    else {
        $BackupRelativePath = [System.IO.Path]::GetRelativePath(
            $RuntimeDirectory,
            $DestinationPath
        )
    }

    $BackupPath = Join-Path $BackupDirectory $BackupRelativePath

    New-Item -Path (Split-Path $BackupPath -Parent) `
        -ItemType Directory -Force | Out-Null

    Copy-Item -LiteralPath $DestinationPath -Destination $BackupPath

    if ((Get-FileSha256 $DestinationPath) -ne (Get-FileSha256 $BackupPath)) {
        throw "Backup verification failed: $DestinationPath"
    }

    $BackupMap[$DestinationPath] = $BackupPath
}

# ============================================================
# Stage Runtime and Manifest
# ============================================================

$StagingDirectory = Join-Path $ProfileDirectory (
    '.pwsh-config-stage.{0}' -f [guid]::NewGuid().ToString('N')
)

$TransactionSucceeded = $false

try {
    New-Item -Path $StagingDirectory -ItemType Directory | Out-Null

    $NewManifestFiles = @{}

    foreach ($RelativePath in $ManagedRelativePaths) {
        $SourceFile = Join-Path $ProjectRoot $RelativePath
        $StagedFile = Join-Path $StagingDirectory $RelativePath

        New-Item -Path (Split-Path $StagedFile -Parent) `
            -ItemType Directory -Force | Out-Null

        Copy-Item -LiteralPath $SourceFile -Destination $StagedFile
        $NewManifestFiles[$RelativePath] = Get-FileSha256 $StagedFile
    }

    $Manifest = @{
        Project          = 'hetfs/pwsh-config'
        Version          = 1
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

    # Verify staged files against source and manifest hashes.
    foreach ($RelativePath in $ManagedRelativePaths) {
        $SourceFile = Join-Path $ProjectRoot $RelativePath
        $StagedFile = Join-Path $StagingDirectory $RelativePath

        if ((Get-FileSha256 $SourceFile) -ne (Get-FileSha256 $StagedFile)) {
            throw "Source/staged hash mismatch: $RelativePath"
        }

        if ($NewManifestFiles[$RelativePath] -ne (Get-FileSha256 $StagedFile)) {
            throw "Staged file/manifest hash mismatch: $RelativePath"
        }
    }

    # ========================================================
    # Commit, Verify, and Roll Back
    # ========================================================

    $CommitRecords = [System.Collections.Generic.List[string]]::new()

    try {
        # Detect changes since the initial snapshot.
        foreach ($DestinationPath in $DestinationSnapshots.Keys) {
            if (-not (Test-SnapshotUnchanged `
                -Path $DestinationPath `
                -Snapshot $DestinationSnapshots[$DestinationPath]
            )) {
                throw "Destination changed during installation: $DestinationPath"
            }
        }

        # Recheck source and staged files immediately before commit.
        foreach ($RelativePath in $ManagedRelativePaths) {
            $SourceFile = Join-Path $ProjectRoot $RelativePath
            $StagedFile = Join-Path $StagingDirectory $RelativePath

            if ((Get-FileSha256 $SourceFile) -ne (Get-FileSha256 $StagedFile)) {
                throw "Source file changed immediately before commit: $RelativePath"
            }
        }

        # Deploy all managed runtime files.
        foreach ($RelativePath in $ManagedRelativePaths) {
            $StagedFile = Join-Path $StagingDirectory $RelativePath
            $DestinationFile = Join-Path $RuntimeDirectory $RelativePath

            $CommitRecords.Add($DestinationFile)

            Write-AtomicFileFromSource `
                -SourcePath $StagedFile `
                -DestinationPath $DestinationFile
        }

        # Deploy the manifest after the runtime files.
        $CommitRecords.Add($ManifestPath)

        Write-AtomicFileFromSource `
            -SourcePath $StagedManifestPath `
            -DestinationPath $ManifestPath

        # Install the stable loader last.
        if (-not $PreserveExistingLoader) {
            $CommitRecords.Add($ProfilePath)

            Write-AtomicTextFile `
                -Path $ProfilePath `
                -Content $LoaderContent
        }

        # Verify stable loader.
        $InstalledLoader = Get-Content -LiteralPath $ProfilePath -Raw

        if ($PreserveExistingLoader) {
            $LoaderVerified = Test-ProfileHasStableLoaderPrefix `
                -Content $InstalledLoader `
                -StableLoader $LoaderContent
        }
        else {
            $LoaderVerified = [string]::Equals(
                (ConvertTo-NormalizedText $InstalledLoader),
                (ConvertTo-NormalizedText $LoaderContent),
                [System.StringComparison]::Ordinal
            )
        }

        if (-not $LoaderVerified) {
            throw "Stable loader verification failed: $ProfilePath"
        }

        # Verify deployed runtime hashes.
        foreach ($RelativePath in $ManagedRelativePaths) {
            $InstalledFile = Join-Path $RuntimeDirectory $RelativePath

            if (-not (Test-Path -LiteralPath $InstalledFile -PathType Leaf)) {
                throw "Runtime file is missing after deployment: $InstalledFile"
            }

            if ((Get-FileSha256 $InstalledFile) -ne $NewManifestFiles[$RelativePath]) {
                throw "Runtime hash verification failed: $InstalledFile"
            }
        }

        # Verify the deployed manifest.
        $InstalledManifest = Get-Content -LiteralPath $ManifestPath -Raw |
            ConvertFrom-Json -AsHashtable

        if (
            $InstalledManifest -isnot [System.Collections.IDictionary] -or
            $InstalledManifest.Project -ne 'hetfs/pwsh-config' -or
            $InstalledManifest.Version -ne 1 -or
            $InstalledManifest.Files -isnot [System.Collections.IDictionary]
        ) {
            throw "Installed manifest verification failed: $ManifestPath"
        }

        foreach ($RelativePath in $ManagedRelativePaths) {
            if (-not $InstalledManifest.Files.Contains($RelativePath)) {
                throw "Manifest is missing a managed file: $RelativePath"
            }

            if ([string]$InstalledManifest.Files[$RelativePath] -ne
                [string]$NewManifestFiles[$RelativePath]
            ) {
                throw "Manifest hash mismatch: $RelativePath"
            }
        }

        $TransactionSucceeded = $true
    }
    catch {
        $CommitError = $_
        $RollbackErrors = [System.Collections.Generic.List[string]]::new()

        # Restore files in reverse commit order.
        $CommitRecords.Reverse()

        foreach ($DestinationPath in $CommitRecords) {
            try {
                if ($BackupMap.ContainsKey($DestinationPath)) {
                    Restore-FileFromBackup `
                        -BackupPath $BackupMap[$DestinationPath] `
                        -DestinationPath $DestinationPath
                }
                elseif (Test-Path -LiteralPath $DestinationPath -PathType Leaf) {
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
            throw @"
Installation failed.

Original error:
$($CommitError.Exception.Message)

Rollback errors:
$($RollbackErrors -join [Environment]::NewLine)

Backup directory:
$BackupDirectory

Inspect the backup and destination files before retrying.
"@
        }

        throw @"
Installation failed. Rollback completed successfully.

Error:
$($CommitError.Exception.Message)

Backup directory:
$BackupDirectory
"@
    }
}
finally {
    if (Test-Path -LiteralPath $StagingDirectory -PathType Container) {
        Remove-Item -LiteralPath $StagingDirectory `
            -Recurse -Force -ErrorAction SilentlyContinue
    }
}

if (-not $TransactionSucceeded) {
    throw 'Installation did not complete successfully.'
}

# ============================================================
# Final Result
# ============================================================

Write-Host ''
Write-Host 'PowerShell profile runtime installed successfully.' `
    -ForegroundColor Green

Write-Host "Loader:  $ProfilePath"
Write-Host "Runtime: $RuntimeDirectory"

if ($PreserveExistingLoader) {
    Write-Host 'Profile: existing loader and customizations preserved.' `
        -ForegroundColor Cyan
}

if ($BackupDirectory) {
    Write-Host "Backup:  $BackupDirectory"
}

Write-Host ''
Write-Host 'Preserved: HETFSCustom.ps1, Modules, Scripts, and unrelated files.'
Write-Host 'Restart PowerShell to load the installed profile.'
