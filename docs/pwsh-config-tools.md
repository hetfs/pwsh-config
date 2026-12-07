# PowerShell Profile Setup — Installed Tools

This document lists the developer tools and PowerShell module installed or configured by the Windows `setup.ps1` script in the current `pwsh-config` project.

The script manages **16 developer tools through WinGet** and installs the **Terminal-Icons** PowerShell module through the PowerShell Gallery. It also configures Yazi's Windows MIME-type detection dependency when the required executable is available.

**Repository:** [hetfs/pwsh-config](https://github.com/hetfs/pwsh-config)

---

## 1. Developer Tools

The following 16 developer tools are managed by `setup.ps1`.

| Tool | Description | Installation Method | URL |
|---|---|---|---|
| **gsudo** | Windows sudo-like utility for running commands with elevated privileges. | WinGet | [GitHub](https://github.com/gerardog/gsudo) |
| **Git** | Distributed version control system for tracking code changes. | WinGet | [Git](https://git-scm.com/) |
| **Lazygit** | Terminal-based interface for managing Git repositories. | WinGet | [GitHub](https://github.com/jesseduffield/lazygit) |
| **Wget2** | HTTP/HTTPS downloader for retrieving files from the web. | WinGet | [GitHub](https://github.com/rockdaboot/wget2) |
| **cURL** | Command-line tool for transferring data using URLs and various network protocols. | WinGet | [cURL](https://curl.se/) |
| **GNU Tar** | Utility for creating and extracting archive files. | WinGet | [GnuWin32](http://gnuwin32.sourceforge.net/packages/gtar.htm) |
| **UnZip** | Command-line utility for extracting ZIP archives. | WinGet | [GnuWin32](http://gnuwin32.sourceforge.net/packages/unzip.htm) |
| **fzf** | General-purpose command-line fuzzy finder for files, commands, and text. | WinGet | [GitHub](https://github.com/junegunn/fzf) |
| **bat** | Enhanced `cat` replacement with syntax highlighting and Git integration. | WinGet | [GitHub](https://github.com/sharkdp/bat) |
| **fd** | Fast, user-friendly alternative to the `find` command. | WinGet | [GitHub](https://github.com/sharkdp/fd) |
| **ripgrep (`rg`)** | Fast recursive text-search utility and alternative to `grep`. | WinGet | [GitHub](https://github.com/BurntSushi/ripgrep) |
| **delta** | Syntax-highlighting pager for Git diff output. | WinGet | [GitHub](https://github.com/dandavison/delta) |
| **eza** | Modern replacement for `ls` with additional listing features. | WinGet | [GitHub](https://github.com/eza-community/eza) |
| **Yazi** | Terminal file manager with efficient navigation and file operations. | WinGet | [Installation documentation](https://yazi-rs.github.io/docs/next/installation/) |
| **zoxide** | Smart directory-navigation utility that learns frequently used locations. | WinGet | [GitHub](https://github.com/ajeetdsouza/zoxide) |
| **Starship** | Fast, customizable, cross-shell prompt. | WinGet | [Starship](https://starship.rs/) |

---

## 2. PowerShell Module

The setup script installs the following PowerShell module for the current user.

| Module | Description | Installation Method | URL |
|---|---|---|---|
| **Terminal-Icons** | Displays icons for files and directories in terminal listings. | PowerShell Gallery, current user | [PowerShell Gallery](https://www.powershellgallery.com/packages/Terminal-Icons/) |

Terminal-Icons is installed separately from the WinGet package inventory.

---

## 3. Yazi Windows Configuration

Yazi uses `file.exe` for file-type detection on Windows.

The setup script attempts to locate the executable provided by Git for Windows:

```text
Git\usr\bin\file.exe
```

When the executable is found, the script configures the `YAZI_FILE_ONE` environment variable for the current Windows user and the active PowerShell process.

This enables Yazi's MIME-type detection without installing an additional package.

The configuration depends on Git for Windows providing the expected executable. If it cannot be located, the script reports the relevant configuration status.

---

## 4. Installation Behavior

The Windows `setup.ps1` script provides the following installation behavior.

| Feature | Behavior |
|---|---|
| **Idempotent installation** | Checks WinGet package state and skips packages that are already installed. |
| **WinGet packages** | Installs packages silently with package and source agreements accepted. |
| **Executable verification** | Checks installed tools for their expected command-line executable. |
| **PATH refresh** | Refreshes the current PowerShell process PATH after installation actions. |
| **Terminal-Icons** | Installs the module for the current user through the PowerShell Gallery. |
| **PowerShell Gallery** | Checks connectivity and registers the default PSGallery repository if it is missing. |
| **Yazi configuration** | Attempts to configure `YAZI_FILE_ONE` using Git for Windows' `file.exe`. |
| **Installation summary** | Reports installed, already-installed, failed, skipped, and previewed actions. |
| **WhatIf and Confirm** | Supports PowerShell's `-WhatIf` and `-Confirm` parameters. |

The script is designed to be safely rerun when the required tools are already installed.

---

## 5. Not Installed by This Script

The following tools and components appeared in earlier tool inventories but are **not installed by the current `setup.ps1`**.

| Tool / Component | Status |
|---|---|
| **lf** | Not installed by this script. |
| **Neovim (`nvim`)** | Not installed by this script. |
| **Nerd Fonts — Hack** | Not installed by this script. |
| **Nerd Fonts — FiraCode** | Not installed by this script. |
| **Nerd Fonts — JetBrainsMono** | Not installed by this script. |

These tools and fonts must be installed separately if required by the user's environment.

Other tools managed by dedicated project scripts should not be considered part of this setup script's installation inventory.

---

## 6. Related Configuration and Installation Scripts

The `pwsh-config` repository maintains separate scripts for configuring applications and installing additional tools.

```text
scripts/
├── config-tools/
│   ├── bat-config.ps1
│   ├── duckdb-config.ps1
│   ├── eza-config.ps1
│   ├── fzf-config.ps1
│   ├── git-config.ps1
│   ├── PowerShell-native.ps1
│   ├── starship-config.ps1
│   ├── tldr-config.ps1
│   ├── win-terminal-cfg.ps1
│   ├── yazi-terminal-integration-HETFS.ps1
│   ├── yazi-terminal-integration.ps1
│   ├── yt-dlp-config.ps1
│   └── zoxide-config.ps1
│
└── install-tools/
    ├── bat-setup.ps1
    ├── eza-setup.ps1
    ├── fzf-setup.ps1
    ├── nerd-fonts-install.ps1
    ├── usvg-win-64-install.ps1
    ├── yazi-alt-install.ps1
    ├── yazi-dependencies-instal.ps1
    └── yazi-plugins-install.ps1
```

These scripts are maintained independently from the main `setup.ps1` developer-tool installation.

- `config-tools/` contains application configuration and integration scripts.
- `install-tools/` contains dedicated tool installation and dependency setup scripts.

Their managed tools and components are not included in the 16-package WinGet inventory unless they are explicitly added to `setup.ps1`.

---

## 7. Maintenance

When updating this document:

1. Review the package declarations in `setup.ps1`.
2. Confirm the WinGet package count.
3. Verify executable checks and package installation behavior.
4. Review the Terminal-Icons installation logic.
5. Confirm the `YAZI_FILE_ONE` configuration behavior.
6. Update the list of tools explicitly excluded from the setup script.
7. Keep tools installed by dedicated scripts separate from this inventory.
8. Verify the related script paths against the repository before changing the directory listing.

The `setup.ps1` script remains the source of truth for the tools installed by the Windows setup workflow.

---

**Project:** [hetfs/pwsh-config](https://github.com/hetfs/pwsh-config)

**Purpose:** A modular PowerShell profile focused on a clean, maintainable shell environment and practical developer-tool integration.

