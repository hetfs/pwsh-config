PowerShell Configuration Architecture

1. Overview

"pwsh-config" is a modular PowerShell configuration project designed to provide a consistent, maintainable, and customizable interactive shell environment across Windows, Linux, and macOS.

The project uses PowerShell 7 or later and separates shared shell functionality from operating-system-specific configuration, personal customization, and external application management.

Although the project is Windows-oriented, its architecture supports cross-platform profile functionality. Platform-specific behavior is isolated so that shared functionality can remain consistent without introducing unnecessary operating-system dependencies.

Repository: https://github.com/hetfs/pwsh-config

2. Purpose

The purpose of "pwsh-config" is to establish a structured and reusable PowerShell environment with clear configuration ownership and predictable startup behavior.

It provides:

- A managed PowerShell profile runtime.
- Shared native PowerShell modules.
- Operating-system-specific profile extensions.
- A separate personal customization layer.
- Explicit profile deployment and lifecycle operations.
- External tool installation and configuration workflows.
- Application-specific configuration management.
- Documentation and development conventions.

The architecture keeps interactive shell initialization independent from operations that install applications, modify external configuration, or change the system environment.

3. Architectural Model

The project is organized around distinct layers with clearly defined responsibilities.

3.1 Shared profile runtime

The shared runtime lives in "profile/".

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

3.2 Platform extensions

The "profile.d/" directory contains operating-system-specific configuration.

Platform| Extension
Windows| "profile.d/windows.ps1"
Linux| "profile.d/linux.ps1"
macOS| "profile.d/macos.ps1"

The profile loader selects the matching platform extension for the current PowerShell session.

Platform-specific functionality remains isolated from shared modules unless the implementation is genuinely portable.

3.3 Personal customization

"HETFSCustom.ps1" provides a separate location for personal configuration.

It allows users to extend or override managed defaults without modifying the project's shared runtime.

Personal settings may include:

- Custom aliases and functions.
- User-specific environment variables.
- Local tool preferences.
- Additional integrations.
- Machine-specific configuration.

The managed deployment process should preserve personal configuration.

3.4 Lifecycle management

Root-level scripts manage installation, setup, deployment, and removal.

These operations remain separate from normal profile startup.

The project uses explicit lifecycle operations so that installing applications, deploying configuration, and modifying external files do not happen unexpectedly when PowerShell starts.

3.5 External tool management

External tools and applications have their own installation and configuration workflows.

The project separates:

- Tool installation and dependency preparation.
- External application configuration.
- Interactive shell integration.
- Application-specific configuration files.

This separation keeps tool management independent from the shared PowerShell runtime.

4. Design Principles

4.1 Separation of responsibilities

Each module, script, and configuration directory has a defined purpose.

Shared profile modules should not duplicate functionality already provided by other modules.

Application configuration should remain separate from PowerShell startup logic.

4.2 Predictable startup

Profile initialization should be lightweight, ordered, and repeatable.

Normal startup should not perform:

- Package installation.
- Software updates.
- Repository downloads.
- Destructive maintenance.
- Unrequested external configuration changes.

4.3 Cross-platform consistency

Shared PowerShell functionality should behave consistently across Windows, Linux, and macOS wherever the underlying capabilities are supported.

Operating-system-specific behavior belongs in the platform extension layer.

Cross-platform support must be verified at the feature level. A script written in PowerShell is not automatically portable simply because PowerShell itself runs on multiple operating systems.

4.4 Managed and personal configuration separation

Project-managed configuration and user-owned customization must remain independent.

Updates should preserve personal settings and avoid replacing files outside the project's ownership.

4.5 Explicit lifecycle operations

Installation, setup, deployment, tool configuration, and uninstallation must be intentional operations.

Each operation should have a clearly defined responsibility and documented behavior.

4.6 Safe configuration management

Scripts should validate existing configuration before modifying it.

Where appropriate, they should provide:

