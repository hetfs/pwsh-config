# PowerShell Configuration Architecture

## 1. Overview

`pwsh-config` is a modular, Windows-oriented PowerShell configuration project designed to provide a consistent interactive shell while keeping profile startup predictable, maintainable, and customizable.

The project combines:

- A managed PowerShell profile runtime
- Shared native PowerShell modules
- Operating-system-specific profile configuration
- Personal profile customization
- Profile deployment and lifecycle scripts
- External tool installation and configuration scripts
- Starship prompt configurations
- Yazi configuration, plugins, and flavors
- DuckDB startup configuration
- Project documentation and assets

The project targets PowerShell 7 or later.

Repository:

https://github.com/hetfs/pwsh-config

The architecture separates interactive shell initialization from operations that install applications, modify external configuration, or prepare application-specific environments.

The shared profile is designed to work across Windows, Linux, and macOS wherever functionality is supported. The project remains Windows-oriented, with Windows-specific behavior maintained separately from shared PowerShell functionality.

---

## 2. Architectural Principles

### 2.1 Separation of responsibilities

Each directory and profile module owns a defined responsibility.

Profile modules should not duplicate functionality already provided by the shared core or another module.

Application configuration should remain separate from the PowerShell profile runtime.

### 2.2 Predictable startup

The profile loads foundational modules before dependent modules.

Normal profile startup should remain lightweight and should not perform package installation, downloads, software updates, or destructive configuration operations.

### 2.3 Shared and platform-specific configuration

The profile architecture separates shared PowerShell functionality from operating-system-specific behavior.

- `profile/` contains shared native PowerShell modules.
- `profile.d/windows.ps1` contains Windows-specific configuration.
- `profile.d/linux.ps1` contains Linux-specific configuration.
- `profile.d/macos.ps1` contains macOS-specific configuration.

The loader selects only the platform module appropriate to the current PowerShell session.

### 2.4 Managed and personal configuration separation

Managed profile modules and personal customization are maintained separately.

This allows the project to evolve without requiring personal settings to be embedded into the managed runtime.

### 2.5 Explicit lifecycle operations

Installation, setup, profile deployment, tool installation, tool configuration, and removal are performed through dedicated scripts rather than automatically during every PowerShell session.

### 2.6 Configuration ownership

The project distinguishes between:

- Managed project files
- Managed application configuration
- User-owned personal customization
- Installed application data and external configuration

Updates and uninstallation should respect these ownership boundaries.

### 2.7 Maintainability

Scripts and configuration files should have clear names, limited responsibilities, consistent formatting, and documented behavior.

---

## 3. Repository Structure

The following tree represents the current modular project structure. File inventories should be updated when the repository changes.

