 <div align="center">
<p align="center">
  <img
    src="assets/pwsh-config-banner.png"
    alt="pwsh-config — HETFS LTD Edition"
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

The project separates the Git repository from the installed PowerShell runtime. The repository is the source of the configuration; the installed profile is what PowerShell loads during startup.

This design allows the repository to be moved or updated without making the shell depend on a fixed checkout location.

### Project goals

- **Modular** separate profile functionality into focused files.
- **Native-first** use PowerShell capabilities wherever practical.
- **Maintainable** keep configuration readable and easy to troubleshoot.
- **Customizable** support personal settings outside the managed runtime.
- **Safe** preserve user-owned configuration and avoid unexpected destructive operations.
- **Lightweight startup** load configuration without downloading or installing tools.
- **Repository-independent** keep the installed profile independent of the Git working directory.

---

## Features

### Modular PowerShell Profile

The profile is organized into numbered modules with a defined loading order.

### Developer Productivity

Provides practical functions, aliases, editor integration, and command-line enhancements for daily development.

### Git Integration

Provides Git-related shortcuts and helper functions while leaving repository operations under the user's control.

### Navigation

Includes directory navigation helpers for common locations and project workflows.

### Command-Line Experience

Supports PSReadLine configuration, command completion, and prompt customization.

### Personal Customization

Personal settings and functions are maintained separately from the managed profile runtime.

### Startup Reliability

The profile tracks module loading errors and reports failures without unnecessarily preventing the remaining profile from loading.

---

## Requirements

| Requirement | Description |
|---|---|
| PowerShell | 7.0 or newer |
| Operating system | Windows |
| Internet access | Required for online bootstrap or downloading the repository |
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

The bootstrap downloads the project from GitHub, validates the required project files, and initiates the installation workflow.

The intended workflow is:

1. Download the project archive from the selected branch.
2. Extract the project into a temporary working directory.
3. Validate the project structure and required scripts.
4. Run `setup.ps1` to install or verify developer dependencies.
5. Run `setprofile.ps1` to deploy the PowerShell profile.
6. Remove temporary files after successful completion, unless configured to retain them.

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

The repository can be stored in any suitable location. The installed profile must not depend on this directory remaining unchanged.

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

It should preserve existing personal customization, profile backups, user-installed modules, scripts, and unrelated files.

#### 4. Restart PowerShell

Close and reopen your PowerShell terminal.

The installed profile should load automatically.

To verify that the profile is active, run:

```powershell
Get-ProfileHelp
```

---

## Installation Architecture

The project separates three components:

1. The **repository**, which contains the source configuration and installation scripts.
2. The **installed runtime**, which PowerShell loads during startup.
3. The **personal customization file**, which contains user-specific settings.

The intended installed layout is:

```text
Documents/
└── PowerShell/
    ├── Microsoft.PowerShell_profile.ps1
    ├── HETFSCustom.ps1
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
    ├── Modules/
    │   └── ... user-installed modules ...
    │
    └── Scripts/
        └── ... user-installed scripts ...
```

The exact installation target is determined from the current user's PowerShell profile location rather than a hardcoded user directory.

The installed profile resolves its modules relative to its own installed location. It does not embed the Git repository's absolute path.

### Repository independence

The repository may be located in a directory such as:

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

The installer must not replace or delete the entire `Documents\PowerShell` directory.

Existing user-owned data—including modules, scripts, backups, and unrelated profile files—must remain intact.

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
| `10-docker.ps1` | Docker-related functions and integration |
| `11-help.ps1` | Profile help and documentation commands |

Modules are loaded in numerical order.

Each module has a focused responsibility. Shared infrastructure is initialized before dependent modules, and profile diagnostics track module loading failures.

If an optional module is unavailable, the profile should report the issue and continue loading other modules where possible.

---

## Personal Customization

Personal configuration is stored separately from the managed profile runtime:

```text
$HOME\Documents\PowerShell\HETFSCustom.ps1
```

The file is loaded after the managed profile modules, making it the preferred location for personal additions and overrides.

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

It should be created only when it does not already exist, preserved during profile updates, and excluded from uninstallation.

For detailed guidance, see [HETFScustom.md](./docs/HETFScustom.md).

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

The uninstaller is intended to remove only project-owned files.

It should preserve:

- `HETFSCustom.ps1`
- Existing profile backups
- User-installed PowerShell modules
- User-installed PowerShell scripts
- Other PowerShell profile files
- The Git repository
- Installed developer tools

The uninstaller must not remove the entire PowerShell profile directory.

Review the uninstall script before running it if you have manually modified managed profile files.

---

## Design Principles

### No Startup Installation

Loading the profile does not install tools, download scripts, or perform automatic updates.

### Explicit Git Operations

Git helper functions do not automatically stage, commit, push, pull, delete branches, or rewrite history unless a specific function is explicitly invoked for that purpose.

### Personal Configuration Is Separate

Personal customization belongs in `HETFSCustom.ps1`, not in the managed runtime modules.

### Repository Independence

The installed profile must not depend on the location of the Git repository.

### Small, Focused Modules

Each module has a specific responsibility. New functionality should be added to the appropriate module rather than expanding the core unnecessarily.

### Maintainable Over Clever

The project favors readable PowerShell, predictable behavior, and clear error handling over unnecessary abstraction.

---

## Documentation

| Document | Description |
|---|---|
| [Architecture](./docs/architecture.md) | Project structure and architectural responsibilities |
| [Tool Configuration](./docs/pwsh-config-tools.md) | External tools and their configuration |
| [Personal Customization](./docs/HETFScustom.md) | User-owned profile customization |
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

---

## Acknowledgments

This project builds on the PowerShell ecosystem and the work of developers who maintain the tools used in modern terminal environments.

Relevant projects include:

- [PowerShell](https://github.com/PowerShell/PowerShell)
- [PSReadLine](https://github.com/PowerShell/PSReadLine)
- [Starship](https://github.com/starship/starship)
- [zoxide](https://github.com/ajeetdsouza/zoxide)
- [Terminal-Icons](https://github.com/devblackops/Terminal-Icons)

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