- Idempotent execution.
- Backups and recovery mechanisms.
- Integrity verification.
- Clear warnings and errors.
- Protection against overwriting unrelated user data.

4.7 Maintainability

The project should favor:

- Native PowerShell functionality.
- Small, focused modules.
- Consistent naming conventions.
- Explicit dependencies.
- Clear configuration ownership.
- Reusable implementation patterns.
- Documentation that reflects actual repository behavior.

5. Platform Support Contract

The project targets PowerShell 7 or later on three operating systems.

Area| Windows| Linux| macOS
PowerShell runtime| Supported| Supported| Supported
Shared profile architecture| Supported| Supported| Supported
Platform extensions| Dedicated module| Dedicated module| Dedicated module
Personal customization| Supported| Supported| Supported
Profile deployment| Verify implementation| Verify implementation| Verify implementation
Dependency installation| Windows-oriented| Requires platform-specific verification| Requires platform-specific verification
External tool configuration| Per-script verification| Per-script verification| Per-script verification

The table describes architectural intent, not a blanket certification of every feature.

Individual capabilities must be verified against their implementation before being documented as fully supported.

The detailed compatibility matrix and platform implementation rules belong in "platform-layer.md".

6. Configuration Ownership

The project distinguishes between three primary ownership categories.

Category| Examples| Responsibility
Managed runtime| "profile/", "profile.d/"| Project
Managed application configuration| "starship/", "yazi/", "duckdb/"| Project, subject to application-specific deployment behavior
Personal customization| "HETFSCustom.ps1" and local settings| User

Installed application configuration may also exist outside the repository.

Deployment, updates, and uninstallation must respect these ownership boundaries.

7. Architectural Boundaries

The following responsibilities should remain separate:

Component| Responsibility
"bootstrap.ps1"| Initiates the bootstrap workflow
"setup.ps1"| Coordinates project setup and preparation
"setprofile.ps1"| Deploys the managed profile runtime and stable profile loader
"uninstall.ps1"| Removes managed profile integration according to the uninstall contract
"Microsoft.PowerShell_profile.ps1"| Managed profile startup entry point
"profile/"| Shared interactive shell functionality
"profile.d/"| Operating-system-specific configuration
"HETFSCustom.ps1"| Personal customization
"scripts/config-tools/"| External application configuration
"scripts/install-tools/"| External tool installation and dependency preparation

These boundaries prevent profile initialization from becoming an installation framework or a collection of unrelated maintenance operations.

8. Non-Goals

"pwsh-config" is not intended to:

- Replace PowerShell itself.
- Replace operating-system package managers.
- Install every external application automatically during startup.
- Force users to adopt a single terminal emulator or editor.
- Mix personal configuration into managed profile modules.
- Guarantee identical behavior for operating-system-specific applications.
- Modify unrelated user configuration without explicit intent.

The project provides an organized PowerShell environment and configuration management workflow while allowing users to retain control over their systems.

9. Architecture Documentation

The architecture is documented through focused documents:

Document| Responsibility
"Overview" (overview.md)| Project purpose, architectural model, and design principles
"Repository Layout" (repository-layout.md)| Directory structure and component ownership
"Profile Runtime" (profile-runtime.md)| Shared modules and startup lifecycle
"Platform Layer" (platform-layer.md)| Windows, Linux, and macOS behavior
"Personalization" (personalization.md)| Personal and machine-specific customization
"Deployment" (deployment.md)| Profile installation, manifests, verification, and rollback
"Tooling" (tooling.md)| External tool installation and configuration
"Diagnostics" (diagnostics.md)| Profile status, warnings, errors, and troubleshooting

10. Summary

"pwsh-config" provides a modular PowerShell configuration architecture built around predictable startup, shared functionality, platform isolation, explicit lifecycle operations, and clear configuration ownership.

Its design keeps the managed profile runtime independent from external application management while providing a dedicated extension layer for Windows, Linux, and macOS.

The result is a maintainable and extensible PowerShell environment that supports cross-platform development without sacrificing platform-specific functionality or user control.
