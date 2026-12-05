# PowerShell Configuration Architecture

## 1. Overview

`pwsh-config` is a modular, Windows-oriented PowerShell configuration project designed to provide a consistent shell environment while keeping profile startup predictable, maintainable, and customizable.

The project combines:

- A managed PowerShell profile runtime
- Personal profile customization
- Lifecycle and installation scripts
- External tool configuration scripts
- Tool installation and dependency preparation
- Starship prompt configurations
- Yazi configuration, plugins, and flavors
- DuckDB startup configuration
- Project documentation and assets

The project targets PowerShell 7 or later.

Repository:

<https://github.com/hetfs/pwsh-config>

The architecture separates interactive shell initialization from operations that install applications, modify external configuration, or prepare application-specific environments.

---

## 2. Architectural Principles

### 2.1 Modular responsibilities

Each directory and profile module owns a defined responsibility.

Profile modules should not duplicate functionality already provided by the shared core or another module.

Application configuration should remain separate from the PowerShell profile runtime.

### 2.2 Predictable startup

The profile loads foundational modules before dependent modules.

Normal profile startup should remain lightweight and should not perform package installation, downloads, software updates, or destructive configuration operations.

### 2.3 Managed and personal configuration separation

Managed profile modules and personal customization are maintained separately.

This allows the project to evolve without requiring personal settings to be embedded into the managed runtime.

### 2.4 Explicit lifecycle operations

Installation, setup, profile registration, tool installation, tool configuration, and removal are performed through dedicated scripts rather than automatically during every PowerShell session.

### 2.5 Configuration ownership

The project distinguishes between:

- Managed project files
- Application configuration maintained by the project
- User-owned personal customization
- Installed application data and external configuration

Updates and uninstallation should respect these ownership boundaries.

### 2.6 Maintainability

Scripts and configuration files should have clear names, limited responsibilities, consistent formatting, and documented behavior.

---

## 3. Repository Structure

The following tree reflects the repository layout provided for this architecture document. The directory names and script paths should be kept synchronized with the actual repository when files are renamed or reorganized.

```text
pwsh-config/
│
├── .editorconfig
├── bootstrap.ps1
├── cliff.toml
├── CONTRIBUTING.md
├── HETFSCustom.ps1
├── LICENSE
├── Microsoft.PowerShell_profile.ps1
├── README.md
├── setprofile.ps1
├── setup.ps1
├── uninstall.ps1
│
├── assets/
│   └── pwsh-config-banner.png
│
├── docs/
│   ├── architecture.md
│   ├── HETFScustom.md
│   ├── keybindings.md
│   ├── pwsh-config-tools.md
│   ├── roadmap.md
│   ├── TODO.md
│   ├── Yazi-CLI-package-management.md
│   └── yazi-plugins.md
│
├── duckdb/
│   └── .duckdbrc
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
│   ├── config-tools/
│   │   ├── bat-config.ps1
│   │   ├── duckdb-config.ps1
│   │   ├── eza-config.ps1
│   │   ├── fzf-config.ps1
│   │   ├── git-config.ps1
│   │   ├── starship-config.ps1
│   │   ├── tldr-config.ps1
│   │   ├── win-terminal-cfg.ps1
│   │   ├── yt-dlp-config.ps1
│   │   └── zoxide-config.ps1
│   │
│   └── install-tools/
│       ├── usvg-win-64-install.ps1
│       ├── yazi-alt-install.ps1
│       ├── yazi-dependencies-instal.ps1
│       └── yazi-plugins-install.ps1
│
├── starship/
│   ├── 01-starship.toml
│   ├── 03-starship.toml
│   └── default-starship.toml
│
├── yazi/
│   ├── cspell.json
│   ├── init.lua
│   ├── keymap.toml
│   ├── theme.toml
│   ├── yazi.toml
│   │
│   ├── config/
│   │   ├── init.lua
│   │   ├── keymap.toml
│   │   ├── package.toml
│   │   ├── theme.toml
│   │   ├── yazi.toml
│   │   │
│   │   ├── flavors/
│   │   │   ├── flavor.toml
│   │   │   └── tmtheme.xml
│   │   │
│   │   └── plugins/
│   │       └── plugin-name.yazi/
│   │           └── flavor.toml
│   │
│   ├── flavors/
│   │   └── catppuccin-mocha.yazi/
│   │       ├── flavor.toml
│   │       ├── LICENSE
│   │       ├── LICENSE-tmtheme
│   │       ├── preview.png
│   │       ├── README.md
│   │       └── tmtheme.xml
│   │
│   └── plugins/
│       ├── chmod.yazi/
│       ├── compress.yazi/
│       ├── confirm-quit.yazi/
│       ├── custom-shell.yazi/
│       ├── diff.yazi/
│       ├── duckdb.yazi/
│       ├── exiftool.yazi/
│       ├── folder-rules.yazi/
│       ├── full-border.yazi/
│       ├── git.yazi/
│       ├── mount.yazi/
│       ├── omni-trash.yazi/
│       ├── parent-arrow.yazi/
│       ├── piper.yazi/
│       ├── rclone.yazi/
│       ├── search-leave.yazi/
│       ├── smart-enter.yazi/
│       ├── smart-paste.yazi/
│       ├── smart-switch.yazi/
│       ├── smart-tab.yazi/
│       ├── starship.yazi/
│       ├── toggle-pane.yazi/
│       ├── types.yazi/
│       ├── vcs-files.yazi/
│       ├── yafg.yazi/
│       ├── yazip.yazi/
│       └── zoom.yazi/
```