```text
pwsh-config/
│
├── .editorconfig
├── bootstrap.ps1
├── cliff.toml
├── CONTRIBUTING.md
├── HETFSCustom.ps1
├── LICENSE
├── MicrosoftPowerShell_profile.ps1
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
│   ├── pwsh-config-plan.md
│   ├── pwsh-config-tools.md
│   ├── roadmap.md
│   ├── TODO.md
│   ├── Yazi-CLI-package-management.md
│   ├── yazi-plugins.md
│   └── yazi-terminal-integration.md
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
│   ├── 10-eza.ps1
│   ├── 11-docker.ps1
│   ├── 12-bat.ps1
│   ├── 13-ripgrep.ps1
│   ├── 14-delta.ps1
│   ├── 15-fzf.ps1
│   ├── 16-zoxide.ps1
│   └── 17-help.ps1
│
├── profile.d/
│   ├── windows.ps1
│   ├── linux.ps1
│   └── macos.ps1
│
├── scripts/
│   ├── config-tools/
│   │   ├── bat-config.ps1
│   │   ├── duckdb-config.ps1
│   │   ├── eza-config.ps1
│   │   ├── fzf-config.ps1
│   │   ├── git-config.ps1
│   │   ├── PowerShell-native.ps1
│   │   ├── starship-config.ps1
│   │   ├── tldr-config.ps1
│   │   ├── win-terminal-cfg.ps1
│   │   ├── yazi-terminal-integration-HETFS.ps1
│   │   ├── yazi-terminal-integration.ps1
│   │   ├── yt-dlp-config.ps1
│   │   └── zoxide-config.ps1
│   │
│   └── install-tools/
│       ├── bat-setup.ps1
│       ├── eza-setup.ps1
│       ├── fzf-setup.ps1
│       ├── nerd-fonts-install.ps1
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
│   ├── config/
│   │   ├── init.lua
│   │   ├── keymap.toml
│   │   ├── package.toml
│   │   ├── theme.toml
│   │   ├── yazi.toml
│   │   ├── flavors/
│   │   └── plugins/
│   ├── flavors/
│   │   └── catppuccin-mocha.yazi/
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
| `setprofile.ps1` | Deploys the managed profile runtime and stable current-host profile loader. |
| `uninstall.ps1` | Removes the installed project configuration according to the documented uninstall procedure. |
| `Microsoft.PowerShell_profile.ps1` | Managed profile entry point that loads shared modules, the matching platform module, and personal customization. |
| `HETFSCustom.ps1` | Personal customization entry point, kept separate from managed profile modules. |
| `README.md` | Project introduction, usage overview, and primary documentation entry point. |
| `CONTRIBUTING.md` | Contribution guidelines and repository development conventions. |
| `LICENSE` | Project license. |
| `.editorconfig` | Repository-wide editor conventions. |
| `cliff.toml` | Configuration for automated changelog generation. |

The lifecycle scripts should coordinate installation and configuration operations without duplicating the implementation of profile modules.

The responsibilities of `bootstrap.ps1`, `setup.ps1`, and `setprofile.ps1` should remain distinct and documented in their respective help text.

### 4.1 `setprofile.ps1`

`setprofile.ps1` is responsible for deploying the managed profile runtime to the current host's PowerShell profile directory.

The deployment model is:

```text
Current-host profile directory/
│
├── Microsoft.PowerShell_profile.ps1
│
└── pwsh-config/
    ├── Microsoft.PowerShell_profile.ps1
    ├── .pwsh-config-manifest.json
    ├── profile/
    └── profile.d/
