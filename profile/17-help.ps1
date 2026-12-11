#Requires -Version 7.0

<#
.SYNOPSIS
    Provides help, command discovery, and diagnostic status for pwsh-config.

.DESCRIPTION
    Exposes:
      Get-ProfileHelp
      Get-ProfileStatus
      Show-ProfileStatus
      Find-ProfileCommand

    Reads loader state initialized by the profile runtime.
    Does not initialize or modify loader-owned state.
#>

# ============================================================================
# Configuration
# ============================================================================

$script:PwshConfig17ModuleInventory = @(
    '00-core.ps1'
    '01-environment.ps1'
    '02-editor.ps1'
    '03-aliases.ps1'
    '04-functions.ps1'
    '05-navigation.ps1'
    '06-git.ps1'
    '07-psreadline.ps1'
    '08-completions.ps1'
    '09-prompt.ps1'
    '10-docker.ps1'
    '11-eza.ps1'
    '12-bat.ps1'
    '13-ripgrep.ps1'
    '14-delta.ps1'
    '15-fzf.ps1'
    '16-zoxide.ps1'
    '17-help.ps1'
)

$script:PwshConfig17Catalog = @'
Core|Get-ProfileHelp|Display pwsh-config command help|Get-ProfileHelp -Category Git|Function
Core|Get-ProfileStatus|Inspect profile runtime and loader status|Get-ProfileStatus|Function
Core|Show-ProfileStatus|Display a readable profile status summary|Show-ProfileStatus|Function
Core|Find-ProfileCommand|Search the profile command catalog|Find-ProfileCommand docker|Function
Environment|Get-ProfilePath|Display configured profile paths|Get-ProfilePath|Function
Environment|Add-ProfilePath|Add a directory to the process PATH|Add-ProfilePath -Path "$HOME/bin"|Function
Navigation|Set-Location|Change the current working directory|Set-Location $HOME|Cmdlet
Navigation|Get-Location|Display the current working directory|Get-Location|Cmdlet
Git|gs|Display Git status|gs|Alias
Git|gl|Display Git log|gl|Alias
Git|gd|Display Git diff|gd|Alias
Git|gco|Switch Git branches|gco main|Alias
Git|gcm|Create a Git commit|gcm "Update documentation"|Alias
Git|lazygit|Launch the lazygit terminal interface|lazygit|Application
Docker|docker|Run Docker commands|docker ps -a|Application
Docker|dclean|Remove unused Docker resources|dclean|Function
Docker|dps|Display running Docker containers|dps|Function
Docker|dstop|Stop running Docker containers|dstop|Function
Docker|dlogs|Follow container logs|dlogs container-name|Function
Eza|eza|List files with eza|eza -la|Application
Eza|ll|List detailed directory contents|ll|Alias
Eza|lt|Display a directory tree|lt|Alias
Bat|bat|Display files with syntax highlighting|bat README.md|Application
Bat|bcat|Display a file with bat|bcat README.md|Function
Ripgrep|rg|Search file contents recursively|rg "pattern" .|Application
Ripgrep|rgi|Search case-insensitively|rgi "pattern" .|Function
Delta|delta|Syntax-highlighted Git diffs|git diff|Application
Delta|git-delta|Display Git diffs using delta|git-delta|Function
Fzf|fzf|Interactive command-line fuzzy finder|fzf|Application
Fzf|fcd|Fuzzy-select a directory|fcd|Function
Fzf|fshow|Fuzzy-search Git history|fshow|Function
Fzf|fkill|Interactively select a process to stop|fkill|Function
Zoxide|z|Jump to a frequently used directory|z projects|Function
Zoxide|zi|Interactively select a directory|zi|Function
Help|Get-Help|Display PowerShell command help|Get-Help Get-ChildItem|Cmdlet
Help|Get-Command|Discover available commands|Get-Command -Name Get-*|Cmdlet
Help|Get-Member|Inspect object properties and methods|Get-Member -InputObject (Get-Process)|Cmdlet
'@

