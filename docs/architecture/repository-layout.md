# Repository Layout

## 1. Overview

The `pwsh-config` repository separates the shared PowerShell profile runtime, platform-specific extensions, personal customization reference, application configuration, lifecycle scripts, and documentation.

Each top-level directory has a defined responsibility. This separation keeps interactive shell initialization independent of external application installation and configuration. It also makes the project easier to maintain, test, and extend across supported operating systems.

This document describes the repository structure represented by the inventory below. Update it whenever files or directories are added, removed, or renamed.

**Repository:** https://github.com/hetfs/pwsh-config

## 2. Repository Structure

The following tree records the supplied repository layout. It preserves the actual filenames, including overlapping numeric prefixes and existing spelling.

```text
pwsh-config/
├── .editorconfig
├── LICENSE
├── README.md
├── CONTRIBUTING.md
├── HETFSCustom.ps1
├── Microsoft.PowerShell_profile.ps1
├── bootstrap.ps1
├── setup.ps1
├── setprofile.ps1
├── uninstall.ps1
├── cliff.toml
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
│   ├── 10-docker.ps1
│   ├── 10-eza.ps1
│   ├── 11-docker.ps1
│   ├── 11-help.ps1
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
│   └── macOS.ps1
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
└── yazi/
    ├── cspell.json
    ├── init.lua
    ├── keymap.toml
    ├── theme.toml
    └── yazi.toml
```

**Inventory note:** The `profile/` directory contains overlapping numeric prefixes. The inventory preserves the filenames as they appear in the repository. Do not infer module ordering from the numeric prefixes alone. The actual loading sequence is determined by the profile loader and should be documented separately.

## 3. Root-Level Files

Root-level files provide the project's entry points, lifecycle operations, configuration references, and repository metadata.

| File | Responsibility |
|---|---|
| `README.md` | Project introduction, quick start, and primary navigation |
| `CONTRIBUTING.md` | Contribution guidelines |
| `LICENSE` | Project licensing |
| `.editorconfig` | Editor and formatting conventions |
| `cliff.toml` | Automated changelog generation configuration |
| `bootstrap.ps1` | Downloads the project and coordinates the Windows bootstrap workflow |
| `setup.ps1` | Installs or prepares external tools and dependencies |
| `setprofile.ps1` | Deploys the managed profile runtime and stable profile loader |
| `uninstall.ps1` | Removes managed profile integration according to the selected options |
| `Microsoft.PowerShell_profile.ps1` | Repository source for the profile loader |
| `HETFSCustom.ps1` | Reference template for personal customization |

The lifecycle scripts have distinct responsibilities:

- `bootstrap.ps1` coordinates the initial Windows installation workflow.
- `setup.ps1` handles external tool and dependency setup.
- `setprofile.ps1` deploys the managed PowerShell profile runtime.
- `uninstall.ps1` removes the managed integration while respecting user-owned files.

The root-level `Microsoft.PowerShell_profile.ps1` is a repository source file used by the deployment workflow. It should not be confused with the installed profile loader or the shared modules under `profile/`.

The repository's `HETFSCustom.ps1` is a customization reference. The active user-owned customization file is maintained in the user's PowerShell profile directory, outside the managed runtime. Deployment must preserve that file.

Implementation details belong in the deployment and operations documentation.

## 4. Profile Runtime

### 4.1. `profile/`

Contains shared PowerShell profile modules.

These modules provide common shell functionality intended for reuse across supported operating systems.

Responsibilities include:

- Environment initialization.
- Editor configuration.
- Aliases and functions.
- Navigation and Git integration.
- Interactive input and completion.
- Prompt configuration.
- Optional command-line tool integrations.
- Help and diagnostics.

The numbered filenames indicate an intended organizational convention. However, the current inventory contains overlapping prefixes. The actual module loading sequence must be verified against the profile loader rather than inferred from filename order.

Shared functionality should remain in this directory unless it requires operating-system-specific behavior.

### 4.2. `profile.d/`

Contains operating-system-specific PowerShell profile extensions.

| File | Platform |
|---|---|
| `windows.ps1` | Windows |
| `linux.ps1` | Linux |
| `macOS.ps1` | macOS |

Only the extension matching the current PowerShell session's operating system should be loaded.

Platform-specific behavior belongs here. Functionality shared across supported platforms should remain in `profile/` to avoid unnecessary duplication.

## 5. Script Organization

The `scripts/` directory contains explicit workflows for installing and configuring external applications.

These scripts are separate from the shared profile modules. They should run only through an intentional setup or configuration workflow, not as an implicit side effect of normal profile startup.

### 5.1. `scripts/config-tools/`

Contains scripts that configure external tools and applications.

| Script | Responsibility |
|---|---|
| `bat-config.ps1` | bat configuration |
| `duckdb-config.ps1` | DuckDB configuration |
| `eza-config.ps1` | eza configuration |
| `fzf-config.ps1` | fzf configuration |
| `git-config.ps1` | Git configuration |
| `PowerShell-native.ps1` | Native PowerShell configuration |
| `starship-config.ps1` | Starship configuration |
| `tldr-config.ps1` | tldr / tlrc configuration |
| `win-terminal-cfg.ps1` | Windows Terminal configuration |
| `yazi-terminal-integration.ps1` | Yazi terminal integration |
| `yazi-terminal-integration-HETFS.ps1` | HETFS-specific Yazi terminal integration |
| `yt-dlp-config.ps1` | yt-dlp configuration |
| `zoxide-config.ps1` | zoxide configuration |

These scripts perform explicit configuration operations outside normal PowerShell profile initialization.

Their presence does not mean that every supported application is installed or configured automatically.