The repository tree is the source of truth for the current project layout. Documentation should be updated when files or directories are renamed, added, or removed.

---

## 4. Root-Level Components

Root-level files provide project entry points, lifecycle operations, and primary project metadata.

| File | Responsibility |
|---|---|
| `bootstrap.ps1` | Initiates the bootstrap workflow. |
| `setup.ps1` | Coordinates project setup and preparation. |
| `setprofile.ps1` | Installs or registers the PowerShell profile entry point. |
| `uninstall.ps1` | Removes the installed project configuration according to the documented uninstall procedure. |
| `Microsoft.PowerShell_profile.ps1` | PowerShell profile entry point that loads the managed runtime. |
| `HETFSCustom.ps1` | Personal customization entry point, loaded separately from managed profile modules. |
| `README.md` | Project introduction, usage overview, and primary documentation entry point. |
| `CONTRIBUTING.md` | Contribution guidelines and repository development conventions. |
| `LICENSE` | Project license. |
| `.editorconfig` | Repository-wide editor conventions. |
| `cliff.toml` | Configuration for automated changelog generation. |

The lifecycle scripts should coordinate installation and configuration operations without duplicating the implementation of profile modules.

The responsibilities of `bootstrap.ps1`, `setup.ps1`, and `setprofile.ps1` should remain distinct and documented in their respective help text.

---

## 5. Profile Runtime

The `profile/` directory contains the managed PowerShell runtime.

The numbered modules establish a stable loading sequence and communicate their intended responsibilities.

### 5.1 Module loading order

| Order | Module | Responsibility |
|---:|---|---|
| 00 | `00-core.ps1` | Shared profile infrastructure, common helpers, and foundational state. |
| 01 | `01-environment.ps1` | Environment variables and shell environment preparation. |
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

It provides shared infrastructure used by other profile modules, such as common helper functions and profile state.

The core module should not become a general-purpose collection of unrelated aliases, tool integrations, or user-specific customizations.

### 5.3 Environment and editor configuration

`01-environment.ps1` establishes the shell environment required by the remaining modules.

`02-editor.ps1` defines editor-related configuration used by interactive commands and shell workflows.

These modules should establish configuration rather than install or update external applications.

### 5.4 Interactive shell modules

The aliases, functions, navigation, Git, PSReadLine, completions, prompt, and Docker modules provide interactive shell functionality.

Each module should remain focused on its named responsibility.

### 5.5 Help module

`11-help.ps1` provides user-facing information about the profile and its available commands.

It should document the profile's own functionality rather than replace PowerShell's built-in help system.