```

The stable loader is installed at `$PROFILE`.

The managed runtime is installed in a project-owned directory adjacent to the current-host profile file. The stable loader resolves the runtime relative to its own `$PSScriptRoot`, rather than depending on the original repository location.

The installer should:

- Validate required managed source files.
- Parse-check managed PowerShell source before deployment.
- Track deployed managed files using a SHA-256 manifest.
- Avoid overwriting modified or untracked managed files.
- Back up existing managed files and the current-host profile when applicable.
- Preserve recognized stable loaders with user customizations appended.
- Stage files before committing the deployment.
- Verify deployed files and manifest hashes.
- Roll back committed changes if deployment or verification fails.
- Preserve `HETFSCustom.ps1`, `Modules`, `Scripts`, and unrelated user files.

The installer should not install external applications or configure unrelated tools.

---

## 5. Profile Runtime

The profile runtime consists of two layers:

1. Shared native PowerShell modules under `profile/`.
2. Operating-system-specific configuration under `profile.d/`.

The numbered shared modules establish a stable loading sequence and communicate their intended responsibilities.

### 5.1 Shared module loading order

| Order | Module | Responsibility |
|---:|---|---|
| 00 | `00-core.ps1` | Shared profile infrastructure, common helpers, and foundational state. |
| 01 | `01-environment.ps1` | Environment variables and shell environment preparation. |
| 02 | `02-editor.ps1` | Editor selection and editor-related configuration. |
| 03 | `03-aliases.ps1` | Command aliases and short command names. |
| 04 | `04-functions.ps1` | General-purpose native PowerShell functions. |
| 05 | `05-navigation.ps1` | Directory navigation and navigation-tool integration. |
| 06 | `06-git.ps1` | Git-related functions, aliases, and shell integration. |
| 07 | `07-psreadline.ps1` | PSReadLine configuration, key bindings, and interactive input behavior. |
| 08 | `08-completions.ps1` | Command completion configuration and completion integrations. |
| 09 | `09-prompt.ps1` | Prompt initialization and prompt-related integration. |
| 10 | `10-eza.ps1` | Optional eza integration and directory-listing commands. |
| 11 | `11-docker.ps1` | Docker-related shell integration and convenience commands. |
| 12 | `12-bat.ps1` | Optional bat integration and file-viewing helpers. |
| 13 | `13-ripgrep.ps1` | Optional ripgrep integration and search helpers. |
| 14 | `14-delta.ps1` | Optional delta integration for Git diff and pager workflows. |
| 15 | `15-fzf.ps1` | Optional fzf integration and fuzzy interactive selection. |
| 16 | `16-zoxide.ps1` | Optional zoxide integration for directory navigation. |
| 17 | `17-help.ps1` | Profile help, usage information, and profile-related documentation commands. |

The loader should preserve this order.

Modules that depend on shared functions or environment configuration should be loaded after those dependencies have been initialized.

### 5.2 Core module

`00-core.ps1` is the foundational module.

It provides shared infrastructure used by other profile modules, such as:

- Profile state
- Common helper functions
- Command detection
- Profile path resolution
- Consistent profile messages

The core module should not become a general-purpose collection of unrelated aliases, tool integrations, or user-specific customizations.

### 5.3 Environment and editor configuration

`01-environment.ps1` establishes the shell environment required by the remaining modules.

`02-editor.ps1` defines editor-related configuration used by interactive commands and shell workflows.

These modules should establish session configuration rather than install or update external applications.

### 5.4 Interactive shell modules

The aliases, functions, navigation, Git, PSReadLine, completions, prompt, and Docker modules provide interactive shell functionality.

Each module should remain focused on its named responsibility.

### 5.5 Optional tool integrations

The eza, bat, ripgrep, delta, fzf, and zoxide modules provide optional command-line integrations.

These modules should:

- Detect whether the corresponding executable is available.
- Remain safe when the tool is absent.
- Avoid installing or updating tools.
- Avoid modifying external configuration during startup.
- Avoid duplicating functionality already owned by shared modules.
- Provide session integration only when the tool is available and appropriate.

Installing or configuring these tools is the responsibility of the explicit scripts under `scripts/`.

### 5.6 Help module

`17-help.ps1` provides user-facing information about the profile and its available commands.

It should document the profile's own functionality rather than replace PowerShell's built-in help system.

---

## 6. Platform-Specific Profile Configuration

The `profile.d/` directory is the platform extension layer for the shared native PowerShell profile.

It contains configuration that should only be loaded on the operating system for which it is intended.

The platform layer does not replace or duplicate the shared numbered modules.

### 6.1 Windows configuration

File:

`profile.d/windows.ps1`

This module contains Windows-specific configuration, including:

- Windows-specific environment variables.
- Windows application and executable paths.
- Windows Terminal integration.
- Windows-specific command helpers.
- Windows-only CLI integrations.
- Windows-specific system behavior.

Windows-specific configuration should not be placed in shared modules unless the behavior is genuinely cross-platform and can be handled safely.

### 6.2 Linux configuration

File:

`profile.d/linux.ps1`

This module contains Linux-specific configuration, including:

- Linux-specific environment variables.
- Linux executable and application paths.
- Linux terminal integration.
- Linux-specific command helpers.
- Linux-only CLI integrations.
- Linux-specific system behavior.

Linux-specific commands should not be loaded on Windows or macOS.

### 6.3 macOS configuration

File:

`profile.d/macos.ps1`

This module contains macOS-specific configuration, including:

- Homebrew environment initialization.
- macOS application paths.
- macOS-specific environment variables.
- macOS terminal integration.
- macOS-specific command helpers.
- macOS-only CLI integrations.

macOS-specific commands should not be loaded on Windows or Linux.

### 6.4 Platform module standards

Platform modules should:

- Remain limited to their operating system's configuration.
- Avoid duplicating shared functionality.
- Detect optional commands before configuring integrations.
- Avoid installing or updating external tools.
- Avoid destructive maintenance.
- Use repeatable environment setup.
- Avoid duplicate PATH entries.
- Report platform-specific failures through profile diagnostics.
- Remain separate from personal customization.

---

## 7. Profile Initialization

The profile initialization sequence is designed to be predictable and consistent.

The intended flow is:

1. PowerShell starts and loads the current-host `$PROFILE`.
2. The stable loader locates the installed managed runtime.
3. The managed runtime loads the numbered shared modules in their defined order.
4. The current operating system is detected.
5. Exactly one matching platform module is loaded.
6. `HETFSCustom.ps1` is loaded last, allowing personal configuration to override or extend managed defaults.

```text
PowerShell session
       │
       ▼
