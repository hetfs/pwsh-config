# PowerShell Configuration Architecture

## 1. Overview

`pwsh-config` is a modular, Windows-oriented PowerShell configuration project designed to provide a consistent shell environment while keeping profile startup predictable, maintainable, and easy to customize.

The project separates configuration into four primary areas:

- **Profile runtime** — modular PowerShell profile components loaded during shell startup.
- **Lifecycle scripts** — scripts responsible for installing, configuring, setting up, or removing the profile.
- **Tool configuration** — dedicated configuration scripts for command-line utilities and Windows Terminal.
- **Personal customization** — user-specific configuration maintained separately from the managed profile modules.

The architecture follows a modular design: each profile module has a defined responsibility, and the main profile entry point loads modules in a predictable order.

The project prioritizes a clean separation between profile initialization and system-level changes. Profile startup should remain lightweight and should not perform package installation, downloads, or software updates.

## 2. Architectural Principles

### 2.1 Modular responsibilities

Profile functionality is divided into numbered modules. Each module owns a specific concern and is loaded according to its position in the startup sequence.

Modules should avoid duplicating functionality already provided by the shared core or another module.

### 2.2 Predictable startup

The profile should load in a deterministic order so that foundational functions and environment configuration are available before dependent features are initialized.

Startup should not unexpectedly modify the system or initiate network operations.

### 2.3 Managed and personal configuration separation

The managed profile runtime and personal customization are kept separate.

This allows the managed configuration to evolve without requiring personal customizations to be embedded directly into the core profile modules.

### 2.4 Explicit lifecycle operations

Installation, setup, configuration, and removal are handled by dedicated scripts rather than being performed automatically during every PowerShell session.

### 2.5 Maintainability

Scripts should have clear names, limited responsibilities, consistent error handling, and documented behavior.

The project targets PowerShell 7 or later.

## 3. Repository Structure

```text
pwsh-config/
│
├── .editorconfig
├── bootstrap.ps1
├── cliff.toml
├── HETFSCustom.ps1
├── Microsoft.PowerShell_profile.ps1
├── README.md
├── setprofile.ps1
├── setup.ps1
├── uninstall.ps1
│
├── docs/
│   ├── HETFScustom.md
│   ├── pwsh-config-tools.md
│   └── TODO.md
│
├── profile/
│   ├── 00-core.ps1
│   ├── 01-environment.ps1
│   ├── 02-editor.ps1
│   ├── 03-aliases.ps1
│   ├── 04-functions.ps1
│   ├── 05-navigation.ps1
│   ├── 06-git.ps1
│   ├── 07-psreadline.ps1
│   ├── 08-completions.ps1
│   ├── 09-prompt.ps1
│   ├── 10-docker.ps1
│   └── 11-help.ps1
│
├── scripts/
│   └── toots-config/
│       ├── bat-config.ps1
│       ├── eza-config.ps1
│       ├── fzf-config.ps1
│       ├── git-config.ps1
│       ├── starship-config.ps1
│       ├── tldr-config.ps1
│       ├── win-terminal-cfg.ps1
│       ├── yt-dlp-config.ps1
│       └── zoxide-config.ps1
│
└── starship/
    ├── 01-starship.toml
    ├── 03-starship.toml
    └── default-starship.toml
```

## 4. Root-Level Components

Root-level files provide the project entry points, lifecycle operations, and user customization.

| File | Responsibility |
|---|---|
| `bootstrap.ps1` | Bootstrap entry point for initiating the project setup workflow. |
| `setup.ps1` | Main setup script for preparing or configuring the project. |
| `setprofile.ps1` | Profile installation or registration entry point. |
| `uninstall.ps1` | Removes the installed project configuration according to the project's uninstall procedure. |
| `Microsoft.PowerShell_profile.ps1` | PowerShell profile entry point that loads the managed runtime. |
| `HETFSCustom.ps1` | Personal customization entry point, loaded separately from the managed profile modules. |
| `README.md` | Project introduction, usage overview, and primary documentation entry point. |
| `.editorconfig` | Defines repository-wide editor conventions. |
| `cliff.toml` | Configuration for automated changelog generation. |

The lifecycle scripts should coordinate installation and configuration operations without duplicating the implementation of profile modules.

The exact responsibilities of `bootstrap.ps1`, `setup.ps1`, and `setprofile.ps1` should remain distinct and documented in their respective help text. They should not become interchangeable entry points with overlapping behavior.