$script:PwshConfig17Aliases = @(
    @{
        Name   = 'ph'
        Target = 'Get-ProfileHelp'
    }
    @{
        Name   = 'pf'
        Target = 'Find-ProfileCommand'
    }
    @{
        Name   = 'pss'
        Target = 'Show-ProfileStatus'
    }
)

# ============================================================================
# Internal functions
# ============================================================================

function Get-PwshProfileHelpDirectory {
    [CmdletBinding()]
    param()

    $directory = Get-Variable `
        -Name 'PwshProfileDirectory' `
        -Scope Script `
        -ErrorAction SilentlyContinue

    if (
        $null -ne $directory -and
        -not [string]::IsNullOrWhiteSpace([string]$directory.Value)
    ) {
        return [System.IO.Path]::GetFullPath([string]$directory.Value)
    }

    if (-not [string]::IsNullOrWhiteSpace($PSScriptRoot)) {
        return [System.IO.Path]::GetFullPath($PSScriptRoot)
    }

    return $null
}

function Get-PwshProfileLoaderState {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    $variable = Get-Variable `
        -Name $Name `
        -Scope Script `
        -ErrorAction SilentlyContinue

    if ($null -eq $variable) {
        return [pscustomobject]@{
            Available = $false
            Value     = $null
        }
    }

    return [pscustomobject]@{
        Available = $true
        Value     = $variable.Value
    }
}

function ConvertTo-PwshProfileStateArray {
    [CmdletBinding()]
    param(
        [AllowNull()]
        [object]$Value
    )

    $items = [System.Collections.Generic.List[object]]::new()

    if ($null -eq $Value) {
        return ,@()
    }

    if ($Value -is [string]) {
        if (-not [string]::IsNullOrWhiteSpace($Value)) {
            $items.Add($Value)
        }
    }
    else {
        foreach ($item in $Value) {
            if ($null -eq $item) {
                continue
            }

            if (
                $item -is [string] -and
                [string]::IsNullOrWhiteSpace($item)
            ) {
                continue
            }

            $items.Add($item)
        }
    }

    return ,@($items.ToArray())
}

function ConvertTo-PwshProfileComponentName {
    [CmdletBinding()]
    param(
        [AllowNull()]
        [object]$Component
    )

    if ($null -eq $Component) {
        return $null
    }

    if ($Component -is [string]) {
        $name = $Component
    }
    else {
        $name = $null

        foreach ($propertyName in @('Name', 'Module', 'Path', 'File')) {
            $property = $Component.PSObject.Properties[$propertyName]

            if (
                $null -ne $property -and
                -not [string]::IsNullOrWhiteSpace([string]$property.Value)
            ) {
                $name = [string]$property.Value
                break
            }
        }

        if ($null -eq $name) {
            $name = [string]$Component
        }
    }

    if ([string]::IsNullOrWhiteSpace($name)) {
        return $null
    }

    return [System.IO.Path]::GetFileName($name)
}

function ConvertTo-PwshProfileComponentList {
    [CmdletBinding()]
    param(
        [AllowNull()]
        [object]$Value
    )

    $names = [System.Collections.Generic.List[string]]::new()

    foreach ($item in (ConvertTo-PwshProfileStateArray -Value $Value)) {
        $name = ConvertTo-PwshProfileComponentName -Component $item

        if (
            -not [string]::IsNullOrWhiteSpace($name) -and
            -not $names.Contains($name)
        ) {
            $names.Add($name)
        }
    }

    return ,@($names.ToArray())
}

function Get-PwshProfileRecordMessage {
    [CmdletBinding()]
    param(
        [AllowNull()]
        [object]$Record
    )

    if ($null -eq $Record) {
        return ''
    }

    if ($Record -is [string]) {
        return $Record
    }

    foreach ($propertyName in @('Message', 'Exception', 'Error', 'Path', 'Name')) {
        $property = $Record.PSObject.Properties[$propertyName]

        if (
            $null -ne $property -and
            $null -ne $property.Value -and
            -not [string]::IsNullOrWhiteSpace([string]$property.Value)
        ) {
            return [string]$property.Value
        }
    }

    return [string]$Record
}

