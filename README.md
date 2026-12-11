# pwsh-config

<div align="center">

<img src="assets/pwsh-config-banner.png" alt="pwsh-config HETFS LTD Edition" width="100%" />

**HETFS LTD Edition**

A modular, developer-focused PowerShell profile designed for a clean, reliable, and customizable terminal experience.

**Minimum installation. Compose the rest.**

[![PowerShell](https://img.shields.io/badge/PowerShell-7.0%2B-blue?logo=powershell&logoColor=white)](https://learn.microsoft.com/powershell/)
[![Platforms](https://img.shields.io/badge/Platforms-Windows%20%7C%20Linux%20%7C%20macOS-informational)](./docs/operations/cross-platform.md)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](./LICENSE)

[Documentation](./docs/README.md) · [Installation](#installation) · [Architecture](#architecture) · [Developer Tools](#developer-tools) · [Contributing](./CONTRIBUTING.md)

</div>

---

## Table of Contents

- [Overview](#overview)
  - [Architecture and Ownership](#architecture-and-ownership)
  - [Project Goals](#project-goals)
- [Features](#features)
  - [Modular Profile](#modular-profile)
  - [Developer Productivity](#developer-productivity)
  - [Git Integration](#git-integration)
  - [Navigation](#navigation-and-directory-management)
  - [Interactive Terminal](#interactive-command-line-experience)
  - [Personal Customization](#personal-customization)
  - [Diagnostics](#startup-diagnostics-and-troubleshooting)
  - [Application Configuration](#application-configuration)
  - [Yazi Integration](#yazi-integration)
- [Requirements](#requirements)
- [Installation](#installation)
  - [Online Bootstrap](#option-1-windows-online-bootstrap)
  - [Local Bootstrap](#run-the-bootstrap-locally)
  - [Manual Installation](#option-2-manual-installation)
- [Architecture](#architecture)
  - [Shared Runtime](#shared-profile-runtime)
  - [Platform Extensions](#platform-extensions)
  - [Personal Customization](#personal-customization-1)
  - [Lifecycle Scripts](#lifecycle-scripts)
- [Developer Tools](#developer-tools)
- [Yazi Configuration](#yazi-configuration)
- [Updating](#updating)
- [Uninstallation](#uninstallation)
- [Design Principles](#design-principles)
- [Repository Structure](#repository-structure)
- [Documentation](#documentation)
- [Contributing](#contributing)
- [Acknowledgments](#acknowledgments)
- [Support](#support)

---

## Overview

`pwsh-config` is a modular, cross-platform PowerShell configuration framework designed to provide a consistent, productive, and extensible command-line environment.

It enhances the default PowerShell experience with developer utilities, Git integration, intelligent navigation, interactive command-line enhancements, application configurations, and customizable prompts.

Built around a **native-first, modular architecture**, the project organizes functionality into focused profile modules with clearly defined responsibilities. This approach improves maintainability, simplifies troubleshooting, and makes the configuration easier to extend.

### Architecture and Ownership

`pwsh-config` separates the Git repository from the installed PowerShell runtime, establishing clear ownership boundaries between project-managed configuration, platform-specific behavior, and personal customization.

| Component | Responsibility |
|---|---|
| **Repository** | Contains configuration source files, scripts, documentation, and installation workflows. |
| **Managed runtime** | Contains the deployed PowerShell profile and managed configuration files. |
| **Platform extensions** | Provide operating system-specific behavior for Windows, macOS, and Linux. |
| **Personal customization** | Keeps user-owned functions, aliases, environment settings, and preferences separate from managed files. |

This separation allows the repository to be moved, renamed, or updated without making the installed PowerShell profile dependent on a fixed Git checkout location.

### Project Goals

| Goal | Description |
|---|---|
| **Modular** | Organizes functionality into focused modules with defined responsibilities and loading order. |
| **Native-first** | Prioritizes built-in PowerShell capabilities wherever practical. |
| **Maintainable** | Keeps configuration readable, structured, and straightforward to troubleshoot. |
| **Customizable** | Supports personal configuration without modifying project-managed files. |
| **Safe** | Protects user-owned configuration and avoids unexpected destructive operations. |
| **Lightweight startup** | Loads configuration without installing tools, downloading dependencies, or running package managers. |
| **Repository-independent** | Keeps the installed runtime independent of the Git working directory. |
| **Cross-platform** | Shares common functionality while accommodating Windows, macOS, and Linux differences. |

## Features

`pwsh-config` combines modular PowerShell profile components, developer utilities, and application-specific configurations to provide an integrated command-line environment.

### Modular Profile

Organizes profile functionality into numbered modules with a defined loading order.

Shared infrastructure initializes before dependent modules. Platform-specific configuration and optional personal customization are loaded through separate integration points.

### Developer Productivity

Provides practical functions, command aliases, editor integration, and command-line enhancements for everyday development workflows.

Supported utilities include:

- [bat](https://github.com/sharkdp/bat) — Syntax-highlighted `cat` replacement.
- [eza](https://eza.rocks/) — Modern directory listing.
- [fd](https://github.com/sharkdp/fd) — Fast file search.
- [ripgrep](https://github.com/BurntSushi/ripgrep) — High-performance recursive text search.
- [fzf](https://github.com/junegunn/fzf) — General-purpose command-line fuzzy finder.

### Git Integration

Provides Git shortcuts, command helpers, and terminal integrations for common repository workflows.

Supported tools include:

- [Git](https://git-scm.com/) — Distributed version control.
- [Lazygit](https://github.com/jesseduffield/lazygit) — Terminal-based Git interface.
- [delta](https://github.com/dandavison/delta) — Syntax-highlighted Git diff pager.

Git operations remain under the user's control. The configuration does not automatically modify repository history or execute destructive Git operations.

### Navigation and Directory Management

Provides directory navigation helpers and integrations that make working across projects and directories more efficient.

- [zoxide](https://github.com/ajeetdsouza/zoxide) — Intelligent directory navigation based on usage history.
- [Yazi](https://yazi-rs.github.io/) — Terminal file manager with configurable navigation and file operations.

### Interactive Command-Line Experience

Enhances the PowerShell terminal through several complementary components:

- **PSReadLine:** Interactive command-line editing, history, and keyboard configuration.
- **Command completions:** Improved command and parameter discovery.
- **Prompt customization:** Native PowerShell prompt support and integration with [Starship](https://starship.rs/).
- **Fuzzy finding:** Interactive file, directory, command, content, and history discovery through [fzf](https://github.com/junegunn/fzf).

### Personal Customization

Supports an optional, user-owned `HETFSCustom.ps1` file for personal functions, aliases, environment variables, and preferences.

The customization file remains outside the managed runtime ownership boundary. It is loaded when present and preserved during project updates and maintenance operations.

### Startup Diagnostics and Troubleshooting

Provides profile diagnostics, status reporting, and command discovery to help identify:

- Module-loading failures.
- Missing dependencies.
- Platform configuration issues.
- Runtime initialization problems.
- Profile component loading status.

Module failures are reported without unnecessarily preventing subsequent independent modules from loading.

### Application Configuration

Includes dedicated configuration scripts for supported developer tools and terminal applications.

| Tool | Purpose | Official Resource |
|---|---|---|
| [bat](https://github.com/sharkdp/bat) | Syntax-highlighted file viewing | [GitHub](https://github.com/sharkdp/bat) |
| [DuckDB](https://duckdb.org/) | In-process analytical database | [Website](https://duckdb.org/) |
| [eza](https://eza.rocks/) | Modern directory listing | [Website](https://eza.rocks/) |
| [fzf](https://github.com/junegunn/fzf) | Command-line fuzzy finding | [GitHub](https://github.com/junegunn/fzf) |
| [Git](https://git-scm.com/) | Version control | [Website](https://git-scm.com/) |
| [PowerShell](https://github.com/PowerShell/PowerShell) | Cross-platform automation shell | [GitHub](https://github.com/PowerShell/PowerShell) |
| [Starship](https://starship.rs/) | Customizable shell prompt | [Website](https://starship.rs/) |
| [tldr](https://github.com/tldr-pages/tldr) | Simplified command-line documentation | [GitHub](https://github.com/tldr-pages/tldr) |
| [Windows Terminal](https://github.com/microsoft/terminal) | Modern terminal application | [GitHub](https://github.com/microsoft/terminal) |
| [yt-dlp](https://github.com/yt-dlp/yt-dlp) | Media download utility | [GitHub](https://github.com/yt-dlp/yt-dlp) |
| [zoxide](https://github.com/ajeetdsouza/zoxide) | Intelligent directory navigation | [GitHub](https://github.com/ajeetdsouza/zoxide) |

### Yazi Integration

Provides dedicated configuration and integration support for [Yazi](https://yazi-rs.github.io/), including:

- Configuration files for application behavior, keybindings, and themes.
- Installation and dependency management scripts.
- PowerShell and terminal integration.
- Plugin installation and configuration.
- Custom themes and application settings.
- Optional configuration profiles through `YAZI_CONFIG_HOME`.

See the [Yazi Configuration](#yazi-configuration) section and the [Yazi Guide](./docs/guides/tools/yazi.md).

## Requirements

| Requirement | Description |
|---|---|
| PowerShell | Version 7.0 or newer |
| Operating systems | Windows, Linux, and macOS |
| Git | Required for cloning and updating a Git checkout |
| Internet access | Required for online bootstrap and downloading external dependencies |
| External tools | Optional unless required by a particular integration |

The shared profile runtime is designed for cross-platform use. However, not every installer, dependency, platform extension, or external tool configuration supports every operating system.

**The profile does not automatically install missing dependencies during startup.**

## Installation

Choose the installation method that matches your operating system and workflow.

### Option 1: Windows Online Bootstrap

The bootstrap provides a convenient way to obtain the project and initiate installation without manually cloning the repository.

Open PowerShell 7 and run:

```powershell
irm https://raw.githubusercontent.com/hetfs/pwsh-config/main/bootstrap.ps1 | iex
```

The Windows bootstrap obtains the project from GitHub, validates the required project files, and initiates the installation workflow.

The workflow includes:

1. Downloading the project archive.
2. Extracting the project into a temporary working directory.
3. Validating the project structure and required scripts.
4. Running `setup.ps1` to install or verify developer dependencies.
5. Running `setprofile.ps1` to deploy the PowerShell profile runtime.
6. Cleaning up temporary files according to the bootstrap workflow.

The online bootstrap does not require Git or a permanent repository checkout.

> **Security:** The online bootstrap executes a script downloaded from GitHub. Review `bootstrap.ps1` before running it if you want to inspect the installation process.

### Run the Bootstrap Locally

For greater control, download the bootstrap script and execute it locally.

```powershell
$BootstrapPath = Join-Path $env:TEMP 'pwsh-config-bootstrap.ps1'

Invoke-WebRequest `
    -Uri 'https://raw.githubusercontent.com/hetfs/pwsh-config/main/bootstrap.ps1' `
    -OutFile $BootstrapPath

Unblock-File -LiteralPath $BootstrapPath

& $BootstrapPath
```

Running the script locally allows you to inspect its contents and use supported script parameters directly.

### Option 2: Manual Installation

Manual installation gives you control over the repository location and update workflow.

#### 1. Clone the Repository

Choose a directory where you want to keep the project.

```powershell
git clone https://github.com/hetfs/pwsh-config.git "$HOME/Projects/pwsh-config"

Set-Location "$HOME/Projects/pwsh-config"
```

The repository can be stored in any suitable location. The installed profile is designed not to depend on this directory remaining unchanged.

#### 2. Install Developer Dependencies

On Windows, run the dependency setup script:

```powershell
.\setup.ps1
```

The setup script installs or verifies the project's supported developer dependencies.

This dependency setup workflow is Windows-specific. On Linux and macOS, install external tools using the package manager or installation method appropriate to your operating system.

#### 3. Deploy the Profile Runtime

On Windows:

```powershell
.\setprofile.ps1
```

On Linux and macOS:

```powershell
pwsh ./setprofile.ps1
```

The deployment script installs or updates the managed profile runtime for the current PowerShell host.

The deployment process uses an ownership manifest and SHA-256 hashes to track managed files and protect local modifications.

#### 4. Restart PowerShell

Close and reopen your PowerShell terminal.

Verify that the profile is active:

```powershell
Get-ProfileHelp
```

For detailed installation and deployment information, see [Installation Design](./docs/architecture/installation-design.md).

## Architecture

The project separates shared functionality, platform-specific behavior, personal customization, and lifecycle operations.

### Shared Profile Runtime

The `profile/` directory contains numbered modules with focused responsibilities.

<details>
  <summary><strong>Shared profile runtime</strong></summary>

  | Module | Responsibility |
  |---|---|
  | `00-core.ps1` | Shared profile infrastructure |
  | `01-environment.ps1` | Environment configuration |
  | `02-editor.ps1` | Editor integration |
  | `03-aliases.ps1` | Command aliases |
  | `04-functions.ps1` | General-purpose functions |
  | `05-navigation.ps1` | Directory navigation |
  | `06-git.ps1` | Git integration |
  | `07-psreadline.ps1` | Interactive command-line editing |
  | `08-completions.ps1` | Command completions |
  | `09-prompt.ps1` | Prompt configuration |
  | `10-docker.ps1` | Docker integration |
  | `11-eza.ps1` | eza integration |
  | `12-bat.ps1` | bat integration |
  | `13-ripgrep.ps1` | ripgrep integration |
  | `14-delta.ps1` | delta integration |
  | `15-fzf.ps1` | fzf integration |
  | `16-zoxide.ps1` | zoxide integration |
  | `17-help.ps1` | Profile help and command discovery |

  Modules are loaded in numerical order. Shared infrastructure is initialized before dependent modules.

</details>

### Platform Extensions

The `profile.d/` directory contains operating system-specific extensions:

```text
profile.d/
├── windows.ps1
├── linux.ps1
└── macos.ps1
```

The shared runtime provides common functionality, while platform extensions handle differences in operating system behavior and available utilities.

### Personal Customization

Personal settings belong in the user-owned `HETFSCustom.ps1` file in the PowerShell profile directory.

The repository provides `New-HETFSCustom.ps1` to generate this file without overwriting an existing customization file.

Use personal customization for:

- Environment variables.
- Personal aliases and functions.
- Machine-specific settings.
- Optional module imports.
- Personal prompt preferences.
- Other user-specific configuration.

The customization file is not part of the managed runtime and is preserved during deployment.

See [Personalization](./docs/architecture/personalization.md) and [Customization](./docs/operations/customization.md).

### Lifecycle Scripts

Root-level scripts manage installation, deployment, and removal.

| Script | Responsibility |
|---|---|
| `bootstrap.ps1` | Windows online installation workflow |
| `setup.ps1` | Windows developer dependency installation |
| `setprofile.ps1` | Managed profile runtime deployment |
| `uninstall.ps1` | Current-host profile loader removal |
| `New-HETFSCustom.ps1` | Personal customization file generation |

The installed runtime is separate from the Git repository. The stable PowerShell profile loader resolves the runtime relative to its own location rather than relying on a hardcoded repository path.

For more information, see [Architecture Overview](./docs/architecture/overview.md).

## Developer Tools

The Windows `setup.ps1` script installs supported developer tools through WinGet and the Terminal-Icons PowerShell module through the PowerShell Gallery.

<details>
  <summary><strong>Developer tools (16)</strong></summary>

  The current dependency workflow includes the following 16 developer tools:

  | Tool | Purpose | Official Website |
  |---|---|---|
  | [gsudo](https://github.com/gerardog/gsudo) | Windows sudo-like elevation utility | [GitHub](https://github.com/gerardog/gsudo) |
  | [Git](https://git-scm.com/) | Distributed version control | [Website](https://git-scm.com/) |
  | [Lazygit](https://github.com/jesseduffield/lazygit) | Terminal-based Git interface | [GitHub](https://github.com/jesseduffield/lazygit) |
  | [Wget2](https://gitlab.com/gnuwget/wget2) | HTTP/HTTPS downloader | [GitLab](https://gitlab.com/gnuwget/wget2) |
  | [cURL](https://curl.se/) | URL and network data transfer | [Website](https://curl.se/) |
  | [GNU Tar](https://www.gnu.org/software/tar/) | Archive creation and extraction | [GNU](https://www.gnu.org/software/tar/) |
  | [UnZip](https://infozip.sourceforge.net/UnZip.html) | ZIP archive extraction | [Info-ZIP](https://infozip.sourceforge.net/) |
  | [fzf](https://github.com/junegunn/fzf) | Command-line fuzzy finder | [GitHub](https://github.com/junegunn/fzf) |
  | [bat](https://github.com/sharkdp/bat) | Syntax-highlighted `cat` replacement | [GitHub](https://github.com/sharkdp/bat) |
  | [fd](https://github.com/sharkdp/fd) | Fast file search | [GitHub](https://github.com/sharkdp/fd) |
  | [ripgrep](https://github.com/BurntSushi/ripgrep) | Recursive text search (`rg`) | [GitHub](https://github.com/BurntSushi/ripgrep) |
  | [delta](https://github.com/dandavison/delta) | Syntax-highlighted Git diff pager | [GitHub](https://github.com/dandavison/delta) |
  | [eza](https://eza.rocks/) | Modern directory listing | [Website](https://eza.rocks/) |
  | [Yazi](https://yazi-rs.github.io/) | Terminal file manager | [Website](https://yazi-rs.github.io/) |
  | [zoxide](https://github.com/ajeetdsouza/zoxide) | Smart directory navigation | [GitHub](https://github.com/ajeetdsouza/zoxide) |
  | [Starship](https://starship.rs/) | Customizable shell prompt | [Website](https://starship.rs/) |

</details>

### PowerShell Module

| Module | Purpose |
|---|---|
| [Terminal-Icons](https://github.com/devblackops/Terminal-Icons) | Displays file and directory icons in terminal listings |

### Yazi Windows Dependency

Yazi uses `file.exe` for file-type detection on Windows.

The Windows setup workflow attempts to locate the executable provided by Git for Windows:

```text
Git\usr\bin\file.exe
```

When available, the configuration uses `YAZI_FILE_ONE` to identify the executable.

External tools have independent installation and update lifecycles. Deploying the profile runtime does not automatically update installed applications.

See [Tooling](./docs/architecture/tooling.md) for integration details.

## Yazi Configuration

The repository includes Yazi configuration files and supporting installation scripts.

The `yazi/` directory contains:

| File | Purpose |
|---|---|
| `cspell.json` | Spell-check configuration |
| `init.lua` | Lua initialization |
| `keymap.toml` | Keybindings |
| `theme.toml` | Theme configuration |
| `yazi.toml` | Main Yazi configuration |

The project also provides scripts for:

- Yazi dependency installation.
- Alternate configuration installation.
- Plugin installation.
- Terminal integration.

The default Yazi configuration directory is `~/.config/yazi`. An alternate configuration can be maintained separately using `YAZI_CONFIG_HOME`.

See the [Yazi Guide](./docs/guides/tools/yazi.md) for configuration and usage details.

## Updating

Updating `pwsh-config` involves two separate operations:

1. Updating the local project source.
2. Deploying the updated profile runtime.

For a Git checkout:

```powershell
Set-Location "$HOME/Projects/pwsh-config"

git fetch origin
git status
git pull --ff-only
```

Deploy the updated runtime.

On Windows:

```powershell
.\setprofile.ps1
```

On Linux and macOS:

```powershell
pwsh ./setprofile.ps1
```

To preview deployment changes, use `-WhatIf`:

```powershell
.\setprofile.ps1 -WhatIf
```

On Windows, the bootstrap workflow can also download the latest project and deploy the runtime without rerunning dependency installation:

```powershell
.\bootstrap.ps1 -SkipDependencies
```

The project does not automatically update during profile startup.

For complete instructions, see [Updating pwsh-config](./docs/operations/update.md).

## Uninstallation

Run the uninstaller from the repository or downloaded project directory:

```powershell
.\uninstall.ps1
```

The uninstaller targets the current user's current-host PowerShell profile loader.

It checks the existing profile before removal and creates a verified backup when removal proceeds. Modified or unrecognized profile content is protected by the uninstallation safeguards.

The uninstaller does not automatically remove:

- The installed runtime directory.
- The Git repository.
- `HETFSCustom.ps1`.
- Other PowerShell profile files.
- User-installed modules or scripts.
- External developer tools.
- Existing backups.

It does not delete the entire PowerShell profile directory.

For complete instructions, see [Uninstalling pwsh-config](./docs/operations/uninstall.md).

## Design Principles

The project follows these principles to maintain predictable behavior and a manageable configuration lifecycle:

- **Modularity:** Keep profile functionality in focused modules.
- **Native-first:** Prefer built-in PowerShell capabilities wherever practical.
- **Cross-platform:** Share common functionality while respecting operating system differences.
- **Safe deployment:** Track managed files and protect user modifications.
- **Personalization:** Keep user-owned settings outside managed runtime files.
- **Lightweight startup:** Do not install tools, download dependencies, or perform automatic updates during profile loading.
- **Repository independence:** Do not make the installed runtime depend on a fixed Git checkout location.
- **Maintainability:** Prefer readable PowerShell, predictable behavior, and clear diagnostics.

## Repository Structure

<details>
  <summary><strong>Repository Structure</strong></summary>

  ```text
  pwsh-config/
  ├── .editorconfig
  ├── bootstrap.ps1
  ├── cliff.toml
  ├── CONTRIBUTING.md
  ├── LICENSE
  ├── Microsoft.PowerShell_profile.ps1
  ├── New-HETFSCustom.ps1
  ├── README.md
  ├── setprofile.ps1
  ├── setup.ps1
  ├── uninstall.ps1
  │
  ├── assets/
  │   └── pwsh-config-banner.png
  │
  ├── docs/
  │   ├── architecture/
  │   ├── contributing/
  │   ├── guides/
  │   ├── operations/
  │   ├── planning/
  │   └── README.md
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
  │   ├── 11-eza.ps1
  │   ├── 12-bat.ps1
  │   ├── 13-ripgrep.ps1
  │   ├── 14-delta.ps1
  │   ├── 15-fzf.ps1
  │   ├── 16-zoxide.ps1
  │   └── 17-help.ps1
  │
  ├── profile.d/
  │   ├── linux.ps1
  │   ├── macos.ps1
  │   └── windows.ps1
  │
  ├── scripts/
  │   ├── config-tools/
  │   ├── install-tools/
  │   └── shared/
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

  For a detailed file and ownership breakdown, see [Repository Layout](./docs/architecture/repository-layout.md).

</details>

## Documentation

The project documentation is organized by responsibility, separating architectural decisions, operational procedures, practical guides, and contribution workflows.

| Section | Description |
|---|---|
| [Architecture](./docs/architecture/overview.md) | System design, components, and ownership boundaries. |
| [Operations](./docs/operations/cross-platform.md) | Configuration, maintenance, troubleshooting, and removal. |
| [Guides](./docs/guides/tools/cross-platform.md) | Practical tool and cross-platform guidance. |
| [Contributing](./docs/contributing/conventions.md) | Development conventions and contribution workflows. |
| [Planning](./docs/planning/plan.md) | Project direction and planned work. |

For the complete documentation index, start with [Documentation](./docs/README.md).

## Contributing

Contributions, improvements, and bug reports are welcome.

When contributing:

- Keep modules focused on a single responsibility.
- Follow the existing PowerShell coding conventions.
- Maintain PowerShell 7 compatibility.
- Preserve the separation between shared runtime and platform extensions.
- Keep installation and update operations out of profile startup.
- Preserve user-owned customization files.
- Document new commands and dependencies.
- Keep the repository structure and documentation synchronized.

See [CONTRIBUTING.md](./CONTRIBUTING.md) for contribution instructions.

## Acknowledgments

This project builds on the PowerShell ecosystem and the work of developers who maintain the tools used in modern terminal environments.

- [PowerShell](https://github.com/PowerShell/PowerShell)
- [PSReadLine](https://github.com/PowerShell/PSReadLine)
- [Starship](https://github.com/starship/starship)
- [eza](https://github.com/eza-community/eza)
- [zoxide](https://github.com/ajeetdsouza/zoxide)
- [Yazi](https://github.com/sxyazi/yazi)
- [fzf](https://github.com/junegunn/fzf)
- [delta](https://github.com/dandavison/delta)

## Support

For issues, questions, or feature requests:

- [GitHub Issues](https://github.com/hetfs/pwsh-config/issues)
- [Project Repository](https://github.com/hetfs/pwsh-config)

## License

This project is licensed under the [MIT License](./LICENSE).

---

<div align="center">

**Built for a productive, modular, and maintainable PowerShell experience.**

**Happy PowerShelling!**

</div>
