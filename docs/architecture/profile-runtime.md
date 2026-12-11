# Profile Runtime

## 1. Purpose

The profile runtime loads the managed PowerShell configuration into the current PowerShell session.

It separates shared profile functionality from operating-system-specific behavior and personal customization. The runtime loads these components in a predictable order, records loading results, and allows startup to continue when an individual component fails.

The runtime is located in the managed installation directory:

```text
Documents/
└── PowerShell/
    ├── Microsoft.PowerShell_profile.ps1
    ├── HETFSCustom.ps1
    └── pwsh-config/
        ├── Microsoft.PowerShell_profile.ps1
        ├── profile/
        ├── profile.d/
        └── scripts/
```

The installed profile has two distinct responsibilities:

- The stable loader resolves and starts the installed runtime.
- The runtime entry point initializes and loads the profile components.

This separation allows the repository to be moved or removed without breaking an already deployed profile.

## 2. Startup sequence

PowerShell executes the installed profile for the current host. That profile is the stable loader generated from:

```text
scripts/shared/pwsh-config-loader.ps1
```

The stable loader resolves the runtime relative to `$PSScriptRoot`, verifies that the runtime entry point exists and is a file, and dot-sources it.

The runtime entry point then performs the following operations:

1. Initializes diagnostic state.
2. Resolves the runtime, shared module, platform, and customization paths.
3. Detects the operating system.
4. Loads `00-core.ps1`.
5. Loads the explicitly declared shared modules if core initialization succeeds.
6. Loads the matching platform extension if core initialization succeeds and the operating system is supported.
7. Attempts to load `HETFSCustom.ps1`, independently of core and platform loading.
8. Reports startup errors and warnings.
9. Removes its temporary loader variables and helper functions.

### Startup flow

```text
PowerShell starts
       |
       v
Installed stable loader
Microsoft.PowerShell_profile.ps1
       |
       v
Resolve installed runtime
       |
       v
Verify runtime entry point
       |
       v
Dot-source runtime entry point
       |
       v
Initialize diagnostics and paths
       |
       v
Detect operating system
       |
       v
Load 00-core.ps1
       |
       +------ Core initialized? ------+
       |                               |
      Yes                              No
       |                               |
       v                               v
Load shared modules              Skip shared modules
       |                          and platform extension
       v                               |
Load one platform extension           |
if supported                          |
       |                               |
       +---------------+---------------+
                       |
                       v
              Load HETFSCustom.ps1
              if available
                       |
                       v
              Report diagnostics
                       |
                       v
                Startup ends
```

The shared module inventory is explicit. The runtime does not discover modules by scanning the directory.

Each component is dot-sourced into the runtime loader's scope. This allows functions and variables established by one component to remain available to subsequent components in the same session.

## 3. Stable loader and runtime entry point

The stable loader and runtime entry point are separate files with different responsibilities.

### Stable loader

The canonical stable loader template is:

```text
scripts/shared/pwsh-config-loader.ps1
```

The installed copy is deployed to the current-host PowerShell profile path:

```text
Documents/PowerShell/Microsoft.PowerShell_profile.ps1
```

It resolves the runtime using `$PSScriptRoot`:

```powershell
$ProfileRuntimeRoot = Join-Path `
    -Path $PSScriptRoot `
    -ChildPath 'pwsh-config'

$ProfileEntryPoint = Join-Path `
    -Path $ProfileRuntimeRoot `
    -ChildPath 'Microsoft.PowerShell_profile.ps1'
```

The stable loader verifies that the runtime entry point exists and is a file before dot-sourcing it.

If the runtime cannot be found, it displays a warning and recommends running `setprofile.ps1`.

The stable loader does not:

- Depend on the original repository location.
- Modify `$PROFILE` or persistent environment variables.
- Perform network operations.
- Install, update, or configure external tools.
- Initialize the modular profile itself.

Changes to the canonical template require redeployment through `setprofile.ps1`. The installed copy should not be edited directly because `uninstall.ps1` compares it with the canonical template when determining whether removal is safe.

### Runtime entry point

The runtime entry point is:

```text
Microsoft.PowerShell_profile.ps1
```

It resides inside the installed runtime directory:

```text
Documents/PowerShell/pwsh-config/
```

It owns component loading, diagnostic collection, platform selection, and startup cleanup.

The stable loader invokes it using dot-sourcing, so the runtime executes in the caller's scope.

## 4. Runtime paths

The runtime derives its paths from `$PSScriptRoot`, not the current working directory.

It initializes these script-scoped variables:

| Variable | Purpose |
|---|---|
| `$script:PwshProfileRuntimeRoot` | Installed runtime root. |
| `$script:PwshProfileModuleDirectory` | Shared profile module directory. |
| `$script:PwshProfilePlatformDirectory` | Platform extension directory. |
| `$script:PwshProfilePersonalDirectory` | Parent directory of the installed runtime, where `HETFSCustom.ps1` is located. |

The expected directory structure is:

