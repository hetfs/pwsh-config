#Requires -Version 7.0
#Requires -PSEdition Core

<#
.SYNOPSIS
    Installs and verifies essential Windows developer tools.

.DESCRIPTION
    Installs 15 developer tools through WinGet and Terminal-Icons
    through PowerShell Gallery.

    WinGet verification requires:
      1. Exact package ID in installed-package inventory.
      2. Expected executable is discoverable.
      3. Executable is in an accepted installation directory.

    Strict inventory policy:
      - Microsoft.WinGet.Client is required for actual WinGet installs.
      - The script does not install or update that module automatically.
      - Unknown package inventory state never triggers installation.
      - Terminal-Icons installation is independent of WinGet inventory.

    PATH handling:
      - Updates the current process PATH only.
      - Preserves existing process PATH order.
      - Adds missing Machine and User PATH entries.
      - Does not persist PATH changes.

    Exit codes:
      0 = Successful setup or successful WhatIf preview.
      1 = Failed or unknown installation state.
      2 = Installed, but one or more tools remain unverified.

.NOTES
    Run with PowerShell 7:
        pwsh -File .\setup.ps1

    Do not dot-source this script. It exits with its documented code.
#>

[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------

$script:Tools = @(
    [pscustomobject]@{
        Name                = 'gsudo'
        PackageId           = 'gerardog.gsudo'
        Executable          = 'gsudo.exe'
        Commands            = @('gsudo')
        ProgramFilesFolders = @('gsudo')
    }
    [pscustomobject]@{
        Name                = 'Git'
        PackageId           = 'Git.Git'
        Executable          = 'git.exe'
        Commands            = @('git')
        ProgramFilesFolders = @('Git')
    }
    [pscustomobject]@{
        Name                = 'Lazygit'
        PackageId           = 'JesseDuffield.lazygit'
        Executable          = 'lazygit.exe'
        Commands            = @('lazygit')
        ProgramFilesFolders = @('lazygit')
    }
    [pscustomobject]@{
        Name                = 'Wget2'
        PackageId           = 'GNU.Wget2'
        Executable          = 'wget2.exe'
        Commands            = @('wget2')
        ProgramFilesFolders = @('Wget2')
    }
    [pscustomobject]@{
        Name                = 'cURL'
        PackageId           = 'cURL.cURL'
        Executable          = 'curl.exe'
        Commands            = @('curl')
        ProgramFilesFolders = @('curl')
    }
    [pscustomobject]@{
        Name                = 'GNU Tar'
        PackageId           = 'GnuWin32.Tar'
        Executable          = 'tar.exe'
        Commands            = @('tar')
        ProgramFilesFolders = @('GnuWin32')
    }
    [pscustomobject]@{
        Name                = 'UnZip'
        PackageId           = 'GnuWin32.UnZip'
        Executable          = 'unzip.exe'
        Commands            = @('unzip')
        ProgramFilesFolders = @('GnuWin32')
    }
    [pscustomobject]@{
        Name                = 'fzf'
        PackageId           = 'junegunn.fzf'
        Executable          = 'fzf.exe'
        Commands            = @('fzf')
        ProgramFilesFolders = @('fzf')
    }
    [pscustomobject]@{
        Name                = 'bat'
        PackageId           = 'sharkdp.bat'
        Executable          = 'bat.exe'
        Commands            = @('bat')
        ProgramFilesFolders = @('bat')
    }
    [pscustomobject]@{
        Name                = 'fd'
        PackageId           = 'sharkdp.fd'
        Executable          = 'fd.exe'
        Commands            = @('fd')
        ProgramFilesFolders = @('fd')
    }
    [pscustomobject]@{
        Name                = 'ripgrep'
        PackageId           = 'BurntSushi.ripgrep.MSVC'
        Executable          = 'rg.exe'
        Commands            = @('rg')
        ProgramFilesFolders = @('ripgrep')
    }
    [pscustomobject]@{
        Name                = 'delta'
        PackageId           = 'dandavison.delta'
        Executable          = 'delta.exe'
        Commands            = @('delta')
        ProgramFilesFolders = @('delta')
    }
    [pscustomobject]@{
        Name                = 'eza'
        PackageId           = 'eza-community.eza'
        Executable          = 'eza.exe'
        Commands            = @('eza')
        ProgramFilesFolders = @('eza')
    }
    [pscustomobject]@{
        Name                = 'zoxide'
        PackageId           = 'ajeetdsouza.zoxide'
        Executable          = 'zoxide.exe'
        Commands            = @('zoxide')
        ProgramFilesFolders = @('zoxide')
    }
    [pscustomobject]@{
        Name                = 'Starship'
        PackageId           = 'Starship.Starship'
        Executable          = 'starship.exe'
        Commands            = @('starship')
        ProgramFilesFolders = @('Starship')
    }
)

$script:ModuleName = 'Terminal-Icons'
$script:ModuleMinimumVersion = [version]'0.11.0'
$script:InstallationResults = [System.Collections.Generic.List[object]]::new()

$script:WinGetLinksDirectories = @(
    (Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Links')
    (Join-Path $env:ProgramFiles 'WinGet\Links')
) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }

$script:WinGetPackageDirectories = @(
    (Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Packages')
    (Join-Path $env:ProgramFiles 'WinGet\Packages')
) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }

# These packages may have Windows-provided commands with the same names.
# A Windows system executable must never verify a WinGet installation.
$script:SystemProvidedCommands = @(
    'cURL.cURL'
    'GnuWin32.Tar'
)

# ---------------------------------------------------------------------------
# Result handling
# ---------------------------------------------------------------------------

function Add-InstallationResult {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name,

        [Parameter(Mandatory)]
        [string]$PackageId,

        [Parameter(Mandatory)]
        [ValidateSet(
            'Installed',
            'AlreadyInstalled',
            'WhatIf',
            'Failed',
            'Unknown',
            'Skipped'
        )]
        [string]$Status,

        [AllowNull()]
        [object]$PackageInstalled,

        [AllowNull()]
        [object]$CommandAvailable,

        [AllowNull()]
        [object]$PathVerified,

        [AllowNull()]
        [object]$Verified,

        [AllowNull()]
        [string]$ExecutablePath,

        [AllowNull()]
        [string]$DetectionMethod,

        [AllowNull()]
        [string]$Version,

        [Parameter(Mandatory)]
        [string]$Message
    )

    $result = [pscustomobject]@{
        Name             = $Name
        PackageId        = $PackageId
        Status           = $Status
        PackageInstalled = $PackageInstalled
        CommandAvailable = $CommandAvailable
        PathVerified     = $PathVerified
        Verified         = $Verified
        ExecutablePath   = $ExecutablePath
        DetectionMethod  = $DetectionMethod
        Version          = $Version
        Message          = $Message
        Timestamp        = Get-Date
    }

    $script:InstallationResults.Add($result)
    return $result
}

