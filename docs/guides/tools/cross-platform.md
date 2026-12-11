# Cross-Platform Support

## 1. Overview

`pwsh-config` provides a shared PowerShell profile experience across Windows, Linux, and macOS.

The project separates common shell functionality from operating-system-specific behavior. This allows users to maintain a consistent environment without requiring every command, dependency, or integration to behave identically on every platform.

The runtime architecture has three primary layers:

1. **Shared profile:** Common PowerShell functionality under `profile/`.
2. **Platform extensions:** Operating-system-specific functionality under `profile.d/`.
3. **Personal customization:** User-owned configuration loaded from `HETFSCustom.ps1`.

External tool installation and configuration are managed separately from profile startup.

The project targets PowerShell 7.0 or newer. Individual features may have additional requirements or platform limitations.

## 2. Support Contract

Cross-platform support applies to the shared profile architecture. It does not imply that every external application, installation script, or operating-system utility is available on every platform.

| Area | Windows | Linux | macOS |
| --- | --- | --- | --- |
| PowerShell runtime | Supported | Supported | Supported |
| Shared profile modules | Required | Required | Required |
| Platform extension | `windows.ps1` | `linux.ps1` | `macos.ps1` |
| Personal customization | Supported | Supported | Supported |
| Native PowerShell functionality | Supported | Supported | Supported |
| Platform-specific utilities | Windows-dependent | Distribution-dependent | macOS-dependent |
| External tool integrations | Tool-dependent | Tool-dependent | Tool-dependent |
| Dependency installation | Script-specific | Script-specific | Script-specific |

The following principles govern platform support:

- Shared modules must avoid unnecessary operating-system assumptions.
- Platform-specific functionality belongs in the corresponding extension.
- Optional dependencies must be checked before use.
- Missing optional tools must not unnecessarily prevent unrelated modules from loading.
- Platform-specific installation requirements must be documented.
- Support claims must reflect tested behavior, not assumptions based on PowerShell compatibility.

A feature is not considered cross-platform validated merely because its source code parses successfully on all three operating systems.

## 3. Runtime Architecture

### 3.1 Shared Profile Modules

Shared functionality belongs under `profile/`.

```text
profile/
├── 00-core.ps1
├── 01-environment.ps1
├── 02-editor.ps1
├── 03-aliases.ps1
├── 04-functions.ps1
├── 05-navigation.ps1
├── 06-git.ps1
├── 07-psreadline.ps1
├── 08-completions.ps1
├── 09-prompt.ps1
├── 10-eza.ps1
├── 11-docker.ps1
├── 12-bat.ps1
├── 13-ripgrep.ps1
├── 14-delta.ps1
├── 15-fzf.ps1
├── 16-zoxide.ps1
└── 17-help.ps1
```

Shared modules provide functionality that can reasonably operate across supported platforms.

Examples include:

- Environment configuration.
- Editor selection.
- Aliases and general-purpose functions.
- Navigation helpers.
- Git integration.
- PSReadLine configuration.
- Command completions.
- Prompt configuration.
- Optional command-line tool integrations.
- Profile diagnostics and help.

A shared module must not assume that a Windows-only command, Linux package manager, or macOS application exists.

When a feature requires an external command, the module must detect its availability and handle its absence safely.

### 3.2 Platform Extensions

Platform-specific functionality belongs under `profile.d/`.

```text
profile.d/
├── windows.ps1
├── linux.ps1
└── macos.ps1
```

Each extension contains functionality that depends on the corresponding operating system.

The loader must select the matching extension using PowerShell's platform variables:

- `$IsWindows`
- `$IsLinux`
- `$IsMacOS`

Only the matching platform extension should be loaded.

The project uses lowercase filenames, including `macos.ps1`. The loader, deployment manifest, and documentation must use these canonical filenames consistently.

### 3.3 Personal Customization

Personal customization is maintained separately from managed shared and platform-specific modules.

The installed file is:

```text
HETFSCustom.ps1
```

It is loaded after the shared modules and the matching platform extension.

Users can place personal functions, aliases, environment variables, machine-specific settings, and optional imports in this file.

Deployment and update operations must preserve the installed user-owned customization file.

See [Personalization Architecture](../../architecture/personalization.md).
## 4. Platform-Specific Behavior

### 4.1 Windows

Windows-specific functionality belongs in `profile.d/windows.ps1`.

The extension may provide:

