# Tooling Architecture

## 1. Overview

`pwsh-config` provides a PowerShell environment that integrates with external command-line tools without making every tool a requirement for profile startup.

The project separates tooling into three responsibilities:

1. **Installation:** Acquiring external applications and dependencies.
2. **Runtime integration:** Detecting available executables and exposing PowerShell functions or initialization scripts.
3. **Tool configuration:** Applying application-specific settings and integration.

This separation keeps the core profile usable when optional tools are missing. The profile does not install applications or update persistent tool configuration during normal startup.

## 2. Tooling Boundaries

| Layer | Location | Responsibility |
|---|---|---|
| Shared runtime | `profile/` | Detects available tools and provides PowerShell integration. |
| Dependency setup | `setup.ps1` | Installs the supported Windows dependency set. |
| Tool installers | `scripts/install-tools/` | Provides focused installation workflows. |
| Tool configuration | `scripts/config-tools/` | Configures individual applications. |
| Application configuration | `starship/`, `yazi/`, `duckdb/` | Stores application-specific configuration. |

These layers have different ownership and lifecycle rules. Installing a tool does not automatically mean its configuration script has been executed.

## 3. Optional Dependency Model

External applications are optional unless a specific operation requires them.

The shared runtime uses command discovery, primarily through `Get-Command`, to determine whether an executable is available.

The core module provides:

```powershell
Test-ProfileCommand -Name 'git'
```

This helper checks whether an external application is available. It does not invoke the application or install it.

Individual modules decide how to behave when a dependency is unavailable. Depending on the integration, they may:

- Skip initialization.
- Register a helper that checks availability when invoked.
- Use an available alternative.
- Display a warning when the user requests an operation that requires the missing tool.

This allows the profile to load without requiring every external application.

## 4. Runtime Integrations

The shared profile modules provide integrations for the following tools.

| Tool | Runtime module | Integration |
|---|---|---|
| Git | `06-git.ps1` | Git helpers and command integration. |
| Starship | `09-prompt.ps1` | Prompt initialization when available. |
| eza | `10-eza.ps1` | Enhanced directory listing. |
| Docker | `11-docker.ps1` | Docker-related helpers. |
| bat | `12-bat.ps1` | Enhanced file viewing. |
| ripgrep | `13-ripgrep.ps1` | Text-search helpers. |
| Delta | `14-delta.ps1` | Optional Git pager integration. |
| fzf | `15-fzf.ps1` | Interactive fuzzy-selection helpers. |
| zoxide | `16-zoxide.ps1` | Directory navigation integration. |

The integrations are modular. Their availability and behavior depend on the corresponding executable and, where applicable, other dependencies.

### 4.1. Git

Git integration provides PowerShell-friendly commands and helpers around the Git executable.

Git remains an external dependency. The profile does not install Git or automatically modify persistent Git configuration.

The separate Git configuration script is responsible for applying project-specific Git settings.

### 4.2. Starship

Starship provides the shell prompt integration.

The prompt module checks for the Starship executable and initializes it when available. Starship is not required for the shared runtime to load.

The repository also contains Starship configuration files under `starship/`. Application configuration and runtime initialization remain separate responsibilities.

### 4.3. eza

eza provides enhanced directory-listing functionality.

The eza module integrates the executable into the PowerShell environment while preserving existing commands where possible.

The integration is optional. If eza is unavailable, the profile can continue loading without it.

### 4.4. Docker

The Docker module provides Docker-related PowerShell helpers.

The module does not install Docker Engine, Docker Desktop, or container runtimes. Those components have their own installation and lifecycle requirements.

### 4.5. bat

bat provides enhanced file viewing and syntax-highlighted output.

The bat module provides its PowerShell integration when the executable is available. It does not install bat or persistently change user environment variables.

### 4.6. ripgrep

ripgrep provides fast text-search functionality.

The profile exposes the `Search-Text` helper and forwards supported search options to the ripgrep executable.

The integration uses the external executable when available rather than installing it during profile startup.

### 4.7. Delta

Delta provides enhanced Git diff and pager output.

The Delta module provides explicit commands to enable and disable Delta as the Git pager for the current PowerShell session.

It checks for both Git and Delta before enabling the integration. It also preserves an existing non-Delta `GIT_PAGER` value unless the user explicitly uses `-Force`.