```text
Documents/PowerShell/
├── Microsoft.PowerShell_profile.ps1
├── HETFSCustom.ps1
└── pwsh-config/
    ├── Microsoft.PowerShell_profile.ps1
    ├── profile/
    │   ├── 00-core.ps1
    │   └── ...
    └── profile.d/
        ├── windows.ps1
        ├── linux.ps1
        └── macos.ps1
```

The runtime checks that its root and component files are regular filesystem entries rather than reparse points. This helps prevent loading components through redirected runtime paths.

The runtime does not depend on the current working directory being the repository or installation directory.

### Core-owned path variable

`$script:PwshProfileDirectory` is deliberately not initialized by the runtime loader.

It is owned by `00-core.ps1`, which initializes it and applies its intended variable protection.

The distinction is important: the loader discovers the module directory, while core initialization owns the shared profile directory variable.

## 5. Core initialization

The first runtime component is:

```text
profile/00-core.ps1
```

Core initialization establishes foundational profile functionality used by subsequent modules.

The core module provides:

- `$script:PwshConfigRoot`
- `$script:PwshProfileDirectory`
- `Test-ProfileCommand`
- `Get-ProfilePath`
- `Write-ProfileMessage`

`Get-ProfilePath` resolves paths relative to the project root. It rejects rooted paths and normalized paths that escape the project root.

Its containment check is lexical. It does not resolve symbolic links or establish physical filesystem containment.

### Core failure behavior

Core initialization is required for shared modules and the platform extension.

If `00-core.ps1` is missing, inaccessible, or fails during execution:

- The runtime records the core component as failed.
- Shared modules are skipped.
- The platform extension is skipped.
- Personal customization is still attempted independently.
- Startup diagnostics report the failure.

A failed core initialization does not prevent the runtime from attempting to load `HETFSCustom.ps1`.

## 6. Shared profile modules

Shared modules provide functionality that is not restricted to a particular operating system.

They reside in:

```text
profile/
```

The runtime loads the following modules in an explicit order:

| Order | Module | Responsibility |
|---:|---|---|
| 00 | `00-core.ps1` | Core initialization, shared paths, and foundational helpers. |
| 01 | `01-environment.ps1` | Environment configuration. |
| 02 | `02-editor.ps1` | Editor configuration and selection. |
| 03 | `03-aliases.ps1` | Shared aliases. |
| 04 | `04-functions.ps1` | General-purpose profile functions. |
| 05 | `05-navigation.ps1` | Navigation helpers. |
| 06 | `06-git.ps1` | Git-related helpers and integration. |
| 07 | `07-psreadline.ps1` | PSReadLine configuration. |
| 08 | `08-completions.ps1` | Command completion configuration. |
| 09 | `09-prompt.ps1` | Prompt configuration. |
| 10 | `10-docker.ps1` | Docker-related helpers. |
| 11 | `11-eza.ps1` | Eza integration. |
| 12 | `12-bat.ps1` | Bat integration. |
| 13 | `13-ripgrep.ps1` | Ripgrep integration. |
| 14 | `14-delta.ps1` | Delta integration. |
| 15 | `15-fzf.ps1` | Fuzzy-finder integration. |
| 16 | `16-zoxide.ps1` | Zoxide integration. |
| 17 | `17-help.ps1` | Profile help and diagnostics commands. |

The runtime does not automatically load every `.ps1` file in `profile/`. Only the modules declared in its component inventory are loaded.

### Module loading behavior

Each shared module is processed independently.

- **Loaded:** The file exists, passes the regular-file check, and executes successfully.
- **Skipped:** The file is missing, inaccessible, or cannot be loaded because core initialization failed.
- **Failed:** The file exists but throws an error during execution.

A missing shared module produces a warning and is recorded as skipped.

A module that fails during execution is recorded as failed. The runtime continues attempting to load subsequent shared modules.

The module inventory must remain synchronized with the installer's managed inventory and the module list maintained by `17-help.ps1`.

## 7. Platform extensions

Platform-specific functionality resides in:

```text
profile.d/
```

The runtime detects the operating system using PowerShell's platform variables and selects one extension.

| Operating system | Extension |
|---|---|
| Windows | `windows.ps1` |
| Linux | `linux.ps1` |
| macOS | `macos.ps1` |

Only one platform extension is selected during startup. The runtime does not load all platform files.

The platform extension is loaded after the shared modules and requires successful core initialization.

### Platform loading behavior

| Condition | Result |
|---|---|
| Supported platform and extension loads successfully | `Loaded` |
| Extension is missing or inaccessible | `NotFound` |
| Extension throws an error | `Failed` |
| Core initialization fails | `Skipped` |
| Operating system is unsupported | `Unsupported` |

An unsupported operating system is recorded as an error. The runtime does not attempt to load an arbitrary platform extension.

The canonical macOS extension filename is `macos.ps1`. Keep this lowercase spelling consistent across the repository, loader, installer inventory, tests, and documentation.

## 8. Personal customization

Personal customization is stored outside the managed runtime directory:

```text
Documents/PowerShell/HETFSCustom.ps1
```

The runtime derives this location from the parent directory of `$script:PwshProfileRuntimeRoot`.

This file is user-owned. It is not a shared profile module and should not be treated as part of the managed runtime's implementation.

### Loading behavior

Personal customization is attempted after the shared modules and platform extension.

Unlike those components, customization does not depend on successful core initialization.

| Condition | Status |
|---|---|
| Customization file does not exist | `NotFound` |
| Customization file loads successfully | `Loaded` |
| Customization file throws an error | `Failed` |
| Runtime path is unavailable or the existing path cannot be loaded as a regular file | `Unavailable` |

An absent customization file is normal and does not produce an error.

A failed customization file is recorded in the diagnostic state without preventing the runtime from completing its startup process.

## 9. Diagnostics and error handling

The runtime maintains diagnostic information in script scope so that loaded profile functions can inspect the results.

### Diagnostic collections

| Variable | Purpose |
|---|---|
| `$script:PwshProfileLoadedModules` | Successfully loaded components. |
| `$script:PwshProfileSkippedModules` | Components that were skipped. |
| `$script:PwshProfileFailedModules` | Components that failed during loading. |
| `$script:PwshProfileLoadErrors` | Recorded loading errors. |
| `$script:PwshProfileLoadWarnings` | Recorded loading warnings. |

### Runtime status variables

| Variable | Purpose |
|---|---|
| `$script:PwshProfileCoreInitialized` | Indicates whether core initialization succeeded. |
| `$script:PwshProfilePlatform` | Detected operating system. |
| `$script:PwshProfilePlatformStatus` | Platform extension loading status. |
| `$script:PwshProfileCustomizationStatus` | Personal customization loading status. |
| `$script:PwshProfileDirectory` | Core-owned profile directory variable. |

The runtime uses these statuses for platform loading:

- `NotLoaded`
- `Loaded`
- `Failed`
- `NotFound`
- `Skipped`
- `Unsupported`

Customization uses:

- `NotFound`
- `Loaded`
- `Failed`
- `Unavailable`

### Error handling

The runtime temporarily changes `$ErrorActionPreference` to `Stop` while dot-sourcing each component.

It restores the previous preference in a `finally` block, including when component loading fails.

This allows errors raised by commands that honor `$ErrorActionPreference` to be caught and recorded by the loader.

The runtime does not stop loading all remaining components because one shared module fails.

Unintended success-stream output from components is discarded. Modules that invoke native executables must check their exit codes explicitly when success matters.

### Startup summary

When errors or warnings have been recorded, the runtime displays a summary containing their respective counts.

If `Get-ProfileStatus` is available, it also displays guidance for retrieving detailed diagnostics.

The runtime removes its temporary `PwshLoader*` variables and internal helper functions after startup. The `PwshProfile` diagnostic state remains available to the current session.

## 10. Startup side effects

Profile startup is designed to be lightweight.

The stable loader and runtime entry point do not:

- Download files.
- Install or update tools.
- Invoke package managers to install software.
- Create directories.
- Perform network operations.
- Persistently modify environment variables.
- Modify the user's PowerShell profile path.

Profile modules may configure the current PowerShell session. For example, a module may add an existing tool directory to the process-level `PATH` or define functions and aliases.

These session-level changes are distinct from persistent system or user configuration changes.

### Lifecycle separation

| Operation | Responsibility |
|---|---|
| Startup | Load the installed runtime and configure the current session. |
| Setup | Install or prepare required tools and dependencies. |
| Deployment | Install or update the managed runtime and stable loader. |
| Uninstallation | Remove the managed profile components according to the uninstall workflow. |

Installation, setup, deployment, and removal belong to lifecycle scripts rather than ordinary profile startup.

## 11. Maintenance rules

Changes to the profile runtime should preserve the following rules:

1. Keep the stable loader minimal and self-contained.
2. Resolve runtime paths relative to `$PSScriptRoot`.
3. Keep shared modules in an explicit, predictable loading order.
4. Keep the module inventory synchronized with the installer's managed inventory and `17-help.ps1`.
5. Load only the platform extension matching the current operating system.
6. Keep platform-specific behavior out of shared modules.
7. Preserve independent loading of personal customization.
8. Record component failures without unnecessarily aborting startup.
9. Restore temporary preference changes in `finally` blocks.
10. Keep startup free of installation, update, network, and directory-creation operations.
11. Preserve the user-owned `HETFSCustom.ps1` file.
12. Keep the stable loader template synchronized with the deployed copy.
13. Use `macos.ps1` consistently for the macOS platform extension.

## 12. Related documentation

- [Architecture Overview](./overview.md)
- [Repository Layout](./repository-layout.md)
- [Platform Layer](./platform-layer.md)
- [Personalization](./personalization.md)
- [Deployment](./deployment.md)
- [Installation Design](./installation-design.md)
- [Diagnostics](./diagnostics.md)
- [Cross-Platform Operations](../operations/cross-platform.md)