- Windows environment configuration.
- Windows system information.
- Recycle Bin operations.
- DNS cache management.
- Elevated PowerShell sessions.
- Windows-native command integration.

Representative commands include:

| Command | Purpose |
| --- | --- |
| `Remove-ToRecycleBin` | Move supported files or directories to the Windows Recycle Bin. |
| `Get-Uptime` | Retrieve system uptime. |
| `Get-SystemInfo` | Display Windows system information. |
| `Clear-DnsCache` | Clear the Windows DNS resolver cache when supported. |
| `Start-AdminPowerShell` | Start an elevated PowerShell session. |

Windows-specific functionality must account for:

- Windows PowerShell versus PowerShell 7 behavior.
- Available Windows-native commands.
- Administrative privileges.
- Windows Terminal and console-host differences.
- Optional utilities that may not be installed.

The project targets PowerShell 7 or newer. It does not promise that every function works in Windows PowerShell 5.1.

### 4.2 Linux

Linux-specific functionality belongs in `profile.d/linux.ps1`.

The extension may provide:

- Linux environment configuration.
- Trash integration.
- System information and uptime.
- DNS cache management.
- Administrative command integration.
- Linux-specific filesystem and process helpers.

Representative commands include:

| Command | Purpose |
| --- | --- |
| `Remove-ToTrash` | Move supported files or directories to the available trash implementation. |
| `Get-Uptime` | Retrieve system uptime. |
| `Get-SystemInfo` | Display Linux system information. |
| `Clear-DnsCache` | Clear the DNS cache when a supported resolver service is detected. |
| `Start-AdminPowerShell` | Start an elevated PowerShell session when a supported privilege mechanism is available. |

Linux behavior must account for differences between distributions and service managers.

Potential differences include:

- `apt`, `dnf`, `pacman`, and other package managers.
- `systemd-resolved`, NetworkManager, and other DNS implementations.
- `sudo` availability and privilege configuration.
- Desktop trash utilities and FreeDesktop-compatible environments.
- Headless servers without graphical services.

The shared profile must not assume that a Linux system has a desktop environment or a particular package manager.

When a required utility is unavailable, the corresponding function should report the limitation without preventing unrelated profile functionality from loading.

### 4.3 macOS

macOS-specific functionality belongs in `profile.d/macos.ps1`.

The extension may provide:

- macOS environment configuration.
- Finder and Trash integration.
- System information and uptime.
- DNS cache management.
- Administrative command integration.
- macOS-native application and command integration.

Representative commands include:

| Command | Purpose |
| --- | --- |
| `Remove-ToTrash` | Move supported files or directories to the macOS Trash. |
| `Get-Uptime` | Retrieve system uptime. |
| `Get-SystemInfo` | Display macOS system information. |
| `Clear-DnsCache` | Clear DNS caches using supported macOS commands. |
| `Start-AdminPowerShell` | Start an administrative PowerShell session where supported. |

macOS behavior must account for:

- Native utilities and their availability.
- Finder and graphical-session dependencies.
- Differences between Intel and Apple Silicon environments.
- Administrative privileges.
- Homebrew and other optional package managers.
- Environments without graphical services.

The extension must not assume that Finder or another desktop application is available in every execution environment.

## 5. External Tool Compatibility

External command-line tools are optional dependencies.

Their installation and configuration are separate from the shared profile runtime.

A tool may support all three operating systems while its installation script supports only one. These are separate compatibility claims.

The following table describes the project's tool integration boundaries:

| Tool | Profile integration | Platform considerations |
| --- | --- | --- |
| bat | Syntax-highlighted file viewing | External executable required. |
| Delta | Git diff presentation | Requires compatible Git and Delta installations. |
| eza | Directory listing | External executable required. |
| fzf | Fuzzy finding | External executable and supported shell integration required. |
| ripgrep | Recursive text search | External executable required. |
| Starship | Optional prompt provider | External executable and valid configuration required. |
| zoxide | Directory navigation | External executable and shell initialization required. |
| Docker | Docker CLI helpers | Requires Docker CLI; daemon availability is separate. |
| Git | Git shortcuts and helpers | Requires Git; optional Lazygit and Delta integrations have separate requirements. |
| Yazi | Terminal file management | Managed through focused configuration and installation workflows. |
| DuckDB | Analytical database | Managed through focused configuration workflows. |
| tre | Tree viewer | Uses its dedicated installation workflow. |
| tdf | Terminal PDF viewer | Has additional build and runtime dependencies. |

