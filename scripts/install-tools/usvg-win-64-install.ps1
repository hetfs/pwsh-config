
#Requires -Version 7.0

# ============================================================
# Install usvg - Latest Official Windows x64 Release
# PowerShell 7+
# ============================================================

[CmdletBinding()]
param(
    [string]$UsvgHome = "$env:LOCALAPPDATA\Programs\usvg"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$Repository = "linebender/resvg"
$AssetName = "usvg-win-x86_64.zip"
$ReleaseApi = "https://api.github.com/repos/$Repository/releases/latest"

$DownloadPath = Join-Path $env:TEMP $AssetName
$InstallParent = Split-Path -Parent $UsvgHome
$StagePath = Join-Path $InstallParent "usvg-stage-$([guid]::NewGuid().ToString('N'))"
$BackupPath = Join-Path $InstallParent "usvg-backup-$([guid]::NewGuid().ToString('N'))"

try {
    Write-Host "`n[1/6] Getting latest resvg release..." -ForegroundColor Cyan

    $Headers = @{
        Accept                 = "application/vnd.github+json"
        "X-GitHub-Api-Version" = "2022-11-28"
        "User-Agent"            = "usvg-windows-installer"
    }

    $Release = Invoke-RestMethod `
        -Uri $ReleaseApi `
        -Headers $Headers

    $Asset = $Release.assets |
        Where-Object { $_.name -eq $AssetName } |
        Select-Object -First 1

    if (-not $Asset) {
        throw "Asset '$AssetName' was not found in release $($Release.tag_name)."
    }

    Write-Host "Release: $($Release.tag_name)" -ForegroundColor Green
    Write-Host "Asset:   $($Asset.name)"

    Write-Host "`n[2/6] Downloading archive..." -ForegroundColor Cyan

    Invoke-WebRequest `
        -Uri $Asset.browser_download_url `
        -OutFile $DownloadPath

    # Verify SHA-256 when GitHub provides an asset digest.
    if ($Asset.digest -and $Asset.digest.StartsWith("sha256:")) {
        $ExpectedHash = $Asset.digest.Substring(7).ToLowerInvariant()
        $ActualHash = (Get-FileHash -Path $DownloadPath -Algorithm SHA256).Hash.ToLowerInvariant()

        if ($ActualHash -ne $ExpectedHash) {
            throw "SHA-256 verification failed. The downloaded archive may be corrupted."
        }

        Write-Host "SHA-256 verified." -ForegroundColor Green
    }
    else {
        Write-Warning "Release asset does not provide a SHA-256 digest; skipping hash verification."
    }

    Write-Host "`n[3/6] Extracting archive..." -ForegroundColor Cyan

    New-Item -ItemType Directory -Path $InstallParent -Force |
        Out-Null

    New-Item -ItemType Directory -Path $StagePath -Force |
        Out-Null

    Expand-Archive `
        -Path $DownloadPath `
        -DestinationPath $StagePath `
        -Force

    $UsvgExe = Get-ChildItem `
        -Path $StagePath `
        -Filter "usvg.exe" `
        -File `
        -Recurse |
        Select-Object -First 1

    if (-not $UsvgExe) {
        throw "usvg.exe was not found in the downloaded archive."
    }

    Write-Host "Executable found: $($UsvgExe.FullName)" -ForegroundColor Green

    Write-Host "`n[4/6] Installing usvg..." -ForegroundColor Cyan

    # Preserve the existing installation until the new archive is valid.
    if (Test-Path $UsvgHome) {
        Move-Item -Path $UsvgHome -Destination $BackupPath
    }

    try {
        Move-Item -Path $StagePath -Destination $UsvgHome
    }
    catch {
        # Restore the previous installation if replacement fails.
        if (Test-Path $BackupPath) {
            Move-Item -Path $BackupPath -Destination $UsvgHome
        }

        throw
    }

    # Determine the executable directory after moving the staged folder.
    $RelativeExeDirectory = [IO.Path]::GetRelativePath(
        $StagePath,
        (Split-Path -Parent $UsvgExe.FullName)
    )

    if ($RelativeExeDirectory -eq ".") {
        $UsvgBin = $UsvgHome
    }
    else {
        $UsvgBin = Join-Path $UsvgHome $RelativeExeDirectory
    }

    $UsvgExePath = Join-Path $UsvgBin "usvg.exe"

    if (-not (Test-Path $UsvgExePath)) {
        throw "Installed executable was not found: $UsvgExePath"
    }

    Write-Host "Installed to: $UsvgHome" -ForegroundColor Green
    Write-Host "Binary path: $UsvgBin"

    Write-Host "`n[5/6] Updating user PATH..." -ForegroundColor Cyan

    $UserPath = [Environment]::GetEnvironmentVariable(
        "Path",
        "User"
    )

    $PathEntries = @(
        $UserPath -split ";" |
            Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
    )

    $NormalizedUsvgBin = [IO.Path]::GetFullPath($UsvgBin).TrimEnd("\")
    $PathExists = $PathEntries | Where-Object {
        [IO.Path]::GetFullPath($_.Trim().Trim('"')).TrimEnd("\") -ieq $NormalizedUsvgBin
    }

    if (-not $PathExists) {
        $NewUserPath = (@($PathEntries) + $UsvgBin) -join ";"

        [Environment]::SetEnvironmentVariable(
            "Path",
            $NewUserPath,
            "User"
        )

        Write-Host "Added to user PATH." -ForegroundColor Green
    }
    else {
        Write-Host "Already present in user PATH." -ForegroundColor Yellow
    }

    # Update this PowerShell process so verification works immediately.
    $ProcessPathEntries = @(
        $env:Path -split ";" |
            Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
    )

    $ProcessPathExists = $ProcessPathEntries | Where-Object {
        [IO.Path]::GetFullPath($_.Trim().Trim('"')).TrimEnd("\") -ieq $NormalizedUsvgBin
    }

    if (-not $ProcessPathExists) {
        $env:Path = "$UsvgBin;$env:Path"
    }

    # Remove the old backup after successful installation.
    if (Test-Path $BackupPath) {
        Remove-Item -Path $BackupPath -Recurse -Force
    }

    Write-Host "`n[6/6] Verifying installation..." -ForegroundColor Cyan

    Get-Command usvg -ErrorAction Stop |
        Format-List Name, Source, CommandType

    Write-Host "`nusvg --help" -ForegroundColor DarkGray
    & $UsvgExePath --help

    if ($LASTEXITCODE -ne 0) {
        throw "usvg --help returned exit code $LASTEXITCODE"
    }

    Write-Host "`nInstallation completed successfully." -ForegroundColor Green
}
catch {
    Write-Error $_
}
finally {
    if (Test-Path $DownloadPath) {
        Remove-Item -Path $DownloadPath -Force
    }

    if (Test-Path $StagePath) {
        Remove-Item -Path $StagePath -Recurse -Force
    }
}
