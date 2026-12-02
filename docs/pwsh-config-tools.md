# PowerShell Profile Setup  Installed Tools

This document lists the developer tools and PowerShell module installed or configured by the Windows `setup.ps1` script in the current `pwsh-config` project.

The script installs **16 developer tools through WinGet** and the **Terminal-Icons** PowerShell module through PowerShell Gallery. It also configures Yazi's Windows MIME-detection dependency.

Repository: [hetfs/pwsh-config](https://github.com/hetfs/pwsh-config)

## Developer Tools

| Tool | Description | Installation Method | URL |
|---|---|---|---|
| **gsudo** | Windows sudo-like elevation utility for running commands with elevated privileges. | WinGet | [GitHub](https://github.com/gerardog/gsudo) |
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
| **Yazi** | Terminal file manager with efficient navigation and file operations. | WinGet | [Official Documentation](https://yazi-rs.github.io/docs/next/installation/) |
| **zoxide** | Smart directory-navigation utility that learns frequently used locations. | WinGet | [GitHub](https://github.com/ajeetdsouza/zoxide) |
| **Starship** | Fast, customizable, cross-shell prompt. | WinGet | [Starship](https://starship.rs/) |

## PowerShell Module

| Module | Description | Installation Method | URL |
|---|---|---|---|
| **Terminal-Icons** | PowerShell module that displays icons for files and directories in terminal listings. | PowerShell Gallery, current user | [PowerShell Gallery](https://www.powershellgallery.com/packages/Terminal-Icons/) |

## Yazi Windows Configuration

Yazi uses `file.exe` for file-type detection on Windows.

The setup script attempts to locate the executable provided by Git for Windows:

```text
Git\usr\bin\file.exe
```

When found, the script configures the `YAZI_FILE_ONE` environment variable for the current Windows user and the active PowerShell process.

This configuration enables Yazi's MIME-type detection without installing an additional package.

## Installation Behavior

- **Idempotent installation:** The script checks WinGet package state and skips packages that are already installed.
- **WinGet packages:** Installed silently with package and source agreements accepted.
- **Executable verification:** Installed tools are checked for their expected command-line executable.
- **PATH refresh:** The current PowerShell process PATH is refreshed after installation actions.
- **Terminal-Icons:** Installed for the current user through PowerShell Gallery.
- **PowerShell Gallery:** The script checks connectivity and registers the default PSGallery repository if it is missing.
- **Yazi configuration:** The script attempts to configure `YAZI_FILE_ONE` using Git for Windows' `file.exe`.
- **Installation summary:** The script reports installed, already-installed, failed, skipped, and previewed actions.
- **WhatIf and Confirm:** The script supports PowerShell's `-WhatIf` and `-Confirm` parameters.

## Not Installed by This Script

The following items appeared in earlier tool inventories but are **not installed by the current `setup.ps1`**:

| Tool / Component | Status |
|---|---|
| **lf** | Not installed by this script. |
| **Neovim (`nvim`)** | Not installed by this script. |
| **Nerd Fonts — Hack** | Not installed by this script. |
| **Nerd Fonts — FiraCode** | Not installed by this script. |
| **Nerd Fonts — JetBrainsMono** | Not installed by this script. |

These tools and fonts must be installed separately if required by the user's environment.

---

**Project:** [hetfs/pwsh-config](https://github.com/hetfs/pwsh-config)
**Purpose:** A modular PowerShell profile focused on a clean, maintainable shell environment and practical developer-tool integration.
