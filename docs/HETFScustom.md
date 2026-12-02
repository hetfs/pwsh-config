# HETFSCustom.md

# Using `HETFSCustom.ps1`

`HETFSCustom.ps1` is the personal customization file for the `pwsh-config` PowerShell profile.

It lets you add your own environment settings, aliases, functions, and optional module imports without editing the managed profile modules. The managed profile loads this file **after** its core and numbered modules, so personal settings can override managed defaults.

## File location

The file is stored outside the managed runtime:

```text
$HOME\Documents\PowerShell\HETFSCustom.ps1
```

On Windows, this is normally:

```text
C:\Users\<YourUser>\Documents\PowerShell\HETFSCustom.ps1
```

The installed runtime is in the sibling `pwsh-config` directory. Keep `HETFSCustom.ps1` beside that directory, not inside it. This keeps personal settings separate from files managed by the installer.

## How it is loaded

When PowerShell starts, the profile:

1. Loads the managed core.
2. Loads the numbered profile modules in order.
3. Loads `HETFSCustom.ps1`, if the file exists.

The custom file is dot-sourced into the profile session. That means variables, functions, aliases, and environment changes defined in it remain available in the current PowerShell session.

If the file is missing, the managed profile can still load. If the custom file encounters an error, the profile reports a warning.

## Editing the file

Open the file in your preferred editor:

```powershell
nvim "$HOME\Documents\PowerShell\HETFSCustom.ps1"
```

Or use Notepad:

```powershell
notepad "$HOME\Documents\PowerShell\HETFSCustom.ps1"
```

After saving, reload the profile or open a new PowerShell session to apply the changes. To reload the current profile:

```powershell
. $PROFILE
```

Reloading runs the profile configuration again. It does not install tools or update the repository.

## What belongs in this file?

Use `HETFSCustom.ps1` for personal configuration that should not be shared as part of the managed profile.

Examples include:

- Personal environment variables
- Personal aliases and functions
- Optional modules you use
- Machine-specific settings
- Personal overrides for managed defaults

Keep general profile functionality in the appropriate numbered module. Keep machine-specific or private settings out of files committed to the repository.

## Examples

### Set personal environment variables

```powershell
$env:EDITOR = 'nvim'
$env:VISUAL = 'nvim'
```

Environment variables set this way apply to the current PowerShell process and programs launched from it.

### Add an alias

```powershell
Set-Alias -Name 'nv' -Value 'nvim' -Scope Global -Force
```

Choose an alias name that does not conflict with a command you regularly use.

### Add a personal function

```powershell
function Get-MyProjects {
    [CmdletBinding()]
    param()

    Get-ChildItem -Path "$HOME\Projects" -Directory
}
```

The function is available in the current session after the profile loads.

### Import an optional module

Check that a module is installed before importing it:

```powershell
if (Get-Module -ListAvailable -Name 'Terminal-Icons') {
    Import-Module -Name 'Terminal-Icons'
}
```

If the module is not installed, the import is skipped.

## Override managed settings

Because the custom file loads last, you can use it to override a managed setting.

For example, if a managed module sets an editor preference, you can set your own preference in `HETFSCustom.ps1`:

```powershell
$env:EDITOR = 'nvim'
$env:VISUAL = 'nvim'
```

Prefer a documented setting or variable provided by the managed module. Avoid changing internal variables unless you understand how the module uses them.

## Optional machine-specific customization

The profile can also load a machine-specific file when present:

```text
HETFSCustom-<COMPUTERNAME>.ps1
```

For example:

```text
HETFSCustom-DESKTOP-ABC123.ps1
```

Store this file in the same PowerShell profile directory as `HETFSCustom.ps1`.

Use machine-specific files for settings that should apply only on one computer, such as local paths or workstation-specific preferences. Do not place passwords, tokens, or other secrets in profile files.

## Safety and maintenance

- **Do not put installation or update commands in this file.** Profile startup should remain predictable and offline.
- **Do not put personal customizations in managed modules.** Updates may replace managed files.
- **Do not store secrets in the profile.** Environment variables and profile files are not a secure secret store.
- **Keep customizations small and understandable.** A failure in this file can prevent later lines in it from running.
- **Use `try/catch` for optional operations** that may fail, such as importing an optional module or calling an external tool.

The profile installer is designed to preserve `HETFSCustom.ps1` because it is outside the managed runtime. Keep a separate backup of important personal configuration as well.

## Troubleshooting

### My changes are not applied

Confirm that you edited the file at:

```powershell
Join-Path -Path ([Environment]::GetFolderPath('MyDocuments')) -ChildPath 'PowerShell\HETFSCustom.ps1'
```

Then reload the profile:

```powershell
. $PROFILE
```

### The profile reports a customization error

Read the warning printed during profile startup. Check the indicated line or operation in `HETFSCustom.ps1`.

To isolate the issue, temporarily comment out the recent customization, reload the profile, and restore it once corrected.

### A command is not available

Check whether the command's external tool or module is installed and available on `PATH`. Defining an alias or function does not install the command it calls.

## Summary

`HETFSCustom.ps1` is the personal layer of `pwsh-config`. Use it for your own settings and functions, keep it outside the managed runtime, and let the numbered modules handle shared profile functionality.


