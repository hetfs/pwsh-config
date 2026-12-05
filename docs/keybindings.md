# PowerShell Profile Setup — Installed Tools

This document lists the developer tools and PowerShell module installed or configured by the Windows `setup.ps1` script in the current `pwsh-config` project.

The script installs **16 developer tools through WinGet** and the **Terminal-Icons** PowerShell module through the PowerShell Gallery. It also attempts to configure Yazi's Windows MIME-detection dependency when the required executable is available.

**Repository:** [hetfs/pwsh-config](https://github.com/hetfs/pwsh-config)

---

## 1. Developer Tools

The following developer tools are installed or verified by `setup.ps1`.

| Tool | Description | Installation Method | Project |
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

| Module | Description | Installation Method | Project |
|---|---|---|---|
| **Terminal-Icons** | PowerShell module that displays icons for files and directories in terminal listings. | PowerShell Gallery, current user | [PowerShell Gallery](https://www.powershellgallery.com/packages/Terminal-Icons/) |

Terminal-Icons is installed for the current user rather than system-wide.

---

## 3. Yazi Windows Configuration

Yazi uses `file.exe` for file-type and MIME detection on Windows.

The setup script attempts to locate the executable provided by Git for Windows:

```text
Git\usr\bin\file.exe
```

When the executable is found, the script configures the `YAZI_FILE_ONE` environment variable for:

- The current Windows user
- The active PowerShell process

This allows Yazi to use Git for Windows' `file.exe` for MIME-type detection without installing an additional package.

If the executable cannot be located, the script reports the configuration result rather than assuming the dependency is available.

---

## 4. Installation Behavior

The `setup.ps1` script follows these installation and verification practices:

- **Idempotent installation:** Checks WinGet package state and skips packages that are already installed.
- **WinGet installation:** Installs packages silently with package and source agreements accepted.
- **Executable verification:** Checks installed tools for their expected command-line executable.
- **PATH refresh:** Refreshes the current PowerShell process PATH after installation actions.
- **Terminal-Icons:** Installs the module for the current user through the PowerShell Gallery.
- **PowerShell Gallery:** Checks connectivity and registers the default PSGallery repository if it is missing.
- **Yazi configuration:** Attempts to configure `YAZI_FILE_ONE` using Git for Windows' `file.exe`.
- **Installation summary:** Reports installed, already-installed, failed, skipped, and previewed actions.
- **WhatIf and Confirm:** Supports PowerShell's `-WhatIf` and `-Confirm` parameters.

The script is intended to be safe to run repeatedly while reporting the outcome of each installation or configuration action.

---

## 5. Not Installed by This Script

The following items appeared in earlier tool inventories but are **not installed by the current `setup.ps1`**.

| Tool / Component | Status |
|---|---|
| **lf** | Not installed by this script. |
| **Neovim (`nvim`)** | Not installed by this script. |
| **Nerd Fonts — Hack** | Not installed by this script. |
| **Nerd Fonts — FiraCode** | Not installed by this script. |
| **Nerd Fonts — JetBrainsMono** | Not installed by this script. |

These tools and fonts must be installed separately if required by the user's environment.

---

## 6. Summary

The Windows `setup.ps1` script establishes the foundational developer-tool environment for `pwsh-config`.

It installs 16 developer tools through WinGet, installs Terminal-Icons through the PowerShell Gallery, and attempts to configure Yazi's Windows MIME-detection dependency.

Additional tools, fonts, and application-specific configurations are managed separately through the project's dedicated installation and configuration scripts.

---

**Project:** [hetfs/pwsh-config](https://github.com/hetfs/pwsh-config)

**Purpose:** A modular PowerShell profile focused on a clean, maintainable shell environment and practical developer-tool integration.