---

## 6. Profile Initialization

The profile initialization sequence is designed to be predictable and consistent.

The intended flow is:

1. PowerShell starts and loads `Microsoft.PowerShell_profile.ps1`.
2. The profile entry point locates and loads the managed profile runtime.
3. The numbered modules are loaded in their defined order.
4. Managed profile initialization completes.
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

---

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

---

## 8. Tool Configuration Scripts

The `scripts/config-tools/` directory contains dedicated configuration scripts for external command-line tools and terminal applications.

Each script is responsible for configuring its corresponding tool.

| Script | Tool or application |
|---|---|
| `bat-config.ps1` | bat |
| `duckdb-config.ps1` | DuckDB |
| `eza-config.ps1` | eza |
| `fzf-config.ps1` | fzf |
| `git-config.ps1` | Git |
| `starship-config.ps1` | Starship |
| `tldr-config.ps1` | tldr / tlrc |
| `win-terminal-cfg.ps1` | Windows Terminal |
| `yt-dlp-config.ps1` | yt-dlp |
| `zoxide-config.ps1` | zoxide |

These scripts are separate from the profile runtime because they may perform configuration operations that should not run during every PowerShell startup.

Configuration scripts should:

- Validate required tools and configuration paths.
- Avoid unnecessary changes when the desired configuration is already present.
- Preserve user data where appropriate.
- Use backups or recovery mechanisms before replacing existing configuration.
- Provide clear success, warning, and error messages.
- Avoid silently overwriting unrelated user configuration.

The directory name is `config-tools`. Documentation and scripts should use this exact path unless the directory is intentionally renamed.

---

## 9. Tool Installation Scripts

The `scripts/install-tools/` directory contains scripts dedicated to installing or preparing external tools.

| Script | Responsibility |
|---|---|
| `usvg-win-64-install.ps1` | Installs or prepares the Windows x64 usvg tool. |
| `yazi-alt-install.ps1` | Installs or prepares the alternate Yazi configuration environment. |
| `yazi-dependencies-instal.ps1` | Installs or prepares dependencies required by the Yazi configuration. |
| `yazi-plugins-install.ps1` | Installs or recreates the configured Yazi plugin environment. |

Tool installation scripts are separate from the PowerShell profile runtime because package installation and configuration changes should be explicit operations.

They should not be invoked automatically during normal profile startup.

### 9.1 Yazi alternate configuration

The alternate Yazi configuration is managed using `YAZI_CONFIG_HOME`.

The default alternate configuration directory is:

```text
%USERPROFILE%\.config\yazi-alt
```

The installation workflow should maintain the alternate configuration separately from Yazi's default configuration.

This separation allows the project to manage its own configuration and packages without replacing unrelated user settings.

The installer should preserve an existing `YAZI_CONFIG_HOME` value when that is part of its documented behavior.

---

## 10. Starship Configuration

The `starship/` directory contains Starship prompt configuration files.

| File | Intended role |
|---|---|
| `default-starship.toml` | Default Starship configuration. |
| `01-starship.toml` | Additional Starship configuration variant. |
| `03-starship.toml` | Additional Starship configuration variant. |

These files are configuration variants rather than independent profile modules.

The Starship setup script is responsible for configuring the relationship between the selected configuration and the installed Starship application.

The precise selection or merge behavior of these files should be defined by:

`scripts/config-tools/starship-config.ps1`

---

## 11. Yazi Configuration

The `yazi/` directory contains the project's Yazi file-manager configuration, plugins, flavors, and supporting assets.

Yazi is maintained separately from the PowerShell profile because it has its own configuration formats, package system, plugin runtime, and application-specific behavior.

### 11.1 Yazi root configuration files

The root of `yazi/` contains:

| File | Responsibility |
|---|---|
| `init.lua` | Lua-based initialization. |
| `keymap.toml` | Keybinding configuration. |
| `theme.toml` | Theme configuration. |
| `yazi.toml` | Main Yazi configuration. |
| `cspell.json` | Spell-check configuration for Yazi-related source and documentation. |

