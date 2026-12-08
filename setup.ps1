#Requires -Version 7.0

<#
.SYNOPSIS
    Installs essential Windows developer tools and Terminal-Icons.

.DESCRIPTION
    Installs 15 developer tools through WinGet and the Terminal-Icons
    PowerShell module through PowerShell Gallery.

    Features:
      - Windows platform validation
      - PowerShell 7.0+ requirement
      - WinGet prerequisite validation
      - Installed-package detection
      - Idempotent installation workflow
      - Executable and module verification
      - Process PATH refresh
      - Structured installation results
      - Installation summary
      - Supports -WhatIf and -Confirm

    This script does not install Yazi or configure Yazi-related
    environment variables.

.NOTES
    Requirements:
      - Windows
      - PowerShell 7.0+
      - WinGet
      - Internet connectivity when installation is required

    Terminal-Icons is installed for the current user.
    The module is not imported into the current PowerShell session.
    Profile configuration is responsible for importing it.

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

    if ($PSVersionTable.PSVersion -lt [version]'7.0') {
        throw 'PowerShell 7.0 or later is required.'
    }

    Write-Host 'Windows platform detected.' -ForegroundColor Green

    Write-Host (
        'PowerShell version: {0}' -f $PSVersionTable.PSVersion
    ) -ForegroundColor Green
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

    if (-not [string]::IsNullOrWhiteSpace($command.Source)) {
        return $command.Source
    }

    return $command.Definition
}

function Invoke-WinGetCommand {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Executable,

        [Parameter(Mandatory)]
        [string[]]$Arguments
    )

    $nativePreference = Get-Variable `
        -Name PSNativeCommandUseErrorActionPreference `
        -ErrorAction SilentlyContinue

    $hadLocalPreference = (
        Test-Path Variable:PSNativeCommandUseErrorActionPreference
    )

    $previousPreference = $null

    if ($null -ne $nativePreference) {
        $previousPreference = $nativePreference.Value
    }

    try {
        # Native stderr should be captured as diagnostic output rather
        # than terminating the installer through PowerShell preferences.
        $PSNativeCommandUseErrorActionPreference = $false

        $outputItems = @(& $Executable @Arguments 2>&1)

        # Capture the native exit code immediately after execution.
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
        '--disable-interactivity'
    )

    $result = Invoke-WinGetCommand `
        -Executable $Executable `
        -Arguments $arguments

    if ($result.ExitCode -ne 0) {
        throw (
            'Could not determine the installed state of package ' +
            '"{0}". WinGet returned exit code {1}. {2}' -f
            $PackageId,
            $result.ExitCode,
            $result.Output
        )
    }

    # WinGet list output is tabular text. Match the package ID as a
    # complete token rather than matching a partial package identifier.
    $escapedId = [regex]::Escape($PackageId)

    $pattern = '(?im)(?<![\w.-]){0}(?![\w.-])' -f $escapedId

    $isInstalled = $result.Output -match $pattern

    return [PSCustomObject]@{
        Known     = $true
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
# Process PATH Management
# ============================================================

function Update-ProcessPath {
    [CmdletBinding()]
    param()

    # Prefer the current persistent Machine and User PATH entries.
    # Append the existing process PATH to retain process-only entries.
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
            'Checking {0} ({1})...' -f
            $tool.Name,
            $tool.PackageId
        ) -ForegroundColor Cyan

        try {
            $packageState = Get-WinGetPackageState `
                -Executable $WinGetExecutable `
                -PackageId $tool.PackageId

            if (-not $packageState.Known) {
                throw (
                    'WinGet could not determine the package state for ' +
                    $tool.PackageId
                )
            }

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

            # A failed install is not automatically treated as an
            # already-installed package. Re-query and require both
            # a successful query and a positive installed result.
            $updatedState = Get-WinGetPackageState `
                -Executable $WinGetExecutable `
                -PackageId $tool.PackageId

            if ($updatedState.Installed) {
                Add-InstallationResult `
                    -Name $tool.Name `
                    -PackageId $tool.PackageId `
                    -Command $tool.Command `
                    -Status AlreadyInstalled `
                    -Message (
                        'WinGet returned exit code {0}, but its package ' +
                        'inventory confirms that the package is installed.' -f
                        $installResult.ExitCode
                    ) |
                    Out-Null

                Write-Host (
                    '{0} is installed.' -f $tool.Name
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

        Write-Host (
            'Terminal-Icons is already installed.'
        ) -ForegroundColor Green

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
                    -Command 'Terminal-Icons' `
                    -Status Skipped `
                    -Message 'PowerShell Gallery registration was not performed.' |
                    Out-Null

                return
            }

            Register-PSRepository -Default -ErrorAction Stop
        }

        Write-Host (
            'Installing Terminal-Icons...'
        ) -ForegroundColor Yellow

        Install-Module `
            -Name $script:ModuleName `
            -Repository PSGallery `
            -Scope CurrentUser `
            -Force `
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

        Write-Host (
            'Terminal-Icons installed successfully.'
        ) -ForegroundColor Green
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
            'Verified {0}: {1}' -f
            $tool.Name,
            $executable.Path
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
    Write-Host ('=' * 76) -ForegroundColor Cyan
    Write-Host ' Developer Tools Installation Summary' -ForegroundColor Cyan
    Write-Host ('=' * 76) -ForegroundColor Cyan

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
        '  WhatIf:             {0}' -f $counts.WhatIf
    ) -ForegroundColor Cyan

    Write-Host ('=' * 76) -ForegroundColor Cyan
}

# ============================================================
# Main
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
    # Install developer tools
    # --------------------------------------------------------

    Install-DeveloperTools -WinGetExecutable $wingetExecutable

    # --------------------------------------------------------
    # Refresh PATH after successful installation actions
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
