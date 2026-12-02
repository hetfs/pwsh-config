#Requires -Version 7.0

<#
.SYNOPSIS
    Installs essential Windows developer tools, Yazi, and Terminal-Icons.

.DESCRIPTION
    Installs 16 developer tools through WinGet and the Terminal-Icons
    PowerShell module through PowerShell Gallery.

    Features:
      - Windows platform validation
      - PowerShell 7.0+ requirement
      - Internet connectivity testing
      - WinGet prerequisite validation
      - Installed-package detection
      - Idempotent installation workflow
      - Executable and module verification
      - Process PATH refresh
      - Yazi YAZI_FILE_ONE configuration
      - Structured installation results
      - Installation summary
      - Supports -WhatIf and -Confirm

.NOTES
    Requires:
      - Windows
      - PowerShell 7.0+
      - WinGet
      - Internet connectivity when installation is required

    Terminal-Icons is installed for the current user.

    Yazi uses Git for Windows' usr\bin\file.exe for MIME detection.
    The script configures YAZI_FILE_ONE at the User environment level.

    This script does not install Chocolatey or Nerd Fonts.

.EXAMPLE
    .\setup.ps1

.EXAMPLE
    .\setup.ps1 -WhatIf

.EXAMPLE
    .\setup.ps1 -Confirm

.EXAMPLE
    .\setup.ps1 -Verbose
#>

[CmdletBinding(
    SupportsShouldProcess = $true,
    ConfirmImpact = 'Medium'
)]
param()

Set-StrictMode -Version Latest

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

# ============================================================
# Configuration
# ============================================================

$script:Tools = @(
    [PSCustomObject]@{
        Name        = 'gsudo'
        Command     = 'gsudo'
        PackageId   = 'gerardog.gsudo'
        Description = 'Elevation utility'
    }
    [PSCustomObject]@{
        Name        = 'Git'
        Command     = 'git'
        PackageId   = 'Git.Git'
        Description = 'Version control'
    }
    [PSCustomObject]@{
        Name        = 'Lazygit'
        Command     = 'lazygit'
        PackageId   = 'JesseDuffield.lazygit'
        Description = 'Terminal Git interface'
    }
    [PSCustomObject]@{
        Name        = 'Wget2'
        Command     = 'wget2'
        PackageId   = 'GNU.Wget2'
        Description = 'HTTP downloader'
    }
    [PSCustomObject]@{
        Name        = 'cURL'
        Command     = 'curl'
        PackageId   = 'cURL.cURL'
        Description = 'HTTP client'
    }
    [PSCustomObject]@{
        Name        = 'GNU Tar'
        Command     = 'tar'
        PackageId   = 'GnuWin32.Tar'
        Description = 'Archive utility'
    }
    [PSCustomObject]@{
        Name        = 'UnZip'
        Command     = 'unzip'
        PackageId   = 'GnuWin32.UnZip'
        Description = 'ZIP extraction utility'
    }
    [PSCustomObject]@{
        Name        = 'fzf'
        Command     = 'fzf'
        PackageId   = 'junegunn.fzf'
        Description = 'Fuzzy finder'
    }
    [PSCustomObject]@{
        Name        = 'bat'
        Command     = 'bat'
        PackageId   = 'sharkdp.bat'
        Description = 'Enhanced cat replacement'
    }
    [PSCustomObject]@{
        Name        = 'fd'
        Command     = 'fd'
        PackageId   = 'sharkdp.fd'
        Description = 'File finder'
    }
    [PSCustomObject]@{
        Name        = 'ripgrep'
        Command     = 'rg'
        PackageId   = 'BurntSushi.ripgrep.MSVC'
        Description = 'Fast text search'
    }
    [PSCustomObject]@{
        Name        = 'delta'
        Command     = 'delta'
        PackageId   = 'dandavison.delta'
        Description = 'Git diff viewer'
    }
    [PSCustomObject]@{
        Name        = 'eza'
        Command     = 'eza'
        PackageId   = 'eza-community.eza'
        Description = 'Modern directory listing'
    }
    [PSCustomObject]@{
        Name        = 'Yazi'
        Command     = 'yazi'
        PackageId   = 'sxyazi.yazi'
        Description = 'Terminal file manager'
    }
    [PSCustomObject]@{
        Name        = 'zoxide'
        Command     = 'zoxide'
        PackageId   = 'ajeetdsouza.zoxide'
        Description = 'Directory navigation'
    }
    [PSCustomObject]@{
        Name        = 'Starship'
        Command     = 'starship'
        PackageId   = 'Starship.Starship'
        Description = 'Cross-shell prompt'
    }
)

