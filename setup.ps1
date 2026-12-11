#Requires -Version 7.0
#Requires -PSEdition Core

<#
.SYNOPSIS
    Installs essential Windows developer tools and Terminal-Icons.

.DESCRIPTION
    Installs 15 developer tools through WinGet and the Terminal-Icons
    PowerShell module through PowerShell Gallery.

    Features:
      - Windows and PowerShell prerequisite validation
      - WinGet operational validation
      - Structured WinGet package inventory
      - Explicit unknown package state
      - Idempotent installation workflow
      - Independent package and executable verification
      - Expected installation-location verification
      - Process PATH refresh
      - Structured installation results
      - Installation summary
      - Supports -WhatIf and -Confirm

    Package inventory and executable availability are independent.
    Executable availability does not establish package provenance.
    Path verification establishes location only, not package ownership.

    Microsoft.WinGet.Client is required for reliable package inventory
    during an actual installation. The script does not install this
    module automatically.

    WhatIf previews do not require Microsoft.WinGet.Client.

    This script does not install Yazi or configure Yazi-related
    environment variables.

.NOTES
    Requirements:
      - Windows
      - PowerShell 7.0+
      - WinGet
      - Microsoft.WinGet.Client for actual package-state detection
      - Internet connectivity when installation is required

    Terminal-Icons is installed for the current user.
    The module is not imported into the current PowerShell session.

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
# 00. Configuration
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

$script:ModuleName = 'Terminal-Icons'

$script:InstallationResults =
    [System.Collections.Generic.List[object]]::new()

$script:PackageInventoryMethod = 'Unavailable'