# ---------------------------------------------------------------------------
# Platform and prerequisite validation
# ---------------------------------------------------------------------------

function Test-SetupPlatform {
    [CmdletBinding()]
    param()

    if (-not $IsWindows) {
        throw 'This setup script requires Windows.'
    }

    if ($PSVersionTable.PSVersion -lt [version]'7.0') {
        throw 'PowerShell 7.0 or later is required.'
    }

    if ([string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
        throw 'LOCALAPPDATA is not available in this session.'
    }

    if ([string]::IsNullOrWhiteSpace($env:ProgramFiles)) {
        throw 'ProgramFiles is not available in this session.'
    }
}

function Test-WinGetAvailable {
    [CmdletBinding()]
    param()

    $command = Get-Command -Name 'winget.exe' -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    return ($null -ne $command)
}

# ---------------------------------------------------------------------------
# Process PATH management
# ---------------------------------------------------------------------------

function Update-ProcessPath {
    [CmdletBinding()]
    param()

    $pathEntries = [System.Collections.Generic.List[string]]::new()
    $seen = [System.Collections.Generic.HashSet[string]]::new(
        [System.StringComparer]::OrdinalIgnoreCase
    )

    $rawEntries = @(
        $env:PATH
        [Environment]::GetEnvironmentVariable('PATH', 'Machine')
        [Environment]::GetEnvironmentVariable('PATH', 'User')
    )

    foreach ($rawPath in $rawEntries) {
        if ([string]::IsNullOrWhiteSpace($rawPath)) {
            continue
        }

        foreach ($entry in ($rawPath -split ';')) {
            $candidate = ([string]$entry).Trim().Trim('"')

            if ([string]::IsNullOrWhiteSpace($candidate)) {
                continue
            }

            $candidate = [Environment]::ExpandEnvironmentVariables($candidate)

            if ($seen.Add($candidate)) {
                $pathEntries.Add($candidate)
            }
        }
    }

    $env:PATH = $pathEntries -join ';'
}

# ---------------------------------------------------------------------------
# WinGet package inventory
# ---------------------------------------------------------------------------

function Initialize-WinGetPackageInventory {
    [CmdletBinding()]
    param()

    $module = Get-Module -ListAvailable -Name 'Microsoft.WinGet.Client' |
        Sort-Object -Property Version -Descending |
        Select-Object -First 1

    if ($null -eq $module) {
        return [pscustomobject]@{
            Available = $false
            Message   = 'Microsoft.WinGet.Client is not installed.'
        }
    }

    try {
        Import-Module Microsoft.WinGet.Client -ErrorAction Stop

        $command = Get-Command -Name 'Get-WinGetPackage' `
            -ErrorAction SilentlyContinue

        if ($null -eq $command) {
            return [pscustomobject]@{
                Available = $false
                Message   = 'Get-WinGetPackage is not available after importing Microsoft.WinGet.Client.'
            }
        }

        return [pscustomobject]@{
            Available = $true
            Message   = 'WinGet package inventory is available.'
        }
    }
    catch {
        return [pscustomobject]@{
            Available = $false
            Message   = $_.Exception.Message
        }
    }
}

function Get-WinGetPackageState {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$PackageId
    )

    try {
        $packages = @(
            Get-WinGetPackage -Id $PackageId -MatchOption Equals `
                -ErrorAction Stop
        )

        $match = $packages | Where-Object {
            $id = if ($_.PSObject.Properties['Id']) {
                [string]$_.Id
            }
            elseif ($_.PSObject.Properties['PackageIdentifier']) {
                [string]$_.PackageIdentifier
            }
            else {
                ''
            }

            $id -ieq $PackageId
        } | Select-Object -First 1

        if ($null -ne $match) {
            $version = if ($match.PSObject.Properties['InstalledVersion']) {
                [string]$match.InstalledVersion
            }
            elseif ($match.PSObject.Properties['Version']) {
                [string]$match.Version
            }
            else {
                $null
            }

            return [pscustomobject]@{
                State   = 'Installed'
                Method  = 'Microsoft.WinGet.Client'
                Version = $version
                Message = "Exact package ID '$PackageId' is installed."
            }
        }

        return [pscustomobject]@{
            State   = 'NotInstalled'
            Method  = 'Microsoft.WinGet.Client'
            Version = $null
            Message = "Exact package ID '$PackageId' is not installed."
        }
    }
    catch {
        return [pscustomobject]@{
            State   = 'Unknown'
            Method  = 'Microsoft.WinGet.Client'
            Version = $null
            Message = $_.Exception.Message
        }
    }
}