The module does not automatically modify persistent Git configuration or persistent environment variables.

### 4.8. fzf

fzf provides interactive fuzzy selection.

The profile exposes helpers for selecting items and finding files, directories, and other content. File discovery can use fd or ripgrep when available, with a PowerShell fallback for supported operations.

Interactive selection requires fzf and a suitable terminal environment.

### 4.9. zoxide

zoxide provides database-backed directory navigation.

The profile uses the official PowerShell initialization generated by:

```powershell
zoxide init powershell
```

The integration checks that zoxide is available and avoids replacing existing `z` or `zi` commands.

Additional helpers expose database operations, including adding, querying, listing, and removing directories.

## 5. Dependency Installation

The main dependency setup entry point is `setup.ps1`.

It is Windows-oriented and uses WinGet to install the configured developer tool packages. It also installs the `Terminal-Icons` PowerShell module for the current user.

The configured WinGet package set includes:

| Tool | WinGet package ID |
|---|---|
| gsudo | `gerardog.gsudo` |
| Git | `Git.Git` |
| Lazygit | `JesseDuffield.lazygit` |
| Wget2 | `GNU.Wget2` |
| cURL | `cURL.cURL` |
| GNU Tar | `GnuWin32.Tar` |
| UnZip | `GnuWin32.UnZip` |
| fzf | `junegunn.fzf` |
| bat | `sharkdp.bat` |
| fd | `sharkdp.fd` |
| ripgrep | `BurntSushi.ripgrep.MSVC` |
| Delta | `dandavison.delta` |
| eza | `eza-community.eza` |
| zoxide | `ajeetdsouza.zoxide` |
| Starship | `Starship.Starship` |

The setup script checks for installed packages before attempting installation. It records installation outcomes, verifies tool availability, refreshes the current process PATH after successful package installation, and supports `-WhatIf` and `-Confirm`.

Its prerequisites include:

- Windows.
- PowerShell 7.0 or later.
- WinGet.
- Internet connectivity when package downloads are required.

`setup.ps1` does not install Yazi or configure the `YAZI_FILE_ONE` environment variable. Yazi installation and its platform-specific dependencies are handled separately.

**Platform limitation:** `setup.ps1` is not a cross-platform dependency manager. Linux and macOS users must install the tools they want through package managers or installation methods appropriate to their platforms.

## 6. Focused Installation Scripts

The `scripts/install-tools/` directory contains focused installation workflows.

The current inventory includes:

- `bat-setup.ps1`
- `eza-setup.ps1`
- `fzf-setup.ps1`
- `nerd-fonts-install.ps1`
- `usvg-win-64-install.ps1`
- `yazi-alt-install.ps1`
- `yazi-dependencies-instal.ps1`

These scripts are separate from profile startup and the main deployment transaction.

Their platform requirements and side effects should be documented individually in the relevant tool guides. The existence of a script does not imply that it supports every operating system.

## 7. Tool Configuration Scripts

The `scripts/config-tools/` directory contains application-specific configuration workflows.

The current inventory includes:

- `bat-config.ps1`
- `duckdb-config.ps1`
- `eza-config.ps1`
- `fzf-config.ps1`
- `git-config.ps1`
- `PowerShell-native.ps1`
- `starship-config.ps1`
- `tldr-config.ps1`
- `win-terminal-cfg.ps1`
- `yazi-terminal-integration-HETFS.ps1`
- `yazi-terminal-integration.ps1`
- `yt-dlp-config.ps1`
- `zoxide-config.ps1`

These scripts are not automatically executed by the shared profile loader.

Some configuration scripts modify the current user's PowerShell profile or application settings. Review their behavior before running them, especially when the project already manages the current-host profile.

For example, the zoxide configuration script manages a marked block in `$PROFILE`. The shared runtime instead initializes zoxide from its own module. These are separate configuration paths and should not be applied blindly on top of each other.

## 8. Application Configuration

Application configuration is stored separately from the PowerShell runtime.

Current configuration locations include:

```text
starship/
├── 01-starship.toml
├── 03-starship.toml
└── default-starship.toml

yazi/
├── cspell.json
├── init.lua
├── keymap.toml
├── theme.toml
└── yazi.toml

duckdb/
└── .duckdbrc
```

These directories contain application-specific configuration, not PowerShell profile modules.