function Get-PwshProfilePlatformName {
    [CmdletBinding()]
    param()

    if ($IsWindows) {
        return 'Windows'
    }

    if ($IsLinux) {
        return 'Linux'
    }

    if ($IsMacOS) {
        return 'macOS'
    }

    return 'Unknown'
}

function Get-PwshProfileHelpCatalog {
    [CmdletBinding()]
    param()

    foreach ($line in ($script:PwshConfig17Catalog -split '\r?\n')) {
        if ([string]::IsNullOrWhiteSpace($line)) {
            continue
        }

        $parts = $line -split '\|', 5

        if ($parts.Count -ne 5) {
            continue
        }

        [pscustomobject]@{
            Category    = $parts[0]
            Name        = $parts[1]
            Description = $parts[2]
            Example     = $parts[3]
            Type        = $parts[4]
        }
    }
}

function Get-PwshProfileDiagnosticState {
    [CmdletBinding()]
    param()

    $stateNames = [ordered]@{
        LoadedModules       = 'PwshProfileLoadedModules'
        SkippedModules      = 'PwshProfileSkippedModules'
        FailedModules       = 'PwshProfileFailedModules'
        Platform            = 'PwshProfilePlatform'
        PlatformStatus      = 'PwshProfilePlatformStatus'
        CustomizationStatus = 'PwshProfileCustomizationStatus'
        LoadErrors          = 'PwshProfileLoadErrors'
        LoadWarnings        = 'PwshProfileLoadWarnings'
    }

    $values = [ordered]@{}
    $availability = [ordered]@{}

    foreach ($key in $stateNames.Keys) {
        $state = Get-PwshProfileLoaderState -Name $stateNames[$key]

        $values[$key] = $state.Value
        $availability[$key] = [bool]$state.Available
    }

    $stateAvailable = @(
        $availability.Values | Where-Object { -not $_ }
    ).Count -eq 0

    $platform = if ($availability.Platform) {
        [string]$values.Platform
    }
    else {
        Get-PwshProfilePlatformName
    }

    [pscustomobject]@{
        StateAvailable  = [bool]$stateAvailable
        StateProperties = [pscustomobject]$availability

        LoadedModules = @(
            ConvertTo-PwshProfileStateArray -Value $values.LoadedModules
        )

        SkippedModules = @(
            ConvertTo-PwshProfileStateArray -Value $values.SkippedModules
        )

        FailedModules = @(
            ConvertTo-PwshProfileStateArray -Value $values.FailedModules
        )

        Platform            = $platform
        PlatformStatus      = if ($availability.PlatformStatus) {
            [string]$values.PlatformStatus
        }
        else {
            'Not reported by loader'
        }

        CustomizationStatus = if ($availability.CustomizationStatus) {
            [string]$values.CustomizationStatus
        }
        else {
            'Not reported by loader'
        }

        LoadErrors = @(
            ConvertTo-PwshProfileStateArray -Value $values.LoadErrors
        )

        LoadWarnings = @(
            ConvertTo-PwshProfileStateArray -Value $values.LoadWarnings
        )
    }
}