# ---------------------------------------------------------------------------
# Executable discovery and location verification
# ---------------------------------------------------------------------------

function Get-ExecutableCandidates {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Tool
    )

    $candidates = [System.Collections.Generic.List[string]]::new()
    $seen = [System.Collections.Generic.HashSet[string]]::new(
        [System.StringComparer]::OrdinalIgnoreCase
    )

    # First, discover commands available through the current process PATH.
    foreach ($commandName in $Tool.Commands) {
        $commands = @(
            Get-Command -Name $commandName -All -CommandType Application `
                -ErrorAction SilentlyContinue
        )

        foreach ($command in $commands) {
            if ([string]::IsNullOrWhiteSpace($command.Source)) {
                continue
            }

            try {
                $path = [IO.Path]::GetFullPath($command.Source)
            }
            catch {
                continue
            }

            if ($seen.Add($path)) {
                $candidates.Add($path)
            }
        }
    }

    # Check WinGet command-link directories.
    foreach ($directory in $script:WinGetLinksDirectories) {
        if ([string]::IsNullOrWhiteSpace($directory)) {
            continue
        }

        $path = Join-Path $directory $Tool.Executable

        if (Test-Path -LiteralPath $path -PathType Leaf) {
            $fullPath = [IO.Path]::GetFullPath($path)

            if ($seen.Add($fullPath)) {
                $candidates.Add($fullPath)
            }
        }
    }

    # Search known installation roots directly.
    # Include Program Files (x86), which is where GnuWin32 commonly installs.
    $baseDirectories = @(
        $env:ProgramFiles
        ${env:ProgramFiles(x86)}
        $env:LOCALAPPDATA
    ) | Where-Object {
        -not [string]::IsNullOrWhiteSpace($_)
    }

    foreach ($baseDirectory in $baseDirectories) {
        foreach ($folder in $Tool.ProgramFilesFolders) {
            $toolDirectory = Join-Path $baseDirectory $folder

            $candidatePaths = @(
                (Join-Path $toolDirectory $Tool.Executable)
            )

            # GnuWin32 places executables in its bin subdirectory.
            if ($folder -eq 'GnuWin32') {
                $candidatePaths += Join-Path $toolDirectory 'bin' |
                    ForEach-Object {
                        Join-Path $_ $Tool.Executable
                    }
            }

            foreach ($candidatePath in $candidatePaths) {
                if (-not (Test-Path -LiteralPath $candidatePath -PathType Leaf)) {
                    continue
                }

                try {
                    $fullPath = [IO.Path]::GetFullPath($candidatePath)
                }
                catch {
                    continue
                }

                if ($seen.Add($fullPath)) {
                    $candidates.Add($fullPath)
                }
            }
        }
    }

    return @($candidates)
}

function Get-ExpectedInstallationRoots {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Tool
    )

    $roots = [System.Collections.Generic.List[string]]::new()

    $baseDirectories = @(
        $env:LOCALAPPDATA
        $env:ProgramFiles
        ${env:ProgramFiles(x86)}
    ) | Where-Object {
        -not [string]::IsNullOrWhiteSpace($_)
    }

    foreach ($baseDirectory in $baseDirectories) {
        foreach ($folder in $Tool.ProgramFilesFolders) {
            $toolDirectory = Join-Path $baseDirectory $folder
            $roots.Add($toolDirectory)

            if ($folder -eq 'GnuWin32') {
                $roots.Add((Join-Path $toolDirectory 'bin'))
            }
        }
    }

    foreach ($directory in $script:WinGetPackageDirectories) {
        if (-not [string]::IsNullOrWhiteSpace($directory)) {
            $roots.Add($directory)
        }
    }

    foreach ($directory in $script:WinGetLinksDirectories) {
        if (-not [string]::IsNullOrWhiteSpace($directory)) {
            $roots.Add($directory)
        }
    }

    return @(
        $roots |
            Where-Object { -not [string]::IsNullOrWhiteSpace($_) } |
            Select-Object -Unique
    )
}

function Test-PathWithinRoot {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [string]$Root
    )

    try {
        $fullPath = [IO.Path]::GetFullPath($Path)
        $fullRoot = [IO.Path]::GetFullPath($Root)

        $fullRoot = $fullRoot.TrimEnd('\', '/') +
            [IO.Path]::DirectorySeparatorChar

        return $fullPath.StartsWith(
            $fullRoot,
            [StringComparison]::OrdinalIgnoreCase
        )
    }
    catch {
        return $false
    }
}

function Test-SystemDirectoryPath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    $systemDirectory = [Environment]::SystemDirectory

    if ([string]::IsNullOrWhiteSpace($systemDirectory)) {
        return $false
    }

    try {
        $fullPath = [IO.Path]::GetFullPath($Path)
        $fullSystemDirectory = [IO.Path]::GetFullPath($systemDirectory)
    }
    catch {
        return $false
    }

    return (
        $fullPath.StartsWith(
            $fullSystemDirectory.TrimEnd('\', '/') +
                [IO.Path]::DirectorySeparatorChar,
            [StringComparison]::OrdinalIgnoreCase
        ) -or
        $fullPath.Equals(
            $fullSystemDirectory,
            [StringComparison]::OrdinalIgnoreCase
        )
    )
}

function Find-DeveloperTool {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Tool
    )

    $candidates = @(Get-ExecutableCandidates -Tool $Tool)

    if ($candidates.Count -eq 0) {
        return [pscustomobject]@{
            Available = $false
            Path      = $null
            PathValid = $false
            System    = $false
            Message   = "Executable '$($Tool.Executable)' was not found."
        }
    }

    $roots = @(Get-ExpectedInstallationRoots -Tool $Tool)

    foreach ($candidate in $candidates) {
        foreach ($root in $roots) {
            if (Test-PathWithinRoot -Path $candidate -Root $root) {
                return [pscustomobject]@{
                    Available = $true
                    Path      = $candidate
                    PathValid = $true
                    System    = $false
                    Message   = 'Executable found in an accepted installation location.'
                }
            }
        }
    }

    $systemCandidate = $null

    if ($Tool.PackageId -in $script:SystemProvidedCommands) {
        $systemCandidate = $candidates |
            Where-Object {
                Test-SystemDirectoryPath -Path $_
            } |
            Select-Object -First 1
    }

    $selectedCandidate = if ($null -ne $systemCandidate) {
        $systemCandidate
    }
    else {
        $candidates[0]
    }

    $isSystem = (
        $Tool.PackageId -in $script:SystemProvidedCommands -and
        (Test-SystemDirectoryPath -Path $selectedCandidate)
    )

    $message = if ($isSystem) {
        'Only a Windows-provided executable was found. It does not verify the WinGet installation.'
    }
    else {
        'Executable was found, but not in an accepted installation location.'
    }

    return [pscustomobject]@{
        Available = $true
        Path      = $selectedCandidate
        PathValid = $false
        System    = $isSystem
        Message   = $message
    }
}

function Get-ToolVerification {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Tool,

        [Parameter(Mandatory)]
        [pscustomobject]$PackageState
    )

    $command = Find-DeveloperTool -Tool $Tool

    $packageInstalled = switch ($PackageState.State) {
        'Installed'    { $true }
        'NotInstalled' { $false }
        default        { $null }
    }

    $verified = (
        $PackageState.State -eq 'Installed' -and
        $command.Available -and
        $command.PathValid
    )

    return [pscustomobject]@{
        PackageInstalled = $packageInstalled
        CommandAvailable = [bool]$command.Available
        PathVerified     = [bool]$command.PathValid
        Verified         = [bool]$verified
        ExecutablePath   = $command.Path
        Message          = $command.Message
    }
}

# ---------------------------------------------------------------------------
# WinGet installation
# ---------------------------------------------------------------------------

function Invoke-WinGetInstall {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$PackageId
    )

    $winget = Get-Command -Name 'winget.exe' -CommandType Application `
        -ErrorAction Stop |
        Select-Object -First 1

    $arguments = @(
        'install'
        '--id'
        $PackageId
        '--exact'
        '--silent'
        '--accept-package-agreements'
        '--accept-source-agreements'
        '--disable-interactivity'
    )

    $output = @()
    $exitCode = $null

    try {
        $output = @(& $winget.Source @arguments 2>&1)
        $exitCode = $LASTEXITCODE
    }
    catch {
        return [pscustomobject]@{
            Succeeded = $false
            ExitCode  = $null
            Output    = @($_.Exception.Message)
            Message   = $_.Exception.Message
        }
    }

    $textOutput = (
        $output | ForEach-Object { [string]$_ }
    ) -join [Environment]::NewLine

    return [pscustomobject]@{
        Succeeded = ($exitCode -eq 0)
        ExitCode  = $exitCode
        Output    = $output
        Message   = $textOutput
    }
}

function Install-DeveloperTool {
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Tool,

        [Parameter(Mandatory)]
        [bool]$InventoryAvailable
    )

    $common = @{
        Name             = $Tool.Name
        PackageId        = $Tool.PackageId
        PackageInstalled = $null
        CommandAvailable = $null
        PathVerified     = $null
        Verified         = $false
        ExecutablePath   = $null
        DetectionMethod  = $null
        Version          = $null
    }

    if (-not $InventoryAvailable) {
        if ($WhatIfPreference) {
            return Add-InstallationResult @common `
                -Status WhatIf `
                -Message 'Preview only. WinGet package inventory is unavailable, so package state cannot be established.'
        }

        return Add-InstallationResult @common `
            -Status Unknown `
            -Message 'Installation skipped because strict WinGet package inventory is unavailable.'
    }

    $before = Get-WinGetPackageState -PackageId $Tool.PackageId

    if ($before.State -eq 'Unknown') {
        if ($WhatIfPreference) {
            return Add-InstallationResult @common `
                -Status WhatIf `
                -DetectionMethod $before.Method `
                -Message "Preview only. Initial package inventory is inconclusive: $($before.Message)"
        }

        return Add-InstallationResult @common `
            -Status Unknown `
            -DetectionMethod $before.Method `
            -Message "Installation skipped because package inventory is inconclusive: $($before.Message)"
    }

    if ($before.State -eq 'Installed') {
        $check = Get-ToolVerification -Tool $Tool -PackageState $before

        return Add-InstallationResult `
            -Name $Tool.Name `
            -PackageId $Tool.PackageId `
            -Status AlreadyInstalled `
            -PackageInstalled $check.PackageInstalled `
            -CommandAvailable $check.CommandAvailable `
            -PathVerified $check.PathVerified `
            -Verified $check.Verified `
            -ExecutablePath $check.ExecutablePath `
            -DetectionMethod $before.Method `
            -Version $before.Version `
            -Message $check.Message
    }

    $target = "WinGet package $($Tool.PackageId)"

    if (-not $PSCmdlet.ShouldProcess($target, 'Install')) {
        return Add-InstallationResult @common `
            -Status WhatIf `
            -DetectionMethod $before.Method `
            -Message 'Installation was not performed because WhatIf or confirmation declined the action.'
    }

    $install = Invoke-WinGetInstall -PackageId $Tool.PackageId

    if (-not $install.Succeeded) {
        return Add-InstallationResult @common `
            -Status Failed `
            -DetectionMethod 'WinGet CLI' `
            -Message "WinGet installation failed with exit code '$($install.ExitCode)'. $($install.Message)"
    }

    Update-ProcessPath

    $after = Get-WinGetPackageState -PackageId $Tool.PackageId

    if ($after.State -eq 'Unknown') {
        return Add-InstallationResult @common `
            -Status Unknown `
            -DetectionMethod $after.Method `
            -Message "WinGet returned exit code $($install.ExitCode), but post-install package inventory failed: $($after.Message)"
    }

    if ($after.State -eq 'NotInstalled') {
        return Add-InstallationResult @common `
            -Status Failed `
            -PackageInstalled $false `
            -DetectionMethod $after.Method `
            -Message "WinGet returned exit code $($install.ExitCode), but the exact package ID was not found in installed-package inventory."
    }

    $check = Get-ToolVerification -Tool $Tool -PackageState $after

    return Add-InstallationResult `
        -Name $Tool.Name `
        -PackageId $Tool.PackageId `
        -Status Installed `
        -PackageInstalled $check.PackageInstalled `
        -CommandAvailable $check.CommandAvailable `
        -PathVerified $check.PathVerified `
        -Verified $check.Verified `
        -ExecutablePath $check.ExecutablePath `
        -DetectionMethod $after.Method `
        -Version $after.Version `
        -Message $check.Message
}

# ---------------------------------------------------------------------------
# Terminal-Icons installation and verification
# ---------------------------------------------------------------------------

function Get-TerminalIconsModule {
    [CmdletBinding()]
    param()

    $modules = @(
        Get-Module -ListAvailable -Name $script:ModuleName |
            Where-Object {
                try {
                    [version]$_.Version -ge $script:ModuleMinimumVersion
                }
                catch {
                    $false
                }
            } |
            Sort-Object -Property Version -Descending
    )

    return $modules | Select-Object -First 1
}

function Install-TerminalIconsModule {
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
    param()

    $module = Get-TerminalIconsModule

    if ($null -ne $module) {
        return Add-InstallationResult `
            -Name $script:ModuleName `
            -PackageId 'PowerShellGallery:Terminal-Icons' `
            -Status AlreadyInstalled `
            -PackageInstalled $null `
            -CommandAvailable $true `
            -PathVerified $true `
            -Verified $true `
            -ExecutablePath $module.ModuleBase `
            -DetectionMethod 'Get-Module -ListAvailable' `
            -Version ([string]$module.Version) `
            -Message "Terminal-Icons version $($module.Version) is available."
    }

    $target = "PowerShell module $($script:ModuleName)"

    if (-not $PSCmdlet.ShouldProcess($target, 'Install from PowerShell Gallery')) {
        return Add-InstallationResult `
            -Name $script:ModuleName `
            -PackageId 'PowerShellGallery:Terminal-Icons' `
            -Status WhatIf `
            -PackageInstalled $null `
            -CommandAvailable $false `
            -PathVerified $false `
            -Verified $false `
            -ExecutablePath $null `
            -DetectionMethod 'Get-Module -ListAvailable' `
            -Version $null `
            -Message 'Terminal-Icons installation was previewed or declined.'
    }

    try {
        if (-not (Get-Command -Name Install-Module -ErrorAction SilentlyContinue)) {
            throw 'Install-Module is not available in this PowerShell session.'
        }

        Install-Module `
            -Name $script:ModuleName `
            -Repository PSGallery `
            -Scope CurrentUser `
            -MinimumVersion $script:ModuleMinimumVersion `
            -Force `
            -ErrorAction Stop

        $module = Get-TerminalIconsModule

        if ($null -eq $module) {
            return Add-InstallationResult `
                -Name $script:ModuleName `
                -PackageId 'PowerShellGallery:Terminal-Icons' `
                -Status Failed `
                -PackageInstalled $null `
                -CommandAvailable $false `
                -PathVerified $false `
                -Verified $false `
                -ExecutablePath $null `
                -DetectionMethod 'Get-Module -ListAvailable' `
                -Version $null `
                -Message 'Install-Module completed, but Terminal-Icons could not be verified.'
        }

        return Add-InstallationResult `
            -Name $script:ModuleName `
            -PackageId 'PowerShellGallery:Terminal-Icons' `
            -Status Installed `
            -PackageInstalled $null `
            -CommandAvailable $true `
            -PathVerified $true `
            -Verified $true `
            -ExecutablePath $module.ModuleBase `
            -DetectionMethod 'Get-Module -ListAvailable' `
            -Version ([string]$module.Version) `
            -Message "Terminal-Icons version $($module.Version) was installed and verified."
    }
    catch {
        return Add-InstallationResult `
            -Name $script:ModuleName `
            -PackageId 'PowerShellGallery:Terminal-Icons' `
            -Status Failed `
            -PackageInstalled $null `
            -CommandAvailable $false `
            -PathVerified $false `
            -Verified $false `
            -ExecutablePath $null `
            -DetectionMethod 'PowerShellGet' `
            -Version $null `
            -Message $_.Exception.Message
    }
}