$script:InstallationResults =
    [System.Collections.Generic.List[object]]::new()

$script:ModuleName = 'Terminal-Icons'

$script:YaziFileOneName = 'Yazi MIME helper'

$script:WinGetAlreadyInstalledCodes = @(
    -1978335135  # APPINSTALLER_CLI_ERROR_PACKAGE_ALREADY_INSTALLED
    -1978334963  # APPINSTALLER_CLI_ERROR_INSTALL_ALREADY_INSTALLED
    -1978334962  # APPINSTALLER_CLI_ERROR_INSTALL_DOWNGRADE
)

$script:WinGetUpdateNotApplicableCode = -1978335189

# ============================================================
# Result Management
# ============================================================

function Add-InstallationResult {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name,

        [string]$PackageId,

        [string]$Command,

        [Parameter(Mandatory)]
        [ValidateSet(
            'Installed',
            'AlreadyInstalled',
            'Failed',
            'Skipped',
            'WhatIf'
        )]
        [string]$Status,

        [string]$Path,

        [string]$Message
    )

    $result = [PSCustomObject]@{
        Name      = $Name
        PackageId = $PackageId
        Command   = $Command
        Status    = $Status
        Path      = $Path
        Verified  = $false
        Message   = $Message
    }

    $script:InstallationResults.Add($result)

    return $result
}

function Get-InstallationResult {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    return $script:InstallationResults |
        Where-Object Name -EQ $Name |
        Select-Object -Last 1
}

# ============================================================
# Platform Validation
# ============================================================

function Test-SetupPlatform {
    [CmdletBinding()]
    param()

    Write-Host ''
    Write-Host 'Validating platform...' -ForegroundColor Cyan

    if (-not $IsWindows) {
        throw 'This setup script supports Windows only.'
    }

    if ($PSVersionTable.PSVersion.Major -lt 7) {
        throw 'PowerShell 7.0 or later is required.'
    }

    Write-Host 'Windows platform detected.' -ForegroundColor Green

    Write-Host (
        'PowerShell version: {0}' -f $PSVersionTable.PSVersion
    ) -ForegroundColor Green
}

# ============================================================
# Internet Connectivity
# ============================================================

function Test-InternetEndpoint {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [uri]$Uri,

        [ValidateRange(1, 120)]
        [int]$TimeoutSeconds = 15
    )

    try {
        $null = Invoke-WebRequest `
            -Uri $Uri `
            -Method Get `
            -TimeoutSec $TimeoutSeconds `
            -MaximumRedirection 5 `
            -ErrorAction Stop

        return [PSCustomObject]@{
            Success = $true
            Uri     = $Uri.AbsoluteUri
            Message = 'Connection successful.'
        }
    }
    catch {
        return [PSCustomObject]@{
            Success = $false
            Uri     = $Uri.AbsoluteUri
            Message = $_.Exception.Message
        }
    }
}

function Test-InternetConnection {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$EndpointName,

        [Parameter(Mandatory)]
        [uri]$Uri
    )

    Write-Host (
        'Testing internet connectivity: {0}...' -f $EndpointName
    ) -ForegroundColor Cyan

    $result = Test-InternetEndpoint -Uri $Uri

    if (-not $result.Success) {
        Write-Host (
            'Connection unavailable: {0}' -f $result.Message
        ) -ForegroundColor Red

        return $false
    }

    Write-Host (
        'Connection available: {0}' -f $EndpointName
    ) -ForegroundColor Green

    return $true
}

# ============================================================
# WinGet Discovery and Execution
# ============================================================

function Get-WinGetExecutable {
    [CmdletBinding()]
    param()

    $command = Get-Command `
        -Name 'winget.exe' `
        -CommandType Application `
        -ErrorAction SilentlyContinue

    if ($null -eq $command) {
        return $null
    }

    return $command.Source
}

