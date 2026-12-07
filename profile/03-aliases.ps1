#Requires -Version 7.0

<#
.SYNOPSIS
    Defines convenient aliases for the PowerShell profile.

.DESCRIPTION
    Creates a small collection of aliases for frequently used commands.

    Design principles:
      - Preserve existing PowerShell commands and aliases.
      - Register aliases only when their target commands are available.
      - Verify application targets as applications.
      - Avoid replacing built-in aliases and command names.
      - Use global scope for interactive-session availability.
      - Keep Git aliases in 06-git.ps1.
      - Keep argument-based shortcuts in 04-functions.ps1.
      - Keep shared profile code portable across Windows, Linux, and macOS.

.NOTES
    Project: https://github.com/hetfs/pwsh-config
    Module:  03-aliases.ps1
    Requires: PowerShell 7.0+
#>

# ============================================================
# Alias Definitions and Registration
# ============================================================

# Use a child scope for temporary variables. Aliases are
# explicitly registered in the global session scope.
& {
    $ProfileAliases = @(
        # ----------------------------------------------------
        # Editor
        # ----------------------------------------------------

        @{
            Name        = 'n'
            Value       = 'nvim'
            Description = 'Neovim editor'
            TargetType  = 'Application'
        }

        # ----------------------------------------------------
        # PowerShell
        # ----------------------------------------------------

        @{
            Name        = 'which'
            Value       = 'Get-Command'
            Description = 'Find a command using Get-Command'
            TargetType  = 'Command'
        }
    )

    foreach ($ProfileAlias in $ProfileAliases) {
        # Preserve existing commands, aliases, and functions.
        if (Get-Command -Name $ProfileAlias.Name -ErrorAction SilentlyContinue) {
            Write-Verbose (
                "Skipping '{0}': command already exists." -f
                $ProfileAlias.Name
            )

            continue
        }

        # Verify that the target is available.
        $TargetCommand = if ($ProfileAlias.TargetType -eq 'Application') {
            Get-Command `
                -Name $ProfileAlias.Value `
                -CommandType Application `
                -ErrorAction SilentlyContinue
        }
        else {
            Get-Command `
                -Name $ProfileAlias.Value `
                -ErrorAction SilentlyContinue
        }

        if (-not $TargetCommand) {
            Write-Verbose (
                "Skipping '{0}': target '{1}' is unavailable." -f
                $ProfileAlias.Name,
                $ProfileAlias.Value
            )

            continue
        }

        # Register the alias globally for the current session.
        try {
            Set-Alias `
                -Name $ProfileAlias.Name `
                -Value $ProfileAlias.Value `
                -Description $ProfileAlias.Description `
                -Scope Global `
                -ErrorAction Stop

            Write-Verbose (
                "Registered alias '{0}' -> '{1}'." -f
                $ProfileAlias.Name,
                $ProfileAlias.Value
            )
        }
        catch {
            Write-Verbose (
                "Unable to register alias '{0}': {1}" -f
                $ProfileAlias.Name,
                $_.Exception.Message
            )
        }
    }
}

# ============================================================
# Cleanup
# ============================================================

Remove-Variable `
    -Name ProfileAliases,
          ProfileAlias,
          TargetCommand `
    -ErrorAction SilentlyContinue