function Get-PwshProfileModuleAccounting {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Directory,

        [Parameter(Mandatory)]
        [string[]]$Expected,

        [Parameter(Mandatory)]
        [string[]]$LoadedComponents,

        [Parameter(Mandatory)]
        [string[]]$SkippedComponents,

        [Parameter(Mandatory)]
        [string[]]$FailedComponents
    )

    $existing = [System.Collections.Generic.List[string]]::new()
    $missing = [System.Collections.Generic.List[string]]::new()

    $directoryExists = (
        -not [string]::IsNullOrWhiteSpace($Directory) -and
        (Test-Path -LiteralPath $Directory -PathType Container)
    )

    foreach ($module in $Expected) {
        $path = if ($directoryExists) {
            Join-Path -Path $Directory -ChildPath $module
        }
        else {
            $null
        }

        if (
            $null -ne $path -and
            (Test-Path -LiteralPath $path -PathType Leaf)
        ) {
            $existing.Add($module)
        }
        else {
            $missing.Add($module)
        }
    }

    # Preserve expected inventory order.
    $loaded = @(
        foreach ($module in $Expected) {
            if ($LoadedComponents -contains $module) {
                $module
            }
        }
    )

    $skipped = @(
        foreach ($module in $Expected) {
            if ($SkippedComponents -contains $module) {
                $module
            }
        }
    )

    $failed = @(
        foreach ($module in $Expected) {
            if ($FailedComponents -contains $module) {
                $module
            }
        }
    )

    $unaccounted = @(
        foreach ($module in $Expected) {
            if (
                $loaded -notcontains $module -and
                $skipped -notcontains $module -and
                $failed -notcontains $module
            ) {
                $module
            }
        }
    )

    [pscustomobject]@{
        Expected    = @($Expected)
        Existing    = @($existing.ToArray())
        Loaded      = @($loaded)
        Skipped     = @($skipped)
        Failed      = @($failed)
        Missing     = @($missing.ToArray())
        Unaccounted = @($unaccounted)

        Count = [pscustomobject]@{
            Expected    = $Expected.Count
            Existing    = $existing.Count
            Loaded      = $loaded.Count
            Skipped     = $skipped.Count
            Failed      = $failed.Count
            Missing     = $missing.Count
            Unaccounted = $unaccounted.Count
        }
    }
}

# ============================================================================
# Public command: Get-ProfileHelp
# ============================================================================

function Get-ProfileHelp {
    [CmdletBinding()]
    param(
        [Parameter(Position = 0)]
        [ValidateNotNullOrEmpty()]
        [string]$Name,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]$Category,

        [Parameter()]
        [switch]$Detailed
    )

    $results = @(Get-PwshProfileHelpCatalog)

    if (-not [string]::IsNullOrWhiteSpace($Category)) {
        $results = @(
            $results | Where-Object {
                $_.Category -like "*$Category*"
            }
        )
    }

    if (-not [string]::IsNullOrWhiteSpace($Name)) {
        $results = @(
            $results | Where-Object {
                $_.Name -like "*$Name*" -or
                $_.Description -like "*$Name*" -or
                $_.Category -like "*$Name*"
            }
        )
    }

    if ($results.Count -eq 0) {
        Write-Warning 'No matching profile commands were found.'
        return
    }

    if ($Detailed) {
        $results |
            Sort-Object Category, Name |
            Format-List Category, Name, Description, Example, Type

        return
    }

    $results |
        Sort-Object Category, Name |
        Format-Table Category, Name, Description -AutoSize
}

# ============================================================================
# Public command: Get-ProfileStatus
# ============================================================================

