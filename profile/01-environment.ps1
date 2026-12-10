#Requires -Version 7.0

<#
.SYNOPSIS
    Configures the PowerShell profile environment.

.DESCRIPTION
    Provides helpers for managing the current process environment.

    Changes are session-scoped. This module does not modify persistent
    user or machine environment variables.

    Responsibilities:
      - Manage the current process PATH.
      - Add existing user-level tool directories.
      - Preserve unrelated PATH entries.
      - Maintain deterministic user-directory ordering.
      - Report environment configuration diagnostics.

    By default, existing ~/.local/bin and ~/.cargo/bin directories
    are configured automatically when the profile loads.

    Automatic initialization can be disabled by setting:

        PWSH_CONFIG_SKIP_USER_PATHS=1

    Add-ProfileUserPaths remains available when automatic
    initialization is disabled.

.NOTES
    Load order:
      This module expects 00-core.ps1 to provide
      Write-PwshConfigDiagnostic. A local diagnostic fallback is used
      when the core function is unavailable.

    PATH changes affect only the current PowerShell process.

    Module ownership marker:
      pwsh-config:01-environment:v2
#>

& {
    $ModuleMarker = 'pwsh-config:01-environment:v2'

    # ========================================================
    # Internal Function Definitions
    # ========================================================

    $FunctionDefinitions = [ordered]@{

        '__PwshConfig01V2_WriteDiagnostic' = {

            [CmdletBinding()]
            param(
                [Parameter(Mandatory)]
                [ValidateSet('Loaded', 'Skipped', 'Warning', 'Error', 'Info')]
                [string]$Status,

                [Parameter(Mandatory)]
                [AllowEmptyString()]
                [string]$Message
            )

            if ($false) {
                'pwsh-config:01-environment:v2'
            }

            $CoreDiagnostic = Get-Command `
                -Name 'Write-PwshConfigDiagnostic' `
                -CommandType Function `
                -ErrorAction SilentlyContinue

            if ($null -ne $CoreDiagnostic) {
                Write-PwshConfigDiagnostic `
                    -Module '01-environment' `
                    -Status $Status `
                    -Message $Message

                return
            }

            $FullMessage = 'pwsh-config [01-environment] {0}: {1}' -f
                $Status,
                $Message

            switch ($Status) {
                'Warning' {
                    Write-Warning -Message $FullMessage
                }

                'Error' {
                    Write-Error `
                        -Message $FullMessage `
                        -ErrorAction Continue
                }

                default {
                    Write-Verbose -Message $FullMessage
                }
            }
        }

        '__PwshConfig01V2_NormalizePath' = {

            [CmdletBinding()]
            param(
                [Parameter(Mandatory)]
                [AllowEmptyString()]
                [string]$Path
            )

            if ($false) {
                'pwsh-config:01-environment:v2'
            }

            $Candidate = $Path.Trim()

            if ([string]::IsNullOrWhiteSpace($Candidate)) {
                throw 'The supplied path is empty.'
            }

            # Remove matching surrounding quotes. Reject unmatched quotes.
            $StartsWithQuote = (
                $Candidate.StartsWith('"') -or
                $Candidate.StartsWith("'")
            )

            $EndsWithQuote = (
                $Candidate.EndsWith('"') -or
                $Candidate.EndsWith("'")
            )

            if ($StartsWithQuote -or $EndsWithQuote) {
                if (
                    $Candidate.Length -lt 2 -or
                    $Candidate[0] -ne $Candidate[$Candidate.Length - 1]
                ) {
                    throw 'The supplied path contains unmatched surrounding quotes.'
                }

                $Candidate = $Candidate.Substring(
                    1,
                    $Candidate.Length - 2
                )
            }

            if ([string]::IsNullOrWhiteSpace($Candidate)) {
                throw 'The supplied path is empty after quote removal.'
            }

            $Candidate = [Environment]::ExpandEnvironmentVariables(
                $Candidate
            )

            return [System.IO.Path]::GetFullPath($Candidate)
        }

        # ====================================================
        # Public Function: Add-ProfilePath
        # ====================================================

        'Add-ProfilePath' = {

            <#
            .SYNOPSIS
                Adds or repositions a directory in the current process PATH.

            .DESCRIPTION
                Adds a directory to PATH without creating duplicate
                normalized entries.

                Existing matching entries are repositioned when necessary.
                Unrelated entries retain their original relative order.

                Path comparisons are case-insensitive on Windows and
                case-sensitive on Unix-like platforms.

                Changes affect only the current PowerShell process.

            .PARAMETER Path
                Directory to add to PATH.

            .PARAMETER Position
                Prepend places the directory first.
                Append places the directory last.

            .OUTPUTS
                System.Boolean
                True when PATH was changed; otherwise, False.
            #>

            [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Low')]
            param(
                [Parameter(Mandatory)]
                [ValidateNotNullOrEmpty()]
                [string]$Path,

                [ValidateSet('Prepend', 'Append')]
                [string]$Position = 'Prepend'
            )

            if ($false) {
                'pwsh-config:01-environment:v2'
            }

            try {
                $ResolvedPath = __PwshConfig01V2_NormalizePath -Path $Path
            }
            catch {
                __PwshConfig01V2_WriteDiagnostic `
                    -Status 'Warning' `
                    -Message (
                        "Invalid PATH directory '{0}': {1}" -f
                        $Path,
                        $_.Exception.Message
                    )

                return $false
            }

            if (-not (Test-Path `
                -LiteralPath $ResolvedPath `
                -PathType Container `
                -ErrorAction SilentlyContinue)) {

                __PwshConfig01V2_WriteDiagnostic `
                    -Status 'Skipped' `
                    -Message "PATH directory does not exist: $ResolvedPath"

                return $false
            }

            $PathSeparator = [string][System.IO.Path]::PathSeparator

            $PathComparison = if ($IsWindows) {
                [System.StringComparison]::OrdinalIgnoreCase
            }
            else {
                [System.StringComparison]::Ordinal
            }

            $CurrentPath = [string]$env:PATH
            $CurrentEntries = @()

            if (-not [string]::IsNullOrWhiteSpace($CurrentPath)) {
                $CurrentEntries = @(
                    $CurrentPath -split [regex]::Escape($PathSeparator) |
                        Where-Object {
                            -not [string]::IsNullOrWhiteSpace($_)
                        }
                )
            }

            # Remove all normalized occurrences of the target directory.
            # Preserve unrelated entries in their original order.
            $RemainingEntries = [System.Collections.Generic.List[string]]::new()

            foreach ($Entry in $CurrentEntries) {
                $NormalizedEntry = $null

                try {
                    $NormalizedEntry = __PwshConfig01V2_NormalizePath `
                        -Path $Entry
                }
                catch {
                    # Preserve entries that cannot be normalized.
                }

                if (
                    $null -ne $NormalizedEntry -and
                    [string]::Equals(
                        $NormalizedEntry,
                        $ResolvedPath,
                        $PathComparison
                    )
                ) {
                    continue
                }

                $RemainingEntries.Add($Entry)
            }

            if ($Position -eq 'Prepend') {
                $UpdatedEntries = @($ResolvedPath) + @($RemainingEntries.ToArray())
            }
            else {
                $UpdatedEntries = @($RemainingEntries.ToArray()) + @($ResolvedPath)
            }

            $UpdatedPath = $UpdatedEntries -join $PathSeparator

            if ([string]::Equals(
                $CurrentPath,
                $UpdatedPath,
                [System.StringComparison]::Ordinal
            )) {
                __PwshConfig01V2_WriteDiagnostic `
                    -Status 'Info' `
                    -Message "PATH already contains '$ResolvedPath' in the requested position."

                return $false
            }

            if (-not $PSCmdlet.ShouldProcess(
                'Current process PATH',
                "Add or reposition '$ResolvedPath' ($Position)"
            )) {
                return $false
            }

            $env:PATH = $UpdatedPath

            __PwshConfig01V2_WriteDiagnostic `
                -Status 'Info' `
                -Message "Configured PATH ($Position): $ResolvedPath"

            return $true
        }

        # ====================================================
        # Public Function: Add-ProfileUserPaths
        # ====================================================

        'Add-ProfileUserPaths' = {

            <#
            .SYNOPSIS
                Adds existing user-level tool directories to PATH.

            .DESCRIPTION
                Configures these directories when they exist:

                  - ~/.local/bin
                  - ~/.cargo/bin

                Existing matching entries are repositioned to enforce
                the declared order. Duplicate matching entries are removed.

                Unrelated PATH entries retain their original relative order.
                Entries that cannot be normalized are preserved.

                Empty PATH entries are removed when PATH is rebuilt.

                Changes affect only the current PowerShell process.

            .PARAMETER Position
                Prepend places the configured directories first.
                Append places them last.

            .OUTPUTS
                PSCustomObject[]
                One result per configured user directory.
            #>

            [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Low')]
            param(
                [ValidateSet('Prepend', 'Append')]
                [string]$Position = 'Prepend'
            )

            if ($false) {
                'pwsh-config:01-environment:v2'
            }

            $Results = [System.Collections.Generic.List[object]]::new()

            if ([string]::IsNullOrWhiteSpace($HOME)) {
                __PwshConfig01V2_WriteDiagnostic `
                    -Status 'Warning' `
                    -Message 'HOME is not set; skipping user tool directory configuration.'

                $Results.Add(
                    [PSCustomObject]@{
                        Path          = $null
                        Exists        = $false
                        WasPresent    = $false
                        Added         = $false
                        ExistingCount = 0
                        Position      = $Position
                        WouldChange   = $false
                        Status        = 'Skipped'
                    }
                )

                return $Results.ToArray()
            }

            $UserPathEntries = @(
                (Join-Path -Path $HOME -ChildPath '.local/bin')
                (Join-Path -Path $HOME -ChildPath '.cargo/bin')
            )

            $ValidEntries = [System.Collections.Generic.List[object]]::new()

            foreach ($Entry in $UserPathEntries) {
                if (-not (Test-Path `
                    -LiteralPath $Entry `
                    -PathType Container `
                    -ErrorAction SilentlyContinue)) {

                    $Results.Add(
                        [PSCustomObject]@{
                            Path          = $Entry
                            Exists        = $false
                            WasPresent    = $false
                            Added         = $false
                            ExistingCount = 0
                            Position      = $Position
                            WouldChange   = $false
                            Status        = 'Skipped'
                        }
                    )

                    __PwshConfig01V2_WriteDiagnostic `
                        -Status 'Skipped' `
                        -Message "User tool directory does not exist: $Entry"

                    continue
                }

                try {
                    $ResolvedPath = __PwshConfig01V2_NormalizePath `
                        -Path $Entry
                }
                catch {
                    $Results.Add(
                        [PSCustomObject]@{
                            Path          = $Entry
                            Exists        = $false
                            WasPresent    = $false
                            Added         = $false
                            ExistingCount = 0
                            Position      = $Position
                            WouldChange   = $false
                            Status        = 'Warning'
                        }
                    )

                    __PwshConfig01V2_WriteDiagnostic `
                        -Status 'Warning' `
                        -Message (
                            "Invalid user tool directory '{0}': {1}" -f
                            $Entry,
                            $_.Exception.Message
                        )

                    continue
                }

                $ValidEntries.Add(
                    [PSCustomObject]@{
                        Path          = $ResolvedPath
                        ExistingCount = 0
                        ExistingIndex = -1
                    }
                )
            }

            if ($ValidEntries.Count -eq 0) {
                return $Results.ToArray()
            }

            $PathSeparator = [string][System.IO.Path]::PathSeparator

            $PathComparison = if ($IsWindows) {
                [System.StringComparison]::OrdinalIgnoreCase
            }
            else {
                [System.StringComparison]::Ordinal
            }

            $CurrentPath = [string]$env:PATH
            $CurrentEntries = @()

            if (-not [string]::IsNullOrWhiteSpace($CurrentPath)) {
                $CurrentEntries = @(
                    $CurrentPath -split [regex]::Escape($PathSeparator) |
                        Where-Object {
                            -not [string]::IsNullOrWhiteSpace($_)
                        }
                )
            }

            # Record the existing count and first position for each
            # configured directory.
            for ($Index = 0; $Index -lt $CurrentEntries.Count; $Index++) {
                $Entry = $CurrentEntries[$Index]
                $NormalizedEntry = $null

                try {
                    $NormalizedEntry = __PwshConfig01V2_NormalizePath `
                        -Path $Entry
                }
                catch {
                    continue
                }

                foreach ($UserEntry in $ValidEntries) {
                    if ([string]::Equals(
                        $NormalizedEntry,
                        $UserEntry.Path,
                        $PathComparison
                    )) {
                        $UserEntry.ExistingCount++

                        if ($UserEntry.ExistingIndex -eq -1) {
                            $UserEntry.ExistingIndex = $Index
                        }

                        break
                    }
                }
            }

            # Remove configured directories before reinserting them.
            $RemainingEntries = [System.Collections.Generic.List[string]]::new()

            foreach ($Entry in $CurrentEntries) {
                $NormalizedEntry = $null
                $IsManagedEntry = $false

                try {
                    $NormalizedEntry = __PwshConfig01V2_NormalizePath `
                        -Path $Entry
                }
                catch {
                    # Preserve entries that cannot be normalized.
                }

                if ($null -ne $NormalizedEntry) {
                    foreach ($UserEntry in $ValidEntries) {
                        if ([string]::Equals(
                            $NormalizedEntry,
                            $UserEntry.Path,
                            $PathComparison
                        )) {
                            $IsManagedEntry = $true
                            break
                        }
                    }
                }

                if (-not $IsManagedEntry) {
                    $RemainingEntries.Add($Entry)
                }
            }

            $ManagedPaths = @(
                $ValidEntries | ForEach-Object {
                    $_.Path
                }
            )

            if ($Position -eq 'Prepend') {
                $UpdatedEntries = @($ManagedPaths) + @($RemainingEntries.ToArray())
            }
            else {
                $UpdatedEntries = @($RemainingEntries.ToArray()) + @($ManagedPaths)
            }

            $UpdatedPath = $UpdatedEntries -join $PathSeparator

            $PathChanged = -not [string]::Equals(
                $CurrentPath,
                $UpdatedPath,
                [System.StringComparison]::Ordinal
            )

            $Applied = $false

            if ($PathChanged) {
                if ($PSCmdlet.ShouldProcess(
                    'Current process PATH',
                    "Configure user tool directories ($Position)"
                )) {
                    $env:PATH = $UpdatedPath
                    $Applied = $true
                }
            }

            # Determine each directory's actual placement independently.
            for ($Index = 0; $Index -lt $ValidEntries.Count; $Index++) {
                $UserEntry = $ValidEntries[$Index]

                $ExpectedIndex = if ($Position -eq 'Prepend') {
                    $Index
                }
                else {
                    $UpdatedEntries.Count - $ValidEntries.Count + $Index
                }

                $NeedsConfiguration = (
                    $UserEntry.ExistingCount -ne 1 -or
                    $UserEntry.ExistingIndex -ne $ExpectedIndex
                )

                $WouldChange = $NeedsConfiguration -and -not $Applied

                if (-not $NeedsConfiguration) {
                    $Status = 'AlreadyPresent'
                }
                elseif (-not $Applied) {
                    if ($UserEntry.ExistingCount -eq 0) {
                        $Status = 'WouldAdd'
                    }
                    else {
                        $Status = 'WouldConfigure'
                    }
                }
                elseif ($UserEntry.ExistingCount -eq 0) {
                    $Status = 'Added'
                }
                else {
                    $Status = 'Configured'
                }

                $Added = (
                    $UserEntry.ExistingCount -eq 0 -and
                    $Applied
                )

                $Results.Add(
                    [PSCustomObject]@{
                        Path          = $UserEntry.Path
                        Exists        = $true
                        WasPresent    = ($UserEntry.ExistingCount -gt 0)
                        Added         = $Added
                        ExistingCount = $UserEntry.ExistingCount
                        Position      = $Position
                        WouldChange   = $WouldChange
                        Status        = $Status
                    }
                )

                $Message = switch ($Status) {
                    'Added' {
                        "Added user tool directory ($Position): $($UserEntry.Path)"
                    }

                    'Configured' {
                        "Configured user tool directory ($Position): $($UserEntry.Path)"
                    }

                    'WouldAdd' {
                        "Would add user tool directory ($Position): $($UserEntry.Path)"
                    }

                    'WouldConfigure' {
                        "Would configure user tool directory ($Position): $($UserEntry.Path)"
                    }

                    default {
                        "User tool directory already configured: $($UserEntry.Path)"
                    }
                }

                __PwshConfig01V2_WriteDiagnostic `
                    -Status 'Info' `
                    -Message $Message
            }

            $AvailableCount = $ValidEntries.Count

            $AddedCount = @(
                $Results | Where-Object {
                    $_.Exists -and $_.Added
                }
            ).Count

            $PresentCount = @(
                $Results | Where-Object {
                    $_.Exists -and $_.WasPresent
                }
            ).Count

            __PwshConfig01V2_WriteDiagnostic `
                -Status 'Info' `
                -Message (
                    'User tool directories: {0} available, {1} newly added, {2} previously present.' -f
                    $AvailableCount,
                    $AddedCount,
                    $PresentCount
                )

            return $Results.ToArray()
        }
    }

    # ========================================================
    # Function Registration
    # ========================================================

    $InternalFunctionNames = @(
        '__PwshConfig01V2_WriteDiagnostic'
        '__PwshConfig01V2_NormalizePath'
    )

    $RegistrationFailed = $false

    foreach ($FunctionName in $InternalFunctionNames) {
        $ExistingCommand = Get-Command `
            -Name $FunctionName `
            -CommandType Function `
            -ErrorAction SilentlyContinue

        if ($null -ne $ExistingCommand) {
            $IsOwned = $ExistingCommand.ScriptBlock.ToString().Contains(
                $ModuleMarker
            )

            if (-not $IsOwned) {
                Write-Warning (
                    "pwsh-config [01-environment]: Internal function '{0}' is already defined and is not owned by this module. Environment module registration was skipped." -f
                    $FunctionName
                )

                $RegistrationFailed = $true
                break
            }
        }
    }

    if (-not $RegistrationFailed) {
        foreach ($FunctionName in $FunctionDefinitions.Keys) {
            $ExistingCommand = Get-Command `
                -Name $FunctionName `
                -CommandType Function `
                -ErrorAction SilentlyContinue

            $FunctionBody = $FunctionDefinitions[$FunctionName]

            if ($null -ne $ExistingCommand) {
                $IsOwned = $ExistingCommand.ScriptBlock.ToString().Contains(
                    $ModuleMarker
                )

                if (-not $IsOwned) {
                    if ($FunctionName -in $InternalFunctionNames) {
                        Write-Warning (
                            "pwsh-config [01-environment]: Internal function '{0}' is already defined and is not owned by this module. Registration was skipped." -f
                            $FunctionName
                        )

                        $RegistrationFailed = $true
                        break
                    }

                    Write-Warning (
                        "pwsh-config [01-environment]: Preserving existing function '{0}'. It is not owned by this module." -f
                        $FunctionName
                    )

                    continue
                }
            }

            Set-Item `
                -Path "Function:\global:$FunctionName" `
                -Value $FunctionBody `
                -Force
        }
    }

    # ========================================================
    # Environment Initialization
    # ========================================================

    if ($RegistrationFailed) {
        Write-Warning (
            'pwsh-config [01-environment]: Environment initialization skipped because an internal function name is already in use.'
        )

        return
    }

    $SkipAutomaticUserPaths = [string]::Equals(
        $env:PWSH_CONFIG_SKIP_USER_PATHS,
        '1',
        [System.StringComparison]::Ordinal
    )

    $UserPathCommand = Get-Command `
        -Name 'Add-ProfileUserPaths' `
        -CommandType Function `
        -ErrorAction SilentlyContinue

    $UserPathIsOwned = (
        $null -ne $UserPathCommand -and
        $UserPathCommand.ScriptBlock.ToString().Contains($ModuleMarker)
    )

    if ($SkipAutomaticUserPaths) {
        __PwshConfig01V2_WriteDiagnostic `
            -Status 'Skipped' `
            -Message 'Automatic user PATH initialization disabled by PWSH_CONFIG_SKIP_USER_PATHS.'
    }
    elseif ($UserPathIsOwned) {
        # Suppress function output during profile initialization.
        $null = Add-ProfileUserPaths -Position Prepend
    }
    else {
        __PwshConfig01V2_WriteDiagnostic `
            -Status 'Skipped' `
            -Message 'Automatic user PATH initialization skipped because Add-ProfileUserPaths is not owned by this module.'
    }

    __PwshConfig01V2_WriteDiagnostic `
        -Status 'Loaded' `
        -Message 'Environment configuration initialized.'
}
