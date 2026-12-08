
#Requires -Version 7.0

<#
.SYNOPSIS
    Initializes shared PowerShell profile infrastructure.

.DESCRIPTION
    Defines shared profile paths, diagnostic state, and common helper
    functions used by the remaining profile modules.

    This module is portable across Windows, Linux, and macOS.

    It performs no network operations, installs no applications, and
    makes no persistent environment changes.

.NOTES
    This module must load before all other shared profile modules.

    It provides the foundational infrastructure:
      - PwshConfigRoot
      - PwshProfileDirectory
      - PwshConfigDiagnostics
      - Test-ProfileCommand
      - Get-ProfilePath
      - Write-ProfileMessage
      - Write-PwshConfigDiagnostic

    Loader lifecycle state remains owned by the profile entry point.
    Tool-specific and platform-specific behavior belongs in the
    corresponding modules.
#>

# ============================================================
# Profile State
# ============================================================

$script:PwshProfileDirectory = [System.IO.Path]::GetFullPath(
    $PSScriptRoot
)

# An explicit root override is supported for isolated test fixtures.
# Production execution derives the root from the installed module path.
$TestRoot = [Environment]::GetEnvironmentVariable(
    'PWSCONFIG_TEST_ROOT'
)

if (-not [string]::IsNullOrWhiteSpace($TestRoot)) {
    if (-not [System.IO.Path]::IsPathRooted($TestRoot)) {
        throw 'PWSCONFIG_TEST_ROOT must contain an absolute path.'
    }

    $script:PwshConfigRoot = [System.IO.Path]::GetFullPath(
        $TestRoot
    )
}
else {
    $script:PwshConfigRoot = [System.IO.Path]::GetFullPath(
        (Join-Path -Path $script:PwshProfileDirectory -ChildPath '..')
    )
}

# Validate the runtime layout before exposing shared path helpers.
$RequiredDirectories = @(
    'profile'
    'profile.d'
)