These files are maintained as part of the repository's Yazi configuration.

The relationship between the root-level files and the files under `yazi/config/` should be documented according to the actual installation workflow. They should not be assumed to be interchangeable or automatically synchronized.

### 11.2 Yazi configuration source

The `yazi/config/` directory contains a separate set of configuration files:

| File | Responsibility |
|---|---|
| `init.lua` | Plugin initialization and Lua-based configuration. |
| `keymap.toml` | Custom keybindings. |
| `package.toml` | Package-manager manifest for plugins and flavors. |
| `theme.toml` | Theme and flavor selection. |
| `yazi.toml` | Main Yazi configuration. |

The directory also contains:

- `flavors/` — flavor-related configuration assets.
- `plugins/` — plugin configuration or plugin-specific assets.

The root and `config/` copies should not be assumed to be interchangeable without verifying how the installation scripts use them.

### 11.3 Yazi flavors

The `yazi/flavors/` directory contains flavor assets maintained by the project.

The current bundled flavor is:

`catppuccin-mocha.yazi/`

Its files include:

- `flavor.toml`
- `tmtheme.xml`
- `preview.png`
- `README.md`
- `LICENSE`
- `LICENSE-tmtheme`

Flavor assets control aspects of Yazi's appearance and may include theme definitions or supporting preview assets.

### 11.4 Yazi plugins

The `yazi/plugins/` directory contains plugin implementations maintained or bundled with the repository.

The plugin inventory includes:

| Plugin | General purpose |
|---|---|
| `chmod.yazi` | File permission operations. |
| `compress.yazi` | File and directory compression workflows. |
| `confirm-quit.yazi` | Confirmation before quitting. |
| `custom-shell.yazi` | Custom shell integration. |
| `diff.yazi` | File comparison workflows. |
| `duckdb.yazi` | DuckDB integration. |
| `exiftool.yazi` | Media metadata inspection. |
| `folder-rules.yazi` | Folder-specific behavior. |
| `full-border.yazi` | Interface border styling. |
| `git.yazi` | Git integration. |
| `mount.yazi` | Mount-related workflows. |
| `omni-trash.yazi` | Trash and deletion workflows. |
| `parent-arrow.yazi` | Parent-directory visual indicator. |
| `piper.yazi` | Pipeline and command integration. |
| `rclone.yazi` | rclone integration. |
| `search-leave.yazi` | Search navigation behavior. |
| `smart-enter.yazi` | Context-aware Enter behavior. |
| `smart-paste.yazi` | Context-aware paste behavior. |
| `smart-switch.yazi` | Smart switching behavior. |
| `smart-tab.yazi` | Tab-related navigation behavior. |
| `starship.yazi` | Starship prompt integration. |
| `toggle-pane.yazi` | Pane toggling. |
| `types.yazi` | File type-related behavior. |
| `vcs-files.yazi` | Version-control file navigation. |
| `yafg.yazi` | Yazi-related file or visual workflow integration. |
| `yazip.yazi` | Archive-related workflows. |
| `zoom.yazi` | Zoom-related interface behavior. |

Each plugin is maintained in its own directory using the Yazi plugin naming convention:

`plugin-name.yazi/`

Plugin files may include:

- `main.lua`
- Supporting Lua modules
- `README.md`
- `LICENSE`
- Other plugin-specific assets

The plugin inventory and usage details are documented in:

`docs/yazi-plugins.md`

### 11.5 Alternate configuration environment

The Yazi installation scripts prepare the alternate configuration environment using `YAZI_CONFIG_HOME`.

The default installed alternate configuration directory is:

```text
%USERPROFILE%\.config\yazi-alt
```

The repository's Yazi source files are maintained separately from the installed alternate configuration directory.

This separation allows the project to manage its configuration, plugins, and packages without replacing unrelated user settings.

Detailed Yazi documentation is maintained in:

- `docs/yazi-plugins.md`
- `docs/Yazi-CLI-package-management.md`
- `docs/keybindings.md`

---

## 12. DuckDB Configuration

The `duckdb/` directory contains the DuckDB configuration file.