The presence of a tool integration in the repository does not mean the tool is installed automatically.

### 5.1 Dependency Detection

Profile modules must detect external commands before invoking them.

Use PowerShell command discovery rather than assuming an executable is available:

```powershell
$EzaCommand = Get-Command `
    -Name 'eza' `
    -CommandType Application `
    -ErrorAction SilentlyContinue

if ($EzaCommand) {
    # Initialize the optional eza integration.
}
```

The module must handle missing commands without unnecessarily affecting other modules.

A missing optional dependency should produce an appropriate diagnostic when useful. It should not be reported as an unexpected fatal error.

### 5.2 PATH Handling

Profile startup may adjust the current process environment when required by the profile design.

It must not:

- Persist PATH changes to the operating system during startup.
- Append duplicate entries on repeated profile loading.
- Assume that all platforms use the same executable locations.
- Override user-defined PATH configuration without an explicit reason.

Installation scripts and personal customization are responsible for their own persistent environment changes.

### 5.3 Shell Initialization

Some tools require shell-specific initialization.

Such initialization belongs in the relevant profile module or an explicitly managed configuration workflow.

It must not introduce hidden installation, network access, or persistent configuration changes during startup.

## 6. Installation and Lifecycle Boundaries

Cross-platform runtime deployment and dependency installation are separate responsibilities.

The project uses distinct lifecycle scripts:

| Script | Responsibility |
| --- | --- |
| `bootstrap.ps1` | Optional source bootstrap workflow. |
| `setup.ps1` | Windows-oriented dependency installation and setup. |
| `setprofile.ps1` | Managed profile deployment and updates. |
| `uninstall.ps1` | Managed profile integration removal. |

### 6.1 Shared Deployment

The managed runtime should be deployable independently of the repository checkout location.

Deployment must:

- Validate required source files.
- Resolve the target PowerShell profile.
- Track managed files and their ownership.
- Detect destination conflicts.
- Preserve user-owned configuration.
- Create and verify backups where required.
- Verify deployment results.
- Handle failures without silently damaging existing files.

### 6.2 Windows Dependency Setup

`setup.ps1` is Windows-oriented and uses WinGet for its supported dependency workflow.

It must not be presented as a universal dependency installer.

Linux and macOS users should use installation methods appropriate to their operating systems and the individual tools they need.

### 6.3 Focused Installation Scripts

Scripts under `scripts/install-tools/` manage individual tools and their requirements.

Each script must document:

- Supported operating systems.
- Required package managers or build tools.
- External dependencies.
- Files and directories it modifies.
- Persistent environment changes.
- Expected installation results.

Do not assume that a script is portable merely because it is written in PowerShell.

### 6.4 Startup Independence

Profile startup must remain independent of installation and maintenance operations.

It must not automatically:

- Install external tools.
- Download missing dependencies.
- Update installed applications.
- Clone or pull the repository.
- Rewrite persistent user configuration.
- Perform destructive maintenance.

See [Deployment Architecture](../../architecture/deployment.md) and [Tooling Architecture](../../architecture/tooling.md).
## 7. Portability Requirements for Contributors

Contributors should preserve the cross-platform architecture when adding or modifying functionality.

### 7.1 Use Platform-Neutral PowerShell

Prefer PowerShell-native commands and APIs where they provide consistent behavior.

Avoid unnecessary assumptions about:

- Path separators.
- Drive letters.
- Executable extensions.
- Filesystem case sensitivity.
- Package managers.
- Desktop environments.
- Shell-specific environment variables.
- Operating-system command availability.

Use `$HOME` and PowerShell path APIs rather than hardcoding user directories.

For filesystem operations, prefer PowerShell path handling:

```powershell
$Path = Join-Path -Path $HOME -ChildPath '.config'
```

Avoid assuming that a Windows-style path is valid on Linux or macOS.

### 7.2 Keep Platform-Specific Code Isolated

If a function depends on an operating-system-specific command or API, place it in the appropriate platform extension.

Do not introduce platform-specific behavior into shared modules when it can be isolated cleanly.

If a shared function needs different implementations across operating systems, use explicit platform detection and document the behavior.

### 7.3 Handle Optional Dependencies Safely

Before using an external executable:

1. Detect its availability.
2. Validate that the required command or capability is present.
3. Initialize the integration only when its requirements are satisfied.
4. Report missing dependencies appropriately.
5. Preserve unrelated profile functionality.

Do not treat every missing optional command as a profile failure.

### 7.4 Preserve Existing User Configuration

Configuration scripts must distinguish between managed project files and user-owned files.

They must not silently overwrite unrelated configuration.

When an operation would modify existing user data, provide appropriate conflict detection, backup, preview, or confirmation behavior.

### 7.5 Maintain Predictable Startup

Shared and platform-specific modules must:

- Have focused responsibilities.
- Avoid unnecessary initialization.
- Handle missing dependencies.
- Avoid duplicate initialization on profile reload.
- Report meaningful errors and warnings.
- Avoid network-dependent startup behavior.

See [Contribution Conventions](../../contributing/conventions.md) and [PowerShell Module Template](../../contributing/module-template.md).
## 8. Validation Strategy

Cross-platform support must be verified on the corresponding operating systems.

Passing PowerShell syntax validation on one platform does not prove that a module works correctly on another.

### 8.1 Shared Runtime Validation

Validate:

- PowerShell parsing.
- Shared module loading.
- Module ordering.
- Repeated profile loading.
- Missing optional dependencies.
- PATH handling.
- Command conflicts.
- Diagnostics behavior.
- Personal customization loading.
- Offline startup.

### 8.2 Platform Extension Validation

| Validation area | Windows | Linux | macOS |
| --- | --- | --- | --- |
| Correct extension selection | Required | Required | Required |
| System information | Required | Required | Required |
| Uptime | Required | Required | Required |
| Trash or Recycle Bin operations | Required | Required | Required |
| DNS cache behavior | Required | Required | Required |
| Administrative helpers | Required | Required | Required |
| Missing optional utilities | Required | Required | Required |
| Headless behavior | Where applicable | Required where applicable | Where applicable |

Tests must account for platform-specific prerequisites and expected limitations.

### 8.3 Lifecycle Validation

Validate deployment and removal on supported PowerShell environments.

Include:

- Fresh deployment.
- Repeated deployment.
- Deployment over an existing profile.
- Modified managed-file detection.
- Destination conflict detection.
- Backup creation and verification.
- Failure recovery.
- Uninstallation.
- Preservation of personal customization.
- Preservation of unrelated profile content.

### 8.4 Validation Evidence

A feature should be marked validated only when its relevant tests have passed.

Keep the distinction between:

| Validation level | Meaning |
| --- | --- |
| Source reviewed | The implementation has been inspected. |
| Syntax validated | PowerShell parsing and applicable static checks pass. |
| Runtime validated | The feature has been executed and tested. |
| Platform validated | The feature has passed on its target operating system. |

Do not describe a feature as fully cross-platform validated when native testing remains incomplete.

See [Project Roadmap](../../planning/roadmap.md) and [Implementation Tasks](../../planning/todo.md).

## 9. Known Limitations and Support Boundaries

The following boundaries are intentional:

- PowerShell 7 or newer is the supported runtime target.
- `setup.ps1` is Windows-oriented and uses WinGet.
- Individual tool installers may support fewer platforms than the shared runtime.
- Desktop integrations may not work in headless environments.
- Linux behavior can vary by distribution, resolver, and desktop environment.
- macOS behavior can vary by system version, architecture, and graphical-session availability.
- External tools remain optional dependencies.
- Cross-platform compatibility must be established through testing, not inferred from source syntax alone.

The project should document newly discovered limitations rather than silently expanding compatibility claims.

## 10. Further Reading

- [Architecture Overview](../../architecture/overview.md)
- [Repository Layout](../../architecture/repository-layout.md)
- [Profile Runtime](../../architecture/profile-runtime.md)
- [Platform Layer](../../architecture/platform-layer.md)
- [Personalization](../../architecture/personalization.md)
- [Deployment](../../architecture/deployment.md)
- [Tooling](../../architecture/tooling.md)
- [Diagnostics](../../architecture/diagnostics.md)
- [Updating](../../operations/update.md)
- [Uninstallation](../../operations/uninstall.md)
- [Troubleshooting](../../operations/troubleshooting.md)
- [Contribution Conventions](../../contributing/conventions.md)
- [PowerShell Module Template](../../contributing/module-template.md)
- [Cross-Platform Testing](../../architecture/cross-platform-test.md)
---

## Guiding Principle# Cross-Platform Support

## 1. Overview

`pwsh-config` provides a shared PowerShell profile experience across Windows, Linux, and macOS.

The project separates common shell functionality from operating-system-specific behavior. This allows users to maintain a consistent environment without requiring every command, dependency, or integration to behave identically on every platform.

The runtime architecture has three primary layers:

1. **Shared profile:** Common PowerShell functionality under `profile/`.
2. **Platform extensions:** Operating-system-specific functionality under `profile.d/`.
3. **Personal customization:** User-owned configuration loaded from `HETFSCustom.ps1`.

External tool installation and configuration are managed separately from profile startup.

The project targets PowerShell 7.0 or newer. Individual features may have additional requirements or platform limitations.

## 2. Support Contract

Cross-platform support applies to the shared profile architecture. It does not imply that every external application, installation script, or operating-system utility is available on every platform.

| Area | Windows | Linux | macOS |
| --- | --- | --- | --- |
| PowerShell runtime | Supported | Supported | Supported |
| Shared profile modules | Required | Required | Required |
| Platform extension | `windows.ps1` | `linux.ps1` | `macos.ps1` |
| Personal customization | Supported | Supported | Supported |
| Native PowerShell functionality | Supported | Supported | Supported |
| Platform-specific utilities | Windows-dependent | Distribution-dependent | macOS-dependent |
| External tool integrations | Tool-dependent | Tool-dependent | Tool-dependent |
| Dependency installation | Script-specific | Script-specific | Script-specific |

The following principles govern platform support:

- Shared modules must avoid unnecessary operating-system assumptions.
- Platform-specific functionality belongs in the corresponding extension.
- Optional dependencies must be checked before use.
- Missing optional tools must not unnecessarily prevent unrelated modules from loading.
- Platform-specific installation requirements must be documented.
- Support claims must reflect tested behavior, not assumptions based on PowerShell compatibility.

A feature is not considered cross-platform validated merely because its source code parses successfully on all three operating systems.

## 3. Runtime Architecture

### 3.1 Shared Profile Modules

Shared functionality belongs under `profile/`.

```text
profile/
├── 00-core.ps1
├── 01-environment.ps1
├── 02-editor.ps1
├── 03-aliases.ps1
├── 04-functions.ps1
├── 05-navigation.ps1
├── 06-git.ps1
├── 07-psreadline.ps1
├── 08-completions.ps1
├── 09-prompt.ps1
├── 10-docker.ps1
├── 11-eza.ps1
├── 12-bat.ps1
├── 13-ripgrep.ps1
├── 14-delta.ps1
├── 15-fzf.ps1
├── 16-zoxide.ps1
└── 17-help.ps1
```

Shared modules provide functionality that can reasonably operate across supported platforms.

Examples include:

- Environment configuration.
- Editor selection.
- Aliases and general-purpose functions.
- Navigation helpers.
- Git integration.
- PSReadLine configuration.
- Command completions.
- Prompt configuration.
- Optional command-line tool integrations.
- Profile diagnostics and help.

A shared module must not assume that a Windows-only command, Linux package manager, or macOS application exists.

When a feature requires an external command, the module must detect its availability and handle its absence safely.

### 3.2 Platform Extensions

Platform-specific functionality belongs under `profile.d/`.

```text
profile.d/
├── windows.ps1
├── linux.ps1
└── macos.ps1
```

Each extension contains functionality that depends on the corresponding operating system.

The loader must select the matching extension using PowerShell's platform variables:

- `$IsWindows`
- `$IsLinux`
- `$IsMacOS`

Only the matching platform extension should be loaded.

The project uses lowercase filenames, including `macos.ps1`. The loader, deployment manifest, and documentation must use these canonical filenames consistently.

### 3.3 Personal Customization

Personal customization is maintained separately from managed shared and platform-specific modules.

The installed file is:

```text
HETFSCustom.ps1
```

It is loaded after the shared modules and the matching platform extension.

Users can place personal functions, aliases, environment variables, machine-specific settings, and optional imports in this file.

Deployment and update operations must preserve the installed user-owned customization file.

See [Personalization Architecture](../../architecture/personalization.md).

## 4. Platform-Specific Behavior

### 4.1 Windows

Windows-specific functionality belongs in `profile.d/windows.ps1`.

The extension may provide:

- Windows environment configuration.
- Windows system information.
- Recycle Bin operations.
- DNS cache management.
- Elevated PowerShell sessions.
- Windows-native command integration.

Representative commands include:

| Command | Purpose |
| --- | --- |
| `Remove-ToRecycleBin` | Move supported files or directories to the Windows Recycle Bin. |
| `Get-Uptime` | Retrieve system uptime. |
| `Get-SystemInfo` | Display Windows system information. |
| `Clear-DnsCache` | Clear the Windows DNS resolver cache when supported. |
| `Start-AdminPowerShell` | Start an elevated PowerShell session. |

Windows-specific functionality must account for:

- Windows PowerShell versus PowerShell 7 behavior.
- Available Windows-native commands.
- Administrative privileges.
- Windows Terminal and console-host differences.
- Optional utilities that may not be installed.

The project targets PowerShell 7 or newer. It does not promise that every function works in Windows PowerShell 5.1.

### 4.2 Linux

Linux-specific functionality belongs in `profile.d/linux.ps1`.

The extension may provide:

- Linux environment configuration.
- Trash integration.
- System information and uptime.
- DNS cache management.
- Administrative command integration.
- Linux-specific filesystem and process helpers.

Representative commands include:

| Command | Purpose |
| --- | --- |
| `Remove-ToTrash` | Move supported files or directories to the available trash implementation. |
| `Get-Uptime` | Retrieve system uptime. |
| `Get-SystemInfo` | Display Linux system information. |
| `Clear-DnsCache` | Clear the DNS cache when a supported resolver service is detected. |
| `Start-AdminPowerShell` | Start an elevated PowerShell session when a supported privilege mechanism is available. |

Linux behavior must account for differences between distributions and service managers.

Potential differences include:

- `apt`, `dnf`, `pacman`, and other package managers.
- `systemd-resolved`, NetworkManager, and other DNS implementations.
- `sudo` availability and privilege configuration.
- Desktop trash utilities and FreeDesktop-compatible environments.
- Headless servers without graphical services.

The shared profile must not assume that a Linux system has a desktop environment or a particular package manager.

When a required utility is unavailable, the corresponding function should report the limitation without preventing unrelated profile functionality from loading.

### 4.3 macOS

macOS-specific functionality belongs in `profile.d/macos.ps1`.

The extension may provide:

- macOS environment configuration.
- Finder and Trash integration.
- System information and uptime.
- DNS cache management.
- Administrative command integration.
- macOS-native application and command integration.

Representative commands include:

| Command | Purpose |
| --- | --- |
| `Remove-ToTrash` | Move supported files or directories to the macOS Trash. |
| `Get-Uptime` | Retrieve system uptime. |
| `Get-SystemInfo` | Display macOS system information. |
| `Clear-DnsCache` | Clear DNS caches using supported macOS commands. |
| `Start-AdminPowerShell` | Start an administrative PowerShell session where supported. |

macOS behavior must account for:

- Native utilities and their availability.
- Finder and graphical-session dependencies.
- Differences between Intel and Apple Silicon environments.
- Administrative privileges.
- Homebrew and other optional package managers.
- Environments without graphical services.

The extension must not assume that Finder or another desktop application is available in every execution environment.

## 5. External Tool Compatibility

External command-line tools are optional dependencies.

Their installation and configuration are separate from the shared profile runtime.

A tool may support all three operating systems while its installation script supports only one. These are separate compatibility claims.

The following table describes the project's tool integration boundaries:

| Tool | Profile integration | Platform considerations |
| --- | --- | --- |
| bat | Syntax-highlighted file viewing | External executable required. |
| Delta | Git diff presentation | Requires compatible Git and Delta installations. |
| eza | Directory listing | External executable required. |
| fzf | Fuzzy finding | External executable and supported shell integration required. |
| ripgrep | Recursive text search | External executable required. |
| Starship | Optional prompt provider | External executable and valid configuration required. |
| zoxide | Directory navigation | External executable and shell initialization required. |
| Docker | Docker CLI helpers | Requires Docker CLI; daemon availability is separate. |
| Git | Git shortcuts and helpers | Requires Git; optional Lazygit and Delta integrations have separate requirements. |
| Yazi | Terminal file management | Managed through focused configuration and installation workflows. |
| DuckDB | Analytical database | Managed through focused configuration workflows. |
| tre | Tree viewer | Uses its dedicated installation workflow. |
| tdf | Terminal PDF viewer | Has additional build and runtime dependencies. |

The presence of a tool integration in the repository does not mean the tool is installed automatically.

### 5.1 Dependency Detection

Profile modules must detect external commands before invoking them.

Use PowerShell command discovery rather than assuming an executable is available:

```powershell
$EzaCommand = Get-Command `
    -Name 'eza' `
    -CommandType Application `
    -ErrorAction SilentlyContinue

if ($EzaCommand) {
    # Initialize the optional eza integration.
}
```

