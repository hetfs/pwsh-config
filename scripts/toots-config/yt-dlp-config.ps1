#Requires -Version 7.0

# ============================================================
# Enhanced yt-dlp Download Manager v3.0.0
# Windows-ready | HDR-first | Playlist-aware | Safe arguments
# ============================================================

[CmdletBinding()]
param(
    [switch]$InstallMissingDependencies,
    [switch]$RebuildConfig,
    [switch]$SkipDependencyCheck
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

#region Configuration

$script:YtDlpVersion = '3.0.0'

$script:Colors = @{
    Success = 'Green'
    Warning = 'Yellow'
    Error   = 'Red'
    Info    = 'Cyan'
    Debug   = 'Gray'
}

$script:ConfigDirectory = Join-Path $env:APPDATA 'yt-dlp'
$script:ArchiveDirectory = Join-Path $script:ConfigDirectory 'archives'
$script:CacheDirectory = Join-Path $script:ConfigDirectory 'channel_cache'
$script:FailedDirectory = Join-Path $script:ConfigDirectory 'failed'
$script:LogDirectory = Join-Path $script:ConfigDirectory 'logs'

$script:ConfigPath = Join-Path $script:ConfigDirectory 'config.txt'
$script:CookiePath = Join-Path $env:USERPROFILE 'Downloads\cookies.txt'

$script:DownloadRoot = Join-Path $env:USERPROFILE 'Downloads'

#endregion

#region UI Helpers

function Write-ManagerHeader {
    param(
        [Parameter(Mandatory)]
        [string]$Message
    )

    Write-Host ''
    Write-Host ('=' * 70) -ForegroundColor $script:Colors.Info
    Write-Host $Message -ForegroundColor $script:Colors.Info
    Write-Host ('=' * 70) -ForegroundColor $script:Colors.Info
}

function Write-ManagerStatus {
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Success', 'Warning', 'Error', 'Info', 'Debug')]
        [string]$Level,

        [Parameter(Mandatory)]
        [string]$Message
    )

    $color = $script:Colors[$Level]
    $symbol = switch ($Level) {
        Success { '[+]' }
        Warning { '[!]' }
        Error   { '[x]' }
        Debug   { '[.]' }
        default { '[*]' }
    }

    Write-Host "$symbol $Message" -ForegroundColor $color
}

function Write-ManagerLog {
    param(
        [Parameter(Mandatory)]
        [string]$Message,

        [Parameter(Mandatory)]
        [string]$Path
    )

    $timestamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    Add-Content -LiteralPath $Path `
        -Value "[$timestamp] $Message" `
        -Encoding utf8
}

#endregion

#region Directory Setup

function Initialize-ManagerDirectories {
    [CmdletBinding()]
    param()

    $directories = @(
        $script:ConfigDirectory
        $script:ArchiveDirectory
        $script:CacheDirectory
        $script:FailedDirectory
        $script:LogDirectory
    )

    foreach ($directory in $directories) {
        if (-not (Test-Path -LiteralPath $directory -PathType Container)) {
            New-Item -ItemType Directory -Path $directory -Force |
                Out-Null
        }
    }

    Write-ManagerStatus -Level Success -Message 'Manager directories are ready.'
}

#endregion

#region Configuration File