# ============================================================
# 01. Result Management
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
            'Unknown',
            'WhatIf'
        )]
        [string]$Status,

        [Nullable[bool]]$PackageInstalled,

        [bool]$CommandAvailable = $false,

        [bool]$ModuleAvailable = $false,

        [bool]$PathVerified = $false,

        [bool]$Verified = $false,

        [string]$Path,

        [string]$DetectionMethod,

        [string]$Message
    )

    $result = [PSCustomObject]@{
        Name             = $Name
        PackageId        = $PackageId
        PackageInstalled = $PackageInstalled
        Command          = $Command
        CommandAvailable = $CommandAvailable
        ModuleAvailable  = $ModuleAvailable
        PathVerified     = $PathVerified
        Verified         = $Verified
        Status           = $Status
        Path             = $Path
        DetectionMethod  = $DetectionMethod
        Message          = $Message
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
# 02. Platform Validation
# ============================================================

function Test-SetupPlatform {
    [CmdletBinding()]
    param()

    Write-Host ''
    Write-Host 'Validating platform...' -ForegroundColor Cyan

    if (-not $IsWindows) {
        throw 'This setup script supports Windows only.'
    }

    if ($PSVersionTable.PSVersion -lt [version]'7.0') {
        throw 'PowerShell 7.0 or later is required.'
    }

    Write-Host 'Windows platform detected.' -ForegroundColor Green

    Write-Host (
        'PowerShell version: {0}' -f $PSVersionTable.PSVersion
    ) -ForegroundColor Green
}

# ============================================================
# 03. Native Command Execution
# ============================================================

function Invoke-WinGetCommand {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Executable,

        [Parameter(Mandatory)]
        [string[]]$Arguments
    )

    $nativePreference = Get-Variable `
        -Name PSNativeCommandUseErrorActionPreference `
        -ErrorAction SilentlyContinue

    $localPreference = Get-Variable `
        -Name PSNativeCommandUseErrorActionPreference `
        -Scope Local `
        -ErrorAction SilentlyContinue

    $hadLocalPreference = $null -ne $localPreference

    $previousPreference = if ($null -ne $nativePreference) {
        $nativePreference.Value
    }
    else {
        $null
    }

    try {
        $PSNativeCommandUseErrorActionPreference = $false

        $outputItems = @(& $Executable @Arguments 2>&1)

        # Capture immediately. Another native invocation would
        # overwrite LASTEXITCODE.
        $exitCode = $LASTEXITCODE

        $output = (
            $outputItems |
                ForEach-Object { $_.ToString() }
        ) -join [Environment]::NewLine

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
                -ErrorAction SilentlyContinue `
                -WhatIf:$false `
                -Confirm:$false
        }
    }
}

# ============================================================
# 04. WinGet Discovery and Validation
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

    if (-not [string]::IsNullOrWhiteSpace($command.Source)) {
        return $command.Source
    }

    return $command.Definition
}

function Test-WinGetOperational {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Executable
    )

    $result = Invoke-WinGetCommand `
        -Executable $Executable `
        -Arguments @('--version')

    if ($result.ExitCode -ne 0) {
        throw (
            (
                'WinGet was found but could not execute successfully. ' +
                'Exit code: {0}. {1}'
            ) -f $result.ExitCode, $result.Output
        )
    }

    if ([string]::IsNullOrWhiteSpace($result.Output)) {
        throw 'WinGet returned an empty version response.'
    }

    Write-Host (
        'WinGet version: {0}' -f $result.Output.Trim()
    ) -ForegroundColor Green
}

# ============================================================
# 05. Structured Package Inventory
# ============================================================

function Initialize-WinGetPackageInventory {
    [CmdletBinding()]
    param()

    $command = Get-Command `
        -Name 'Get-WinGetPackage' `
        -CommandType Cmdlet, Function `
        -ErrorAction SilentlyContinue

    if ($null -eq $command) {
        try {
            Import-Module `
                -Name Microsoft.WinGet.Client `
                -ErrorAction Stop

            $command = Get-Command `
                -Name 'Get-WinGetPackage' `
                -CommandType Cmdlet, Function `
                -ErrorAction SilentlyContinue
        }
        catch {
            Write-Verbose (
                'Microsoft.WinGet.Client is unavailable: {0}' -f
                $_.Exception.Message
            )
        }
    }

    if ($null -eq $command) {
        $script:PackageInventoryMethod = 'Unavailable'

        Write-Warning (
            'Structured WinGet package inventory is unavailable. ' +
            'Package states cannot be established. Install or repair ' +
            'Microsoft.WinGet.Client before running an actual installation.'
        )

        return $false
    }

    $script:PackageInventoryMethod = 'Microsoft.WinGet.Client'

    Write-Host (
        'Package inventory: Microsoft.WinGet.Client'
    ) -ForegroundColor Green

    return $true
}

function Get-WinGetPackageState {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$PackageId
    )

    if ($script:PackageInventoryMethod -ne 'Microsoft.WinGet.Client') {
        return [PSCustomObject]@{
            State     = 'Unknown'
            Known     = $false
            Installed = $null
            PackageId = $PackageId
            Method    = 'Unavailable'
            Message   = 'Structured package inventory is unavailable.'
        }
    }

    try {
        $packages = @(
            Get-WinGetPackage `
                -Id $PackageId `
                -MatchOption Equals `
                -ErrorAction Stop
        )

        $matchingPackages = @(
            foreach ($package in $packages) {
                $idProperty = $package.PSObject.Properties['Id']

                if ($null -eq $idProperty) {
                    $idProperty = $package.PSObject.Properties['PackageIdentifier']
                }

                if ($null -eq $idProperty) {
                    throw (
                        'WinGet package inventory returned an object ' +
                        'without an identifiable package ID.'
                    )
                }

                if (
                    [string]::Equals(
                        [string]$idProperty.Value,
                        $PackageId,
                        [StringComparison]::OrdinalIgnoreCase
                    )
                ) {
                    $package
                }
            }
        )

        $installed = $matchingPackages.Count -gt 0

        return [PSCustomObject]@{
            State     = if ($installed) { 'Installed' } else { 'NotInstalled' }
            Known     = $true
            Installed = $installed
            PackageId = $PackageId
            Method    = 'Microsoft.WinGet.Client'
            Message   = if ($installed) {
                'Exact package identifier found in package inventory.'
            }
            else {
                'Exact package identifier not found in package inventory.'
            }
        }
    }
    catch {
        return [PSCustomObject]@{
            State     = 'Unknown'
            Known     = $false
            Installed = $null
            PackageId = $PackageId
            Method    = 'Microsoft.WinGet.Client'
            Message   = $_.Exception.Message
        }
    }
}