function Invoke-WinGetCommand {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Executable,

        [Parameter(Mandatory)]
        [string[]]$Arguments
    )

    $preferenceVariable = Get-Variable `
        -Name PSNativeCommandUseErrorActionPreference `
        -ErrorAction SilentlyContinue

    $hadLocalPreference = (
        Test-Path Variable:PSNativeCommandUseErrorActionPreference
    )

    $previousPreference = $null

    if ($null -ne $preferenceVariable) {
        $previousPreference = $preferenceVariable.Value
    }

    try {
        $PSNativeCommandUseErrorActionPreference = $false

        $output = (
            & $Executable @Arguments 2>&1 |
                ForEach-Object { $_.ToString() }
        ) -join [Environment]::NewLine

        $exitCode = $LASTEXITCODE

        return [PSCustomObject]@{
            ExitCode = $exitCode
            Output   = $output
        }
    }
    finally {
        if ($hadLocalPreference) {
            $PSNativeCommandUseErrorActionPreference =
                $previousPreference
        }
        else {
            Remove-Variable `
                -Name PSNativeCommandUseErrorActionPreference `
                -Scope Local `
                -ErrorAction SilentlyContinue
        }
    }
}

# ============================================================
# WinGet Package State
# ============================================================

function Get-WinGetPackageState {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Executable,

        [Parameter(Mandatory)]
        [string]$PackageId
    )

    $arguments = @(
        'list'
        '--id'
        $PackageId
        '--exact'
        '--source'
        'winget'
        '--disable-interactivity'
    )

    $result = Invoke-WinGetCommand `
        -Executable $Executable `
        -Arguments $arguments

    $escapedId = [regex]::Escape($PackageId)

    $isInstalled = $result.Output -match (
        '(?i)(?<![\w.]){0}(?![\w.])' -f $escapedId
    )

    return [PSCustomObject]@{
        Known     = ($result.ExitCode -eq 0)
        Installed = [bool]$isInstalled
        ExitCode  = $result.ExitCode
        Output    = $result.Output
    }
}

# ============================================================
# Executable Discovery
# ============================================================

function Get-ExecutableCandidates {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Command
    )

    $candidates = [System.Collections.Generic.List[string]]::new()

    if ($Command -eq 'unzip') {
        $directories = @(
            (Join-Path $env:ProgramFiles 'GnuWin32\bin')
            (Join-Path ${env:ProgramFiles(x86)} 'GnuWin32\bin')
            (Join-Path $env:LOCALAPPDATA 'Programs\GnuWin32\bin')
        )

        foreach ($directory in $directories) {
            if ([string]::IsNullOrWhiteSpace($directory)) {
                continue
            }

            $candidate = Join-Path $directory 'unzip.exe'

            if (-not $candidates.Contains($candidate)) {
                $candidates.Add($candidate)
            }
        }
    }

    return $candidates
}

function Find-DeveloperTool {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Command
    )

    foreach ($candidate in (Get-ExecutableCandidates -Command $Command)) {
        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            return [PSCustomObject]@{
                Name = $Command
                Path = $candidate
            }
        }
    }

    $application = Get-Command `
        -Name $Command `
        -CommandType Application `
        -All `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    if ($null -eq $application) {
        return $null
    }

    return [PSCustomObject]@{
        Name = $Command
        Path = $application.Source
    }
}

# ============================================================
# Process PATH Management
# ============================================================

function Update-ProcessPath {
    [CmdletBinding()]
    param()

    $pathSources = @(
        $env:Path
        [Environment]::GetEnvironmentVariable('Path', 'Machine')
        [Environment]::GetEnvironmentVariable('Path', 'User')
    )

    $uniquePaths = [System.Collections.Generic.List[string]]::new()
    $seenPaths = [System.Collections.Generic.HashSet[string]]::new(
        [StringComparer]::OrdinalIgnoreCase
    )

    foreach ($source in $pathSources) {
        if ([string]::IsNullOrWhiteSpace($source)) {
            continue
        }

        foreach ($entry in ($source -split ';')) {
            $path = $entry.Trim().Trim('"')

            if ([string]::IsNullOrWhiteSpace($path)) {
                continue
            }

            $path = [Environment]::ExpandEnvironmentVariables($path)

            if ($seenPaths.Add($path)) {
                $uniquePaths.Add($path)
            }
        }
    }

    $env:Path = $uniquePaths -join ';'

    Write-Verbose 'Current process PATH refreshed.'
}

# ============================================================
# Developer Tool Installation
# ============================================================

function Install-DeveloperTools {
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)]
        [string]$WinGetExecutable
    )

    Write-Host ''
    Write-Host 'Installing developer tools...' -ForegroundColor Cyan

    foreach ($tool in $script:Tools) {
        Write-Host ''
        Write-Host (
            'Checking {0} ({1})...' -f $tool.Name, $tool.PackageId
        ) -ForegroundColor Cyan

        try {
            $packageState = Get-WinGetPackageState `
                -Executable $WinGetExecutable `
                -PackageId $tool.PackageId

            if ($packageState.Installed) {
                Add-InstallationResult `
                    -Name $tool.Name `
                    -PackageId $tool.PackageId `
                    -Command $tool.Command `
                    -Status AlreadyInstalled `
                    -Message 'WinGet reports that this package is installed.' |
                    Out-Null

                Write-Host (
                    '{0} is already installed.' -f $tool.Name
                ) -ForegroundColor Green

                continue
            }

            $action = 'Install {0} through WinGet' -f $tool.Name

            if (-not $PSCmdlet.ShouldProcess($tool.PackageId, $action)) {
                $status = if ($WhatIfPreference) {
                    'WhatIf'
                }
                else {
                    'Skipped'
                }

                Add-InstallationResult `
                    -Name $tool.Name `
                    -PackageId $tool.PackageId `
                    -Command $tool.Command `
                    -Status $status `
                    -Message 'Installation was not performed.' |
                    Out-Null

                continue
            }

            $arguments = @(
                'install'
                '--id'
                $tool.PackageId
                '--exact'
                '--source'
                'winget'
                '--silent'
                '--accept-package-agreements'
                '--accept-source-agreements'
                '--disable-interactivity'
            )

            Write-Host (
                'Installing {0}...' -f $tool.Name
            ) -ForegroundColor Yellow

            $installResult = Invoke-WinGetCommand `
                -Executable $WinGetExecutable `
                -Arguments $arguments

            if ($installResult.ExitCode -eq 0) {
                Add-InstallationResult `
                    -Name $tool.Name `
                    -PackageId $tool.PackageId `
                    -Command $tool.Command `
                    -Status Installed `
                    -Message 'WinGet completed the installation.' |
                    Out-Null

                Write-Host (
                    '{0} installation completed.' -f $tool.Name
                ) -ForegroundColor Green

                continue
            }

            $updatedState = Get-WinGetPackageState `
                -Executable $WinGetExecutable `
                -PackageId $tool.PackageId

            if (
                $updatedState.Installed -and
                (
                    $installResult.ExitCode -in
                    $script:WinGetAlreadyInstalledCodes -or
                    $installResult.ExitCode -eq
                    $script:WinGetUpdateNotApplicableCode
                )
            ) {
                Add-InstallationResult `
                    -Name $tool.Name `
                    -PackageId $tool.PackageId `
                    -Command $tool.Command `
                    -Status AlreadyInstalled `
                    -Message (
                        'WinGet confirmed the package is installed. ' +
                        'Return code: {0}.' -f $installResult.ExitCode
                    ) |
                    Out-Null

                Write-Host (
                    '{0} is already installed.' -f $tool.Name
                ) -ForegroundColor Green

                continue
            }

            $message = (
                'WinGet installation failed with exit code {0}. {1}' -f
                $installResult.ExitCode,
                $installResult.Output
            )

            Add-InstallationResult `
                -Name $tool.Name `
                -PackageId $tool.PackageId `
                -Command $tool.Command `
                -Status Failed `
                -Message $message |
                Out-Null

            Write-Host (
                'Installation failed: {0}' -f $tool.Name
            ) -ForegroundColor Red

            Write-Verbose $installResult.Output
        }
        catch {
            Add-InstallationResult `
                -Name $tool.Name `
                -PackageId $tool.PackageId `
                -Command $tool.Command `
                -Status Failed `
                -Message $_.Exception.Message |
                Out-Null

            Write-Host (
                'Error installing {0}: {1}' -f
                $tool.Name,
                $_.Exception.Message
            ) -ForegroundColor Red
        }
    }
}

# ============================================================
# Yazi Windows MIME Detection
# ============================================================

function Find-GitFileOne {
    [CmdletBinding()]
    param()

    $candidatePaths = [System.Collections.Generic.List[string]]::new()

    $gitApplications = Get-Command `
        -Name 'git.exe' `
        -CommandType Application `
        -All `
        -ErrorAction SilentlyContinue

    foreach ($gitApplication in $gitApplications) {
        $directory = Split-Path -Path $gitApplication.Source -Parent

        # Git is commonly located in Git\cmd or Git\bin.
        # Walk upward to locate Git\usr\bin\file.exe.
        for ($level = 0; $level -lt 4; $level++) {
            if ([string]::IsNullOrWhiteSpace($directory)) {
                break
            }

            $candidate = Join-Path $directory 'usr\bin\file.exe'

            if (-not $candidatePaths.Contains($candidate)) {
                $candidatePaths.Add($candidate)
            }

            $directory = Split-Path -Path $directory -Parent
        }
    }

    $knownPaths = @(
        (Join-Path $env:ProgramFiles 'Git\usr\bin\file.exe')
        (Join-Path ${env:ProgramFiles(x86)} 'Git\usr\bin\file.exe')
        (Join-Path $env:LOCALAPPDATA 'Programs\Git\usr\bin\file.exe')
    )

    foreach ($path in $knownPaths) {
        if (
            -not [string]::IsNullOrWhiteSpace($path) -and
            -not $candidatePaths.Contains($path)
        ) {
            $candidatePaths.Add($path)
        }
    }

    foreach ($candidate in $candidatePaths) {
        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            return $candidate
        }
    }

    return $null
}

function Configure-YaziFileOne {
    [CmdletBinding(SupportsShouldProcess)]
    param()

    Write-Host ''
    Write-Host 'Configuring Yazi MIME detection...' -ForegroundColor Cyan

    $fileOnePath = Find-GitFileOne

    if ([string]::IsNullOrWhiteSpace($fileOnePath)) {
        Add-InstallationResult `
            -Name $script:YaziFileOneName `
            -PackageId 'Git for Windows' `
            -Command 'file.exe' `
            -Status Failed `
            -Message (
                'Could not locate Git usr\bin\file.exe. ' +
                'Set YAZI_FILE_ONE manually to its full path.'
            ) |
            Out-Null

        Write-Host (
            'Could not locate Git usr\bin\file.exe.'
        ) -ForegroundColor Red

        return
    }

    $currentUserValue = [Environment]::GetEnvironmentVariable(
        'YAZI_FILE_ONE',
        'User'
    )

    if (
        [string]::Equals(
            $currentUserValue,
            $fileOnePath,
            [StringComparison]::OrdinalIgnoreCase
        )
    ) {
        $env:YAZI_FILE_ONE = $fileOnePath

        Add-InstallationResult `
            -Name $script:YaziFileOneName `
            -PackageId 'Git for Windows' `
            -Command 'file.exe' `
            -Status AlreadyInstalled `
            -Path $fileOnePath `
            -Message 'YAZI_FILE_ONE is already configured.' |
            Out-Null

        Write-Host (
            'YAZI_FILE_ONE is already configured: {0}' -f $fileOnePath
        ) -ForegroundColor Green

        return
    }

    $action = 'Set the User environment variable YAZI_FILE_ONE'

    if (-not $PSCmdlet.ShouldProcess($fileOnePath, $action)) {
        $status = if ($WhatIfPreference) {
            'WhatIf'
        }
        else {
            'Skipped'
        }

        Add-InstallationResult `
            -Name $script:YaziFileOneName `
            -PackageId 'Git for Windows' `
            -Command 'file.exe' `
            -Status $status `
            -Path $fileOnePath `
            -Message 'YAZI_FILE_ONE was not changed.' |
            Out-Null

        return
    }

    try {
        [Environment]::SetEnvironmentVariable(
            'YAZI_FILE_ONE',
            $fileOnePath,
            'User'
        )

        # Make it available in the current PowerShell process too.
        $env:YAZI_FILE_ONE = $fileOnePath

        Add-InstallationResult `
            -Name $script:YaziFileOneName `
            -PackageId 'Git for Windows' `
            -Command 'file.exe' `
            -Status Installed `
            -Path $fileOnePath `
            -Message 'User environment variable configured.' |
            Out-Null

        Write-Host (
            'Configured YAZI_FILE_ONE: {0}' -f $fileOnePath
        ) -ForegroundColor Green
    }
    catch {
        Add-InstallationResult `
            -Name $script:YaziFileOneName `
            -PackageId 'Git for Windows' `
            -Command 'file.exe' `
            -Status Failed `
            -Path $fileOnePath `
            -Message $_.Exception.Message |
            Out-Null

        Write-Host (
            'Could not configure YAZI_FILE_ONE: {0}' -f
            $_.Exception.Message
        ) -ForegroundColor Red
    }
}