| File | Responsibility |
|---|---|
| `.duckdbrc` | DuckDB startup configuration and command initialization. |

The DuckDB configuration is maintained separately from the PowerShell profile modules.

The dedicated configuration script is:

`scripts/config-tools/duckdb-config.ps1`

This separation allows DuckDB-specific settings to evolve without changing the profile runtime.

---

## 13. Assets

The `assets/` directory contains project resources used by documentation and other repository content.

| File | Responsibility |
|---|---|
| `pwsh-config-banner.png` | Project banner image. |

Assets should be referenced using repository-relative paths where appropriate.

---

## 14. Documentation

The `docs/` directory contains detailed project documentation.

| Document | Responsibility |
|---|---|
| `architecture.md` | Repository structure, component responsibilities, and architectural principles. |
| `HETFScustom.md` | Personal profile customization instructions. |
| `keybindings.md` | Keybinding reference for supported shell and application workflows. |
| `pwsh-config-tools.md` | External tools and their configuration. |
| `roadmap.md` | Planned project direction and future improvements. |
| `TODO.md` | Outstanding tasks and maintenance items. |
| `Yazi-CLI-package-management.md` | Yazi CLI, package management, and package workflow documentation. |
| `yazi-plugins.md` | Yazi plugin and flavor documentation. |

`README.md` should remain the primary entry point for users.

It should provide a concise overview of the project, basic usage, and links to detailed documentation rather than duplicating the complete architecture or tool configuration instructions.

---

## 15. Installation and Maintenance

Installation and maintenance operations are handled through explicit root-level and tool-specific scripts.

The project lifecycle should follow these general boundaries:

- **Bootstrap** — initiates the setup workflow.
- **Setup** — prepares the configuration and required components.
- **Profile registration** — installs or registers the PowerShell profile entry point.
- **Tool installation** — installs or prepares supported external tools.
- **Tool dependency preparation** — prepares dependencies required by supported applications.
- **Tool configuration** — configures supported external applications.
- **Uninstallation** — removes the managed configuration according to the documented removal procedure.

The scripts should clearly distinguish between managed project files and user-owned configuration.

Uninstallation should avoid deleting unrelated user data or personal configuration unless the user explicitly requests that behavior.

---

## 16. Error Handling and Reliability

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

Scripts intended to be run independently should initialize their required variables and helpers or import shared functionality through an explicit mechanism.

---

## 17. Configuration Ownership

The project distinguishes between three primary configuration ownership categories.

| Category | Examples | Ownership |
|---|---|---|
| Managed runtime | `profile/*.ps1` | Maintained by the project. |
| Managed application configuration | `starship/`, `yazi/`, `duckdb/` | Maintained by the project, subject to each application's configuration strategy. |
| Personal customization | `HETFSCustom.ps1` and user-specific settings | Maintained by the user. |

Installed application configuration may also exist outside the repository, including the alternate Yazi configuration directory.

This distinction is important for updates and uninstallation.

Managed files may be updated through the project lifecycle scripts. Personal configuration should be preserved and should not be silently replaced.

---

## 18. Architectural Summary

The project uses a modular PowerShell configuration with a clear separation of responsibilities:

- Root scripts manage project lifecycle operations.
- `Microsoft.PowerShell_profile.ps1` provides the shell startup entry point.
- The numbered `profile/` modules provide the managed interactive runtime.
- `HETFSCustom.ps1` provides a separate personal customization layer.
- `scripts/config-tools/` contains explicit configuration workflows for external tools.
- `scripts/install-tools/` contains tool installation and dependency preparation scripts.
- `starship/` stores Starship configuration variants.
- `yazi/` contains Yazi configuration, plugins, flavors, and supporting assets.
- `%USERPROFILE%\.config\yazi-alt` is the default installed alternate Yazi configuration directory.
- `duckdb/` contains DuckDB startup configuration.
- `assets/` stores project resources.
- `docs/` contains architecture, usage, customization, and tool references.

This structure keeps the PowerShell profile organized, separates startup from system modification, respects configuration ownership, and provides a maintainable foundation for future extensions.
