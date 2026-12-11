# PowerShell Configuration Architecture

## 1. Overview

`pwsh-config` is a modular PowerShell configuration project designed to provide a consistent, maintainable, and customizable interactive shell environment across Windows, Linux, and macOS.

The project requires PowerShell 7.0 or later. It separates shared shell functionality from operating system-specific configuration, personal customization, and external application management.

Although the project is Windows-oriented, its architecture supports cross-platform profile functionality. Platform-specific behavior is isolated so shared functionality can remain consistent without introducing unnecessary operating system dependencies.

**Repository:** [hetfs/pwsh-config](https://github.com/hetfs/pwsh-config)

## 2. Purpose

The purpose of `pwsh-config` is to establish a structured and reusable PowerShell environment with clear configuration ownership and predictable startup behavior.

It provides:

- A managed PowerShell profile runtime.
- Shared native PowerShell modules.
- Operating system-specific profile extensions.
- A separate personal customization layer.
- Explicit profile deployment and lifecycle operations.
- External tool installation and configuration workflows.
- Application-specific configuration files.
- Documentation and development conventions.

The architecture keeps interactive shell initialization independent from operations that install applications, modify external configuration, or change the system environment.

## 3. Architectural Model

The project is organized around three primary configuration layers, supported by separate lifecycle and external tool management workflows.

### 3.1. Shared Profile Runtime

The shared runtime source lives in `profile/`.

It contains numbered native PowerShell modules that provide common interactive shell functionality, including:

- Environment configuration.
- Editor preferences.
- Aliases and functions.
- Navigation and Git integration.
- PSReadLine and command completions.
- Prompt configuration.
- Optional command-line tool integrations.
- Profile help and diagnostics.

The numbered modules establish a predictable loading order and provide a consistent foundation across supported operating systems.

The shared runtime should contain portable functionality wherever practical. Operating system-specific behavior belongs in the platform extension layer.

### 3.2. Platform Extensions

The `profile.d/` directory contains operating system-specific configuration.

| Platform | Extension |
|---|---|
| Windows | `profile.d/windows.ps1` |
| Linux | `profile.d/linux.ps1` |
| macOS | `profile.d/macos.ps1` |

The profile loader selects the matching platform extension for the current PowerShell session.

Platform-specific functionality remains isolated from shared modules unless the implementation is genuinely portable.

### 3.3. Personal Customization

`HETFSCustom.ps1` provides a separate location for personal configuration.

It allows users to extend or override managed defaults without modifying the project's shared runtime.

Personal settings may include:

- Custom aliases and functions.
- User-specific environment variables.
- Local tool preferences.
- Additional integrations.
- Machine-specific configuration.

The managed deployment process preserves personal configuration. Personal files remain outside the managed runtime's ownership boundary.

### 3.4. Lifecycle Management

Root-level scripts manage project acquisition, dependency setup, profile deployment, and removal.

These operations remain separate from normal profile startup.

| Component | Responsibility |
|---|---|
| `bootstrap.ps1` | Obtains the project and initiates the bootstrap workflow. |
| `setup.ps1` | Installs and verifies supported developer dependencies through the Windows WinGet workflow. |
| `setprofile.ps1` | Deploys the managed profile runtime and stable profile loader. |
| `uninstall.ps1` | Removes managed profile integration according to the uninstallation contract. |

The dependency setup workflow is Windows-specific. Its platform scope must not be confused with the cross-platform design of the shared profile runtime.

Installation, dependency management, profile deployment, and removal should happen through explicit lifecycle operations rather than during normal shell initialization.

### 3.5. External Tool Management

External tools and applications have their own installation and configuration workflows.

The project separates:

- Tool installation and dependency preparation.
- External application configuration.
- Interactive shell integration.
- Application-specific configuration files.

These responsibilities are distributed across directories such as `scripts/install-tools/`, `scripts/config-tools/`, and application configuration directories.

This separation keeps external tool management independent from the shared PowerShell runtime.

## 4. Design Principles

### 4.1. Separation of Responsibilities

Each module, script, and configuration directory has a defined purpose.

Shared profile modules should not duplicate functionality already provided by other modules.

Application configuration should remain separate from PowerShell startup logic.

### 4.2. Predictable Startup

Profile initialization should be lightweight, ordered, and repeatable.

Normal startup must not perform:

- Package installation.
- Software updates.
- Repository downloads.
- Destructive maintenance.
- Unrequested external configuration changes.

Optional integrations should detect their dependencies when needed and avoid preventing unrelated profile functionality from loading.

### 4.3. Cross-Platform Consistency

Shared PowerShell functionality should behave consistently across Windows, Linux, and macOS wherever the underlying capabilities are supported.

Operating system-specific behavior belongs in the platform extension layer.

Cross-platform support must be verified at the feature level. A script written in PowerShell is not automatically portable simply because PowerShell itself runs on multiple operating systems.

### 4.4. Managed and Personal Configuration Separation

Project-managed configuration and user-owned customization must remain independent.

Updates should preserve personal settings and avoid replacing files outside the project's ownership boundary.

### 4.5. Explicit Lifecycle Operations

Installation, dependency setup, deployment, tool configuration, and uninstallation must be intentional operations.

Each operation should have a clearly defined responsibility and documented behavior.

### 4.6. Safe Configuration Management

Scripts should validate existing configuration before modifying it.

Where appropriate, they should provide:

- Idempotent execution.
- Backups and recovery mechanisms.
- Integrity verification.
- Clear warnings and errors.
- Protection against overwriting unrelated user data.

### 4.7. Maintainability

The project should favor:

- Native PowerShell functionality.
- Small, focused modules.
- Consistent naming conventions.
- Explicit dependencies.
- Clear configuration ownership.
- Reusable implementation patterns.
- Documentation that reflects actual repository behavior.

## 5. Platform Support Contract

The project targets PowerShell 7.0 or later on Windows, Linux, and macOS.

The following table describes the intended platform boundaries. It does not certify every individual feature or external tool integration.

| Area | Windows | Linux | macOS |
|---|---|---|---|
| PowerShell runtime | Supported | Supported | Supported |
| Shared profile architecture | Supported | Supported | Supported |
| Platform extensions | Dedicated extension | Dedicated extension | Dedicated extension |
| Personal customization | Supported | Supported | Supported |
| Dependency setup | WinGet workflow | Not provided by the Windows setup workflow | Not provided by the Windows setup workflow |
| External tool installation | Per-script verification | Per-script verification | Per-script verification |
| External tool configuration | Per-script verification | Per-script verification | Per-script verification |

Profile deployment and removal behavior must be evaluated against the relevant lifecycle script before being documented as supported on a platform.

Individual capabilities must be verified against their implementations before being described as fully supported.

The detailed compatibility matrix and platform implementation rules belong in [Platform Layer](./platform-layer.md).

## 6. Configuration Ownership

The project distinguishes between three primary ownership categories.

| Category | Examples | Responsibility |
|---|---|---|
| Managed runtime | `profile/`, `profile.d/` | Project |
| Repository application configuration | `starship/`, `yazi/`, `duckdb/` | Project source, subject to deployment behavior |
| Personal customization | `HETFSCustom.ps1` and local settings | User |

Application configuration files in the repository are project-maintained source files. Their presence does not, by itself, mean that the project deploys or manages the corresponding files in a user's home directory.

Installed application configuration may also exist outside the repository.

Deployment, updates, and uninstallation must respect these ownership boundaries. Project-managed configuration must not be treated as permission to overwrite unrelated user-owned application settings.

## 7. Architectural Boundaries

The following responsibilities should remain separate:

| Component | Responsibility |
|---|---|
| `bootstrap.ps1` | Initiates the bootstrap workflow. |
| `setup.ps1` | Installs and verifies dependencies through the Windows WinGet workflow. |
| `setprofile.ps1` | Deploys the managed profile runtime and stable profile loader. |
| `uninstall.ps1` | Removes managed profile integration according to the uninstallation contract. |
| `Microsoft.PowerShell_profile.ps1` | Provides the profile startup entry point. |
| `profile/` | Contains shared interactive shell functionality. |
| `profile.d/` | Contains operating system-specific configuration. |
| `HETFSCustom.ps1` | Holds personal customization. |
| `scripts/config-tools/` | Contains external application configuration scripts. |
| `scripts/install-tools/` | Contains external tool installation and dependency preparation scripts. |

These boundaries prevent profile initialization from becoming an installation framework or a collection of unrelated maintenance operations.

## 8. Non-Goals

`pwsh-config` is not intended to:

- Replace PowerShell itself.
- Replace operating system package managers.
- Install every external application automatically during startup.
- Force users to adopt a single terminal emulator or editor.
- Mix personal configuration into managed profile modules.
- Guarantee identical behavior for operating system-specific applications.
- Modify unrelated user configuration without explicit intent.

The project provides an organized PowerShell environment and configuration management workflow while allowing users to retain control over their systems.

## 9. Architecture Documentation

The architecture is documented through focused documents:

| Document | Responsibility |
|---|---|
| [Overview](./overview.md) | Project purpose, architectural model, and design principles. |
| [Repository Layout](./repository-layout.md) | Directory structure and component ownership. |
| [Profile Runtime](./profile-runtime.md) | Shared modules and startup lifecycle. |
| [Platform Layer](./platform-layer.md) | Windows, Linux, and macOS behavior. |
| [Personalization](./personalization.md) | Personal and machine-specific customization. |
| [Deployment](./deployment.md) | Profile installation, manifests, verification, and rollback. |
| [Installation Design](./installation-design.md) | Installation architecture and safety considerations. |
| [Tooling](./tooling.md) | External tool installation and configuration. |
| [Diagnostics](./diagnostics.md) | Profile status, warnings, errors, and diagnostics. |

## 10. Summary

`pwsh-config` provides a modular PowerShell configuration architecture built around predictable startup, shared functionality, platform isolation, explicit lifecycle operations, and clear configuration ownership.

Its design keeps the managed profile runtime independent from external application management while providing a dedicated extension layer for Windows, Linux, and macOS.

The result is a maintainable and extensible PowerShell environment that supports cross-platform development without sacrificing platform-specific functionality or user control.