# ============================================================
# Terminal-Icons
# ============================================================

function Test-TerminalIconsInstalled {
    [CmdletBinding()]
    param()

    $module = Get-Module `
        -ListAvailable `
        -Name $script:ModuleName |
        Select-Object -First 1

    return ($null -ne $module)
}

function Install-TerminalIcons {
    [CmdletBinding(SupportsShouldProcess)]
    param()

    Write-Host ''
    Write-Host 'Checking Terminal-Icons...' -ForegroundColor Cyan

    if (Test-TerminalIconsInstalled) {
        Add-InstallationResult `
            -Name $script:ModuleName `
            -PackageId 'PSGallery:Terminal-Icons' `
            -Command 'Terminal-Icons' `
            -Status AlreadyInstalled `
            -Message 'PowerShell module is already available.' |
            Out-Null

        Write-Host 'Terminal-Icons is already installed.' -ForegroundColor Green

        return
    }

    $action = 'Install Terminal-Icons from PowerShell Gallery'

    if (-not $PSCmdlet.ShouldProcess($script:ModuleName, $action)) {
        $status = if ($WhatIfPreference) {
            'WhatIf'
        }
        else {
            'Skipped'
        }

        Add-InstallationResult `
            -Name $script:ModuleName `
            -PackageId 'PSGallery:Terminal-Icons' `
            -Command 'Terminal-Icons' `
            -Status $status `
            -Message 'Module installation was not performed.' |
            Out-Null

        return
    }

    try {
        if (
            -not (
                Test-InternetConnection `
                    -EndpointName 'PowerShell Gallery' `
                    -Uri ([uri]'https://www.powershellgallery.com/api/v2/')
            )
        ) {
            throw 'PowerShell Gallery is unreachable.'
        }

        $repository = Get-PSRepository `
            -Name PSGallery `
            -ErrorAction SilentlyContinue

        if ($null -eq $repository) {
            if (
                $PSCmdlet.ShouldProcess(
                    'PSGallery',
                    'Register the default PowerShell Gallery repository'
                )
            ) {
                Register-PSRepository -Default -ErrorAction Stop
            }
            else {
                Add-InstallationResult `
                    -Name $script:ModuleName `
                    -PackageId 'PSGallery:Terminal-Icons' `
                    -Command 'Terminal-Icons' `
                    -Status Skipped `
                    -Message 'PSGallery registration was not performed.' |
                    Out-Null

                return
            }
        }

        Write-Host 'Installing Terminal-Icons...' -ForegroundColor Yellow

        Install-Module `
            -Name $script:ModuleName `
            -Repository PSGallery `
            -Scope CurrentUser `
            -Force `
            -AllowClobber `
            -Confirm:$false `
            -ErrorAction Stop

        if (-not (Test-TerminalIconsInstalled)) {
            throw 'Terminal-Icons installation could not be verified.'
        }

        Add-InstallationResult `
            -Name $script:ModuleName `
            -PackageId 'PSGallery:Terminal-Icons' `
            -Command 'Terminal-Icons' `
            -Status Installed `
            -Message 'PowerShell module installed and verified.' |
            Out-Null

        Write-Host 'Terminal-Icons installed successfully.' -ForegroundColor Green
    }
    catch {
        Add-InstallationResult `
            -Name $script:ModuleName `
            -PackageId 'PSGallery:Terminal-Icons' `
            -Command 'Terminal-Icons' `
            -Status Failed `
            -Message $_.Exception.Message |
            Out-Null

        Write-Host (
            'Terminal-Icons installation failed: {0}' -f
            $_.Exception.Message
        ) -ForegroundColor Red
    }
}

# ============================================================
# Installation Verification
# ============================================================

function Test-DeveloperTools {
    [CmdletBinding()]
    param()

    Write-Host ''
    Write-Host 'Verifying developer tools...' -ForegroundColor Cyan

    foreach ($tool in $script:Tools) {
        $result = Get-InstallationResult -Name $tool.Name

        if ($null -eq $result) {
            continue
        }

        if ($result.Status -in @('WhatIf', 'Skipped', 'Failed')) {
            continue
        }

        $executable = Find-DeveloperTool -Command $tool.Command

        if ($null -eq $executable) {
            $result.Status = 'Failed'
            $result.Verified = $false
            $result.Message = (
                'The package is installed or installation completed, ' +
                'but executable "{0}" could not be found.' -f
                $tool.Command
            )

            Write-Host (
                'Verification failed: {0} ({1})' -f
                $tool.Name,
                $tool.Command
            ) -ForegroundColor Red

            continue
        }

        $result.Path = $executable.Path
        $result.Verified = $true

        Write-Host (
            'Verified {0}: {1}' -f $tool.Name, $executable.Path
        ) -ForegroundColor Green
    }

    $moduleResult = Get-InstallationResult -Name $script:ModuleName

    if (
        $null -ne $moduleResult -and
        $moduleResult.Status -notin @('WhatIf', 'Skipped', 'Failed')
    ) {
        if (Test-TerminalIconsInstalled) {
            $moduleResult.Verified = $true

            Write-Host (
                'Verified PowerShell module: {0}' -f
                $script:ModuleName
            ) -ForegroundColor Green
        }
        else {
            $moduleResult.Status = 'Failed'
            $moduleResult.Verified = $false
            $moduleResult.Message = (
                'Terminal-Icons could not be found after installation.'
            )

            Write-Host (
                'Verification failed: {0}' -f $script:ModuleName
            ) -ForegroundColor Red
        }
    }
}

# ============================================================
# Installation Summary
# ============================================================

function Show-InstallationSummary {
    [CmdletBinding()]
    param()

    Write-Host ''
    Write-Host ('=' * 70) -ForegroundColor Cyan
    Write-Host ' Installation Summary' -ForegroundColor Cyan
    Write-Host ('=' * 70) -ForegroundColor Cyan

    if ($script:InstallationResults.Count -eq 0) {
        Write-Host 'No installation results were recorded.'
        return
    }

    $script:InstallationResults |
        Select-Object Name, Status, Verified, Message |
        Format-Table -AutoSize -Wrap |
        Out-Host

    $counts = [PSCustomObject]@{
        Installed = @(
            $script:InstallationResults |
                Where-Object Status -EQ 'Installed'
        ).Count

        AlreadyInstalled = @(
            $script:InstallationResults |
                Where-Object Status -EQ 'AlreadyInstalled'
        ).Count

        Failed = @(
            $script:InstallationResults |
                Where-Object Status -EQ 'Failed'
        ).Count

        Skipped = @(
            $script:InstallationResults |
                Where-Object Status -EQ 'Skipped'
        ).Count

        WhatIf = @(
            $script:InstallationResults |
                Where-Object Status -EQ 'WhatIf'
        ).Count
    }

    Write-Host ''
    Write-Host 'Results:' -ForegroundColor Cyan

    Write-Host (
        '  Installed:         {0}' -f $counts.Installed
    ) -ForegroundColor Green

    Write-Host (
        '  Already installed: {0}' -f $counts.AlreadyInstalled
    ) -ForegroundColor Green

    Write-Host (
        '  Failed:            {0}' -f $counts.Failed
    ) -ForegroundColor Red

    Write-Host (
        '  Skipped:           {0}' -f $counts.Skipped
    ) -ForegroundColor Yellow

    Write-Host (
        '  WhatIf:            {0}' -f $counts.WhatIf
    ) -ForegroundColor Cyan

    Write-Host ('=' * 70) -ForegroundColor Cyan
}

# ============================================================
# Main
# ============================================================

try {
    Write-Host ''
    Write-Host ('=' * 70) -ForegroundColor Cyan
    Write-Host ' Windows Developer Tools Setup' -ForegroundColor Cyan
    Write-Host ' https://github.com/hetfs/pwsh-config' `
        -ForegroundColor DarkGray
    Write-Host ('=' * 70) -ForegroundColor Cyan

    # --------------------------------------------------------
    # Validate platform
    # --------------------------------------------------------

    Test-SetupPlatform

    # --------------------------------------------------------
    # Verify WinGet
    # --------------------------------------------------------

    Write-Host ''
    Write-Host 'Checking WinGet...' -ForegroundColor Cyan

    $wingetExecutable = Get-WinGetExecutable

    if ([string]::IsNullOrWhiteSpace($wingetExecutable)) {
        throw (
            'WinGet was not found. Install or repair App Installer ' +
            'before running this script.'
        )
    }

    Write-Host (
        'WinGet found: {0}' -f $wingetExecutable
    ) -ForegroundColor Green

    # --------------------------------------------------------
    # Check Microsoft connectivity
    # --------------------------------------------------------

    Write-Host ''
    Write-Host 'Testing internet connectivity...' -ForegroundColor Cyan

    if (
        -not (
            Test-InternetConnection `
                -EndpointName 'Microsoft' `
                -Uri ([uri]'https://www.microsoft.com/')
        )
    ) {
        throw 'Internet connectivity to Microsoft could not be verified.'
    }

    # --------------------------------------------------------
    # Install developer tools
    # --------------------------------------------------------

    Install-DeveloperTools -WinGetExecutable $wingetExecutable

    # --------------------------------------------------------
    # Refresh PATH after installation actions
    # --------------------------------------------------------

    $hasInstallationActions = @(
        $script:InstallationResults |
            Where-Object Status -EQ 'Installed'
    ).Count -gt 0

    if ($hasInstallationActions -and -not $WhatIfPreference) {
        Update-ProcessPath
    }

    # --------------------------------------------------------
    # Verify developer tools
    # --------------------------------------------------------

    Test-DeveloperTools

    # --------------------------------------------------------
    # Configure Yazi MIME detection
    # --------------------------------------------------------

    Configure-YaziFileOne

    # --------------------------------------------------------
    # Install Terminal-Icons
    # --------------------------------------------------------

    Install-TerminalIcons

    # --------------------------------------------------------
    # Show final results
    # --------------------------------------------------------

    Show-InstallationSummary

    # --------------------------------------------------------
    # Report failures
    # --------------------------------------------------------

    $failedResults = @(
        $script:InstallationResults |
            Where-Object Status -EQ 'Failed'
    )

    if ($failedResults.Count -gt 0) {
        throw (
            'Setup completed with {0} failure(s).' -f
            $failedResults.Count
        )
    }

    if ($WhatIfPreference) {
        Write-Host ''
        Write-Host (
            'Preview completed. No installation actions were performed.'
        ) -ForegroundColor Cyan
    }
    else {
        Write-Host ''
        Write-Host (
            'Developer tools setup completed successfully.'
        ) -ForegroundColor Green
    }
}
catch {
    Write-Host ''
    Write-Host (
        'Setup error: {0}' -f $_.Exception.Message
    ) -ForegroundColor Red

    throw
}