function New-ManagerConfig {
    [CmdletBinding()]
    param(
        [switch]$Force
    )

    if (
        (Test-Path -LiteralPath $script:ConfigPath -PathType Leaf) -and
        -not $Force
    ) {
        Write-ManagerStatus -Level Info -Message (
            "Existing configuration preserved: $script:ConfigPath"
        )
        return
    }

    if (Test-Path -LiteralPath $script:ConfigPath -PathType Leaf) {
        $backupPath = "$script:ConfigPath.bak"

        Copy-Item -LiteralPath $script:ConfigPath `
            -Destination $backupPath `
            -Force

        Write-ManagerStatus -Level Warning -Message (
            "Previous configuration backed up to: $backupPath"
        )
    }

    $configLines = @(
        '--console-title'
        '--progress'
        '--newline'
        '--js-runtimes node'
        '--embed-metadata'
        '--embed-thumbnail'
        '--embed-chapters'
        '--retries 10'
        '--fragment-retries 10'
        '--concurrent-fragments 4'
        '--no-playlist-reverse'
        '--restrict-filenames'
        '--windows-filenames'
        '--no-overwrites'
        '--continue'
        '--sleep-requests 1'
        '--sleep-interval 2'
        '--max-sleep-interval 5'
    )

    $configLines | Set-Content -LiteralPath $script:ConfigPath `
        -Encoding utf8

    Write-ManagerStatus -Level Success -Message (
        "Configuration saved: $script:ConfigPath"
    )

    if (Test-Path -LiteralPath $script:CookiePath -PathType Leaf) {
        Write-ManagerStatus -Level Success -Message (
            "Cookie file detected: $script:CookiePath"
        )
    }
    else {
        Write-ManagerStatus -Level Warning -Message (
            'No cookies.txt found. Some restricted videos may fail.'
        )
    }
}

#endregion

#region Dependency Management

function Test-ManagerCommand {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    return [bool](Get-Command $Name -ErrorAction SilentlyContinue)
}

function Initialize-ManagerDependencies {
    [CmdletBinding()]
    param(
        [switch]$InstallMissing
    )

    Write-ManagerHeader -Message 'Checking dependencies'

    $dependencies = @(
        @{
            Id      = 'yt-dlp.yt-dlp'
            Name    = 'yt-dlp'
            Command = 'yt-dlp'
        }
        @{
            Id      = 'Gyan.FFmpeg'
            Name    = 'FFmpeg'
            Command = 'ffmpeg'
        }
    )

    $wingetAvailable = Test-ManagerCommand -Name 'winget'

    foreach ($dependency in $dependencies) {
        if (Test-ManagerCommand -Name $dependency.Command) {
            $command = Get-Command $dependency.Command -ErrorAction SilentlyContinue

            Write-ManagerStatus -Level Success -Message (
                "$($dependency.Name) is available: $($command.Source)"
            )

            continue
        }

        Write-ManagerStatus -Level Warning -Message (
            "$($dependency.Name) is not installed or not on PATH."
        )

        if (-not $InstallMissing) {
            continue
        }

        if (-not $wingetAvailable) {
            Write-ManagerStatus -Level Error -Message (
                'WinGet is unavailable. Cannot install dependencies.'
            )
            continue
        }

        Write-ManagerStatus -Level Info -Message (
            "Installing $($dependency.Name)..."
        )

        & winget install `
            --id $dependency.Id `
            --exact `
            --source winget `
            --accept-package-agreements `
            --accept-source-agreements `
            --silent

        if ($LASTEXITCODE -ne 0) {
            Write-ManagerStatus -Level Error -Message (
                "WinGet failed to install $($dependency.Name). Exit code: $LASTEXITCODE"
            )
            continue
        }

        Write-ManagerStatus -Level Success -Message (
            "$($dependency.Name) installation command completed."
        )

        Write-ManagerStatus -Level Warning -Message (
            'If the command is still unavailable, open a new PowerShell session to refresh PATH.'
        )
    }
}

function Update-ManagerTools {
    [CmdletBinding()]
    param()

    if (-not (Test-ManagerCommand -Name 'winget')) {
        throw 'WinGet is not available.'
    }

    Write-ManagerHeader -Message 'Updating yt-dlp and FFmpeg'

    $tools = @(
        @{
            Id   = 'yt-dlp.yt-dlp'
            Name = 'yt-dlp'
        }
        @{
            Id   = 'Gyan.FFmpeg'
            Name = 'FFmpeg'
        }
    )

    foreach ($tool in $tools) {
        Write-ManagerStatus -Level Info -Message (
            "Checking updates for $($tool.Name)..."
        )

        & winget upgrade `
            --id $tool.Id `
            --exact `
            --source winget `
            --accept-package-agreements `
            --accept-source-agreements `
            --silent

        if ($LASTEXITCODE -eq 0) {
            Write-ManagerStatus -Level Success -Message (
                "$($tool.Name) update completed or no update was needed."
            )
        }
        else {
            Write-ManagerStatus -Level Warning -Message (
                "$($tool.Name) upgrade returned exit code $LASTEXITCODE."
            )
        }
    }
}

#endregion

#region Helpers

function Get-SafeFileName {
    [CmdletBinding()]
    param(
        [AllowEmptyString()]
        [string]$Name,

        [string]$Fallback = 'Unknown'
    )

    if ([string]::IsNullOrWhiteSpace($Name)) {
        $Name = $Fallback
    }

    $invalidCharacters = [IO.Path]::GetInvalidFileNameChars()

    foreach ($character in $invalidCharacters) {
        $Name = $Name.Replace([string]$character, '_')
    }

    $Name = $Name.Trim().TrimEnd('.')

    if ([string]::IsNullOrWhiteSpace($Name)) {
        return $Fallback
    }

    if ($Name.Length -gt 120) {
        $Name = $Name.Substring(0, 120)
    }

    return $Name
}

function Get-StableCacheKey {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Value
    )

    $bytes = [Text.Encoding]::UTF8.GetBytes($Value)
    $hash = [Security.Cryptography.SHA256]::HashData($bytes)

    return ([Convert]::ToHexString($hash)).ToLowerInvariant()
}

function Get-VideoOutputFolder {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$Video
    )

    $duration = 0

    if ($null -ne $Video.duration) {
        $duration = [double]$Video.duration
    }

    if ($duration -gt 0 -and $duration -le 60) {
        return 'Shorts'
    }

    return 'Videos'
}

function Test-VideoAudioOnly {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$Video
    )

    $categories = @()

    if ($null -ne $Video.categories) {
        $categories = @($Video.categories)
    }

    return ($categories -contains 'Music')
}

function Get-VideoDynamicRange {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$Video
    )

    if ($null -eq $Video.dynamic_range) {
        return 'Unknown'
    }

    if ([string]::IsNullOrWhiteSpace([string]$Video.dynamic_range)) {
        return 'Unknown'
    }

    return [string]$Video.dynamic_range
}

#endregion

#region Preflight Analysis

function Invoke-PreflightAnalysis {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Url,

        [ValidateRange(1, 200)]
        [int]$SampleSize = 50,

        [ValidateRange(1, 30)]
        [int]$CacheDays = 7,

        [switch]$RefreshCache
    )

    Write-ManagerHeader -Message 'Preflight playlist analysis'

    $cacheKey = Get-StableCacheKey -Value $Url
    $cacheFile = Join-Path $script:CacheDirectory "$cacheKey.json"

    if (
        -not $RefreshCache -and
        (Test-Path -LiteralPath $cacheFile -PathType Leaf)
    ) {
        try {
            $cache = Get-Content -LiteralPath $cacheFile -Raw |
                ConvertFrom-Json

            $cacheTimestamp = [DateTimeOffset]::Parse(
                [string]$cache.Timestamp
            )

            if ($cacheTimestamp -gt [DateTimeOffset]::Now.AddDays(-$CacheDays)) {
                Write-ManagerStatus -Level Debug -Message (
                    "Using cached analysis from $($cache.Timestamp)"
                )

                return $cache
            }
        }
        catch {
            Write-ManagerStatus -Level Warning -Message (
                'Cache is invalid or expired. Rebuilding analysis.'
            )
        }
    }

    if (-not (Test-ManagerCommand -Name 'yt-dlp')) {
        Write-ManagerStatus -Level Error -Message 'yt-dlp is unavailable.'
        return $null
    }

    Write-ManagerStatus -Level Info -Message (
        "Sampling up to $SampleSize videos..."
    )

    $dumpArguments = @(
        '--dump-json'
        '--playlist-items'
        "1-$SampleSize"
        '--ignore-errors'
        '--no-warnings'
        '--quiet'
        $Url
    )

    $rawLines = @(& yt-dlp @dumpArguments 2>$null)

    if ($LASTEXITCODE -ne 0 -and $rawLines.Count -eq 0) {
        Write-ManagerStatus -Level Error -Message (
            "yt-dlp metadata extraction failed. Exit code: $LASTEXITCODE"
        )
        return $null
    }

    $videos = [System.Collections.Generic.List[object]]::new()

    foreach ($line in $rawLines) {
        if ([string]::IsNullOrWhiteSpace([string]$line)) {
            continue
        }

        try {
            $video = ([string]$line) | ConvertFrom-Json

            if ($null -eq $video.id -or $null -eq $video.webpage_url) {
                continue
            }

            $video | Add-Member -MemberType NoteProperty `
                -Name 'OutputFolder' `
                -Value (Get-VideoOutputFolder -Video $video) `
                -Force

            $video | Add-Member -MemberType NoteProperty `
                -Name 'AudioOnly' `
                -Value (Test-VideoAudioOnly -Video $video) `
                -Force

            $videos.Add($video)
        }
        catch {
            Write-ManagerStatus -Level Debug -Message (
                'Skipped an invalid metadata line.'
            )
        }
    }

    if ($videos.Count -eq 0) {
        Write-ManagerStatus -Level Warning -Message (
            'No video metadata was returned.'
        )
        return $null
    }

    $firstVideo = $videos[0]

    $hdrVideos = @(
        $videos | Where-Object {
            $range = Get-VideoDynamicRange -Video $_
            $range -ne 'SDR' -and $range -ne 'Unknown'
        }
    )

    $durations = @(
        $videos |
            Where-Object { $null -ne $_.duration } |
            ForEach-Object { [double]$_.duration }
    )

    $averageDuration = 0

    if ($durations.Count -gt 0) {
        $averageDuration = [math]::Round(
            ($durations | Measure-Object -Average).Average,
            2
        )
    }

    $analysis = [PSCustomObject]@{
        Timestamp       = [DateTimeOffset]::Now.ToString('o')
        SourceUrl       = $Url
        TotalVideos     = $videos.Count
        HDRVideos       = $hdrVideos.Count
        Shorts          = @($videos | Where-Object {
            $_.OutputFolder -eq 'Shorts'
        }).Count
        LongVideos      = @($videos | Where-Object {
            $_.OutputFolder -eq 'Videos'
        }).Count
        AverageDuration = $averageDuration
        Channel         = [string]$firstVideo.channel
        ChannelId       = [string]$firstVideo.channel_id
        Playlist       = [string]$firstVideo.playlist
        Videos          = @($videos)
    }

    try {
        $analysis |
            ConvertTo-Json -Depth 20 |
            Set-Content -LiteralPath $cacheFile -Encoding utf8
    }
    catch {
        Write-ManagerStatus -Level Warning -Message (
            "Could not save preflight cache: $_"
        )
    }

    Write-ManagerStatus -Level Success -Message (
        "Analyzed $($analysis.TotalVideos) videos; HDR detected: $($analysis.HDRVideos)"
    )

    return $analysis
}

#endregion

#region Format Selection

function Get-VideoFormatSelector {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$Video,

        [switch]$PreferHDR
    )

    if ($Video.AudioOnly) {
        return 'bestaudio/best'
    }

    $dynamicRange = Get-VideoDynamicRange -Video $Video

    if (
        $PreferHDR -and
        $dynamicRange -ne 'SDR' -and
        $dynamicRange -ne 'Unknown'
    ) {
        # Prefer non-SDR video with audio.
        # Fall back to the best available video/audio combination.
        return 'bv*[dynamic_range!=SDR]+ba/bv*+ba/b'
    }

    return 'bestvideo+bestaudio/best'
}

#endregion

#region Download Function

function Start-Download {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0)]
        [Alias('Link', 'Playlist', 'Channel')]
        [string]$Url,

        [switch]$FailFastHDR,

        [ValidateRange(1, 10)]
        [int]$MaxRetries = 3,

        [ValidateRange(1, 200)]
        [int]$SampleSize = 50,

        [switch]$RefreshCache
    )

    Write-ManagerHeader -Message 'Starting download session'

    if (-not (Test-ManagerCommand -Name 'yt-dlp')) {
        throw 'yt-dlp is not installed or is not available on PATH.'
    }

    if (-not (Test-ManagerCommand -Name 'ffmpeg')) {
        Write-ManagerStatus -Level Warning -Message (
            'FFmpeg is unavailable. Merging and embedding may fail.'
        )
    }

    if (
        $Url -notmatch '^(https?://)?(www\.)?(youtube\.com|youtu\.be)/'
    ) {
        Write-ManagerStatus -Level Warning -Message (
            'The URL does not look like a YouTube URL. Continuing.'
        )
    }

    $analysis = Invoke-PreflightAnalysis `
        -Url $Url `
        -SampleSize $SampleSize `
        -RefreshCache:$RefreshCache

    if ($null -eq $analysis -or $analysis.Videos.Count -eq 0) {
        throw 'Preflight analysis failed or returned no videos.'
    }

    if ($FailFastHDR -and $analysis.HDRVideos -eq 0) {
        Write-ManagerStatus -Level Error -Message (
            'HDR fail-fast is enabled, but no HDR videos were detected in the sample.'
        )
        return
    }

    $channelName = Get-SafeFileName `
        -Name $analysis.Channel `
        -Fallback 'UnknownChannel'

    $playlistName = Get-SafeFileName `
        -Name $analysis.Playlist `
        -Fallback 'Single'

    $archiveName = "$channelName-$playlistName.txt"
    $archivePath = Join-Path $script:ArchiveDirectory $archiveName

    $logFile = Join-Path $script:LogDirectory (
        "$(Get-Date -Format 'yyyy-MM-dd-HHmmss').log"
    )

    $failedUrlFile = Join-Path $script:FailedDirectory 'failed_urls.txt'

    $successCount = 0
    $failedCount = 0
    $skippedCount = 0

    foreach ($video in $analysis.Videos) {
        $videoUrl = [string]$video.webpage_url
        $title = [string]$video.title

        $safeChannel = $channelName
        $safePlaylist = $playlistName
        $folderType = [string]$video.OutputFolder

        $outputFolder = Join-Path $script:DownloadRoot (
            Join-Path $safeChannel (
                Join-Path $safePlaylist $folderType
            )
        )

        if (-not (Test-Path -LiteralPath $outputFolder -PathType Container)) {
            New-Item -ItemType Directory -Path $outputFolder -Force |
                Out-Null
        }

        $outputTemplate = Join-Path $outputFolder (
            '%(playlist_index)s - %(title).150s [%(id)s].%(ext)s'
        )

        $formatSelector = Get-VideoFormatSelector `
            -Video $video `
            -PreferHDR

        $ytdlpArguments = @(
            '--config-locations'
            $script:ConfigPath
            '--format'
            $formatSelector
            '--output'
            $outputTemplate
            '--download-archive'
            $archivePath
            '--no-playlist'
            '--'
            $videoUrl
        )

        if (Test-Path -LiteralPath $script:CookiePath -PathType Leaf) {
            $cookieArguments = @(
                '--cookies'
                $script:CookiePath
            )

            $ytdlpArguments = @(
                $ytdlpArguments[0..1]
                $cookieArguments
                $ytdlpArguments[2..($ytdlpArguments.Count - 1)]
            ) | ForEach-Object { $_ }
        }

        $range = Get-VideoDynamicRange -Video $video

        Write-Host ''
        Write-Host "Video: $title" -ForegroundColor $script:Colors.Info
        Write-Host "HDR: $range | Format: $formatSelector" `
            -ForegroundColor $script:Colors.Debug

        $downloadSucceeded = $false

        for ($attempt = 1; $attempt -le $MaxRetries; $attempt++) {
            Write-ManagerStatus -Level Info -Message (
                "Attempt $attempt of $MaxRetries"
            )

            try {
                & yt-dlp @ytdlpArguments 2>&1 |
                    Tee-Object -FilePath $logFile -Append

                $exitCode = $LASTEXITCODE

                if ($exitCode -eq 0) {
                    $downloadSucceeded = $true
                    $successCount++
                    break
                }

                throw "yt-dlp exited with code $exitCode"
            }
            catch {
                Write-ManagerStatus -Level Warning -Message (
                    "Download attempt $attempt failed: $_"
                )

                Write-ManagerLog `
                    -Path $logFile `
                    -Message "FAILED: $videoUrl | Attempt $attempt | $_"

                if ($attempt -lt $MaxRetries) {
                    $delay = [math]::Min(
                        60,
                        [math]::Pow(2, $attempt) * 5
                    )

                    Write-ManagerStatus -Level Info -Message (
                        "Retrying in $delay seconds..."
                    )

                    Start-Sleep -Seconds $delay
                }
            }
        }

        if (-not $downloadSucceeded) {
            $failedCount++

            $failureEntry = '{0}`t{1}`t{2}' -f (
                Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
            ), $videoUrl, $title

            Add-Content -LiteralPath $failedUrlFile `
                -Value $failureEntry `
                -Encoding utf8
        }
    }

    Write-ManagerHeader -Message 'Download session completed'

    Write-Host "Successful: $successCount" -ForegroundColor $script:Colors.Success
    Write-Host "Failed:     $failedCount" -ForegroundColor $script:Colors.Warning
    Write-Host "Skipped:    $skippedCount" -ForegroundColor $script:Colors.Debug
    Write-Host "Log:       $logFile" -ForegroundColor $script:Colors.Info
}

#endregion

#region Download Statistics

function Get-DownloadStats {
    [CmdletBinding()]
    param()

    Write-ManagerHeader -Message 'Download statistics'

    $archives = @(
        Get-ChildItem -LiteralPath $script:ArchiveDirectory `
            -Filter '*.txt' `
            -File `
            -ErrorAction SilentlyContinue
    )

    if ($archives.Count -eq 0) {
        Write-ManagerStatus -Level Warning -Message (
            'No download archives found.'
        )
        return
    }

    foreach ($archive in $archives) {
        $count = @(
            Get-Content -LiteralPath $archive.FullName `
                -ErrorAction SilentlyContinue |
                Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
        ).Count

        Write-Host (
            '{0,-45} {1,6} videos' -f $archive.BaseName, $count
        ) -ForegroundColor $script:Colors.Info
    }
}

#endregion

#region Manager Initialization

function Initialize-YtDlpManager {
    [CmdletBinding()]
    param(
        [switch]$InstallMissing,
        [switch]$ForceConfig,
        [switch]$SkipDependencyCheck
    )

    Write-ManagerHeader -Message (
        "Enhanced yt-dlp Download Manager v$script:YtDlpVersion"
    )

    Initialize-ManagerDirectories

    New-ManagerConfig -Force:$ForceConfig

    if (-not $SkipDependencyCheck) {
        Initialize-ManagerDependencies -InstallMissing:$InstallMissing
    }

    Write-ManagerHeader -Message 'Manager ready'

    Write-Host @"
Commands:

  Start-Download "https://www.youtube.com/playlist?list=..."
  Start-Download "https://youtu.be/VIDEO_ID" -FailFastHDR
  Start-Download "URL" -RefreshCache
  Get-DownloadStats
  Update-ManagerTools

Configuration:
  $script:ConfigPath

Downloads:
  $script:DownloadRoot

Cookies:
  $script:CookiePath

Notes:
  - HDR-first selection is used when HDR metadata is detected.
  - yt-dlp archive files prevent duplicate downloads.
  - Missing dependencies can be installed with -InstallMissingDependencies.
  - Tools are not automatically upgraded at startup.
"@ -ForegroundColor $script:Colors.Info
}

#endregion

#region Startup

Initialize-YtDlpManager `
    -InstallMissing:$InstallMissingDependencies `
    -ForceConfig:$RebuildConfig `
    -SkipDependencyCheck:$SkipDependencyCheck

#endregion