The module must handle missing commands without unnecessarily affecting other modules.

A missing optional dependency should produce an appropriate diagnostic when useful. It should not be reported as an unexpected fatal error.

### 5.2 PATH Handling

Profile startup may adjust the current process environment when required by the profile design.

It must not:

- Persist PATH changes to the operating system during startup.
- Append duplicate entries on repeated profile loading.
- Assume that all platforms use the same executable locations.
- Override user-defined PATH configuration without an explicit reason.

Installation scripts and personal customization are responsible for their own persistent environment changes.

### 5.3 Shell Initialization

Some tools require shell-specific initialization.

Such initialization belongs in the relevant profile module or an explicitly managed configuration workflow.

It must not introduce hidden installation, network access, or persistent configuration changes during startup.

## 6. Installation and Lifecycle Boundaries

Cross-platform runtime deployment and dependency installation are separate responsibilities.

The project uses distinct lifecycle scripts:

| Script | Responsibility |
| --- | --- |
| `bootstrap.ps1` | Optional source bootstrap workflow. |
| `setup.ps1` | Windows-oriented dependency installation and setup. |
| `setprofile.ps1` | Managed profile deployment and updates. |
| `uninstall.ps1` | Managed profile integration removal. |

### 6.1 Shared Deployment

The managed runtime should be deployable independently of the repository checkout location.