foreach ($Directory in $RequiredDirectories) {
    $DirectoryPath = Join-Path `
        -Path $script:PwshConfigRoot `
        -ChildPath $Directory

    if (-not (
        Test-Path `
            -LiteralPath $DirectoryPath `
            -PathType Container `
            -ErrorAction SilentlyContinue
    )) {
        throw (
            "Invalid pwsh-config runtime root: '{0}'. " +
            "Required directory '{1}' was not found." -f
            $script:PwshConfigRoot,
            $Directory
        )
    }
}

# A single collection stores module-level diagnostic messages.
# Loader lifecycle state is maintained separately by the entry point.
$script:PwshConfigDiagnostics = (
    [System.Collections.Generic.List[object]]::new()
)

# Protect foundational paths against accidental reassignment.
Set-Variable `
    -Name PwshConfigRoot `
    -Scope Script `
    -Option ReadOnly `
    -Force

Set-Variable `
    -Name PwshProfileDirectory `
    -Scope Script `
    -Option ReadOnly `
    -Force

# ============================================================
# Shared Diagnostic Functions
# ============================================================

function Write-PwshConfigDiagnostic {
    <#
    .SYNOPSIS
        Records and reports a profile module diagnostic.

    .DESCRIPTION
        Writes a consistently formatted diagnostic message to the
        appropriate PowerShell stream and records it in the shared
        diagnostic collection.

        Loaded, Skipped, and Info messages use the verbose stream.
        Warning messages use the warning stream.
        Error messages use the error stream.

        Diagnostic recording is independent of stream visibility.

    .PARAMETER Module
        The module reporting the diagnostic, such as 10-eza.

    .PARAMETER Status
        The diagnostic status: Loaded, Skipped, Warning, Error, or Info.

    .PARAMETER Message
        Optional diagnostic details.

    .OUTPUTS
        None
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Module,

        [Parameter(Mandatory)]
        [ValidateSet(
            'Loaded',
            'Skipped',
            'Warning',
            'Error',
            'Info'
        )]
        [string]$Status,

        [Parameter()]
        [AllowEmptyString()]
        [string]$Message
    )

    $ModuleName = $Module.Trim()

    if ([string]::IsNullOrWhiteSpace($ModuleName)) {
        throw 'Module cannot contain only whitespace.'
    }

    $DiagnosticMessage = if (
        [string]::IsNullOrWhiteSpace($Message)
    ) {
        $null
    }
    else {
        $Message.Trim()
    }

    $Prefix = 'pwsh-config [{0}] {1}' -f $ModuleName, $Status

    $FormattedMessage = if ($null -eq $DiagnosticMessage) {
        $Prefix
    }
    else {
        '{0}: {1}' -f $Prefix, $DiagnosticMessage
    }

    # Record first so diagnostics remain available even if the
    # configured output stream preference changes.
    [void]$script:PwshConfigDiagnostics.Add(
        [PSCustomObject]@{
            Module    = $ModuleName
            Status    = $Status
            Message   = $DiagnosticMessage
            Timestamp = [DateTimeOffset]::Now
        }
    )

    switch ($Status) {
        'Warning' {
            Write-Warning `
                -Message $FormattedMessage `
                -WarningAction Continue
        }

        'Error' {
            Write-Error `
                -Message $FormattedMessage `
                -ErrorAction Continue
        }

        default {
            Write-Verbose -Message $FormattedMessage
        }
    }
}

function Write-ProfileMessage {
    <#
    .SYNOPSIS
        Writes a consistently formatted profile message.

    .DESCRIPTION
        Writes a tagged message to the information stream.

        This helper is intended for informational profile messages,
        not module lifecycle diagnostics.

        The caller's InformationAction preference is respected.
        Messages are not added to PwshConfigDiagnostics.

    .PARAMETER Message
        The message to display.

    .PARAMETER Tag
        Optional message category.

    .OUTPUTS
        None
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Message,

        [ValidateNotNullOrEmpty()]
        [string]$Tag = 'Profile'
    )

    $MessageText = $Message.Trim()
    $TagText = $Tag.Trim()

    if ([string]::IsNullOrWhiteSpace($MessageText)) {
        throw 'Message cannot contain only whitespace.'
    }

    if ([string]::IsNullOrWhiteSpace($TagText)) {
        throw 'Tag cannot contain only whitespace.'
    }

    $FormattedMessage = '[pwsh-config][{0}] {1}' -f `
        $TagText,
        $MessageText

    Write-Information -MessageData $FormattedMessage
}

# ============================================================
# Command Discovery
# ============================================================

function Test-ProfileCommand {
    <#
    .SYNOPSIS
        Tests whether an external application is available.

    .DESCRIPTION
        Checks whether PowerShell can discover an external application
        without invoking it.

        PowerShell functions, aliases, and cmdlets are not considered
        external applications by this helper.

        Wildcard command names are supported by Get-Command.

    .PARAMETER Name
        The executable name, path, or wildcard pattern to search for.

    .OUTPUTS
        System.Boolean
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name
    )

    $CommandName = $Name.Trim()

    if ([string]::IsNullOrWhiteSpace($CommandName)) {
        return $false
    }

    $Command = Get-Command `
        -Name $CommandName `
        -CommandType Application `
        -ErrorAction SilentlyContinue |
        Select-Object -First 1

    return $null -ne $Command
}

# ============================================================
# Profile Path Resolution
# ============================================================

function Get-ProfilePath {
    <#
    .SYNOPSIS
        Returns a path relative to the profile project root.

    .DESCRIPTION
        Resolves a relative path against the profile project root.

        Absolute paths and normalized paths that escape the project
        root are rejected to prevent accidental path traversal.

        This is a lexical path check. It does not resolve symbolic
        links, junctions, or other filesystem reparse points.

        Callers that access files through the returned path must
        apply additional filesystem validation when physical path
        containment is a security requirement.

    .PARAMETER RelativePath
        The path relative to the project root.

    .OUTPUTS
        System.String
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$RelativePath
    )

    $NormalizedPath = $RelativePath.Trim()

    if ([string]::IsNullOrWhiteSpace($NormalizedPath)) {
        throw 'RelativePath cannot be empty.'
    }

    if ([System.IO.Path]::IsPathRooted($NormalizedPath)) {
        throw (
            'Get-ProfilePath requires a relative path: {0}' -f
            $RelativePath
        )
    }

    $ResolvedPath = [System.IO.Path]::GetFullPath(
        (Join-Path `
            -Path $script:PwshConfigRoot `
            -ChildPath $NormalizedPath)
    )

    $RootPath = $script:PwshConfigRoot.TrimEnd(
        [System.IO.Path]::DirectorySeparatorChar,
        [System.IO.Path]::AltDirectorySeparatorChar
    )

    # Preserve filesystem root paths such as C:\ and /.
    if ([string]::IsNullOrEmpty($RootPath)) {
        $RootPath = [System.IO.Path]::GetPathRoot(
            $script:PwshConfigRoot
        )
    }

    $RootPrefix = if (
        $RootPath.EndsWith(
            [System.IO.Path]::DirectorySeparatorChar
        ) -or
        $RootPath.EndsWith(
            [System.IO.Path]::AltDirectorySeparatorChar
        )
    ) {
        $RootPath
    }
    else {
        $RootPath + [System.IO.Path]::DirectorySeparatorChar
    }

    $PathComparison = if ($IsWindows) {
        [System.StringComparison]::OrdinalIgnoreCase
    }
    else {
        [System.StringComparison]::Ordinal
    }

    $IsInsideRoot = (
        [string]::Equals(
            $ResolvedPath,
            $RootPath,
            $PathComparison
        ) -or
        $ResolvedPath.StartsWith(
            $RootPrefix,
            $PathComparison
        )
    )

    if (-not $IsInsideRoot) {
        throw (
            'Path escapes the profile project root: {0}' -f
            $RelativePath
        )
    }

    return $ResolvedPath
}

# ============================================================
# Module Initialization Contract
# ============================================================

# This module is intentionally minimal.
#
# Shared infrastructure belongs here. Tool-specific configuration,
# optional integrations, and platform-specific behavior belong in
# their respective modules.
#
# Keep this module first in the profile loading sequence.
