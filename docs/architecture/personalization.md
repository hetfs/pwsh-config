# Personalization

## 1. Purpose

Personalization provides a separate place for user-specific PowerShell settings, functions, aliases, and overrides.

The project uses `HETFSCustom.ps1` to keep personal configuration separate from the managed profile runtime.

This separation allows the shared runtime to evolve and receive updates without requiring users to place personal changes inside managed modules.

## 2. Configuration ownership

The profile has two configuration layers:

| Layer | Location | Ownership |
|---|---|---|
| Managed configuration | `Microsoft.PowerShell_profile.ps1`, `profile/`, and `profile.d/` | `pwsh-config` |
| Personal configuration | `HETFSCustom.ps1` | Individual user |

The managed runtime provides shared behavior and platform-specific functionality.

Personal customization provides user-specific preferences and extensions.

Avoid placing personal overrides directly inside managed modules. Doing so makes future updates harder to review, maintain, and reconcile.

## 3. File location

The installed loader resolves `HETFSCustom.ps1` from the parent directory of the installed runtime root.

For a typical installation, the structure is:

```text
PowerShell profile directory/
├── Microsoft.PowerShell_profile.ps1
├── HETFSCustom.ps1
└── pwsh-config/
    ├── Microsoft.PowerShell_profile.ps1
    ├── profile/
    └── profile.d/
```

The installed runtime resides inside `pwsh-config/`. The loader uses the parent directory of that runtime to locate `HETFSCustom.ps1`.

The customization file must remain outside the managed runtime directory.

### Creating the customization file

The repository provides `New-HETFSCustom.ps1` to create the personal customization file.

Run the generator from the repository root:

```powershell
.\New-HETFSCustom.ps1
```

The generator creates `HETFSCustom.ps1` in the PowerShell profile directory. It does not create the profile directory if it is missing, and it never overwrites an existing customization file.

The generator supports `-WhatIf` and `-Confirm`:

```powershell
.\New-HETFSCustom.ps1 -WhatIf
```

If the file already exists, the generator reports that no changes were made. Edit the existing file directly when you want to update your personal configuration.

### Repository reference file

The repository also contains an `HETFSCustom.ps1` reference configuration.

This file demonstrates possible personal customizations. It is not part of the managed runtime manifest, and deployment does not automatically install or update it.

Treat it as a reference when creating or maintaining your own customization file.

## 4. Loading order

Personal customization is loaded after:

1. Core initialization.
2. Shared profile modules.
3. The selected platform extension.

This ordering allows personal settings to override or extend configuration established by the managed runtime.

For example, a user can override the editor preference after the shared environment configuration has loaded:

```powershell
$EditorOverride = 'nvim'

if (-not [string]::IsNullOrWhiteSpace($EditorOverride)) {
    $env:EDITOR = $EditorOverride
    $env:VISUAL = $EditorOverride
}
```

The customization file is optional. If it is missing, startup continues without treating its absence as an error.

If the file exists but fails to load, the runtime records the failure in its diagnostic state.

## 5. Recommended customization areas

Keep personal configuration organized by responsibility.

### Environment variables

Use this section for session-specific preferences:

```powershell
$env:EDITOR = 'nvim'
$env:VISUAL = 'nvim'
$env:PAGER = 'delta'
```

Only set variables when the corresponding application or preference is relevant to your environment.

### Personal PATH entries

Use a dedicated function to add personal executable directories:

```powershell
function Add-PersonalPathEntries {
    [CmdletBinding()]
    param()

    $Directories = @(
        (Join-Path $HOME 'bin')
        (Join-Path $HOME '.local/bin')
    )

    foreach ($Directory in $Directories) {
        if (
            Test-Path -LiteralPath $Directory -PathType Container
        ) {
            Add-ProfilePath -Path $Directory -Position Prepend
        }
    }
}

Add-PersonalPathEntries
```

This example uses `Add-ProfilePath` from the shared environment module. It avoids duplicating the managed PATH normalization logic.