# ---------------------------------------------------------------------------
# Summary and exit-code calculation
# ---------------------------------------------------------------------------

function Write-InstallationSummary {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object[]]$Results
    )

    $installed = @(
        $Results | Where-Object { $_.Status -eq 'Installed' }
    )

    $alreadyInstalled = @(
        $Results | Where-Object { $_.Status -eq 'AlreadyInstalled' }
    )

    $preview = @(
        $Results | Where-Object { $_.Status -eq 'WhatIf' }
    )

    $failed = @(
        $Results | Where-Object { $_.Status -eq 'Failed' }
    )

    $unknown = @(
        $Results | Where-Object { $_.Status -eq 'Unknown' }
    )

    $unverified = @(
        $Results | Where-Object {
            $_.Status -in @('Installed', 'AlreadyInstalled') -and
            -not $_.Verified
        }
    )

    Write-Host ''
    Write-Host 'Developer Tool Installation Summary' -ForegroundColor Cyan
    Write-Host '===================================' -ForegroundColor Cyan
    Write-Host ("Total:             {0}" -f $Results.Count)
    Write-Host ("Installed:         {0}" -f $installed.Count)
    Write-Host ("Already installed: {0}" -f $alreadyInstalled.Count)
    Write-Host ("Previewed:         {0}" -f $preview.Count)
    Write-Host ("Failed:            {0}" -f $failed.Count)
    Write-Host ("Unknown:           {0}" -f $unknown.Count)
    Write-Host ("Unverified:        {0}" -f $unverified.Count)
    Write-Host ''

    foreach ($result in $Results) {
        $color = switch ($result.Status) {
            'Installed' {
                'Green'
            }
            'AlreadyInstalled' {
                if ($result.Verified) { 'Green' } else { 'Yellow' }
            }
            'WhatIf' {
                'Cyan'
            }
            'Failed' {
                'Red'
            }
            'Unknown' {
                'Yellow'
            }
            default {
                'Gray'
            }
        }

        $verification = if ($null -eq $result.Verified) {
            'N/A'
        }
        elseif ($result.Verified) {
            'Verified'
        }
        else {
            'Not verified'
        }

        Write-Host (
            '[{0,-16}] {1,-14} {2}' -f
            $result.Status,
            $verification,
            $result.Name
        ) -ForegroundColor $color

        if (-not [string]::IsNullOrWhiteSpace($result.Message)) {
            Write-Host ("                  {0}" -f $result.Message) `
                -ForegroundColor DarkGray
        }

        if (-not [string]::IsNullOrWhiteSpace($result.ExecutablePath)) {
            Write-Host ("                  Path: {0}" -f $result.ExecutablePath) `
                -ForegroundColor DarkGray
        }

        if (-not [string]::IsNullOrWhiteSpace($result.Version)) {
            Write-Host ("                  Version: {0}" -f $result.Version) `
                -ForegroundColor DarkGray
        }
    }

    Write-Host ''
}

function Get-SetupExitCode {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object[]]$Results
    )

    $hasFailureOrUnknown = @(
        $Results | Where-Object {
            $_.Status -in @('Failed', 'Unknown')
        }
    ).Count -gt 0

    if ($hasFailureOrUnknown) {
        return 1
    }

    $hasUnverifiedInstallation = @(
        $Results | Where-Object {
            $_.Status -in @('Installed', 'AlreadyInstalled') -and
            -not $_.Verified
        }
    ).Count -gt 0

    if ($hasUnverifiedInstallation) {
        return 2
    }

    return 0
}

# ---------------------------------------------------------------------------
# Main workflow
# ---------------------------------------------------------------------------

function Invoke-Setup {
    [CmdletBinding()]
    param()

    Test-SetupPlatform
    Update-ProcessPath

    Write-Host ''
    Write-Host 'pwsh-config developer tool setup' -ForegroundColor Cyan
    Write-Host '================================' -ForegroundColor Cyan
    Write-Host ("PowerShell: {0}" -f $PSVersionTable.PSVersion)
    Write-Host ("Computer:   {0}" -f $env:COMPUTERNAME)
    Write-Host ("Tools:      {0}" -f $script:Tools.Count)
    Write-Host ''

    $inventory = Initialize-WinGetPackageInventory

    if (-not $inventory.Available) {
        if ($WhatIfPreference) {
            Write-Warning (
                'WinGet package inventory is unavailable. WhatIf mode will preview package operations without installing anything. {0}' -f
                $inventory.Message
            )
        }
        else {
            Write-Warning (
                'Strict inventory policy: WinGet package installation will be skipped. {0}' -f
                $inventory.Message
            )
        }
    }

    $wingetAvailable = Test-WinGetAvailable

    if (-not $wingetAvailable) {
        Write-Warning 'winget.exe is not available. WinGet package installation cannot proceed.'
    }

    foreach ($tool in $script:Tools) {
        try {
            if (-not $wingetAvailable -and -not $WhatIfPreference) {
                $null = Add-InstallationResult `
                    -Name $tool.Name `
                    -PackageId $tool.PackageId `
                    -Status Failed `
                    -PackageInstalled $null `
                    -CommandAvailable $null `
                    -PathVerified $null `
                    -Verified $false `
                    -ExecutablePath $null `
                    -DetectionMethod 'WinGet CLI' `
                    -Version $null `
                    -Message 'winget.exe is not available.'

                continue
            }

            $null = Install-DeveloperTool `
                -Tool $tool `
                -InventoryAvailable ([bool]$inventory.Available)
        }
        catch {
            $null = Add-InstallationResult `
                -Name $tool.Name `
                -PackageId $tool.PackageId `
                -Status Failed `
                -PackageInstalled $null `
                -CommandAvailable $null `
                -PathVerified $null `
                -Verified $false `
                -ExecutablePath $null `
                -DetectionMethod 'Setup exception' `
                -Version $null `
                -Message $_.Exception.Message
        }
    }

    # Terminal-Icons is independent of WinGet package inventory.
    try {
        $null = Install-TerminalIconsModule
    }
    catch {
        $null = Add-InstallationResult `
            -Name $script:ModuleName `
            -PackageId 'PowerShellGallery:Terminal-Icons' `
            -Status Failed `
            -PackageInstalled $null `
            -CommandAvailable $false `
            -PathVerified $false `
            -Verified $false `
            -ExecutablePath $null `
            -DetectionMethod 'Setup exception' `
            -Version $null `
            -Message $_.Exception.Message
    }

    $results = @($script:InstallationResults)

    Write-InstallationSummary -Results $results

    $exitCode = Get-SetupExitCode -Results $results

    switch ($exitCode) {
        0 {
            if ($WhatIfPreference) {
                Write-Host 'Preview completed. No installation changes were made.' `
                    -ForegroundColor Cyan
            }
            else {
                Write-Host 'Setup completed successfully.' -ForegroundColor Green
            }
        }
        1 {
            Write-Warning 'Setup completed with one or more failed or unknown results.'
        }
        2 {
            Write-Warning 'Setup completed, but one or more installed tools could not be fully verified.'
        }
    }

    return $exitCode
}

# ---------------------------------------------------------------------------
# Entry point
# ---------------------------------------------------------------------------

$script:ExitCode = 1

try {
    $script:ExitCode = Invoke-Setup
}
catch {
    Write-Error -Message (
        'Setup terminated because of a fatal error: {0}' -f
        $_.Exception.Message
    )

    $script:ExitCode = 1
}

exit $script:ExitCode
