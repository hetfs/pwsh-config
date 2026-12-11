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

# ---------------------------------------------------------------------------
# Module inventory
# ---------------------------------------------------------------------------

$PwshConfig17ModuleInventory = @(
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

# ---------------------------------------------------------------------------
# Command catalog
#
# Format:
# Category|Name|Description|Example|Type
#
# Do not use an unescaped pipe character in a catalog field.
# ---------------------------------------------------------------------------

$PwshConfig17Catalog = @'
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

# ---------------------------------------------------------------------------
# Alias definitions
# ---------------------------------------------------------------------------

$PwshConfig17AliasDefinitions = @(
    @{
        Name        = 'ph'
        Target      = 'Get-ProfileHelp'
        Description = 'Profile help'
    }
    @{
        Name        = 'pf'
        Target      = 'Find-ProfileCommand'
        Description = 'Find profile commands'
    }
    @{
        Name        = 'pss'
        Target      = 'Show-ProfileStatus'
        Description = 'Profile status summary'
    }
)

# ---------------------------------------------------------------------------
# Internal helpers
# ---------------------------------------------------------------------------

function Get-PwshProfileHelpDirectory {
    [CmdletBinding()]
    param()

    $PwshConfig17DirectoryVariable = Get-Variable `
        -Name 'PwshProfileDirectory' `
        -Scope Script `
        -ErrorAction SilentlyContinue

    if (
        $null -ne $PwshConfig17DirectoryVariable -and
        -not [string]::IsNullOrWhiteSpace(
            [string]$PwshConfig17DirectoryVariable.Value
        )
    ) {
        return [System.IO.Path]::GetFullPath(
            [string]$PwshConfig17DirectoryVariable.Value
        )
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
        [ValidateNotNullOrEmpty()]
        [string]$Name
    )

    $PwshConfig17Variable = Get-Variable `
        -Name $Name `
        -Scope Script `
        -ErrorAction SilentlyContinue

    if ($null -eq $PwshConfig17Variable) {
        return [pscustomobject]@{
            Available = $false
            Value     = $null
        }
    }

    return [pscustomobject]@{
        Available = $true
        Value     = $PwshConfig17Variable.Value
    }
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

function ConvertTo-PwshProfileStateArray {
    [CmdletBinding()]
    param(
        [AllowNull()]
        [object]$Value
    )

    if ($null -eq $Value) {
        return
    }

    if ($Value -is [string]) {
        if (-not [string]::IsNullOrWhiteSpace($Value)) {
            Write-Output -NoEnumerate $Value
        }

        return
    }

    foreach ($PwshConfig17Item in $Value) {
        if ($null -eq $PwshConfig17Item) {
            continue
        }

        if (
            $PwshConfig17Item -is [string] -and
            [string]::IsNullOrWhiteSpace($PwshConfig17Item)
        ) {
            continue
        }

        $PwshConfig17Item
    }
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

    foreach ($PwshConfig17PropertyName in @(
        'Message'
        'Exception'
        'Error'
        'Path'
        'Name'
    )) {
        $PwshConfig17Property = $Record.PSObject.Properties[
            $PwshConfig17PropertyName
        ]

        if (
            $null -ne $PwshConfig17Property -and
            $null -ne $PwshConfig17Property.Value -and
            -not [string]::IsNullOrWhiteSpace(
                [string]$PwshConfig17Property.Value
            )
        ) {
            return [string]$PwshConfig17Property.Value
        }
    }

    return [string]$Record
}

function ConvertTo-PwshProfileModuleName {
    [CmdletBinding()]
    param(
        [AllowNull()]
        [object]$Module
    )

    if ($null -eq $Module) {
        return ''
    }

    if ($Module -is [string]) {
        return [System.IO.Path]::GetFileName($Module)
    }

    foreach ($PwshConfig17PropertyName in @(
        'Name'
        'Module'
        'Path'
        'File'
    )) {
        $PwshConfig17Property = $Module.PSObject.Properties[
            $PwshConfig17PropertyName
        ]

        if (
            $null -ne $PwshConfig17Property -and
            -not [string]::IsNullOrWhiteSpace(
                [string]$PwshConfig17Property.Value
            )
        ) {
            return [System.IO.Path]::GetFileName(
                [string]$PwshConfig17Property.Value
            )
        }
    }

    return [string]$Module
}

function Get-PwshProfileHelpCatalog {
    [CmdletBinding()]
    param()

    foreach ($PwshConfig17Line in $script:PwshConfig17Catalog -split '\r?\n') {
        if ([string]::IsNullOrWhiteSpace($PwshConfig17Line)) {
            continue
        }

        $PwshConfig17Parts = $PwshConfig17Line -split '\|', 5

        if ($PwshConfig17Parts.Count -ne 5) {
            continue
        }

        [pscustomobject]@{
            Category    = $PwshConfig17Parts[0]
            Name        = $PwshConfig17Parts[1]
            Description = $PwshConfig17Parts[2]
            Example     = $PwshConfig17Parts[3]
            Type        = $PwshConfig17Parts[4]
        }
    }
}

function Get-PwshProfileDiagnosticState {
    [CmdletBinding()]
    param()

    $PwshConfig17LoadedState = Get-PwshProfileLoaderState `
        -Name 'PwshProfileLoadedModules'

    $PwshConfig17SkippedState = Get-PwshProfileLoaderState `
        -Name 'PwshProfileSkippedModules'

    $PwshConfig17FailedState = Get-PwshProfileLoaderState `
        -Name 'PwshProfileFailedModules'

    $PwshConfig17PlatformState = Get-PwshProfileLoaderState `
        -Name 'PwshProfilePlatform'

    $PwshConfig17PlatformStatusState = Get-PwshProfileLoaderState `
        -Name 'PwshProfilePlatformStatus'

    $PwshConfig17CustomizationState = Get-PwshProfileLoaderState `
        -Name 'PwshProfileCustomizationStatus'

    $PwshConfig17LoadErrorsState = Get-PwshProfileLoaderState `
        -Name 'PwshProfileLoadErrors'

    $PwshConfig17LoadWarningsState = Get-PwshProfileLoaderState `
        -Name 'PwshProfileLoadWarnings'

    $PwshConfig17LoaderStates = @(
        $PwshConfig17LoadedState
        $PwshConfig17SkippedState
        $PwshConfig17FailedState
        $PwshConfig17PlatformState
        $PwshConfig17PlatformStatusState
        $PwshConfig17CustomizationState
        $PwshConfig17LoadErrorsState
        $PwshConfig17LoadWarningsState
    )

    $PwshConfig17StateProperties = [pscustomobject]@{
        LoadedModules       = [bool]$PwshConfig17LoadedState.Available
        SkippedModules      = [bool]$PwshConfig17SkippedState.Available
        FailedModules       = [bool]$PwshConfig17FailedState.Available
        Platform            = [bool]$PwshConfig17PlatformState.Available
        PlatformStatus      = [bool]$PwshConfig17PlatformStatusState.Available
        CustomizationStatus = [bool]$PwshConfig17CustomizationState.Available
        LoadErrors          = [bool]$PwshConfig17LoadErrorsState.Available
        LoadWarnings        = [bool]$PwshConfig17LoadWarningsState.Available
    }

    $PwshConfig17StateAvailable = (
        @(
            $PwshConfig17LoaderStates | Where-Object {
                -not $_.Available
            }
        ).Count -eq 0
    )

    $PwshConfig17Platform = if ($PwshConfig17PlatformState.Available) {
        [string]$PwshConfig17PlatformState.Value
    }
    else {
        Get-PwshProfilePlatformName
    }

    $PwshConfig17PlatformStatus = if (
        $PwshConfig17PlatformStatusState.Available
    ) {
        [string]$PwshConfig17PlatformStatusState.Value
    }
    else {
        'Not reported by loader'
    }

    $PwshConfig17CustomizationStatus = if (
        $PwshConfig17CustomizationState.Available
    ) {
        [string]$PwshConfig17CustomizationState.Value
    }
    else {
        'Not reported by loader'
    }

    [pscustomobject]@{
        StateAvailable  = [bool]$PwshConfig17StateAvailable
        StateProperties = $PwshConfig17StateProperties

        LoadedModules = @(
            ConvertTo-PwshProfileStateArray `
                -Value $PwshConfig17LoadedState.Value
        )

        SkippedModules = @(
            ConvertTo-PwshProfileStateArray `
                -Value $PwshConfig17SkippedState.Value
        )

        FailedModules = @(
            ConvertTo-PwshProfileStateArray `
                -Value $PwshConfig17FailedState.Value
        )

        Platform            = $PwshConfig17Platform
        PlatformStatus      = $PwshConfig17PlatformStatus
        CustomizationStatus = $PwshConfig17CustomizationStatus

        LoadErrors = @(
            ConvertTo-PwshProfileStateArray `
                -Value $PwshConfig17LoadErrorsState.Value
        )

        LoadWarnings = @(
            ConvertTo-PwshProfileStateArray `
                -Value $PwshConfig17LoadWarningsState.Value
        )
    }
}

# ---------------------------------------------------------------------------
# Get-ProfileHelp
# ---------------------------------------------------------------------------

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

    $PwshConfig17Results = @(Get-PwshProfileHelpCatalog)

    if (-not [string]::IsNullOrWhiteSpace($Category)) {
        $PwshConfig17Results = @(
            $PwshConfig17Results | Where-Object {
                $_.Category -like "*$Category*"
            }
        )
    }

    if (-not [string]::IsNullOrWhiteSpace($Name)) {
        $PwshConfig17Results = @(
            $PwshConfig17Results | Where-Object {
                $_.Name -like "*$Name*" -or
                $_.Description -like "*$Name*" -or
                $_.Category -like "*$Name*"
            }
        )
    }

    if ($PwshConfig17Results.Count -eq 0) {
        Write-Warning 'No matching profile commands were found.'
        return
    }

    if ($Detailed) {
        $PwshConfig17Results |
            Sort-Object Category, Name |
            Format-List Category, Name, Description, Example, Type

        return
    }

    $PwshConfig17Results |
        Sort-Object Category, Name |
        Format-Table Category, Name, Description -AutoSize
}

# ---------------------------------------------------------------------------
# Get-ProfileStatus
# ---------------------------------------------------------------------------

function Get-ProfileStatus {
    [CmdletBinding()]
    param()

    $PwshConfig17ProfileDirectory = Get-PwshProfileHelpDirectory

    if ([string]::IsNullOrWhiteSpace($PwshConfig17ProfileDirectory)) {
        $PwshConfig17RuntimeRoot = $null
    }
    else {
        $PwshConfig17RuntimeRoot = Split-Path `
            -Path $PwshConfig17ProfileDirectory `
            -Parent
    }

    $PwshConfig17ModuleDirectory = if (
        $null -ne $PwshConfig17RuntimeRoot
    ) {
        Join-Path -Path $PwshConfig17RuntimeRoot -ChildPath 'profile'
    }
    else {
        $null
    }

    $PwshConfig17DiagnosticState = Get-PwshProfileDiagnosticState

    $PwshConfig17LoadedModules = @(
        $PwshConfig17DiagnosticState.LoadedModules |
            ForEach-Object {
                ConvertTo-PwshProfileModuleName $_
            } |
            Where-Object {
                -not [string]::IsNullOrWhiteSpace($_)
            }
    )

    $PwshConfig17SkippedModules = @(
        $PwshConfig17DiagnosticState.SkippedModules |
            ForEach-Object {
                ConvertTo-PwshProfileModuleName $_
            } |
            Where-Object {
                -not [string]::IsNullOrWhiteSpace($_)
            }
    )

    $PwshConfig17FailedModules = @(
        $PwshConfig17DiagnosticState.FailedModules |
            ForEach-Object {
                ConvertTo-PwshProfileModuleName $_
            } |
            Where-Object {
                -not [string]::IsNullOrWhiteSpace($_)
            }
    )

    $PwshConfig17ExpectedModules = @(
        $script:PwshConfig17ModuleInventory
    )

    $PwshConfig17ExistingModules = @()
    $PwshConfig17MissingModules = @()

    if (
        -not [string]::IsNullOrWhiteSpace($PwshConfig17ModuleDirectory) -and
        (Test-Path -LiteralPath $PwshConfig17ModuleDirectory -PathType Container)
    ) {
        foreach ($PwshConfig17Module in $PwshConfig17ExpectedModules) {
            $PwshConfig17ModulePath = Join-Path `
                -Path $PwshConfig17ModuleDirectory `
                -ChildPath $PwshConfig17Module

            if (Test-Path -LiteralPath $PwshConfig17ModulePath -PathType Leaf) {
                $PwshConfig17ExistingModules += $PwshConfig17Module
            }
            else {
                $PwshConfig17MissingModules += $PwshConfig17Module
            }
        }
    }
    else {
        $PwshConfig17MissingModules = @($PwshConfig17ExpectedModules)
    }

    $PwshConfig17UnaccountedModules = @(
        foreach ($PwshConfig17Module in $PwshConfig17ExpectedModules) {
            if (
                $PwshConfig17LoadedModules -notcontains $PwshConfig17Module -and
                $PwshConfig17SkippedModules -notcontains $PwshConfig17Module -and
                $PwshConfig17FailedModules -notcontains $PwshConfig17Module
            ) {
                $PwshConfig17Module
            }
        }
    )

    $PwshConfig17PlatformName = $PwshConfig17DiagnosticState.Platform

    $PwshConfig17PlatformFile = switch ($PwshConfig17PlatformName) {
        'Windows' { 'windows.ps1' }
        'Linux'   { 'linux.ps1' }
        'macOS'   { 'macos.ps1' }
        default   { $null }
    }

    $PwshConfig17PlatformPath = if (
        $null -ne $PwshConfig17PlatformFile -and
        $null -ne $PwshConfig17RuntimeRoot
    ) {
        $PwshConfig17PlatformDirectory = Join-Path `
            -Path $PwshConfig17RuntimeRoot `
            -ChildPath 'profile.d'

        Join-Path `
            -Path $PwshConfig17PlatformDirectory `
            -ChildPath $PwshConfig17PlatformFile
    }
    else {
        $null
    }

    $PwshConfig17PlatformFileExists = (
        $null -ne $PwshConfig17PlatformPath -and
        (Test-Path -LiteralPath $PwshConfig17PlatformPath -PathType Leaf)
    )

    $PwshConfig17CustomizationPath = if (
        $null -ne $PwshConfig17RuntimeRoot
    ) {
        $PwshConfig17ProfileRoot = Split-Path `
            -Path $PwshConfig17RuntimeRoot `
            -Parent

        Join-Path `
            -Path $PwshConfig17ProfileRoot `
            -ChildPath 'HETFSCustom.ps1'
    }
    else {
        $null
    }

    $PwshConfig17CustomizationExists = (
        $null -ne $PwshConfig17CustomizationPath -and
        (Test-Path -LiteralPath $PwshConfig17CustomizationPath -PathType Leaf)
    )

    $PwshConfig17LoadErrors = @(
        $PwshConfig17DiagnosticState.LoadErrors
    )

    $PwshConfig17LoadWarnings = @(
        $PwshConfig17DiagnosticState.LoadWarnings
    )

    $PwshConfig17SummaryStatus = 'OK'
    $PwshConfig17SummaryReasons = [System.Collections.Generic.List[string]]::new()

    if (-not $PwshConfig17DiagnosticState.StateAvailable) {
        $PwshConfig17SummaryStatus = 'UNKNOWN'
        $PwshConfig17SummaryReasons.Add(
            'One or more loader diagnostic variables are unavailable.'
        )
    }

    if (
        $PwshConfig17MissingModules.Count -gt 0 -or
        $PwshConfig17FailedModules.Count -gt 0 -or
        $PwshConfig17LoadErrors.Count -gt 0 -or
        $PwshConfig17UnaccountedModules.Count -gt 0
    ) {
        $PwshConfig17SummaryStatus = 'REVIEW'
        $PwshConfig17SummaryReasons.Add(
            'The runtime has missing, unaccounted for, or failed modules, or loader errors.'
        )
    }

    if ($PwshConfig17DiagnosticState.PlatformStatus -eq 'Failed') {
        $PwshConfig17SummaryStatus = 'REVIEW'
        $PwshConfig17SummaryReasons.Add(
            'The platform-specific profile extension failed to load.'
        )
    }

    if (
        $null -ne $PwshConfig17PlatformFile -and
        -not $PwshConfig17PlatformFileExists
    ) {
        $PwshConfig17SummaryStatus = 'REVIEW'
        $PwshConfig17SummaryReasons.Add(
            'The platform-specific profile extension file is missing.'
        )
    }

    if ($PwshConfig17SummaryReasons.Count -eq 0) {
        $PwshConfig17SummaryReasons.Add(
            'The profile runtime passed the available checks.'
        )
    }

    $PwshConfig17CustomizationStatus = if (
        $PwshConfig17CustomizationExists
    ) {
        $PwshConfig17DiagnosticState.CustomizationStatus
    }
    else {
        'NotFound'
    }

    $PwshConfig17ModuleStatus = [pscustomobject]@{
        Expected    = @($PwshConfig17ExpectedModules)
        Existing    = @($PwshConfig17ExistingModules)
        Missing     = @($PwshConfig17MissingModules)
        Loaded      = @($PwshConfig17LoadedModules)
        Skipped     = @($PwshConfig17SkippedModules)
        Failed      = @($PwshConfig17FailedModules)
        Unaccounted = @($PwshConfig17UnaccountedModules)

        Count = [pscustomobject]@{
            Expected    = $PwshConfig17ExpectedModules.Count
            Existing    = $PwshConfig17ExistingModules.Count
            Loaded      = $PwshConfig17LoadedModules.Count
            Skipped     = $PwshConfig17SkippedModules.Count
            Failed      = $PwshConfig17FailedModules.Count
            Missing     = $PwshConfig17MissingModules.Count
            Unaccounted = $PwshConfig17UnaccountedModules.Count
        }
    }

    $PwshConfig17PlatformStatus = [pscustomobject]@{
        Name       = $PwshConfig17PlatformName
        Status     = $PwshConfig17DiagnosticState.PlatformStatus
        File       = $PwshConfig17PlatformFile
        Path       = $PwshConfig17PlatformPath
        FileExists = [bool]$PwshConfig17PlatformFileExists
    }

    $PwshConfig17Customization = [pscustomobject]@{
        Status   = $PwshConfig17CustomizationStatus
        Path     = $PwshConfig17CustomizationPath
        Exists   = [bool]$PwshConfig17CustomizationExists
        Required = $false
    }

    $PwshConfig17Loader = [pscustomobject]@{
        StateAvailable  = [bool]$PwshConfig17DiagnosticState.StateAvailable
        StateProperties = $PwshConfig17DiagnosticState.StateProperties
        Platform        = $PwshConfig17DiagnosticState.Platform
        PlatformStatus  = $PwshConfig17DiagnosticState.PlatformStatus
        LoadedModules   = @($PwshConfig17LoadedModules)
        SkippedModules  = @($PwshConfig17SkippedModules)
        FailedModules   = @($PwshConfig17FailedModules)
        LoadErrors      = @($PwshConfig17LoadErrors)
        LoadWarnings    = @($PwshConfig17LoadWarnings)
    }

    [pscustomobject]@{
        Summary = [pscustomobject]@{
            Status  = $PwshConfig17SummaryStatus
            Message = @($PwshConfig17SummaryReasons)
        }

        Runtime = [pscustomobject]@{
            Root             = $PwshConfig17RuntimeRoot
            ProfileDirectory = $PwshConfig17ProfileDirectory
            Exists           = (
                $null -ne $PwshConfig17RuntimeRoot -and
                (Test-Path -LiteralPath $PwshConfig17RuntimeRoot -PathType Container)
            )
        }

        Loader        = $PwshConfig17Loader
        Modules       = $PwshConfig17ModuleStatus
        Platform      = $PwshConfig17PlatformStatus
        Customization = $PwshConfig17Customization

        Diagnostics = [pscustomobject]@{
            Available   = [bool]$PwshConfig17DiagnosticState.StateAvailable
            Errors      = @($PwshConfig17LoadErrors)
            Warnings    = @($PwshConfig17LoadWarnings)
            HasErrors   = ($PwshConfig17LoadErrors.Count -gt 0)
            HasWarnings = ($PwshConfig17LoadWarnings.Count -gt 0)
        }
    }
}

# ---------------------------------------------------------------------------
# Show-ProfileStatus
# ---------------------------------------------------------------------------

function Show-ProfileStatus {
    <#
    .SYNOPSIS
        Displays profile runtime status.

    .DESCRIPTION
        Displays the runtime summary, loader state, module inventory,
        platform extension, customization status, and diagnostics.

    .PARAMETER Detailed
        Displays individual module states and diagnostic details.

    .EXAMPLE
        Show-ProfileStatus

    .EXAMPLE
        Show-ProfileStatus -Detailed
    #>

    [CmdletBinding()]
    param(
        [switch]$Detailed
    )

    $PwshConfig17Status = Get-ProfileStatus

    if ($null -eq $PwshConfig17Status) {
        Write-Warning 'Profile status information is unavailable.'
        return
    }

    $PwshConfig17SummaryColor = switch (
        $PwshConfig17Status.Summary.Status
    ) {
        'OK'      { 'Green' }
        'REVIEW'  { 'Red' }
        'UNKNOWN' { 'Yellow' }
        default   { 'Yellow' }
    }

    Write-Host ''
    Write-Host 'PowerShell Profile Status' -ForegroundColor Cyan
    Write-Host '=========================' -ForegroundColor Cyan

    Write-Host (
        'Overall status: {0}' -f $PwshConfig17Status.Summary.Status
    ) -ForegroundColor $PwshConfig17SummaryColor

    Write-Host (
        'Runtime: {0}' -f $PwshConfig17Status.Runtime.Root
    )

    Write-Host (
        'Platform: {0}' -f $PwshConfig17Status.Platform.Name
    )

    Write-Host (
        'Platform profile: {0}' -f $PwshConfig17Status.Platform.Status
    )

    Write-Host (
        'Customization: {0}' -f $PwshConfig17Status.Customization.Status
    )

    Write-Host (
        'Loader state available: {0}' -f
        $PwshConfig17Status.Loader.StateAvailable
    )

    Write-Host "`nModule summary" -ForegroundColor Yellow

    Write-Host (
        '  Expected:     {0}' -f $PwshConfig17Status.Modules.Count.Expected
    )

    Write-Host (
        '  Existing:     {0}' -f $PwshConfig17Status.Modules.Count.Existing
    )

    Write-Host (
        '  Loaded:       {0}' -f $PwshConfig17Status.Modules.Count.Loaded
    )

    Write-Host (
        '  Skipped:      {0}' -f $PwshConfig17Status.Modules.Count.Skipped
    )

    Write-Host (
        '  Failed:       {0}' -f $PwshConfig17Status.Modules.Count.Failed
    )

    Write-Host (
        '  Missing:      {0}' -f $PwshConfig17Status.Modules.Count.Missing
    )

    Write-Host (
        '  Unaccounted:  {0}' -f $PwshConfig17Status.Modules.Count.Unaccounted
    )

    foreach ($PwshConfig17Message in $PwshConfig17Status.Summary.Message) {
        if (-not [string]::IsNullOrWhiteSpace([string]$PwshConfig17Message)) {
            Write-Host (
                '  - {0}' -f $PwshConfig17Message
            ) -ForegroundColor $PwshConfig17SummaryColor
        }
    }

    if ($PwshConfig17Status.Modules.Missing.Count -gt 0) {
        Write-Host "`nMissing profile modules" -ForegroundColor Red

        foreach ($PwshConfig17Module in $PwshConfig17Status.Modules.Missing) {
            Write-Host "  - $PwshConfig17Module" -ForegroundColor Red
        }
    }

    if ($PwshConfig17Status.Modules.Failed.Count -gt 0) {
        Write-Host "`nFailed profile modules" -ForegroundColor Red

        foreach ($PwshConfig17Module in $PwshConfig17Status.Modules.Failed) {
            Write-Host "  - $PwshConfig17Module" -ForegroundColor Red
        }
    }

    if ($PwshConfig17Status.Modules.Unaccounted.Count -gt 0) {
        Write-Host "`nUnaccounted profile modules" -ForegroundColor Yellow

        foreach ($PwshConfig17Module in $PwshConfig17Status.Modules.Unaccounted) {
            Write-Host "  - $PwshConfig17Module" -ForegroundColor Yellow
        }
    }

    if ($PwshConfig17Status.Loader.LoadErrors.Count -gt 0) {
        Write-Host "`nLoader errors" -ForegroundColor Red

        foreach ($PwshConfig17Record in $PwshConfig17Status.Loader.LoadErrors) {
            $PwshConfig17Message = Get-PwshProfileRecordMessage `
                -Record $PwshConfig17Record

            Write-Host "  - $PwshConfig17Message" -ForegroundColor Red
        }
    }

    if ($PwshConfig17Status.Loader.LoadWarnings.Count -gt 0) {
        Write-Host "`nLoader warnings" -ForegroundColor Yellow

        foreach ($PwshConfig17Record in $PwshConfig17Status.Loader.LoadWarnings) {
            $PwshConfig17Message = Get-PwshProfileRecordMessage `
                -Record $PwshConfig17Record

            Write-Host "  - $PwshConfig17Message" -ForegroundColor Yellow
        }
    }

    if ($Detailed) {
        Write-Host "`nRuntime details" -ForegroundColor Yellow

        Write-Host (
            '  Profile directory: {0}' -f
            $PwshConfig17Status.Runtime.ProfileDirectory
        )

        Write-Host (
            '  Runtime exists:    {0}' -f
            $PwshConfig17Status.Runtime.Exists
        )

        Write-Host (
            '  Platform file:     {0}' -f
            $PwshConfig17Status.Platform.File
        )

        Write-Host (
            '  Platform path:     {0}' -f
            $PwshConfig17Status.Platform.Path
        )

        Write-Host (
            '  Platform file exists: {0}' -f
            $PwshConfig17Status.Platform.FileExists
        )

        Write-Host (
            '  Customization path: {0}' -f
            $PwshConfig17Status.Customization.Path
        )

        Write-Host (
            '  Customization exists: {0}' -f
            $PwshConfig17Status.Customization.Exists
        )

        Write-Host "`nModule details" -ForegroundColor Yellow

        $PwshConfig17ModuleStates = @{}

        foreach ($PwshConfig17Module in $PwshConfig17Status.Modules.Loaded) {
            $PwshConfig17ModuleStates[$PwshConfig17Module] = 'Loaded'
        }

        foreach ($PwshConfig17Module in $PwshConfig17Status.Modules.Skipped) {
            $PwshConfig17ModuleStates[$PwshConfig17Module] = 'Skipped'
        }

        foreach ($PwshConfig17Module in $PwshConfig17Status.Modules.Failed) {
            $PwshConfig17ModuleStates[$PwshConfig17Module] = 'Failed'
        }

        foreach ($PwshConfig17Module in $PwshConfig17Status.Modules.Missing) {
            $PwshConfig17ModuleStates[$PwshConfig17Module] = 'Missing'
        }

        foreach ($PwshConfig17Module in $PwshConfig17Status.Modules.Unaccounted) {
            if (-not $PwshConfig17ModuleStates.ContainsKey($PwshConfig17Module)) {
                $PwshConfig17ModuleStates[$PwshConfig17Module] = 'Unaccounted'
            }
        }

        foreach ($PwshConfig17Module in $PwshConfig17Status.Modules.Expected) {
            $PwshConfig17ModuleState = if (
                $PwshConfig17ModuleStates.ContainsKey($PwshConfig17Module)
            ) {
                $PwshConfig17ModuleStates[$PwshConfig17Module]
            }
            elseif ($PwshConfig17Status.Modules.Existing -contains $PwshConfig17Module) {
                'Existing'
            }
            else {
                'Unknown'
            }

            $PwshConfig17ModuleColor = switch ($PwshConfig17ModuleState) {
                'Loaded'      { 'Green' }
                'Failed'      { 'Red' }
                'Missing'     { 'Red' }
                'Skipped'     { 'Yellow' }
                'Unaccounted' { 'Yellow' }
                'Existing'    { 'DarkGray' }
                default       { 'Yellow' }
            }

            Write-Host (
                '  {0,-24} {1}' -f
                $PwshConfig17Module,
                $PwshConfig17ModuleState
            ) -ForegroundColor $PwshConfig17ModuleColor
        }

        Write-Host "`nDiagnostic availability" -ForegroundColor Yellow

        Write-Host (
            '  Loader state: {0}' -f
            $PwshConfig17Status.Loader.StateAvailable
        )

        Write-Host (
            '  Diagnostics:  {0}' -f
            $PwshConfig17Status.Diagnostics.Available
        )

        Write-Host (
            '  Errors:       {0}' -f
            $PwshConfig17Status.Diagnostics.Errors.Count
        )

        Write-Host (
            '  Warnings:     {0}' -f
            $PwshConfig17Status.Diagnostics.Warnings.Count
        )

        if ($PwshConfig17Status.Loader.StateProperties) {
            Write-Host "`nLoader state properties" -ForegroundColor Yellow

            $PwshConfig17Status.Loader.StateProperties |
                Format-List
        }
    }

    Write-Host ''

    return $PwshConfig17Status
}

# ---------------------------------------------------------------------------
# Find-ProfileCommand
# ---------------------------------------------------------------------------

function Find-ProfileCommand {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline)]
        [ValidateNotNullOrEmpty()]
        [string]$Name,

        [Parameter()]
        [switch]$All,

        [Parameter()]
        [System.Management.Automation.CommandTypes[]]$CommandType
    )

    process {
        $PwshConfig17CatalogResults = @(
            Get-PwshProfileHelpCatalog | Where-Object {
                $_.Name -like "*$Name*" -or
                $_.Description -like "*$Name*" -or
                $_.Category -like "*$Name*"
            }
        )

        if ($PwshConfig17CatalogResults.Count -gt 0) {
            $PwshConfig17CatalogResults |
                Sort-Object Category, Name |
                Format-Table Category, Name, Description, Type -AutoSize
        }

        $PwshConfig17SearchCommands = (
            $All -or
            $CommandType.Count -gt 0 -or
            $PwshConfig17CatalogResults.Count -eq 0
        )

        if (-not $PwshConfig17SearchCommands) {
            return
        }

        $PwshConfig17GetCommandParameters = @{
            Name        = "*$Name*"
            ErrorAction = 'SilentlyContinue'
        }

        if ($CommandType.Count -gt 0) {
            $PwshConfig17GetCommandParameters.CommandType = $CommandType
        }

        $PwshConfig17Commands = @(
            Get-Command @PwshConfig17GetCommandParameters
        )

        if ($PwshConfig17Commands.Count -eq 0) {
            if ($PwshConfig17CatalogResults.Count -eq 0) {
                Write-Warning "No profile catalog entries or commands matched '$Name'."
            }

            return
        }

        $PwshConfig17Commands |
            Sort-Object Name, CommandType |
            Select-Object Name, CommandType, Source, Definition
    }
}

# ---------------------------------------------------------------------------
# Alias registration
# ---------------------------------------------------------------------------

foreach ($PwshConfig17AliasDefinition in $PwshConfig17AliasDefinitions) {
    $PwshConfig17ExistingCommand = Get-Command `
        -Name $PwshConfig17AliasDefinition.Name `
        -ErrorAction SilentlyContinue

    if ($null -ne $PwshConfig17ExistingCommand) {
        if (
            $PwshConfig17ExistingCommand.CommandType -eq 'Alias' -and
            $PwshConfig17ExistingCommand.Definition -eq
                $PwshConfig17AliasDefinition.Target
        ) {
            continue
        }

        # Do not replace commands or aliases owned by PowerShell or the user.
        continue
    }

    Set-Alias `
        -Name $PwshConfig17AliasDefinition.Name `
        -Value $PwshConfig17AliasDefinition.Target `
        -Scope Script `
        -Force
}

# ---------------------------------------------------------------------------
# Cleanup temporary variables
#
# The catalog and module inventory remain in script scope because the
# public functions use them after this file has finished loading.
# ---------------------------------------------------------------------------

$PwshConfig17TemporaryVariables = @(
    'PwshConfig17AliasDefinitions'
    'PwshConfig17AliasDefinition'
    'PwshConfig17ExistingCommand'
    'PwshConfig17TemporaryVariables'
)

foreach ($PwshConfig17TemporaryVariable in $PwshConfig17TemporaryVariables) {
    Remove-Variable `
        -Name $PwshConfig17TemporaryVariable `
        -Scope Script `
        -Force `
        -ErrorAction SilentlyContinue
}