function Get-ProfileStatus {
    [CmdletBinding()]
    param()

    # ------------------------------------------------------------------------
    # Runtime paths
    # ------------------------------------------------------------------------

    $profileDirectory = Get-PwshProfileHelpDirectory

    $runtimeRoot = if (
        -not [string]::IsNullOrWhiteSpace($profileDirectory)
    ) {
        Split-Path -Path $profileDirectory -Parent
    }
    else {
        $null
    }

    $moduleDirectory = if ($runtimeRoot) {
        Join-Path -Path $runtimeRoot -ChildPath 'profile'
    }
    else {
        $null
    }

    # ------------------------------------------------------------------------
    # Loader state
    # ------------------------------------------------------------------------

    $diagnostic = Get-PwshProfileDiagnosticState

    $loadedComponents = @(
        ConvertTo-PwshProfileComponentList -Value $diagnostic.LoadedModules
    )

    $skippedComponents = @(
        ConvertTo-PwshProfileComponentList -Value $diagnostic.SkippedModules
    )

    $failedComponents = @(
        ConvertTo-PwshProfileComponentList -Value $diagnostic.FailedModules
    )

    # ------------------------------------------------------------------------
    # Numbered profile module accounting
    # ------------------------------------------------------------------------

    $expectedModules = @($script:PwshConfig17ModuleInventory)

    $modules = Get-PwshProfileModuleAccounting `
        -Directory $moduleDirectory `
        -Expected $expectedModules `
        -LoadedComponents $loadedComponents `
        -SkippedComponents $skippedComponents `
        -FailedComponents $failedComponents

    # ------------------------------------------------------------------------
    # Platform extension
    # ------------------------------------------------------------------------

    $platformName = $diagnostic.Platform

    $platformFile = switch ($platformName) {
        'Windows' { 'windows.ps1' }
        'Linux'   { 'linux.ps1' }
        'macOS'   { 'macos.ps1' }
        default   { $null }
    }

    $platformPath = if ($platformFile -and $runtimeRoot) {
        Join-Path `
            -Path (Join-Path -Path $runtimeRoot -ChildPath 'profile.d') `
            -ChildPath $platformFile
    }
    else {
        $null
    }

    $platformFileExists = (
        $null -ne $platformPath -and
        (Test-Path -LiteralPath $platformPath -PathType Leaf)
    )

    $platformLoaded = (
        $null -ne $platformFile -and
        $loadedComponents -contains $platformFile
    )

    $platform = [pscustomobject]@{
        Name       = $platformName
        Status     = $diagnostic.PlatformStatus
        File       = $platformFile
        Path       = $platformPath
        FileExists = [bool]$platformFileExists
        Loaded     = [bool]$platformLoaded
    }

    # ------------------------------------------------------------------------
    # Personal customization
    # ------------------------------------------------------------------------

    $customizationPath = if ($runtimeRoot) {
        $profileRoot = Split-Path -Path $runtimeRoot -Parent

        Join-Path -Path $profileRoot -ChildPath 'HETFSCustom.ps1'
    }
    else {
        $null
    }

    $customizationExists = (
        $null -ne $customizationPath -and
        (Test-Path -LiteralPath $customizationPath -PathType Leaf)
    )

    $customizationLoaded = (
        $loadedComponents -contains 'HETFSCustom.ps1'
    )

    $customizationStatus = if (-not $customizationExists) {
        'NotFound'
    }
    elseif ($diagnostic.CustomizationStatus -eq 'NotFound') {
        'NotLoaded'
    }
    else {
        $diagnostic.CustomizationStatus
    }

    $customization = [pscustomobject]@{
        Status   = $customizationStatus
        Path     = $customizationPath
        Exists   = [bool]$customizationExists
        Loaded   = [bool]$customizationLoaded
        Required = $false
    }

    # ------------------------------------------------------------------------
    # Diagnostics and overall status
    # ------------------------------------------------------------------------

    $loadErrors = @($diagnostic.LoadErrors)
    $loadWarnings = @($diagnostic.LoadWarnings)

    $summaryStatus = 'OK'
    $summaryMessages = [System.Collections.Generic.List[string]]::new()

    if (-not $diagnostic.StateAvailable) {
        $summaryStatus = 'UNKNOWN'
        $summaryMessages.Add(
            'One or more loader diagnostic variables are unavailable.'
        )
    }

    if (
        $modules.Count.Missing -gt 0 -or
        $modules.Count.Failed -gt 0 -or
        $modules.Count.Unaccounted -gt 0 -or
        $loadErrors.Count -gt 0
    ) {
        $summaryStatus = 'REVIEW'
        $summaryMessages.Add(
            'The runtime has missing, unaccounted for, or failed profile modules, or loader errors.'
        )
    }

    if ($diagnostic.PlatformStatus -eq 'Failed') {
        $summaryStatus = 'REVIEW'
        $summaryMessages.Add(
            'The platform-specific profile extension failed to load.'
        )
    }

    if ($platformFile -and -not $platformFileExists) {
        $summaryStatus = 'REVIEW'
        $summaryMessages.Add(
            'The platform-specific profile extension file is missing.'
        )
    }

    if (
        $platformFile -and
        $diagnostic.PlatformStatus -eq 'Loaded' -and
        -not $platformLoaded
    ) {
        $summaryStatus = 'REVIEW'
        $summaryMessages.Add(
            'The platform extension reports Loaded, but is absent from the loader inventory.'
        )
    }

    if (
        $customizationExists -and
        $diagnostic.CustomizationStatus -eq 'Loaded' -and
        -not $customizationLoaded
    ) {
        $summaryStatus = 'REVIEW'
        $summaryMessages.Add(
            'The customization reports Loaded, but is absent from the loader inventory.'
        )
    }

    if ($summaryMessages.Count -eq 0) {
        $summaryMessages.Add(
            'The profile runtime passed the available checks.'
        )
    }

    # ------------------------------------------------------------------------
    # Structured result
    # ------------------------------------------------------------------------

    $loader = [pscustomobject]@{
        StateAvailable  = [bool]$diagnostic.StateAvailable
        StateProperties = $diagnostic.StateProperties

        Platform       = $diagnostic.Platform
        PlatformStatus = $diagnostic.PlatformStatus

        # Compatibility properties: these retain the complete loader list.
        LoadedModules  = @($loadedComponents)
        SkippedModules = @($skippedComponents)
        FailedModules  = @($failedComponents)

        # Explicit component properties.
        LoadedComponents      = @($loadedComponents)
        SkippedComponents     = @($skippedComponents)
        FailedComponents      = @($failedComponents)

        LoadedComponentCount  = $loadedComponents.Count
        SkippedComponentCount = $skippedComponents.Count
        FailedComponentCount  = $failedComponents.Count

        LoadErrors   = @($loadErrors)
        LoadWarnings = @($loadWarnings)
    }

    [pscustomobject]@{
        Summary = [pscustomobject]@{
            Status  = $summaryStatus
            Message = @($summaryMessages.ToArray())
        }

        Runtime = [pscustomobject]@{
            Root             = $runtimeRoot
            ProfileDirectory = $profileDirectory
            Exists           = (
                $null -ne $runtimeRoot -and
                (Test-Path -LiteralPath $runtimeRoot -PathType Container)
            )
        }

        Loader        = $loader
        Modules       = $modules
        Platform      = $platform
        Customization = $customization

        Diagnostics = [pscustomobject]@{
            Available   = [bool]$diagnostic.StateAvailable
            Errors      = @($loadErrors)
            Warnings    = @($loadWarnings)
            HasErrors   = ($loadErrors.Count -gt 0)
            HasWarnings = ($loadWarnings.Count -gt 0)
        }
    }
}

# ============================================================================
# Public command: Show-ProfileStatus
# ============================================================================

function Show-ProfileStatus {
    [CmdletBinding()]
    param(
        [switch]$Detailed
    )

    $status = Get-ProfileStatus

    if ($null -eq $status) {
        Write-Warning 'Profile status information is unavailable.'
        return
    }

    $summaryColor = switch ($status.Summary.Status) {
        'OK'      { 'Green' }
        'REVIEW'  { 'Red' }
        'UNKNOWN' { 'Yellow' }
        default   { 'Yellow' }
    }

    Write-Host ''
    Write-Host 'PowerShell Profile Status' -ForegroundColor Cyan
    Write-Host '=========================' -ForegroundColor Cyan

    Write-Host "Overall status: $($status.Summary.Status)" -ForegroundColor $summaryColor
    Write-Host "Runtime: $($status.Runtime.Root)"
    Write-Host "Platform: $($status.Platform.Name)"
    Write-Host "Platform profile: $($status.Platform.Status)"
    Write-Host "Customization: $($status.Customization.Status)"
    Write-Host "Loader state available: $($status.Loader.StateAvailable)"

    Write-Host "`nProfile module summary" -ForegroundColor Yellow

    foreach ($name in @(
        'Expected'
        'Existing'
        'Loaded'
        'Skipped'
        'Failed'
        'Missing'
        'Unaccounted'
    )) {
        Write-Host (
            '  {0,-14} {1}' -f
            "${name}:",
            $status.Modules.Count.$name
        )
    }

    Write-Host (
        '  {0,-14} {1}' -f
        'Components:',
        $status.Loader.LoadedComponentCount
    )

    foreach ($message in $status.Summary.Message) {
        Write-Host "  - $message" -ForegroundColor $summaryColor
    }

    foreach ($entry in @(
        @{
            Name  = 'Missing profile modules'
            Items = $status.Modules.Missing
            Color = 'Red'
        }
        @{
            Name  = 'Failed profile modules'
            Items = $status.Modules.Failed
            Color = 'Red'
        }
        @{
            Name  = 'Unaccounted profile modules'
            Items = $status.Modules.Unaccounted
            Color = 'Yellow'
        }
    )) {
        if ($entry.Items.Count -gt 0) {
            Write-Host "`n$($entry.Name)" -ForegroundColor $entry.Color

            foreach ($item in $entry.Items) {
                Write-Host "  - $item" -ForegroundColor $entry.Color
            }
        }
    }

    if ($status.Loader.LoadErrors.Count -gt 0) {
        Write-Host "`nLoader errors" -ForegroundColor Red

        foreach ($record in $status.Loader.LoadErrors) {
            Write-Host (
                '  - {0}' -f (Get-PwshProfileRecordMessage -Record $record)
            ) -ForegroundColor Red
        }
    }

    if ($status.Loader.LoadWarnings.Count -gt 0) {
        Write-Host "`nLoader warnings" -ForegroundColor Yellow

        foreach ($record in $status.Loader.LoadWarnings) {
            Write-Host (
                '  - {0}' -f (Get-PwshProfileRecordMessage -Record $record)
            ) -ForegroundColor Yellow
        }
    }

    if ($Detailed) {
        Write-Host "`nRuntime details" -ForegroundColor Yellow
        Write-Host "  Profile directory: $($status.Runtime.ProfileDirectory)"
        Write-Host "  Runtime exists: $($status.Runtime.Exists)"

        Write-Host "`nPlatform details" -ForegroundColor Yellow
        Write-Host "  Platform file: $($status.Platform.File)"
        Write-Host "  Platform path: $($status.Platform.Path)"
        Write-Host "  Platform file exists: $($status.Platform.FileExists)"
        Write-Host "  Platform loaded: $($status.Platform.Loaded)"

        Write-Host "`nCustomization details" -ForegroundColor Yellow
        Write-Host "  Customization path: $($status.Customization.Path)"
        Write-Host "  Customization exists: $($status.Customization.Exists)"
        Write-Host "  Customization loaded: $($status.Customization.Loaded)"

        Write-Host "`nModule details" -ForegroundColor Yellow

        $moduleStates = @{}

        foreach ($module in $status.Modules.Loaded) {
            $moduleStates[$module] = 'Loaded'
        }

        foreach ($module in $status.Modules.Skipped) {
            $moduleStates[$module] = 'Skipped'
        }

        foreach ($module in $status.Modules.Failed) {
            $moduleStates[$module] = 'Failed'
        }

        foreach ($module in $status.Modules.Missing) {
            $moduleStates[$module] = 'Missing'
        }

        foreach ($module in $status.Modules.Unaccounted) {
            if (-not $moduleStates.ContainsKey($module)) {
                $moduleStates[$module] = 'Unaccounted'
            }
        }

        foreach ($module in $status.Modules.Expected) {
            $state = if ($moduleStates.ContainsKey($module)) {
                $moduleStates[$module]
            }
            elseif ($status.Modules.Existing -contains $module) {
                'Existing'
            }
            else {
                'Unknown'
            }

            $color = switch ($state) {
                'Loaded'      { 'Green' }
                'Failed'      { 'Red' }
                'Missing'     { 'Red' }
                'Skipped'     { 'Yellow' }
                'Unaccounted' { 'Yellow' }
                default       { 'DarkGray' }
            }

            Write-Host (
                '  {0,-24} {1}' -f $module, $state
            ) -ForegroundColor $color
        }

        Write-Host "`nLoaded components" -ForegroundColor Yellow

        foreach ($component in $status.Loader.LoadedComponents) {
            Write-Host "  - $component" -ForegroundColor Green
        }

        Write-Host "`nLoader component counts" -ForegroundColor Yellow
        Write-Host "  Loaded:  $($status.Loader.LoadedComponentCount)"
        Write-Host "  Skipped: $($status.Loader.SkippedComponentCount)"
        Write-Host "  Failed:  $($status.Loader.FailedComponentCount)"

        Write-Host "`nDiagnostic availability" -ForegroundColor Yellow
        Write-Host "  Loader state: $($status.Loader.StateAvailable)"
        Write-Host "  Diagnostics:  $($status.Diagnostics.Available)"
        Write-Host "  Errors:       $($status.Diagnostics.Errors.Count)"
        Write-Host "  Warnings:     $($status.Diagnostics.Warnings.Count)"

        Write-Host "`nLoader state properties" -ForegroundColor Yellow
        $status.Loader.StateProperties | Format-List
    }

    Write-Host ''

    return $status
}