## 5. Profile Runtime

The `profile/` directory contains the managed PowerShell runtime.

The modules are numbered to establish a stable loading sequence and communicate their intended responsibilities.

### 5.1 Module loading order

The intended module order is:

| Order | Module | Responsibility |
|---:|---|---|
| 00 | `00-core.ps1` | Shared profile infrastructure, common helpers, and foundational state. |
| 01 | `01-environment.ps1` | Environment variables, PATH-related configuration, and shell environment preparation. |
| 02 | `02-editor.ps1` | Editor selection and editor-related configuration. |
| 03 | `03-aliases.ps1` | Command aliases and short command names. |
| 04 | `04-functions.ps1` | General-purpose PowerShell functions. |
| 05 | `05-navigation.ps1` | Directory navigation and navigation-tool integration. |
| 06 | `06-git.ps1` | Git-related functions, aliases, and shell integration. |
| 07 | `07-psreadline.ps1` | PSReadLine configuration, key bindings, and interactive input behavior. |
| 08 | `08-completions.ps1` | Command completion configuration and completion integrations. |
| 09 | `09-prompt.ps1` | Prompt initialization and prompt-related integration. |
| 10 | `10-docker.ps1` | Docker-related shell integration and convenience commands. |
| 11 | `11-help.ps1` | Profile help, usage information, and profile-related documentation commands. |

The loader should preserve this order.

Modules that depend on shared functions or environment configuration should be loaded after those dependencies have been initialized.

### 5.2 Core module

`00-core.ps1` is the foundational module.

It should provide shared infrastructure used by other profile modules, such as common helper functions and profile state.

The core module should not become a general-purpose collection of unrelated aliases, tool integrations, or user-specific customizations.

### 5.3 Environment and editor configuration

`01-environment.ps1` establishes the shell environment required by the remaining modules.

`02-editor.ps1` defines the editor-related configuration used by interactive commands and shell workflows.

These modules should establish configuration rather than install or update external applications.

### 5.4 Interactive shell modules

The aliases, functions, navigation, Git, PSReadLine, completions, prompt, and Docker modules provide interactive shell functionality.

Each module should remain focused on its named responsibility.

For example, Git-specific commands belong in `06-git.ps1`, while general navigation behavior belongs in `05-navigation.ps1`.

### 5.5 Help module

`11-help.ps1` provides user-facing information about the profile and its available commands.

It should document the profile's own functionality rather than replacing PowerShell's built-in help system.

## 6. Profile Initialization

The profile initialization sequence is designed to be predictable and consistent.

The intended flow is:

1. PowerShell starts and loads `Microsoft.PowerShell_profile.ps1`.
2. The profile entry point locates and loads the managed profile runtime.
3. The numbered modules are loaded in their defined order.
4. The managed profile initialization completes.
5. `HETFSCustom.ps1` is loaded last, allowing personal configuration to override or extend managed defaults.

```text
PowerShell session
       │
       ▼
Microsoft.PowerShell_profile.ps1
       │
       ▼
Managed profile runtime
       │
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
       └── 11-help.ps1
       │
       ▼
HETFSCustom.ps1
       │
       ▼
Interactive PowerShell session
```

### 6.1 Startup restrictions

Profile startup should not:

- Install or update applications.
- Download files or repositories.
- Perform package-manager operations.
- Run setup or uninstall workflows.
- Overwrite personal configuration files.
- Require network access for normal shell initialization.

External tools may be detected or invoked when their associated profile functionality is used, but installation and updates should remain explicit operations.

## 7. Personal Customization

`HETFSCustom.ps1` provides a separate location for personal shell customization.

It is intentionally kept outside the numbered managed runtime.

Personal customization may include:

- User-specific aliases and functions.
- Personal environment variables.
- Local command preferences.
- Additional tool integrations.
- Overrides of managed defaults.

The managed profile should not overwrite this file during routine updates.

The customization file should be loaded after the managed modules so that personal settings can take precedence where appropriate.

Detailed customization guidance is maintained in:

`docs/HETFScustom.md`

## 8. Tool Configuration Scripts

The `scripts/toots-config/` directory contains dedicated configuration scripts for external command-line tools and terminal applications.

Each script is responsible for configuring its corresponding tool.