### 5.2. `scripts/install-tools/`

Contains scripts that install or prepare external applications and dependencies.

| Script | Responsibility |
|---|---|
| `bat-setup.ps1` | bat installation or preparation |
| `eza-setup.ps1` | eza installation or preparation |
| `fzf-setup.ps1` | fzf installation or preparation |
| `nerd-fonts-install.ps1` | Nerd Fonts installation |
| `usvg-win-64-install.ps1` | Windows x64 usvg installation |
| `yazi-alt-install.ps1` | Alternate Yazi environment installation |
| `yazi-dependencies-instal.ps1` | Yazi dependency preparation |
| `yazi-plugins-install.ps1` | Yazi plugin installation |

Installation scripts should remain independent of normal profile initialization. Their platform requirements, prerequisites, and side effects should be documented with the corresponding installation or operations guide.

## 6. Application Configuration Directories

Application configuration directories contain project-maintained source files for external applications. They are separate from the PowerShell profile runtime.

### 6.1. `starship/`

Contains Starship prompt configuration files.

| File | Description |
|---|---|
| `default-starship.toml` | Default configuration |
| `01-starship.toml` | Additional configuration variant |
| `03-starship.toml` | Additional configuration variant |

The configuration selection and deployment behavior are defined by `scripts/config-tools/starship-config.ps1`.

The existence of multiple TOML files does not imply automatic merging or selection. The configuration script determines which source is used and how it is deployed.

### 6.2. `yazi/`

Contains the repository's Yazi configuration source.

| File | Responsibility |
|---|---|
| `init.lua` | Lua initialization |
| `keymap.toml` | Keybindings |
| `theme.toml` | Theme configuration |
| `yazi.toml` | Main Yazi configuration |
| `cspell.json` | Spell-check configuration |

The current inventory contains these files directly under `yazi/`.

Nested `config/`, `plugins/`, and `flavors/` directories described in older documentation are not part of this inventory. Do not document them as existing repository directories unless they are added.

Yazi installation, plugin setup, and terminal integration are handled by dedicated scripts under `scripts/`.

### 6.3. `duckdb/`

Contains DuckDB startup configuration.

| File | Responsibility |
|---|---|
| `.duckdbrc` | DuckDB startup configuration |

DuckDB configuration is maintained separately from the PowerShell profile runtime.

## 7. Documentation and Assets

### 7.1. `docs/`

Contains project architecture, usage, customization, tooling, and planning documentation.

The current inventory includes:

| File | Subject |
|---|---|
| `architecture.md` | Architecture and repository design |
| `HETFScustom.md` | Personal customization |
| `keybindings.md` | Keybinding reference |
| `pwsh-config-plan.md` | Project planning |
| `pwsh-config-tools.md` | External tools |
| `roadmap.md` | Project roadmap |
| `TODO.md` | Outstanding tasks |
| `Yazi-CLI-package-management.md` | Yazi CLI and package management |
| `yazi-plugins.md` | Yazi plugins |
| `yazi-terminal-integration.md` | Yazi terminal integration |

The documentation refactor will organize these materials into architecture, operations, guides, contributing, and planning sections.

The root `README.md` remains the primary user entry point. It should provide concise project information and link to the detailed documentation.

### 7.2. `assets/`

Contains resources used by the README and other project documentation.

Current asset:

- `pwsh-config-banner.png`

Use repository-relative paths when referencing project assets.

## 8. Configuration Ownership

The repository separates configuration according to responsibility and ownership.

| Area | Ownership |
|---|---|
| `profile/` | Project-managed shared runtime modules |
| `profile.d/` | Project-managed platform extensions |
| `HETFSCustom.ps1` | Repository customization reference; not the active user-owned file |
| `starship/` | Project-maintained Starship source configuration |
| `yazi/` | Project-maintained Yazi source configuration |
| `duckdb/` | Project-maintained DuckDB source configuration |
| `scripts/` | Project-maintained installation and configuration workflows |
| Installed external application files | Determined by the relevant deployment workflow and application |

The repository source and installed application configuration are not necessarily stored in the same location.

Deployment documentation must distinguish between files that are:

- Copied into the user's profile or application configuration directory.
- Generated during installation.
- Modified by configuration scripts.
- Preserved because they are user-owned.
- Managed by the project and recorded in its deployment manifest.

The active `HETFSCustom.ps1` file is user-owned. It must remain outside the managed runtime and must not be overwritten or removed by routine deployment operations.

## 9. Repository Maintenance Rules

Apply the following rules when maintaining the repository:

1. Keep shared profile functionality in `profile/`.
2. Keep operating-system-specific behavior in `profile.d/`.
3. Keep personal customization separate from managed runtime modules.
4. Keep external tool installation separate from profile startup.
5. Keep application configuration independent of PowerShell module loading.
6. Update this document whenever repository paths or filenames change.
7. Do not document planned directories as existing implementation.
8. Preserve the distinction between source configuration and deployed configuration.
9. Verify script behavior before documenting platform compatibility.
10. Verify the profile loader before documenting module loading order.
11. Preserve user-owned files during installation, updates, and removal.
12. Keep installation and configuration scripts explicit about their side effects.

## 10. Related Documentation

- [Architecture overview](./architecture.md)
- [Personal customization](./HETFScustom.md)
- [Keybindings](./keybindings.md)
- [External tools](./pwsh-config-tools.md)
- [Project roadmap](./roadmap.md)
- [Outstanding tasks](./TODO.md)
- [Yazi CLI package management](./Yazi-CLI-package-management.md)
- [Yazi plugins](./yazi-plugins.md)
- [Yazi terminal integration](./yazi-terminal-integration.md)
