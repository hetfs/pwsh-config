# pwsh-config

<div align="center">

<img src="assets/pwsh-config-banner.png" alt="pwsh-config HETFS LTD Edition" width="100%" />

**HETFS LTD Edition**

A modular, developer-focused PowerShell profile designed for a clean, reliable, and customizable terminal experience.

**Minimum installation. Compose the rest.**

[![PowerShell](https://img.shields.io/badge/PowerShell-7.0%2B-blue?logo=powershell&logoColor=white)](https://learn.microsoft.com/powershell/)
[![Platforms](https://img.shields.io/badge/Platforms-Windows%20%7C%20Linux%20%7C%20macOS-informational)](./docs/operations/cross-platform.md)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](./LICENSE)

[Documentation](./docs/README.md) · [Installation](#installation) · [Architecture](#architecture) · [Contributing](./CONTRIBUTING.md)

</div>

---

## Overview

`pwsh-config` is a modular PowerShell configuration project that enhances the default shell with developer utilities, productivity functions, Git integration, navigation helpers, command-line completions, and prompt customization.

The project follows a **native-first, modular architecture**. Each profile module has a focused responsibility, making the configuration easier to understand, maintain, and extend.

The project separates the Git repository from the installed PowerShell runtime:

- **Repository:** Contains configuration source, scripts, documentation, and installation workflows.
- **Managed runtime:** Contains the profile files deployed for PowerShell to load.
- **Platform extensions:** Provide operating system-specific behavior.
- **Personal customization:** Keeps user-owned settings separate from managed runtime files.

This separation allows the repository to be moved, renamed, or updated without making the installed profile depend on a fixed checkout location.

### Project goals

- **Modular:** Separate profile functionality into focused files.
- **Native-first:** Use PowerShell capabilities wherever practical.
- **Maintainable:** Keep configuration readable and easy to troubleshoot.
- **Customizable:** Support personal settings outside the managed runtime.
- **Safe:** Protect user-owned configuration and avoid unexpected destructive operations.
- **Lightweight startup:** Load configuration without downloading or installing tools.
- **Repository-independent:** Keep the installed profile independent of the Git working directory.
- **Cross-platform:** Share common functionality while respecting operating system differences.

## Features

### Modular PowerShell profile

The profile is organized into numbered modules with a defined loading order, followed by platform-specific configuration and personal customization.

### Developer productivity

Provides practical functions, aliases, editor integration, and command-line enhancements for daily development.

### Git integration

Provides Git-related shortcuts and helper functions while leaving repository operations under the user's control.

### Navigation

Includes directory navigation helpers and integration with supported navigation tools.

### Command-line experience

Supports PSReadLine configuration, command completion, and prompt customization.

### Personal customization

Supports a separate user-owned `HETFSCustom.ps1` file for personal settings and functions.

### Startup diagnostics

Provides profile diagnostics to help identify module-loading errors and configuration problems without unnecessarily preventing the remaining profile from loading.

### Application configuration

Includes configuration scripts for supported tools such as bat, DuckDB, eza, fzf, Git, Starship, Windows Terminal, yt-dlp, and zoxide.

### Yazi integration

Includes Yazi configuration files, installation and dependency scripts, terminal integration, and plugin installation support.

## Requirements

| Requirement | Description |
|---|---|
| PowerShell | 7.0 or newer |
| Operating systems | Windows, Linux, and macOS |
| Git | Required for cloning and updating a Git checkout |
| Internet access | Required for online bootstrap and downloading external dependencies |
| External tools | Optional unless required by a particular integration |

The shared profile runtime is designed for cross-platform use. However, not every installer, dependency, platform extension, or external tool configuration supports every operating system.

The profile does not automatically install missing dependencies during startup.

## Installation

Choose the installation method that matches your operating system and workflow.

### Option 1: Windows online bootstrap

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

### Run the bootstrap locally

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

### Option 2: Manual installation

Manual installation gives you control over the repository location and update workflow.

#### 1. Clone the repository

Choose a directory where you want to keep the project.

```powershell
git clone https://github.com/hetfs/pwsh-config.git "$HOME/Projects/pwsh-config"

Set-Location "$HOME/Projects/pwsh-config"
```

The repository can be stored in any suitable location. The installed profile is designed not to depend on this directory remaining unchanged.

#### 2. Install developer dependencies

On Windows, run the dependency setup script:

```powershell
.\setup.ps1
```

The setup script installs or verifies the project's supported developer dependencies.

This dependency setup workflow is Windows-specific. On Linux and macOS, install external tools using the package manager or installation method appropriate to your operating system.

#### 3. Deploy the profile runtime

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

### Shared profile runtime

The `profile/` directory contains numbered modules with focused responsibilities.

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

### Platform extensions

The `profile.d/` directory contains operating system-specific extensions:

```text
profile.d/
├── windows.ps1
├── linux.ps1
└── macos.ps1
```

The shared runtime provides common functionality, while platform extensions handle differences in operating system behavior and available utilities.

### Personal customization

Personal settings belong in the user-owned `HETFSCustom.ps1` file in the PowerShell profile directory.

The repository provides `New-HETFSCustom.ps1` to generate this file without overwriting an existing customization file.

Use personal customization for:

- Environment variables
- Personal aliases and functions
- Machine-specific settings
- Optional module imports
- Personal prompt preferences
- Other user-specific configuration

The customization file is not part of the managed runtime and is preserved during deployment.

See [Personalization](./docs/architecture/personalization.md) and [Customization](./docs/operations/customization.md).

### Lifecycle scripts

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

The current dependency workflow includes the following 16 developer tools:

| Tool | Purpose |
|---|---|
| gsudo | Windows sudo-like elevation utility |
| Git | Distributed version control |
| Lazygit | Terminal-based Git interface |
| Wget2 | HTTP/HTTPS downloader |
| cURL | URL and network data transfer |
| GNU Tar | Archive creation and extraction |
| UnZip | ZIP archive extraction |
| fzf | Command-line fuzzy finder |
| bat | Syntax-highlighted `cat` replacement |
| fd | Fast file search |
| ripgrep (`rg`) | Recursive text search |
| delta | Syntax-highlighted Git diff pager |
| eza | Modern directory listing |
| Yazi | Terminal file manager |
| zoxide | Smart directory navigation |
| Starship | Customizable shell prompt |

### PowerShell module

| Module | Purpose |
|---|---|
| Terminal-Icons | Displays file and directory icons in terminal listings |

### Yazi Windows dependency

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

- Yazi dependency installation
- Alternate configuration installation
- Plugin installation
- Terminal integration

The default Yazi configuration directory is `~/.config/yazi`. An alternate configuration can be maintained separately using `YAZI_CONFIG_HOME`.

See the [Yazi guide](./docs/guides/tools/yazi.md) for configuration and usage details.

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

It checks the existing profile before removal and creates a verified backup when removal proceeds. Modified or unrecognized profile content is preserved unless you explicitly use `-Force`.

The uninstaller does not automatically remove:

- The installed runtime directory
- The Git repository
- `HETFSCustom.ps1`
- Other PowerShell profile files
- User-installed modules or scripts
- External developer tools
- Existing backups

It does not delete the entire PowerShell profile directory.

For complete instructions, see [Uninstalling pwsh-config](./docs/operations/uninstall.md).

## Design Principles

- **Modular:** Keep profile functionality in focused modules.
- **Native-first:** Prefer PowerShell capabilities where practical.
- **Cross-platform:** Share common functionality while respecting operating system differences.
- **Safe deployment:** Track managed files and protect user modifications.
- **Personalization:** Keep user-owned settings outside managed runtime files.
- **Lightweight startup:** Do not install tools, download dependencies, or perform automatic updates during profile loading.
- **Repository independence:** Do not make the installed runtime depend on a fixed Git checkout location.
- **Maintainability:** Prefer readable PowerShell, predictable behavior, and clear diagnostics.

## Repository Structure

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

## Documentation

The documentation is organized by responsibility.

| Section | Description |
|---|---|
| [Architecture](./docs/architecture/overview.md) | System design, components, and ownership boundaries |
| [Operations](./docs/operations/cross-platform.md) | Configuration, maintenance, troubleshooting, and removal |
| [Guides](./docs/guides/tools/cross-platform.md) | Practical tool and cross-platform guidance |
| [Contributing](./docs/contributing/conventions.md) | Development conventions and contribution workflows |
| [Planning](./docs/planning/plan.md) | Project direction and planned work |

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

---

<div align="center">

**Built for a productive, modular, and maintainable PowerShell experience.**

**Happy PowerShelling!**

</div>