| Script | Tool or application |
|---|---|
| `bat-config.ps1` | bat |
| `eza-config.ps1` | eza |
| `fzf-config.ps1` | fzf |
| `git-config.ps1` | Git |
| `starship-config.ps1` | Starship |
| `tldr-config.ps1` | tlrc / tldr |
| `win-terminal-cfg.ps1` | Windows Terminal |
| `yt-dlp-config.ps1` | yt-dlp |
| `zoxide-config.ps1` | zoxide |

These scripts are separate from the profile runtime because they may perform configuration operations that should not run during every PowerShell startup.

Configuration scripts should be designed to:

- Validate required tools and configuration paths.
- Avoid unnecessary changes when the desired configuration is already present.
- Preserve user data where appropriate.
- Use backups or other recovery mechanisms before replacing existing configuration.
- Provide clear success, warning, and error messages.
- Avoid silently overwriting unrelated user configuration.

The directory name is currently `toots-config` in the repository. Documentation and scripts should use this exact path unless the directory is intentionally renamed.

## 9. Starship Configuration

The `starship/` directory contains Starship prompt configuration files.

| File | Intended role |
|---|---|
| `default-starship.toml` | Default Starship configuration. |
| `01-starship.toml` | Additional Starship configuration variant. |
| `03-starship.toml` | Additional Starship configuration variant. |

These files should be treated as configuration variants rather than independent profile modules.

The Starship setup script is responsible for configuring the relationship between the selected configuration and the installed Starship application.

The precise selection or merge behavior of these files should be defined by `scripts/toots-config/starship-config.ps1` and documented there.

## 10. Documentation

The `docs/` directory contains supporting project documentation.

| Document | Responsibility |
|---|---|
| `HETFScustom.md` | Instructions and reference for personal profile customization. |
| `pwsh-config-tools.md` | Documentation for external tools and their configuration. |
| `TODO.md` | Outstanding tasks, planned improvements, and project maintenance items. |

`README.md` should remain the primary entry point for users.

It should provide a concise overview of the project, basic usage, and links to detailed documentation rather than duplicating the complete architecture or tool configuration instructions.

## 11. Installation and Maintenance

Installation and maintenance operations are handled through explicit root-level scripts.

The project lifecycle should follow these general boundaries:

- **Bootstrap** — initiates the setup process.
- **Setup** — prepares the configuration and required components.
- **Profile registration** — installs or registers the PowerShell profile entry point.
- **Tool configuration** — configures supported external applications.
- **Uninstallation** — removes the managed configuration according to the documented removal procedure.

The scripts should clearly distinguish between managed project files and user-owned configuration.

Uninstallation should avoid deleting unrelated user data or personal configuration unless the user explicitly requests that behavior.

## 12. Error Handling and Reliability

All project scripts should use consistent error handling appropriate to their operation.

Recommended standards include:

- PowerShell 7 or later.
- Strict mode where compatible with the script's responsibilities.
- Explicit handling of missing commands, files, directories, and configuration paths.
- Clear distinction between fatal errors and recoverable warnings.
- Idempotent behavior for repeatable setup operations.
- Validation before modifying existing configuration.
- Backup or rollback support for destructive changes.
- No reliance on undeclared global state between independently executable scripts.

Scripts that are intended to be run independently should initialize their own required variables and helpers or import shared functionality through an explicit mechanism.

## 13. Configuration Ownership

The project distinguishes between three configuration ownership categories.

| Category | Examples | Ownership |
|---|---|---|
| Managed runtime | `profile/*.ps1` | Maintained by the project. |
| Managed tool configuration | `starship/*.toml` and tool setup scripts | Maintained by the project, subject to the tool's configuration strategy. |
| Personal customization | `HETFSCustom.ps1` and user-specific settings | Maintained by the user. |

This distinction is important for updates and uninstallation.

Managed files may be updated through the project lifecycle scripts. Personal configuration should be preserved and should not be silently replaced.

## 14. Architectural Summary

The project uses a modular PowerShell profile with a clear separation of responsibilities:

- The root scripts manage project lifecycle operations.
- `Microsoft.PowerShell_profile.ps1` provides the shell startup entry point.
- The numbered `profile/` modules provide the managed interactive runtime.
- `HETFSCustom.ps1` provides a separate personal customization layer.
- `scripts/toots-config/` contains explicit configuration workflows for external tools.
- `starship/` stores Starship configuration variants.
- `docs/` contains detailed project documentation.

This structure keeps the profile runtime organized, separates startup from system modification, and provides a maintainable foundation for future extensions.
