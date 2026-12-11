# Customization Guide

## 1. Overview

`pwsh-config` separates the shared PowerShell runtime from personal configuration.

Use `HETFSCustom.ps1` for personal functions, aliases, environment variables, PATH entries, and optional module initialization.

This separation keeps personal changes independent of the managed runtime and reduces the risk of losing customizations during updates.

The recommended ownership model is:

| Component | Responsibility |
|---|---|
| `pwsh-config/profile/` | Shared profile modules |
| `pwsh-config/profile.d/` | Platform-specific profile modules |
| `HETFSCustom.ps1` | Personal customization |
| `Microsoft.PowerShell_profile.ps1` | Profile loader |
| `pwsh-config/` | Installed runtime files |

Do not modify managed runtime files to introduce personal behavior.

## 2. Personal customization file

The profile loader looks for `HETFSCustom.ps1` in the parent directory of the installed runtime directory.

A typical installation looks like this:

```text
PowerShell/
├── Microsoft.PowerShell_profile.ps1
├── HETFSCustom.ps1
└── pwsh-config/
    ├── .pwsh-config-manifest.json
    ├── profile/
    └── profile.d/
```

The repository provides `New-HETFSCustom.ps1` to create the personal customization file.

Run the generator from the repository root:

```powershell
.\New-HETFSCustom.ps1
```

The generator creates `HETFSCustom.ps1` in the expected PowerShell profile directory without overwriting an existing file.

You can also create the file manually:

```powershell
$customProfile = Join-Path (Split-Path $PROFILE -Parent) 'HETFSCustom.ps1'

if (-not (Test-Path -LiteralPath $customProfile)) {
    New-Item -Path $customProfile -ItemType File | Out-Null
}
```

The repository's reference file is not part of the managed runtime deployment. Maintain your personal copy separately.

## 3. Loading behavior

The customization file is loaded after the shared profile modules and platform-specific extensions.

This provides a suitable place to extend or override shared behavior.

The file is optional. If it does not exist, the loader continues without loading personal customizations.

If loading the file fails, the loader records the error in its diagnostic state. Personal customization remains separate from the managed runtime.

## 4. Recommended customization patterns

### 4.1 Environment variables

Use the customization file for user-specific environment variables.

```powershell
$env:EDITOR = 'nvim'
$env:VISUAL = 'nvim'
$env:MY_PROJECTS = Join-Path $HOME 'Projects'
```

Avoid hardcoding machine-specific paths when an environment variable or a path derived from `$HOME` is more appropriate.

### 4.2 PATH entries

Add personal executable directories without replacing the existing PATH.

```powershell
$customPaths = @(
    (Join-Path $HOME 'bin')
    (Join-Path $HOME '.local/bin')
)

$currentPaths = $env:PATH -split [regex]::Escape([IO.Path]::PathSeparator)

foreach ($path in $customPaths) {
    if (
        (Test-Path -LiteralPath $path -PathType Container) -and
        $currentPaths -notcontains $path
    ) {
        $env:PATH = "$path$([IO.Path]::PathSeparator)$env:PATH"
        $currentPaths = $env:PATH -split [regex]::Escape([IO.Path]::PathSeparator)
    }
}
```

This example checks that each directory exists and avoids adding an exact duplicate entry.

PATH conventions and available directories vary by operating system. Verify the paths on each platform where you use the configuration.

### 4.3 Personal functions

Define functions that support your individual workflow.

```powershell
function Set-ProjectLocation {
    [CmdletBinding()]
    param(
        [string]$Path = (Join-Path $HOME 'Projects')
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
        Write-Error "Project directory not found: $Path"
        return
    }

    Set-Location -LiteralPath $Path
}
```

Keep reusable personal functions in this file rather than adding them to shared runtime modules.

### 4.4 Personal aliases

Define aliases for commands you use frequently.

```powershell
Set-Alias -Name croot -Value Set-ProjectLocation
```

Avoid redefining aliases or commands supplied by PowerShell or shared profile modules unless you intentionally want to override them.

### 4.5 Optional module initialization

Import modules that are part of your personal environment.

```powershell
if (Get-Module -ListAvailable -Name Terminal-Icons) {
    Import-Module Terminal-Icons
}
```

Check module availability before importing optional dependencies. This prevents a missing module from unnecessarily interrupting profile initialization.

## 5. Startup safety

PowerShell executes top-level statements in `HETFSCustom.ps1` when the profile loads.

Keep startup work predictable and lightweight.

Recommended:

- Define functions and aliases.
- Set user-specific environment variables.
- Add existing directories to PATH.
- Initialize optional tools when available.
- Keep platform-specific logic behind platform checks.

Avoid:

- Installing packages during profile startup.
- Downloading files or running network requests.
- Performing expensive filesystem scans.
- Starting interactive processes automatically.
- Overwriting the complete PATH.
- Repeatedly modifying persistent user or machine settings.

Place expensive or interactive operations inside functions so they run only when explicitly invoked.

## 6. Platform-specific customization

Use PowerShell's platform variables when personal behavior differs between operating systems.

```powershell
if ($IsWindows) {
    # Windows-specific customization
}
elseif ($IsLinux) {
    # Linux-specific customization
}
elseif ($IsMacOS) {
    # macOS-specific customization
}
```

These variables are available in PowerShell 7 and later, which is the minimum supported version for this project.

Prefer shared PowerShell commands where possible. Isolate platform-specific executable paths, commands, and filesystem assumptions.

## 7. Updating the runtime safely

The deployment process manages the profile loader and runtime files tracked by the installation manifest.

It does not manage your personal `HETFSCustom.ps1` file.

Keep these ownership boundaries in mind:

- Runtime updates should not replace your personal customization file.
- Personal functions and aliases belong outside managed runtime modules.
- Changes to managed files can cause deployment validation to reject an update.
- Keep a separate backup or version-controlled copy of important personal configuration.

Do not place personal customizations inside `pwsh-config/profile/` or `pwsh-config/profile.d/`.

## 8. Troubleshooting

### Customizations are not loading

Check the expected file location:

```powershell
$customProfile = Join-Path (Split-Path $PROFILE -Parent) 'HETFSCustom.ps1'

Test-Path -LiteralPath $customProfile
```

If the file exists, inspect it for syntax errors:

```powershell
if (Test-Path -LiteralPath $customProfile -PathType Leaf) {
    $tokens = $null
    $errors = $null

    [System.Management.Automation.Language.Parser]::ParseFile(
        $customProfile,
        [ref]$tokens,
        [ref]$errors
    ) | Out-Null

    $errors
}
```

An empty error collection indicates that the PowerShell parser did not report syntax errors.

### Inspect profile status

If the shared help module loaded successfully, run:

```powershell
Get-ProfileStatus
```

Use the output to inspect available profile status information and recorded diagnostics.

### Test without loading the profile

Start a clean PowerShell session:

```powershell
pwsh -NoProfile
```

This bypasses profile initialization and helps distinguish profile-related problems from problems in PowerShell itself.

## 9. Related documentation

- [Personalization Architecture](../architecture/personalization.md)
- [Cross-Platform Operations](./cross-platform.md)
- [Updating the Runtime](./update.md)