# ============================================================
# 06. Executable Discovery
# ============================================================

function Get-ExecutableCandidates {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Command
    )

    $candidates = [System.Collections.Generic.List[string]]::new()

    if ($Command -eq 'unzip') {
        $directories = [System.Collections.Generic.List[string]]::new()

        if (-not [string]::IsNullOrWhiteSpace($env:ProgramFiles)) {
            $directories.Add(
                (Join-Path $env:ProgramFiles 'GnuWin32\bin')
            )
        }

        if (-not [string]::IsNullOrWhiteSpace(${env:ProgramFiles(x86)})) {
            $directories.Add(
                (Join-Path ${env:ProgramFiles(x86)} 'GnuWin32\bin')
            )
        }

        if (-not [string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
            $directories.Add(
                (Join-Path $env:LOCALAPPDATA 'Programs\GnuWin32\bin')
            )
        }

        foreach ($directory in $directories) {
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
        [ValidateNotNullOrEmpty()]
        [string]$Command
    )

    foreach ($candidate in (Get-ExecutableCandidates -Command $Command)) {
        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            return [PSCustomObject]@{
                Name = $Command
                Path = (Get-Item -LiteralPath $candidate).FullName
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

    $path = if (-not [string]::IsNullOrWhiteSpace($application.Source)) {
        $application.Source
    }
    else {
        $application.Definition
    }

    return [PSCustomObject]@{
        Name = $Command
        Path = $path
    }
}

# ============================================================
# 07. Installation Location Verification
# ============================================================

function Get-ExpectedInstallationRoots {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$PackageId
    )

    $roots = [System.Collections.Generic.List[string]]::new()

    if (-not [string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
        $roots.Add(
            (Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Links')
        )

        $roots.Add(
            (Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Packages')
        )

        $roots.Add(
            (Join-Path $env:LOCALAPPDATA 'Programs')
        )
    }

    if (-not [string]::IsNullOrWhiteSpace($env:ProgramFiles)) {
        $roots.Add(
            (Join-Path $env:ProgramFiles 'WinGet\Links')
        )

        $roots.Add(
            (Join-Path $env:ProgramFiles 'WinGet\Packages')
        )
    }

    # Known traditional installation locations.
    if ($PackageId -eq 'Git.Git') {
        if (-not [string]::IsNullOrWhiteSpace($env:ProgramFiles)) {
            $roots.Add(
                (Join-Path $env:ProgramFiles 'Git')
            )
        }

        if (-not [string]::IsNullOrWhiteSpace(${env:ProgramFiles(x86)})) {
            $roots.Add(
                (Join-Path ${env:ProgramFiles(x86)} 'Git')
            )
        }
    }

    if ($PackageId -in @('GnuWin32.Tar', 'GnuWin32.UnZip')) {
        if (-not [string]::IsNullOrWhiteSpace($env:ProgramFiles)) {
            $roots.Add(
                (Join-Path $env:ProgramFiles 'GnuWin32')
            )
        }

        if (-not [string]::IsNullOrWhiteSpace(${env:ProgramFiles(x86)})) {
            $roots.Add(
                (Join-Path ${env:ProgramFiles(x86)} 'GnuWin32')
            )
        }
    }

    $normalizedRoots = [System.Collections.Generic.List[string]]::new()

    foreach ($root in $roots) {
        if ([string]::IsNullOrWhiteSpace($root)) {
            continue
        }

        try {
            $normalized = [System.IO.Path]::GetFullPath($root).
                TrimEnd('\') + '\'

            if (-not $normalizedRoots.Contains($normalized)) {
                $normalizedRoots.Add($normalized)
            }
        }
        catch {
            Write-Verbose (
                'Could not normalize installation root {0}: {1}' -f
                $root,
                $_.Exception.Message
            )
        }
    }

    return $normalizedRoots
}

function Test-DeveloperToolPath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$PackageId
    )

    try {
        $fullPath = [System.IO.Path]::GetFullPath($Path)

        $roots = Get-ExpectedInstallationRoots `
            -PackageId $PackageId

        foreach ($root in $roots) {
            if (
                $fullPath.StartsWith(
                    $root,
                    [StringComparison]::OrdinalIgnoreCase
                )
            ) {
                return $true
            }
        }

        return $false
    }
    catch {
        Write-Verbose (
            'Could not verify executable location: {0}' -f
            $_.Exception.Message
        )

        return $false
    }
}

# ============================================================
# 08. Process PATH Management
# ============================================================

function Update-ProcessPath {
    [CmdletBinding()]
    param()

    $pathSources = @(
        [Environment]::GetEnvironmentVariable('Path', 'Machine')
        [Environment]::GetEnvironmentVariable('Path', 'User')
        $env:Path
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
# 09. Developer Tool Installation
# ============================================================

function Install-DeveloperTools {
    [CmdletBinding(
        SupportsShouldProcess,
        ConfirmImpact = 'Medium'
    )]
    param(
        [Parameter(Mandatory)]
        [string]$WinGetExecutable
    )

    Write-Host ''
    Write-Host 'Installing developer tools...' -ForegroundColor Cyan

    foreach ($tool in $script:Tools) {
        Write-Host ''

        Write-Host (
            'Checking {0} ({1})...' -f
            $tool.Name,
            $tool.PackageId
        ) -ForegroundColor Cyan

        # WhatIf must not depend on package inventory.
        # ShouldProcess emits the standard WhatIf preview.
        if ($WhatIfPreference) {
            $action = 'Install {0} through WinGet' -f $tool.Name

            $null = $PSCmdlet.ShouldProcess(
                $tool.PackageId,
                $action
            )

            Add-InstallationResult `
                -Name $tool.Name `
                -PackageId $tool.PackageId `
                -Command $tool.Command `
                -Status WhatIf `
                -DetectionMethod 'Not queried during WhatIf' `
                -Message 'Installation previewed; no changes made.' |
                Out-Null

            continue
        }

        try {
            $packageState = Get-WinGetPackageState `
                -PackageId $tool.PackageId

            if ($packageState.State -eq 'Unknown') {
                Add-InstallationResult `
                    -Name $tool.Name `
                    -PackageId $tool.PackageId `
                    -Command $tool.Command `
                    -Status Unknown `
                    -DetectionMethod $packageState.Method `
                    -Message (
                        'Package state is unknown. Installation was not ' +
                        'attempted to avoid an unsafe installation decision. ' +
                        $packageState.Message
                    ) |
                    Out-Null

                Write-Warning (
                    'Cannot safely determine package state: {0}' -f
                    $tool.Name
                )

                continue
            }

            if ($packageState.Installed) {
                Add-InstallationResult `
                    -Name $tool.Name `
                    -PackageId $tool.PackageId `
                    -Command $tool.Command `
                    -Status AlreadyInstalled `
                    -PackageInstalled $true `
                    -DetectionMethod $packageState.Method `
                    -Message $packageState.Message |
                    Out-Null

                Write-Host (
                    '{0} is already installed.' -f $tool.Name
                ) -ForegroundColor Green

                continue
            }

            $action = 'Install {0} through WinGet' -f $tool.Name

            if (-not $PSCmdlet.ShouldProcess($tool.PackageId, $action)) {
                Add-InstallationResult `
                    -Name $tool.Name `
                    -PackageId $tool.PackageId `
                    -Command $tool.Command `
                    -Status Skipped `
                    -PackageInstalled $false `
                    -DetectionMethod $packageState.Method `
                    -Message 'Installation was declined.' |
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
                    -DetectionMethod $packageState.Method `
                    -Message 'WinGet completed the installation.' |
                    Out-Null

                Write-Host (
                    '{0} installation completed.' -f $tool.Name
                ) -ForegroundColor Green

                continue
            }

            # Re-query after failure. Never interpret a failed query
            # as evidence that the package is absent.
            $updatedState = Get-WinGetPackageState `
                -PackageId $tool.PackageId

            if (
                $updatedState.Known -and
                $updatedState.Installed
            ) {
                Add-InstallationResult `
                    -Name $tool.Name `
                    -PackageId $tool.PackageId `
                    -Command $tool.Command `
                    -Status AlreadyInstalled `
                    -PackageInstalled $true `
                    -DetectionMethod $updatedState.Method `
                    -Message (
                        (
                            'WinGet returned exit code {0}, but package ' +
                            'inventory confirms that the package is installed.'
                        ) -f $installResult.ExitCode
                    ) |
                    Out-Null

                continue
            }

            $message = (
                'WinGet installation failed with exit code {0}. {1}' -f
                $installResult.ExitCode,
                $installResult.Output
            )

            $status = if ($updatedState.State -eq 'Unknown') {
                'Unknown'
            }
            else {
                'Failed'
            }

            Add-InstallationResult `
                -Name $tool.Name `
                -PackageId $tool.PackageId `
                -Command $tool.Command `
                -Status $status `
                -DetectionMethod $updatedState.Method `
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
# 10. Terminal-Icons
# ============================================================

function Test-TerminalIconsInstalled {
    [CmdletBinding()]
    param()

    $module = Get-Module `
        -ListAvailable `
        -Name $script:ModuleName `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    return ($null -ne $module)
}

function Install-TerminalIcons {
    [CmdletBinding(
        SupportsShouldProcess,
        ConfirmImpact = 'Medium'
    )]
    param()

    Write-Host ''
    Write-Host 'Checking Terminal-Icons...' -ForegroundColor Cyan

    if (Test-TerminalIconsInstalled) {
        Add-InstallationResult `
            -Name $script:ModuleName `
            -PackageId 'PSGallery:Terminal-Icons' `
            -ModuleAvailable $true `
            -Status AlreadyInstalled `
            -Message 'PowerShell module is already available.' |
            Out-Null

        Write-Host (
            'Terminal-Icons is already installed.'
        ) -ForegroundColor Green

        return
    }

    $action = 'Install Terminal-Icons from PowerShell Gallery'

    if ($WhatIfPreference) {
        $null = $PSCmdlet.ShouldProcess(
            $script:ModuleName,
            $action
        )

        Add-InstallationResult `
            -Name $script:ModuleName `
            -PackageId 'PSGallery:Terminal-Icons' `
            -Status WhatIf `
            -Message 'Module installation previewed; no changes made.' |
            Out-Null

        return
    }

    if (-not $PSCmdlet.ShouldProcess($script:ModuleName, $action)) {
        Add-InstallationResult `
            -Name $script:ModuleName `
            -PackageId 'PSGallery:Terminal-Icons' `
            -Status Skipped `
            -Message 'Module installation was declined.' |
            Out-Null

        return
    }

    try {
        $repository = Get-PSRepository `
            -Name PSGallery `
            -ErrorAction SilentlyContinue

        if ($null -eq $repository) {
            if (
                -not $PSCmdlet.ShouldProcess(
                    'PSGallery',
                    'Register the default PowerShell Gallery repository'
                )
            ) {
                Add-InstallationResult `
                    -Name $script:ModuleName `
                    -PackageId 'PSGallery:Terminal-Icons' `
                    -Status Skipped `
                    -Message 'PowerShell Gallery registration was declined.' |
                    Out-Null

                return
            }

            # The registration action has received approval.
            # Suppress another nested confirmation or WhatIf check.
            Register-PSRepository `
                -Default `
                -Confirm:$false `
                -WhatIf:$false `
                -ErrorAction Stop
        }

        Write-Host (
            'Installing Terminal-Icons...'
        ) -ForegroundColor Yellow

        # The parent ShouldProcess check has already received approval.
        Install-Module `
            -Name $script:ModuleName `
            -Repository PSGallery `
            -Scope CurrentUser `
            -Force `
            -Confirm:$false `
            -WhatIf:$false `
            -ErrorAction Stop

        if (-not (Test-TerminalIconsInstalled)) {
            throw 'Terminal-Icons installation could not be verified.'
        }

        Add-InstallationResult `
            -Name $script:ModuleName `
            -PackageId 'PSGallery:Terminal-Icons' `
            -Status Installed `
            -ModuleAvailable $true `
            -Message 'PowerShell module installed and verified.' |
            Out-Null

        Write-Host (
            'Terminal-Icons installed successfully.'
        ) -ForegroundColor Green
    }
    catch {
        Add-InstallationResult `
            -Name $script:ModuleName `
            -PackageId 'PSGallery:Terminal-Icons' `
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
# 11. Developer Tool Verification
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

        if (
            $result.Status -in @(
                'WhatIf',
                'Skipped',
                'Unknown',
                'Failed'
            )
        ) {
            continue
        }

        # Package inventory is refreshed independently.
        $packageState = Get-WinGetPackageState `
            -PackageId $tool.PackageId

        if ($packageState.Known) {
            $result.PackageInstalled = $packageState.Installed
            $result.DetectionMethod = $packageState.Method
        }
        else {
            $result.PackageInstalled = $null
        }

        # Executable availability is an independent check.
        $executable = Find-DeveloperTool -Command $tool.Command

        if ($null -eq $executable) {
            $result.CommandAvailable = $false
            $result.Verified = $false
            $result.PathVerified = $false
            $result.Status = 'Failed'

            $result.Message = (
                'The package installation was recorded, but executable ' +
                '"{0}" could not be resolved.' -f $tool.Command
            )

            Write-Host (
                'Command unavailable: {0}' -f $tool.Name
            ) -ForegroundColor Red

            continue
        }

        $result.Path = $executable.Path
        $result.CommandAvailable = $true

        # Verified means command availability only.
        $result.Verified = $true

        # PathVerified establishes location, not package ownership.
        $result.PathVerified = Test-DeveloperToolPath `
            -Path $executable.Path `
            -PackageId $tool.PackageId

        $locationStatus = if ($result.PathVerified) {
            'Expected location'
        }
        else {
            'Location not verified'
        }

        $packageStatus = if ($null -eq $result.PackageInstalled) {
            'Package state unknown'
        }
        elseif ($result.PackageInstalled) {
            'Package detected'
        }
        else {
            'Package not detected'
        }

        Write-Host (
            'Command available: {0} ({1})' -f
            $tool.Name,
            $executable.Path
        ) -ForegroundColor Green

        Write-Host (
            '  {0} | {1}' -f
            $packageStatus,
            $locationStatus
        ) -ForegroundColor DarkGray
    }
}

# ============================================================
# 12. Installation Summary
# ============================================================

function Show-InstallationSummary {
    [CmdletBinding()]
    param()

    Write-Host ''
    Write-Host ('=' * 100) -ForegroundColor Cyan
    Write-Host ' Developer Tools Installation Summary' -ForegroundColor Cyan
    Write-Host ('=' * 100) -ForegroundColor Cyan

    if ($script:InstallationResults.Count -eq 0) {
        Write-Host 'No installation results were recorded.'
        return
    }

    $script:InstallationResults |
        Select-Object `
            Name,
            Status,
            PackageInstalled,
            CommandAvailable,
            ModuleAvailable,
            PathVerified,
            Verified |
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

        Unknown = @(
            $script:InstallationResults |
                Where-Object Status -EQ 'Unknown'
        ).Count

        WhatIf = @(
            $script:InstallationResults |
                Where-Object Status -EQ 'WhatIf'
        ).Count
    }

    Write-Host ''
    Write-Host 'Results:' -ForegroundColor Cyan

    Write-Host (
        '  Installed:          {0}' -f $counts.Installed
    ) -ForegroundColor Green

    Write-Host (
        '  Already installed:  {0}' -f $counts.AlreadyInstalled
    ) -ForegroundColor Green

    Write-Host (
        '  Failed:             {0}' -f $counts.Failed
    ) -ForegroundColor Red

    Write-Host (
        '  Skipped:            {0}' -f $counts.Skipped
    ) -ForegroundColor Yellow

    Write-Host (
        '  Unknown:            {0}' -f $counts.Unknown
    ) -ForegroundColor Yellow

    Write-Host (
        '  WhatIf:             {0}' -f $counts.WhatIf
    ) -ForegroundColor Cyan

    Write-Host ('=' * 100) -ForegroundColor Cyan
}

# ============================================================
# 13. Main
# ============================================================

try {
    Write-Host ''
    Write-Host ('=' * 76) -ForegroundColor Cyan
    Write-Host ' Windows Developer Tools Setup' -ForegroundColor Cyan
    Write-Host ' https://github.com/hetfs/pwsh-config' -ForegroundColor DarkGray
    Write-Host ('=' * 76) -ForegroundColor Cyan

    # --------------------------------------------------------
    # Validate platform
    # --------------------------------------------------------

    Test-SetupPlatform

    # --------------------------------------------------------
    # Discover and validate WinGet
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

    Test-WinGetOperational -Executable $wingetExecutable

    # --------------------------------------------------------
    # Initialize package inventory only for real installations
    # --------------------------------------------------------

    if ($WhatIfPreference) {
        Write-Host ''
        Write-Host (
            'Skipping package inventory during WhatIf preview.'
        ) -ForegroundColor DarkGray
    }
    else {
        Write-Host ''
        Write-Host 'Initializing package inventory...' -ForegroundColor Cyan

        Initialize-WinGetPackageInventory |
            Out-Null
    }

    # --------------------------------------------------------
    # Propagate caller confirmation preferences
    # --------------------------------------------------------

    $confirmRequested = (
        $PSBoundParameters.ContainsKey('Confirm') -and
        [bool]$PSBoundParameters['Confirm']
    )

    # --------------------------------------------------------
    # Install developer tools
    # --------------------------------------------------------

    Install-DeveloperTools `
        -WinGetExecutable $wingetExecutable `
        -WhatIf:$WhatIfPreference `
        -Confirm:$confirmRequested

    # --------------------------------------------------------
    # Refresh process PATH after installation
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

    if (-not $WhatIfPreference) {
        Test-DeveloperTools
    }

    # --------------------------------------------------------
    # Install Terminal-Icons
    # --------------------------------------------------------

    Install-TerminalIcons `
        -WhatIf:$WhatIfPreference `
        -Confirm:$confirmRequested

    # --------------------------------------------------------
    # Show final results
    # --------------------------------------------------------

    Show-InstallationSummary

    # --------------------------------------------------------
    # Report failures and unknown states
    # --------------------------------------------------------

    $failedResults = @(
        $script:InstallationResults |
            Where-Object Status -EQ 'Failed'
    )

    $unknownResults = @(
        $script:InstallationResults |
            Where-Object Status -EQ 'Unknown'
    )

    if ($failedResults.Count -gt 0) {
        throw (
            'Setup completed with {0} failure(s).' -f
            $failedResults.Count
        )
    }

    if (-not $WhatIfPreference -and $unknownResults.Count -gt 0) {
        throw (
            (
                'Setup could not establish the package state of {0} ' +
                'item(s). Install or repair Microsoft.WinGet.Client ' +
                'and run setup.ps1 again.'
            ) -f $unknownResults.Count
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