The presence of multiple configuration files does not establish an automatic selection or deployment mechanism. Refer to the relevant tool configuration script and guide to determine how a particular file is used.

## 9. Yazi Integration

Yazi is an external terminal file manager with its own configuration and runtime requirements.

The project separates Yazi-related responsibilities:

- Installation scripts handle supported installation workflows.
- Configuration files under `yazi/` define application behavior.
- Terminal integration scripts connect Yazi with the PowerShell environment.
- The shared PowerShell profile remains independent of Yazi availability.

The repository contains two terminal integration scripts with different customization targets:

| Script | Target |
|---|---|
| `yazi-terminal-integration.ps1` | `Microsoft.PowerShell_profile.ps1` |
| `yazi-terminal-integration-HETFS.ps1` | `HETFSCustom.ps1` |

Because the main profile deployment process manages the current-host loader, avoid running a separate integration script against that same profile without reviewing the existing content and ownership boundaries.

See the Yazi guides for detailed setup and usage instructions.

## 10. Environment and Configuration Scope

The project distinguishes process-level configuration from persistent configuration.

### Process-scoped settings

Shared runtime modules may change environment variables for the current PowerShell process. Child processes inherit these changes, but they do not automatically persist after the session ends.

Examples include:

- Adding existing user tool directories to the current process PATH.
- Selecting an available editor.
- Enabling Delta as the Git pager for the current session.

### Persistent settings

Installation and configuration scripts may change:

- User-level environment variables.
- PowerShell profile content.
- Git configuration.
- Application configuration files.

These operations are explicit and separate from normal profile startup.

Review the relevant script before applying persistent changes.

## 11. Cross-Platform Contract

The shared profile runtime targets Windows, Linux, and macOS. External tool availability is platform-dependent.

The runtime checks for executables instead of assuming that every supported platform has the same package manager, installation path, or application availability.

| Concern | Windows | Linux | macOS |
|---|---|---|---|
| Shared PowerShell runtime | Supported | Supported | Supported |
| External command discovery | Supported | Supported | Supported |
| Main `setup.ps1` | Supported | Not supported | Not supported |
| Tool installation | Windows-specific workflows | Platform-specific method required | Platform-specific method required |
| Application configuration | Depends on tool | Depends on tool | Depends on tool |

Cross-platform runtime support does not guarantee identical behavior from every external tool. Individual tool guides should identify platform-specific requirements and limitations.

## 12. Design Principles

The tooling architecture follows these principles:

- **Optional dependencies:** Missing tools should not prevent unrelated profile functionality from loading.
- **Explicit installation:** Profile startup must not install or update external applications.
- **Separation of concerns:** Installation, runtime integration, and application configuration remain distinct.
- **Command preservation:** Integrations should avoid replacing existing user commands without a clear reason.
- **Scoped changes:** Session-level changes should remain session-scoped unless a dedicated configuration operation is requested.
- **Platform awareness:** Tool installation and behavior must account for platform-specific requirements.
- **Independent lifecycle:** External tools can be installed, updated, configured, or removed independently of the profile runtime.

## 13. Related Documentation

- [Architecture overview](./overview.md)
- [Repository layout](./repository-layout.md)
- [Profile runtime](./profile-runtime.md)
- [Platform layer](./platform-layer.md)
- [Personalization](./personalization.md)
- [Deployment](./deployment.md)
- [Diagnostics](./diagnostics.md)
- [Cross-platform tool guide](../guides/tools/cross-platform.md)
- [Yazi guide](../guides/tools/yazi.md)
- [Yazi CLI guide](../guides/tools/yazi-cli.md)
- [Yazi terminal integration](../guides/tools/yazi-terminal.md)
- [Starship guide](../guides/tools/starship.md)

## 14. Implementation References

- [`setup.ps1`](https://github.com/hetfs/pwsh-config/blob/main/setup.ps1)
- [`profile/`](https://github.com/hetfs/pwsh-config/tree/main/profile)
- [`scripts/install-tools/`](https://github.com/hetfs/pwsh-config/tree/main/scripts/install-tools)
- [`scripts/config-tools/`](https://github.com/hetfs/pwsh-config/tree/main/scripts/config-tools)
- [`starship/`](https://github.com/hetfs/pwsh-config/tree/main/starship)
- [`yazi/`](https://github.com/hetfs/pwsh-config/tree/main/yazi)