Current-host $PROFILE
       │
       ▼
Stable profile loader
       │
       ▼
Installed pwsh-config runtime
       │
       ├── profile/00-core.ps1
       ├── profile/01-environment.ps1
       ├── profile/02-editor.ps1
       ├── profile/03-aliases.ps1
       ├── profile/04-functions.ps1
       ├── profile/05-navigation.ps1
       ├── profile/06-git.ps1
       ├── profile/07-psreadline.ps1
       ├── profile/08-completions.ps1
       ├── profile/09-prompt.ps1
       ├── profile/10-eza.ps1
       ├── profile/11-docker.ps1
       ├── profile/12-bat.ps1
       ├── profile/13-ripgrep.ps1
       ├── profile/14-delta.ps1
       ├── profile/15-fzf.ps1
       ├── profile/16-zoxide.ps1
       └── profile/17-help.ps1
       │
       ▼
Platform detection
       │
       ├── Windows → profile.d/windows.ps1
       ├── Linux  → profile.d/linux.ps1
       └── macOS  → profile.d/macos.ps1
       │
       ▼
HETFSCustom.ps1
       │
       ▼
Interactive PowerShell session
```

### 7.1 Platform selection

The loader should use PowerShell 7 platform variables:

- `$IsWindows`
- `$IsLinux`
- `$IsMacOS`

Only the matching platform module should be loaded.

If a platform module is missing, the shared profile should remain usable. The missing module should be reported through the profile's diagnostic mechanism.

### 7.2 Startup restrictions

Profile startup should not:

- Install or update applications.
- Download files or repositories.
- Perform package-manager operations.
- Run setup or uninstall workflows.
- Overwrite personal configuration files.
- Require network access for normal shell initialization.

External tools may be detected or invoked when their associated profile functionality is used, but installation and updates should remain explicit operations.

---

## 8. Personal Customization

`HETFSCustom.ps1` provides a separate location for personal shell customization.

It is intentionally kept outside the numbered managed runtime and outside the platform modules.

Personal customization may include:

- User-specific aliases and functions.
- Personal environment variables.
- Local command preferences.
- Additional tool integrations.
- Overrides of managed defaults.
- Personal Windows, Linux, or macOS preferences.

The managed profile should not overwrite this file during routine updates.

The customization file should be loaded after the shared modules and matching platform module so that personal settings can take precedence where appropriate.

Machine-specific customization may be maintained in a separate file named:

`HETFSCustom-<COMPUTERNAME>.ps1`

The machine-specific file should be loaded only when it exists and should remain separate from the managed runtime.

Detailed customization guidance is maintained in:

`docs/HETFScustom.md`

---

## 9. Tool Configuration Scripts

The `scripts/config-tools/` directory contains dedicated configuration scripts for external command-line tools and terminal applications.

| Script | Tool or application |
|---|---|
| `bat-config.ps1` | bat |
| `duckdb-config.ps1` | DuckDB |
| `eza-config.ps1` | eza |
| `fzf-config.ps1` | fzf |
| `git-config.ps1` | Git |
| `PowerShell-native.ps1` | Native PowerShell configuration |
| `starship-config.ps1` | Starship |
| `tldr-config.ps1` | tldr / tlrc |
| `win-terminal-cfg.ps1` | Windows Terminal |
| `yazi-terminal-integration-HETFS.ps1` | Project-specific Yazi terminal integration |
| `yazi-terminal-integration.ps1` | Yazi terminal integration |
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

---

## 10. Tool Installation Scripts

The `scripts/install-tools/` directory contains scripts dedicated to installing or preparing external tools.

| Script | Responsibility |
|---|---|
| `bat-setup.ps1` | Installs or prepares bat. |
| `eza-setup.ps1` | Installs or prepares eza. |
| `fzf-setup.ps1` | Installs or prepares fzf and its optional dependencies. |
| `nerd-fonts-install.ps1` | Installs or prepares Nerd Fonts. |
| `usvg-win-64-install.ps1` | Installs or prepares the Windows x64 usvg tool. |
| `yazi-alt-install.ps1` | Installs or prepares the alternate Yazi configuration environment. |
| `yazi-dependencies-instal.ps1` | Installs or prepares dependencies required by the Yazi configuration. |
| `yazi-plugins-install.ps1` | Installs or recreates the configured Yazi plugin environment. |

Tool installation scripts are separate from the PowerShell profile runtime because package installation and configuration changes should be explicit operations.

They should not be invoked automatically during normal profile startup.

### 10.1 Yazi alternate configuration

The alternate Yazi configuration is managed using `YAZI_CONFIG_HOME`.

The default alternate configuration directory is:

```text
%USERPROFILE%\.config\yazi-alt
```

The installation workflow should maintain the alternate configuration separately from Yazi's default configuration.

This separation allows the project to manage its own configuration and packages without replacing unrelated user settings.

---

## 11. Starship Configuration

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

The managed prompt module should not overwrite an existing user-level Starship configuration.

---

## 12. Yazi Configuration

The `yazi/` directory contains the project's Yazi file-manager configuration, plugins, flavors, and supporting assets.

Yazi is maintained separately from the PowerShell profile because it has its own configuration formats, package system, plugin runtime, and application-specific behavior.

### 12.1 Yazi root configuration files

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

### 12.2 Yazi configuration source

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

### 12.3 Yazi flavors

The `yazi/flavors/` directory contains flavor assets maintained or bundled by the project.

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

### 12.4 Yazi plugins

The `yazi/plugins/` directory contains plugin implementations maintained or bundled with the repository.

Each plugin is maintained in its own directory using the Yazi plugin naming convention:

`plugin-name.yazi/`

The plugin inventory includes:

- `chmod.yazi`
- `compress.yazi`
- `confirm-quit.yazi`
- `custom-shell.yazi`
- `diff.yazi`
- `duckdb.yazi`
- `exiftool.yazi`
- `folder-rules.yazi`
- `full-border.yazi`
- `git.yazi`
- `mount.yazi`
- `omni-trash.yazi`
- `parent-arrow.yazi`
- `piper.yazi`
- `rclone.yazi`
- `search-leave.yazi`
- `smart-enter.yazi`
- `smart-paste.yazi`
- `smart-switch.yazi`
- `smart-tab.yazi`
- `starship.yazi`
- `toggle-pane.yazi`
- `types.yazi`
- `vcs-files.yazi`
- `yafg.yazi`
- `yazip.yazi`
- `zoom.yazi`

Plugin files may include:

- `main.lua`
- Supporting Lua modules
- `README.md`
- `LICENSE`
- Other plugin-specific assets

The plugin inventory and usage details are documented in:

`docs/yazi-plugins.md`

### 12.5 Alternate configuration environment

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
- `docs/yazi-terminal-integration.md`
- `docs/keybindings.md`

---

## 13. DuckDB Configuration

The `duckdb/` directory contains the DuckDB configuration file.

| File | Responsibility |
|---|---|
| `.duckdbrc` | DuckDB startup configuration and command initialization. |

The DuckDB configuration is maintained separately from the PowerShell profile modules.

The dedicated configuration script is:

`scripts/config-tools/duckdb-config.ps1`

This separation allows DuckDB-specific settings to evolve without changing the profile runtime.

---

## 14. Assets

The `assets/` directory contains project resources used by documentation and other repository content.

| File | Responsibility |
|---|---|
| `pwsh-config-banner.png` | Project banner image. |

Assets should be referenced using repository-relative paths where appropriate.

---

## 15. Documentation

The `docs/` directory contains detailed project documentation.

| Document | Responsibility |
|---|---|
| `architecture.md` | Repository structure, component responsibilities, and architectural principles. |
| `HETFScustom.md` | Personal profile customization instructions. |
| `keybindings.md` | Keybinding reference for supported shell and application workflows. |
| `pwsh-config-plan.md` | Project planning and design notes. |
| `pwsh-config-tools.md` | External tools and their configuration. |
| `roadmap.md` | Planned project direction and future improvements. |
| `TODO.md` | Outstanding tasks and maintenance items. |
| `Yazi-CLI-package-management.md` | Yazi CLI, package management, and package workflow documentation. |
| `yazi-plugins.md` | Yazi plugin and flavor documentation. |
| `yazi-terminal-integration.md` | Yazi terminal integration documentation. |

`README.md` should remain the primary entry point for users.

It should provide a concise overview of the project, basic usage, and links to detailed documentation rather than duplicating the complete architecture or tool configuration instructions.

---

## 16. Installation and Maintenance

Installation and maintenance operations are handled through explicit root-level and tool-specific scripts.

The project lifecycle should follow these general boundaries:

- **Bootstrap** — initiates the setup workflow.
- **Setup** — coordinates configuration setup and preparation.
- **Profile deployment** — installs or updates the managed runtime and stable profile loader.
- **Tool installation** — installs or prepares supported external tools.
- **Tool dependency preparation** — prepares dependencies required by supported applications.
- **Tool configuration** — configures supported external applications.
- **Uninstallation** — removes the managed configuration according to the documented removal procedure.

The scripts should clearly distinguish between managed project files and user-owned configuration.

The profile deployment workflow should install:

- The stable current-host profile loader.
- The managed `Microsoft.PowerShell_profile.ps1` entry point.
- The managed `profile/` directory.
- The managed `profile.d/` directory.
- The managed installation manifest.

The installed profile should resolve its runtime relative to the installed profile location rather than relying on the original repository path.

Uninstallation should avoid deleting unrelated user data or personal configuration unless the user explicitly requests that behavior.

---

## 17. Error Handling and Reliability

All project scripts should use consistent error handling appropriate to the script's operation.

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

Profile modules should fail independently where possible. A missing optional tool or platform-specific integration should not prevent unrelated shared modules from loading.

### 17.1 Managed runtime integrity

The profile deployment script should treat the installation manifest as the record of managed runtime files.

The manifest should contain:

- Project identity.
- Manifest version.
- Installation timestamp.
- Source repository.
- Relative paths of managed files.
- SHA-256 hashes for deployed managed files.

Manifest paths should be validated before being used to access files.

The installer should refuse to overwrite files that are not recognized as managed or that have changed since the previous deployment.

---

## 18. Configuration Ownership

The project distinguishes between three primary configuration ownership categories.

| Category | Examples | Ownership |
|---|---|---|
| Managed runtime | `profile/`, `profile.d/`, installed managed entry point | Maintained by the project. |
| Managed application configuration | `starship/`, `yazi/`, `duckdb/` | Maintained by the project, subject to each application's configuration strategy. |
| Personal customization | `HETFSCustom.ps1` and user-specific settings | Maintained by the user. |

Installed application configuration may also exist outside the repository, including the alternate Yazi configuration directory.

This distinction is important for updates and uninstallation.

Managed files may be updated through the project lifecycle scripts. Personal configuration should be preserved and should not be silently replaced.

---

## 19. Architectural Summary

The project uses a modular PowerShell configuration with a clear separation of responsibilities:

- Root scripts manage project lifecycle operations.
- `setprofile.ps1` deploys the managed runtime and stable profile loader.
- `Microsoft.PowerShell_profile.ps1` provides the managed shell startup entry point.
- The numbered `profile/` modules provide the shared managed interactive runtime.
- `profile.d/windows.ps1` provides Windows-specific configuration.
- `profile.d/linux.ps1` provides Linux-specific configuration.
- `profile.d/macos.ps1` provides macOS-specific configuration.
- `HETFSCustom.ps1` provides a separate personal customization layer.
- `scripts/config-tools/` contains explicit configuration workflows for external tools.
- `scripts/install-tools/` contains tool installation and dependency preparation scripts.
- `starship/` stores Starship configuration variants.
- `yazi/` contains Yazi configuration, plugins, flavors, and supporting assets.
- `%USERPROFILE%\.config\yazi-alt` is the default installed alternate Yazi configuration directory.
- `duckdb/` contains DuckDB startup configuration.
- `assets/` stores project resources.
- `docs/` contains architecture, usage, customization, and tool references.

This structure keeps the PowerShell profile organized, separates shared functionality from operating-system-specific configuration, separates startup from system modification, respects configuration ownership, and provides a maintainable foundation for future extensions.

