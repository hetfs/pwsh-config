# PowerShell Profile Setup

<div align="center">

<p align="center">
  <img
    src="assets/pwsh-config-banner.png"
    alt="pwsh-config HETFS LTD Edition"
    width="100%"
  />
</p>

---

# pwsh-config

## **HETFS LTD Edition**

A modular, developer-focused PowerShell profile designed for a clean, reliable, and customizable terminal experience.

**Minimum installation. Compose the rest.**

[![PowerShell](https://img.shields.io/badge/PowerShell-7.0%2B-blue?logo=powershell&logoColor=white)](https://learn.microsoft.com/powershell/)
[![Platform](https://img.shields.io/badge/Platform-Windows-0078D4?logo=windows&logoColor=white)](https://www.microsoft.com/windows)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](./LICENSE)

</div>

---

## Overview

`pwsh-config` is a modular PowerShell profile that enhances the default shell with practical developer tools, productivity functions, Git integration, navigation helpers, command-line completions, and a customizable prompt.

The project follows a **native-first, modular architecture**. Each profile module has a focused responsibility, making the configuration easier to understand, maintain, and extend.

The project separates the Git repository from the installed PowerShell runtime. The repository contains source configuration and installation scripts; the installed runtime is what PowerShell loads during startup.

This separation allows the repository to be moved, renamed, or updated without making the shell depend on a fixed checkout location.

### Project goals

- **Modular** — separate profile functionality into focused files.
- **Native-first** — use PowerShell capabilities wherever practical.
- **Maintainable** — keep configuration readable and easy to troubleshoot.
- **Customizable** — support personal settings outside the managed runtime.
- **Safe** — preserve user-owned configuration and avoid unexpected destructive operations.
- **Lightweight startup** — load configuration without downloading or installing tools.
- **Repository-independent** — keep the installed profile independent of the Git working directory.

---

## Features

### Modular PowerShell Profile

The profile is organized into numbered modules with a defined loading order, followed by platform-specific configuration and personal customization.

### Developer Productivity

Provides practical functions, aliases, editor integration, and command-line enhancements for daily development.

### Git Integration

Provides Git-related shortcuts and helper functions while leaving repository operations under the user's control.

### Navigation

Includes directory navigation helpers and integration with supported navigation tools.

### Command-Line Experience

Supports PSReadLine configuration, command completion, and prompt customization.

### Personal Customization

Personal settings and functions can be maintained separately from the managed profile runtime.

### Startup Reliability

The profile tracks module-loading errors and reports failures without unnecessarily preventing the remaining profile from loading.

### Application Configuration

The repository includes configuration scripts for supported tools such as bat, DuckDB, eza, fzf, Git, Starship, Windows Terminal, yt-dlp, and zoxide.

### Yazi Integration

Includes Yazi configuration files, installation and dependency scripts, and documentation for Yazi-related workflows.

---

## Requirements

| Requirement | Description |
|---|---|
| PowerShell | 7.0 or newer |
| Operating system | Windows |
| Internet access | Required for online bootstrap and downloading dependencies |
| Git | Required for manual repository cloning; not required by the online bootstrap |

Some profile features depend on external command-line tools. These tools are optional unless a particular feature requires them.

The profile does not automatically install missing dependencies during startup.

---

## Installation

You can install `pwsh-config` using the online bootstrap or by manually cloning the repository.

### Option 1: Online Bootstrap

The bootstrap provides a convenient way to obtain the project and initiate installation without manually cloning the repository.

Open PowerShell 7 and run:

```powershell
irm https://raw.githubusercontent.com/hetfs/pwsh-config/main/bootstrap.ps1 | iex
```

The bootstrap obtains the project from GitHub, validates the required project files, and initiates the installation workflow.

The installation workflow is designed to:

1. Download the project archive from the selected branch.
2. Extract the project into a temporary working directory.
3. Validate the project structure and required scripts.
4. Run `setup.ps1` to install or verify developer dependencies.
5. Run `setprofile.ps1` to deploy the PowerShell profile.
6. Clean up temporary files according to the bootstrap's behavior.

The online bootstrap does not require Git and does not need to clone the repository into a permanent directory.

> **Security note:** The online bootstrap executes a script downloaded from the project repository. Review the script before running it if you want to inspect the installation process.

#### Run the bootstrap locally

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

Refer to the bootstrap script's help or parameter documentation for available options.

### Option 2: Manual Installation

Choose this method if you prefer to keep a local copy of the repository and manage updates yourself.

#### 1. Clone the repository

Choose a directory where you want to keep the project.

```powershell
git clone https://github.com/hetfs/pwsh-config.git "$HOME\Projects\pwsh-config"

Set-Location "$HOME\Projects\pwsh-config"
```

The repository can be stored in any suitable location. The installed profile is designed not to depend on this directory remaining unchanged.

#### 2. Install developer dependencies

Run the dependency setup script:

```powershell
.\setup.ps1
```

The setup script installs or verifies the project's supported developer tools.

#### 3. Install the profile

Run the profile installer:

```powershell
.\setprofile.ps1
```

The installer deploys the managed profile runtime into the current user's PowerShell profile directory.

The installer is designed to validate managed source scripts before deployment, track installed files with a SHA-256 manifest, and create backups when updating an existing installation.

It protects existing managed files that have been modified or are not tracked by the installation manifest.

It also recognizes the stable project loader when personal commands or customizations follow it in the current-host profile. When that loader is recognized, the existing profile content is preserved while the managed runtime is updated.

#### 4. Restart PowerShell

Close and reopen your PowerShell terminal.

To verify that the profile is active, run:

```powershell
Get-ProfileHelp
```

---

## Developer Tools

The Windows `setup.ps1` script installs **16 developer tools through WinGet** and the **Terminal-Icons** PowerShell module through the PowerShell Gallery.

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

### PowerShell Module

| Module | Purpose |
|---|---|
| Terminal-Icons | Displays file and directory icons in terminal listings |

### Yazi Windows dependency

Yazi uses `file.exe` for file-type and MIME detection on Windows.

The setup script attempts to locate the executable provided by Git for Windows:

```text
Git\usr\bin\file.exe
```

When found, it configures `YAZI_FILE_ONE` for the current Windows user and active PowerShell process.

For installation details and tools not installed by `setup.ps1`, see [PowerShell Profile Setup — Installed Tools](./docs/pwsh-config-tools.md).

---

## Installation Architecture

The project separates three components:

1. The **repository**, which contains source configuration and installation scripts.
2. The **installed runtime**, which PowerShell loads during startup.
3. The **personal customization**, which contains user-specific settings.

### Installed layout

The managed runtime is installed relative to the current user's PowerShell profile location.

The intended layout is:

```text
Documents/
└── PowerShell/
    ├── Microsoft.PowerShell_profile.ps1
    ├── pwsh-config/
    │   ├── Microsoft.PowerShell_profile.ps1
    │   ├── .pwsh-config-manifest.json
    │   ├── profile/
    │   │   ├── 00-core.ps1
    │   │   ├── 01-environment.ps1
    │   │   ├── 02-editor.ps1
    │   │   ├── 03-aliases.ps1
    │   │   ├── 04-functions.ps1
    │   │   ├── 05-navigation.ps1
    │   │   ├── 06-git.ps1
    │   │   ├── 07-psreadline.ps1
    │   │   ├── 08-completions.ps1
    │   │   ├── 09-prompt.ps1
    │   │   ├── 10-eza.ps1
    │   │   ├── 11-docker.ps1
    │   │   ├── 12-bat.ps1
    │   │   ├── 13-ripgrep.ps1
    │   │   ├── 14-delta.ps1
    │   │   ├── 15-fzf.ps1
    │   │   ├── 16-zoxide.ps1
    │   │   └── 17-help.ps1
    │   └── profile.d/
    │       ├── windows.ps1
    │       ├── linux.ps1
    │       └── macOS.ps1
    ├── HETFSCustom.ps1
    ├── Modules/
    │   └── ... user-installed modules ...
    └── Scripts/
        └── ... user-installed scripts ...
```

The exact installation target is determined from the current user's PowerShell profile location rather than a hardcoded user directory.

The stable loader at `Microsoft.PowerShell_profile.ps1` resolves the managed runtime relative to its own directory:

```powershell
$ProfileRuntimeRoot = Join-Path -Path $PSScriptRoot -ChildPath 'pwsh-config'
$ProfileEntryPoint = Join-Path -Path $ProfileRuntimeRoot -ChildPath 'Microsoft.PowerShell_profile.ps1'
```

The installed runtime resolves its modules relative to its own installed location. It does not embed the Git repository's absolute path.

### Repository independence

The repository may be located in any suitable directory, for example:

```text
C:\Users\Administrator\Desktop\project\pwsh-config
```

or:

```text
D:\Developer\pwsh-config
```

After installation, the repository can be moved or renamed without requiring PowerShell to load the profile from the new location.

The installed runtime remains the source PowerShell uses during startup.

### User data preservation

The installer must not replace or delete the entire `Documents\PowerShell\` directory.

Existing user-owned data—including modules, scripts, backups, personal profile customizations, and unrelated profile files—must remain intact.

---

## Profile Modules

The managed profile runtime is organized into the following modules:

| Module | Responsibility |
|---|---|
| `00-core.ps1` | Shared profile infrastructure and helper functions |
| `01-environment.ps1` | Environment variables and shell environment |
| `02-editor.ps1` | Editor configuration and integration |
| `03-aliases.ps1` | Command aliases |
| `04-functions.ps1` | General productivity functions |
| `05-navigation.ps1` | Directory navigation helpers |
| `06-git.ps1` | Git aliases and helper functions |
| `07-psreadline.ps1` | Interactive command-line editing and history |
| `08-completions.ps1` | Command completion configuration |
| `09-prompt.ps1` | Prompt configuration |
| `10-eza.ps1` | eza integration |
| `11-docker.ps1` | Docker-related functions and integration |
| `12-bat.ps1` | bat integration |
| `13-ripgrep.ps1` | ripgrep integration |
| `14-delta.ps1` | delta integration |
| `15-fzf.ps1` | fzf integration |
| `16-zoxide.ps1` | zoxide integration |
| `17-help.ps1` | Profile help and documentation commands |

Modules are loaded in numerical order.

Each module has a focused responsibility. Shared infrastructure is initialized before dependent modules, and profile diagnostics track module-loading failures.

Platform-specific configuration is loaded from the matching file in `profile.d/` after the shared numbered modules. Personal customization is loaded last.

If an optional tool or module is unavailable, the profile should report the issue and continue loading other modules where possible.

---

## Personal Customization

Personal configuration can be stored separately from the managed profile runtime:

```text
$HOME/Documents/PowerShell/HETFSCustom.ps1
```

The personal customization file is intended for settings that should not be part of the shared project.

Use it for:

- Personal environment variables
- Custom aliases
- Personal functions
- Machine-specific settings
- Optional module imports
- Personal prompt preferences
- Custom behavior that should not be part of the shared project

### Example

```powershell
# Personal editor preference
$env:EDITOR = 'nvim'
$env:VISUAL = 'nvim'

# Personal alias
Set-Alias -Name 'nv' -Value 'nvim' -Scope Global -Force

# Personal function
function Get-MyProjects {
    Get-ChildItem -Path "$HOME\Projects" -Directory
}
```

`HETFSCustom.ps1` is user-owned configuration.

It should be created only when it does not already exist, preserved during profile updates, and excluded from managed runtime deployment.

The repository also contains a root-level `HETFSCustom.ps1`. That file is part of the repository; it should not be confused with the user-owned customization file in the installed PowerShell profile directory.

If you currently keep custom commands directly in the current-host profile, place them after the stable project loader. The profile installer is designed to recognize the stable loader prefix and preserve the complete existing profile content during runtime updates.

For detailed guidance, see [HETFSCustom.md](./docs/HETFScustom.md).

---

## Profile Help

The profile includes a help module for discovering available profile commands.

Run:

```powershell
Get-ProfileHelp
```

Use the help output to inspect the available commands and profile functionality.

The profile also provides command discovery through:

```powershell
Find-ProfileCommand
```

---

## Tool Configuration

The repository provides dedicated configuration scripts for supported external tools.

| Script | Tool |
|---|---|
| `bat-config.ps1` | bat |
| `duckdb-config.ps1` | DuckDB |
| `eza-config.ps1` | eza |
| `fzf-config.ps1` | fzf |
| `git-config.ps1` | Git |
| `PowerShell-native.ps1` | PowerShell-native configuration |
| `starship-config.ps1` | Starship |
| `tldr-config.ps1` | tldr / tlrc |
| `win-terminal-cfg.ps1` | Windows Terminal |
| `yazi-terminal-integration.ps1` | Yazi terminal integration |
| `yazi-terminal-integration-HETFS.ps1` | HETFS Yazi terminal integration |
| `yt-dlp-config.ps1` | yt-dlp |
| `zoxide-config.ps1` | zoxide |

These scripts are located in:

```text
scripts/config-tools/
```

They are separate from profile startup because they may modify external application configuration.

Tool configuration should be performed explicitly.

---

## Yazi Configuration

The repository includes a Yazi configuration and supporting installation scripts.

### Configuration directory

The default Yazi configuration directory is:

```text
%USERPROFILE%\.config\yazi
```

The alternate configuration directory is:

```text
%USERPROFILE%\.config\yazi-alt
```

The alternate configuration is managed through `YAZI_CONFIG_HOME` and kept separate from Yazi's default configuration.

### Yazi configuration files

The repository's `yazi/` directory contains:

| File | Purpose |
|---|---|
| `cspell.json` | Spell-check configuration |
| `init.lua` | Lua initialization |
| `keymap.toml` | Keybindings |
| `theme.toml` | Theme configuration |
| `yazi.toml` | Main Yazi configuration |

### Yazi installation scripts

Yazi-related installation scripts are located in:

```text
scripts/install-tools/
```

The current repository includes:

| Script | Purpose |
|---|---|
| `usvg-win-64-install.ps1` | Windows USVG installation |
| `yazi-alt-install.ps1` | Alternate Yazi configuration installation |
| `yazi-dependencies-instal.ps1` | Yazi dependency installation |
| `yazi-plugins-install.ps1` | Yazi plugin installation |

Use the script names as they currently appear in the repository.

For plugin details, see [Yazi Plugins](./docs/yazi-plugins.md).

For Yazi terminal integration, see [Yazi Terminal Integration](./docs/yazi-terminal-integration.md).

For Yazi CLI package management, see [Yazi CLI Package Management](./docs/Yazi-CLI-package-management.md).

For keybindings, see [Keybindings](./docs/keybindings.md).

---

## Updating

Profile updates deploy the latest managed runtime files from the project source.

### Update using the online bootstrap

Run the bootstrap command again:

```powershell
irm https://raw.githubusercontent.com/hetfs/pwsh-config/main/bootstrap.ps1 | iex
```

The bootstrap obtains the project and initiates the installation workflow.

### Update using your local repository

If you installed by cloning the repository:

```powershell
Set-Location "$HOME\Projects\pwsh-config"

git pull

.\setprofile.ps1
```

Run `setup.ps1` again if you want to install or verify the project's developer dependencies:

```powershell
.\setup.ps1
```

The profile installer is responsible for deploying the managed runtime.

Personal customization remains outside the managed files and should be preserved during updates.

---

## Uninstallation

To remove the installed profile, run the project's uninstaller from the repository or downloaded project directory:

```powershell
.\uninstall.ps1
```

Review the uninstaller before running it, especially if you have manually modified managed profile files.

The uninstaller should remove only project-owned files and preserve user-owned data, including:

- `HETFSCustom.ps1`
- Existing profile backups
- User-installed PowerShell modules
- User-installed PowerShell scripts
- Other PowerShell profile files
- The Git repository
- Installed developer tools

The uninstaller must not remove the entire PowerShell profile directory.

---

## Design Principles

### No Startup Installation

Loading the profile does not install tools, download scripts, or perform automatic updates.

### Explicit Git Operations

Git helper functions do not automatically stage, commit, push, pull, delete branches, or rewrite history unless a specific function is explicitly invoked for that purpose.

### Personal Configuration Is Separate

Personal customization belongs in `HETFSCustom.ps1` or in user-owned profile content, not in the managed runtime modules.

### Repository Independence

The installed profile must not depend on the location of the Git repository.

### Small, Focused Modules

Each module has a specific responsibility. New functionality should be added to the appropriate module rather than expanding the core unnecessarily.

### Maintainable Over Clever

The project favors readable PowerShell, predictable behavior, and clear error handling over unnecessary abstraction.

---

## Repository Structure

```text
pwsh-config/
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
│   ├── linux.ps1
│   ├── macOS.ps1
│   └── windows.ps1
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

Root-level scripts manage bootstrap, setup, profile deployment, and uninstallation.

For the full repository architecture, see [Architecture](./docs/architecture.md).

---

## Documentation

| Document | Description |
|---|---|
| [Architecture](./docs/architecture.md) | Project structure and architectural responsibilities |
| [Tool Configuration](./docs/pwsh-config-tools.md) | External tools and their configuration |
| [Personal Customization](./docs/HETFScustom.md) | User-owned profile customization |
| [Keybindings](./docs/keybindings.md) | Keybinding reference |
| [Yazi Plugins](./docs/yazi-plugins.md) | Yazi plugin and flavor documentation |
| [Yazi Terminal Integration](./docs/yazi-terminal-integration.md) | Yazi terminal integration |
| [Yazi CLI Package Management](./docs/Yazi-CLI-package-management.md) | Yazi CLI package management |
| [TODO](./docs/TODO.md) | Current implementation tasks |
| [Roadmap](./docs/roadmap.md) | Project milestones and future direction |

---

## Contributing

Contributions, improvements, and bug reports are welcome.

When contributing:

- Keep modules focused on a single responsibility.
- Follow the existing module naming convention.
- Use PowerShell 7-compatible syntax.
- Avoid adding installation or update behavior to profile startup.
- Preserve personal customization outside managed files.
- Document new commands and dependencies.
- Keep the repository structure and documentation synchronized.

See [CONTRIBUTING.md](./CONTRIBUTING.md) for contribution guidelines.

---

## Acknowledgments

This project builds on the PowerShell ecosystem and the work of developers who maintain the tools used in modern terminal environments.

Relevant projects include:

- [PowerShell](https://github.com/PowerShell/PowerShell)
- [PSReadLine](https://github.com/PowerShell/PSReadLine)
- [Starship](https://github.com/starship/starship)
- [zoxide](https://github.com/ajeetdsouza/zoxide)
- [Terminal-Icons](https://github.com/devblackops/Terminal-Icons)
- [Yazi](https://github.com/sxyazi/yazi)

---

## Support

For issues, questions, or feature requests:

- [GitHub Issues](https://github.com/hetfs/pwsh-config/issues)
- [Project Repository](https://github.com/hetfs/pwsh-config)

---

<div align="center">

## **Happy PowerShelling!**

Built for a productive, modular, and maintainable PowerShell experience.

</div>

---

## Star History

[![Star History Chart](https://api.star-history.com/svg?repos=hetfs/pwsh-config&type=date&legend=top-left)](https://www.star-history.com/#hetfs/pwsh-config&type=date&legend=top-left)
