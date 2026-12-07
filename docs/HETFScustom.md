# HETFSCustom.md

# Using `HETFSCustom.ps1`

`HETFSCustom.ps1` is the personal customization layer for the `pwsh-config` PowerShell profile.

It lets you define personal environment variables, aliases, functions, optional module imports, and machine-specific settings without modifying the shared profile modules.

The managed profile loads this file **after the shared modules and platform-specific configuration**, allowing your personal settings to override managed defaults.

## File location

The customization file is stored outside the managed runtime, in your PowerShell profile directory:

```text
$HOME/Documents/PowerShell/HETFSCustom.ps1
```

On Windows, this typically resolves to:

```text
C:\Users\<YourUser>\Documents\PowerShell\HETFSCustom.ps1
```

The managed runtime is installed separately in the `pwsh-config` directory.

Keep `HETFSCustom.ps1` in the PowerShell profile directory, not inside the managed runtime. This separates personal settings from files maintained by the installer and helps preserve your customizations during updates.

To resolve the file path dynamically:

```powershell
$CustomProfilePath = Join-Path `
    -Path ([Environment]::GetFolderPath('MyDocuments')) `
    -ChildPath 'PowerShell/HETFSCustom.ps1'
```

This uses the operating system's Documents directory rather than assuming a fixed user path.

## How it is loaded

During PowerShell profile startup, the managed loader:

1. Loads the shared numbered profile modules in order.
2. Loads the matching platform-specific extension.
3. Loads `HETFSCustom.ps1`, if present.

The custom file is dot-sourced into the current PowerShell session. Variables, functions, aliases, and environment changes defined in it remain available after the profile finishes loading.

Because it loads last, personal settings can override values established by earlier modules.

If the file is missing, the managed profile can continue loading. If customization code encounters an error, the loader should report the error or warning without preventing the rest of the profile from loading.

## Creating or editing the file

Open the customization file in Neovim:

```powershell
nvim "$HOME/Documents/PowerShell/HETFSCustom.ps1"
```

Or use Notepad:

```powershell
notepad "$HOME/Documents/PowerShell/HETFSCustom.ps1"
```

If the file does not exist, create it in the PowerShell profile directory.

After saving your changes, reload the profile or open a new PowerShell session.

To reload the current profile:

```powershell
. $PROFILE
```

Reloading executes the profile configuration again. It does not install tools, update the repository, or automatically upgrade dependencies.

## What belongs in this file?

Use `HETFSCustom.ps1` for personal configuration that should not be part of the shared project.

Typical uses include:

- Personal environment variables
- Personal aliases and functions
- Optional PowerShell module imports
- Machine-specific preferences
- Personal overrides for managed defaults
- Local paths and workstation-specific settings

Keep shared functionality in the appropriate numbered profile module. Keep private or machine-specific settings out of files committed to the repository.

## Examples

### Set personal environment variables

```powershell
$env:EDITOR = 'nvim'
$env:VISUAL = 'nvim'
```

These environment variables apply to the current PowerShell process and programs launched from it.

### Add a personal alias

```powershell
Set-Alias `
    -Name 'nv' `
    -Value 'nvim' `
    -Scope Global `
    -Force
```

Choose an alias name that does not conflict with a command you regularly use.

### Add a personal function

```powershell
function Get-MyProjects {
    [CmdletBinding()]
    param()

    $ProjectsPath = Join-Path $HOME 'Projects'

    if (-not (Test-Path -LiteralPath $ProjectsPath -PathType Container)) {
        Write-Warning "Projects directory not found: $ProjectsPath"
        return
    }

    Get-ChildItem `
        -LiteralPath $ProjectsPath `
        -Directory
}
```

The function becomes available in the current session after the profile loads.

### Import an optional module

Check whether a module is installed before importing it:

```powershell
if (Get-Module -ListAvailable -Name 'Terminal-Icons') {
    Import-Module -Name 'Terminal-Icons'
}
```

If the module is not installed, the import is skipped.

For optional modules that may fail to load, use `try/catch`:

```powershell
try {
    if (Get-Module -ListAvailable -Name 'Terminal-Icons') {
        Import-Module -Name 'Terminal-Icons' -ErrorAction Stop
    }
}
catch {
    Write-Warning "Could not import Terminal-Icons: $_"
}
```

## Override managed settings

Since `HETFSCustom.ps1` loads after the managed modules, you can override supported settings in your personal configuration.

For example, if a managed module sets the editor preference:

```powershell
$env:EDITOR = 'nvim'
$env:VISUAL = 'nvim'
```

Prefer documented variables and settings exposed by the managed modules.

Avoid changing internal script variables unless you understand how the corresponding module uses them. Internal implementation details may change during project updates.

## Machine-specific customization

If your profile loader supports machine-specific customization, you can keep separate settings for individual computers using a filename such as:

```text
HETFSCustom-<COMPUTERNAME>.ps1
```

For example:

```text
HETFSCustom-DESKTOP-ABC123.ps1
```

Store the machine-specific file in the same PowerShell profile directory as `HETFSCustom.ps1`.

Use this approach for settings that should apply only to one workstation, such as local paths, development environments, or workstation-specific preferences.

Machine-specific files are optional. Do not assume they are loaded unless the profile loader explicitly supports them.

Do not place passwords, access tokens, or other secrets in profile files.

## Safety and maintenance

- **Keep installation and update commands out of the customization file.** Profile startup should remain predictable and should not unexpectedly install or upgrade software.
- **Do not edit managed modules for personal changes.** Updates may replace managed files.
- **Do not store secrets in the profile.** Profile files and environment variables are not secure secret stores.
- **Keep personal customizations small and understandable.** An error in one customization may prevent later statements in the file from executing.
- **Use `try/catch` for optional operations.** This is particularly useful for optional modules and external commands.
- **Use dynamic paths.** Avoid hardcoding user-specific directories when environment variables or .NET path APIs can resolve them.
- **Back up important customizations.** Keep a separate copy of personal settings even though the installer is designed to preserve `HETFSCustom.ps1`.

## Troubleshooting

### My changes are not applied

Confirm that you edited the expected file:

```powershell
$CustomProfilePath = Join-Path `
    -Path ([Environment]::GetFolderPath('MyDocuments')) `
    -ChildPath 'PowerShell/HETFSCustom.ps1'

Test-Path -LiteralPath $CustomProfilePath
```

Then reload the profile:

```powershell
. $PROFILE
```

If the file exists but changes are not applied, confirm that the profile loader is loading the customization file after the managed modules.

### The profile reports a customization error

Read the warning or error printed during profile startup.

Check the indicated line or operation in `HETFSCustom.ps1`. To isolate the issue, temporarily comment out the most recent customization, reload the profile, and restore it after correcting the error.

### A command is not available

Check whether the external tool or PowerShell module is installed and available.

For an external command:

```powershell
Get-Command -Name 'command-name' -ErrorAction SilentlyContinue
```

For a PowerShell module:

```powershell
Get-Module -ListAvailable -Name 'ModuleName'
```

Defining an alias or function does not install the command it calls.

### My customization was not preserved

Confirm that the file is located outside the managed runtime:

```text
Documents/PowerShell/HETFSCustom.ps1
```

Keep a separate backup of important personal configuration before running installation, update, or uninstall scripts.

## Summary

`HETFSCustom.ps1` is the personal configuration layer of `pwsh-config`.

Use it for your own environment settings, aliases, functions, optional modules, and local preferences. Keep it separate from the managed runtime so your personal configuration remains independent of shared profile updates.

**Personal settings belong in `HETFSCustom.ps1`; shared profile functionality belongs in the numbered modules.**