Deployment must:

- Validate required source files.
- Resolve the target PowerShell profile.
- Track managed files and their ownership.
- Detect destination conflicts.
- Preserve user-owned configuration.
- Create and verify backups where required.
- Verify deployment results.
- Handle failures without silently damaging existing files.

### 6.2 Windows Dependency Setup

`setup.ps1` is Windows-oriented and uses WinGet for its supported dependency workflow.

It must not be presented as a universal dependency installer.

Linux and macOS users should use installation methods appropriate to their operating systems and the individual tools they need.

### 6.3 Focused Installation Scripts

Scripts under `scripts/install-tools/` manage individual tools and their requirements.

Each script must document:

- Supported operating systems.
- Required package managers or build tools.
- External dependencies.
- Files and directories it modifies.
- Persistent environment changes.
- Expected installation results.

Do not assume that a script is portable merely because it is written in PowerShell.

### 6.4 Startup Independence

Profile startup must remain independent of installation and maintenance operations.

It must not automatically:

- Install external tools.
- Download missing dependencies.
- Update installed applications.
- Clone or pull the repository.
- Rewrite persistent user configuration.
- Perform destructive maintenance.

See [Deployment Architecture](../../architecture/deployment.md) and [Tooling Architecture](../../architecture/tooling.md).

## 7. Portability Requirements for Contributors