# ============================================================================
# Public command: Find-ProfileCommand
# ============================================================================

function Find-ProfileCommand {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline)]
        [ValidateNotNullOrEmpty()]
        [string]$Name,

        [switch]$All,

        [System.Management.Automation.CommandTypes[]]$CommandType
    )

    process {
        $catalogResults = @(
            Get-PwshProfileHelpCatalog | Where-Object {
                $_.Name -like "*$Name*" -or
                $_.Description -like "*$Name*" -or
                $_.Category -like "*$Name*"
            }
        )

        if ($catalogResults.Count -gt 0) {
            $catalogResults |
                Sort-Object Category, Name |
                Format-Table Category, Name, Description, Type -AutoSize
        }

        $searchCommands = (
            $All -or
            $CommandType.Count -gt 0 -or
            $catalogResults.Count -eq 0
        )

        if (-not $searchCommands) {
            return
        }

        $parameters = @{
            Name        = "*$Name*"
            ErrorAction = 'SilentlyContinue'
        }

        if ($CommandType.Count -gt 0) {
            $parameters.CommandType = $CommandType
        }

        $commands = @(Get-Command @parameters)

        if ($commands.Count -eq 0) {
            if ($catalogResults.Count -eq 0) {
                Write-Warning "No profile catalog entries or commands matched '$Name'."
            }

            return
        }

        $commands |
            Sort-Object Name, CommandType |
            Select-Object Name, CommandType, Source, Definition
    }
}

# ============================================================================
# Alias registration
# ============================================================================

foreach ($definition in $script:PwshConfig17Aliases) {
    $existing = Get-Command `
        -Name $definition.Name `
        -ErrorAction SilentlyContinue

    if ($null -ne $existing) {
        # Preserve aliases, functions, and commands owned by the user.
        continue
    }

    Set-Alias `
        -Name $definition.Name `
        -Value $definition.Target `
        -Scope Script `
        -Force
}

# ============================================================================
# Cleanup
# ============================================================================

# The inventory and catalog remain in script scope because public functions
# use them after this file has finished loading.

Remove-Variable `
    -Name @(
        'definition'
        'existing'
    ) `
    -Scope Script `
    -Force `
    -ErrorAction SilentlyContinue