The function call at the end applies the entries during profile startup. Remove that call if you prefer to invoke the function manually.

### Personal functions

Add functions that are useful to your individual workflow:

```powershell
function home {
    [CmdletBinding()]
    param()

    Set-Location -LiteralPath $HOME
}
```

Personal functions should complement the managed command set rather than duplicate existing functionality without a specific reason.

### Personal aliases

Use aliases for short command names:

```powershell
Set-Alias -Name cclear -Value Clear-Host -Scope Global -Force
```

Choose names that do not unintentionally conflict with built-in aliases or commands.

### Optional modules

Import optional PowerShell modules only when they are available:

```powershell
if (Get-Module -ListAvailable -Name Terminal-Icons) {
    try {
        Import-Module -Name Terminal-Icons -ErrorAction Stop
    }
    catch {
        Write-Warning "Could not import Terminal-Icons: $($_.Exception.Message)"
    }
}
```

This prevents an unavailable optional module from becoming an unconditional startup dependency.

## 6. Startup behavior and side effects

Personal customization runs during profile startup. Its top-level commands therefore execute whenever the profile is loaded.

Keep startup work predictable.

Recommended practices:

- Prefer session-scoped environment changes.
- Check whether optional executables and modules are available.
- Avoid network requests during startup.
- Avoid installing or updating applications during startup.
- Avoid creating directories unless the user explicitly invokes a function that requires them.
- Catch errors around optional module imports.
- Keep destructive operations behind explicit commands and `ShouldProcess` where appropriate.

A function definition alone does not perform its operation. However, calling that function at the top level of `HETFSCustom.ps1` executes it during startup.

Review top-level statements carefully before adding them.

## 7. Update and deployment considerations

The deployment script manages the runtime files listed in its manifest. `HETFSCustom.ps1` is not part of that managed file list.

This separation is intentional:

- Runtime updates replace or verify managed runtime files.
- Personal customization remains outside the managed runtime.
- Users maintain their own customization file.
- The main loader continues to load the customization file when it exists.

Do not move personal customization into `profile/` or `profile.d/` merely to make it load.

Do not add `HETFSCustom.ps1` to the managed runtime manifest without an explicit ownership decision.

## 8. Troubleshooting

### Personal customization is not loaded

Check that the file is named exactly:

```text
HETFSCustom.ps1
```

Confirm that it is located in the parent directory of the installed runtime root.

Check the runtime diagnostic status:

```powershell
Get-ProfileStatus
```

Also confirm that the profile loader is resolving the expected runtime directory.

### Personal customization fails during startup

Review the warning or error reported during profile loading.

Run PowerShell without loading the profile to isolate the issue:

```powershell
pwsh -NoProfile
```

Then test the customization file explicitly:

```powershell
. '<path-to-HETFSCustom.ps1>'
```

Replace the placeholder with the actual file path.

If the file loads successfully when invoked directly, review the profile loading sequence and any dependencies that may differ during normal startup.

### Personal changes are overwritten

Check whether the changes were made inside a managed runtime file instead of `HETFSCustom.ps1`.

Move personal overrides into the customization file and keep shared behavior in the managed modules.

The deployment process does not manage the personal customization file.

## 9. Maintenance rules

1. Keep user-specific settings in `HETFSCustom.ps1`.
2. Keep shared functionality in managed profile modules.
3. Do not add `HETFSCustom.ps1` to the managed runtime manifest without an explicit ownership decision.
4. Keep optional dependencies optional.
5. Avoid network and installation operations during startup.
6. Use shared helper functions when they already provide the required behavior.
7. Keep personal functions independent of platform-specific commands unless they are intentionally platform-specific.
8. Document any customization that depends on an external executable or module.
9. Review top-level statements for startup side effects.
10. Preserve the loader's position of personal customization as the final loading stage.

## Related documentation

- [Architecture overview](./overview.md)
- [Repository layout](./repository-layout.md)
- [Profile runtime](./profile-runtime.md)
- [Platform layer](./platform-layer.md)
- [Deployment](./deployment.md)