Contributors should preserve the cross-platform architecture when adding or modifying functionality.

### 7.1 Use Platform-Neutral PowerShell

Prefer PowerShell-native commands and APIs where they provide consistent behavior.

Avoid unnecessary assumptions about:

- Path separators.
- Drive letters.
- Executable extensions.
- Filesystem case sensitivity.
- Package managers.
- Desktop environments.
- Shell-specific environment variables.
- Operating-system command availability.

Use `$HOME` and PowerShell path APIs rather than hardcoding user directories.

For filesystem operations, prefer PowerShell path handling:

```powershell
$Path = Join-Path -Path $HOME -ChildPath '.config'
```

Avoid assuming that a Windows-style path is valid on Linux or macOS.

### 7.2 Keep Platform-Specific Code Isolated

If a function depends on an operating-system-specific command or API, place it in the appropriate platform extension.

Do not introduce platform-specific behavior into shared modules when it can be isolated cleanly.

If a shared function needs different implementations across operating systems, use explicit platform detection and document the behavior.

### 7.3 Handle Optional Dependencies Safely

Before using an external executable:

1. Detect its availability.
2. Validate that the required command or capability is present.
3. Initialize the integration only when its requirements are satisfied.
4. Report missing dependencies appropriately.
5. Preserve unrelated profile functionality.

