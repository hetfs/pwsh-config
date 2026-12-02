#Requires -Version 7.0

<#
.SYNOPSIS
    Defines convenient aliases for the PowerShell profile.

.DESCRIPTION
    Creates a small collection of aliases for frequently used commands.

    Design principles:
      - Preserve existing PowerShell commands and aliases.
      - Register aliases only when their target commands are available.
      - Avoid replacing built-in aliases and command names.
      - Use global scope for interactive-session availability.
      - Keep argument-based shortcuts in 04-functions.ps1.

.NOTES
    Project: https://github.com/hetfs/pwsh-config
    Module:  03-aliases.ps1
    Requires: PowerShell 7.0+
#>

Set-StrictMode -Version Latest

# ============================================================
# Alias Definitions
# ============================================================

$ProfileAliases = @(
    # --------------------------------------------------------
    # Git
    # --------------------------------------------------------

    @{
        Name        = 'g'
        Value       = 'git'
        Description = 'Git command-line interface'
        Type        = 'Application'
    }

    @{
        Name        = 'lg'
        Value       = 'lazygit'
        Description = 'Lazygit terminal interface'
        Type        = 'Application'
    }

    # --------------------------------------------------------
    # Editor
    # --------------------------------------------------------

    @{
        Name        = 'n'
        Value       = 'nvim'
        Description = 'Neovim editor'
        Type        = 'Application'
    }

    # --------------------------------------------------------
    # PowerShell
    # --------------------------------------------------------

    @{
        Name        = 'which'
        Value       = 'Get-Command'
        Description = 'Find a command using Get-Command'
        Type        = 'Command'
    }
)

# ============================================================
# Alias Registration
# ============================================================

foreach ($ProfileAlias in $ProfileAliases) {

    $AliasName = $ProfileAlias.Name
    $AliasValue = $ProfileAlias.Value

    # Preserve existing commands, aliases, and functions.
    $ExistingCommand = Get-Command `
        -Name $AliasName `
        -ErrorAction SilentlyContinue

    if ($null -ne $ExistingCommand) {
        Write-Verbose "Skipping '$AliasName': command already exists."
        continue
    }

    # Verify the target command is available.
    if ($ProfileAlias.Type -eq 'Application') {

        if (-not (Test-ProfileCommand -Name $AliasValue)) {
            Write-Verbose "Skipping '$AliasName': '$AliasValue' is unavailable."
            continue
        }
    }
    else {

        if (-not (Get-Command -Name $AliasValue -ErrorAction SilentlyContinue)) {
            Write-Verbose "Skipping '$AliasName': target '$AliasValue' is unavailable."
            continue
        }
    }

    try {
        Set-Alias `
            -Name $AliasName `
            -Value $AliasValue `
            -Scope Global `
            -ErrorAction Stop

        Write-Verbose "Registered alias '$AliasName' -> '$AliasValue'."
    }
    catch {
        Write-Warning "Could not register alias '$AliasName': $($_.Exception.Message)"
    }
}

# ============================================================
# Cleanup
# ============================================================

Remove-Variable `
    -Name ProfileAliases, AliasName, AliasValue, ExistingCommand, ProfileAlias `
    -ErrorAction SilentlyContinue