Do not treat every missing optional command as a profile failure.

### 7.4 Preserve Existing User Configuration

Configuration scripts must distinguish between managed project files and user-owned files.

They must not silently overwrite unrelated configuration.

When an operation would modify existing user data, provide appropriate conflict detection, backup, preview, or confirmation behavior.

### 7.5 Maintain Predictable Startup

Shared and platform-specific modules must:

- Have focused responsibilities.
- Avoid unnecessary initialization.
- Handle missing dependencies.
- Avoid duplicate initialization on profile reload.
- Report meaningful errors and warnings.
- Avoid network-dependent startup behavior.

See [Contribution Conventions](../../contributing/conventions.md) and [PowerShell Module Template](../../contributing/module-template.md).

## 8. Validation Strategy

Cross-platform support must be verified on the corresponding operating systems.

Passing PowerShell syntax validation on one platform does not prove that a module works correctly on another.

### 8.1 Shared Runtime Validation

Validate:

- PowerShell parsing.
- Shared module loading.
- Module ordering.
- Repeated profile loading.
- Missing optional dependencies.
- PATH handling.
- Command conflicts.
- Diagnostics behavior.
- Personal customization loading.
- Offline startup.

### 8.2 Platform Extension Validation

| Validation area | Windows | Linux | macOS |
| --- | --- | --- | --- |
| Correct extension selection | Required | Required | Required |
| System information | Required | Required | Required |
| Uptime | Required | Required | Required |
| Trash or Recycle Bin operations | Required | Required | Required |
| DNS cache behavior | Required | Required | Required |
| Administrative helpers | Required | Required | Required |
| Missing optional utilities | Required | Required | Required |
| Headless behavior | Where applicable | Required where applicable | Where applicable |

Tests must account for platform-specific prerequisites and expected limitations.

### 8.3 Lifecycle Validation

Validate deployment and removal on supported PowerShell environments.

Include:

- Fresh deployment.
- Repeated deployment.
- Deployment over an existing profile.
- Modified managed-file detection.
- Destination conflict detection.
- Backup creation and verification.
- Failure recovery.
- Uninstallation.
- Preservation of personal customization.
- Preservation of unrelated profile content.

### 8.4 Validation Evidence

A feature should be marked validated only when its relevant tests have passed.

Keep the distinction between:

| Validation level | Meaning |
| --- | --- |
| Source reviewed | The implementation has been inspected. |
| Syntax validated | PowerShell parsing and applicable static checks pass. |
| Runtime validated | The feature has been executed and tested. |
| Platform validated | The feature has passed on its target operating system. |

Do not describe a feature as fully cross-platform validated when native testing remains incomplete.

See [Project Roadmap](../../planning/roadmap.md) and [Implementation Tasks](../../planning/todo.md).

## 9. Known Limitations and Support Boundaries

The following boundaries are intentional:

- PowerShell 7 or newer is the supported runtime target.
- `setup.ps1` is Windows-oriented and uses WinGet.
- Individual tool installers may support fewer platforms than the shared runtime.
- Desktop integrations may not work in headless environments.
- Linux behavior can vary by distribution, resolver, and desktop environment.
- macOS behavior can vary by system version, architecture, and graphical-session availability.
- External tools remain optional dependencies.
- Cross-platform compatibility must be established through testing, not inferred from source syntax alone.

The project should document newly discovered limitations rather than silently expanding compatibility claims.

## 10. Further Reading

- [Architecture Overview](../../architecture/overview.md)
- [Repository Layout](../../architecture/repository-layout.md)
- [Profile Runtime](../../architecture/profile-runtime.md)
- [Platform Layer](../../architecture/platform-layer.md)
- [Personalization](../../architecture/personalization.md)
- [Deployment](../../architecture/deployment.md)
- [Tooling](../../architecture/tooling.md)
- [Diagnostics](../../architecture/diagnostics.md)
- [Updating](../../operations/update.md)
- [Uninstallation](../../operations/uninstall.md)
- [Troubleshooting](../../operations/troubleshooting.md)
- [Contribution Conventions](../../contributing/conventions.md)
- [PowerShell Module Template](../../contributing/module-template.md)
- [Cross-Platform Testing](../../architecture/cross-platform-test.md)

---

## Guiding Principle

Shared functionality belongs in the shared runtime. Operating-system-specific behavior belongs in platform extensions. Personal settings belong to the user.

Cross-platform support means preserving a consistent architecture and predictable experience while respecting the real differences between Windows, Linux, and macOS.

Shared functionality belongs in the shared runtime. Operating-system-specific behavior belongs in platform extensions. Personal settings belong to the user.

Cross-platform support means preserving a consistent architecture and predictable experience while respecting the real differences between Windows, Linux, and macOS.
