Repository Layout

1. Overview

The "pwsh-config" repository separates PowerShell profile runtime, platform-specific configuration, personal customization, application configuration, lifecycle scripts, and documentation.

Each top-level directory has a defined responsibility. This structure keeps the interactive shell runtime independent from external application management and makes the project easier to maintain and extend.

This document describes the repository structure on the "main" branch. It should be updated whenever files or directories are added, removed, or renamed.

Repository: https://github.com/hetfs/pwsh-config

2. Repository Structure

The following tree reflects the current repository layout.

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

«Inventory note: The profile directory currently contains overlapping numeric prefixes. The tree preserves the actual filenames rather than assuming a corrected numbering scheme. Module ordering and naming should be documented separately from the repository inventory.»

3. Root-Level Files

Root-level files provide the project's entry points, lifecycle operations, configuration ownership, and repository metadata.

File| Responsibility
"README.md"| Project introduction, quick start, and primary navigation
"CONTRIBUTING.md"| Contribution guidelines
"LICENSE"| Project licensing
".editorconfig"| Editor and formatting conventions
"cliff.toml"| Automated changelog generation configuration
"bootstrap.ps1"| Initiates the bootstrap workflow
"setup.ps1"| Coordinates project setup and preparation
"setprofile.ps1"| Deploys the managed profile runtime and stable profile loader
"uninstall.ps1"| Removes managed profile integration
"Microsoft.PowerShell_profile.ps1"| Managed profile runtime entry point
"HETFSCustom.ps1"| Personal customization entry point

Lifecycle scripts should retain distinct responsibilities. Their implementation details belong in the deployment and operations documentation.

4. Profile Runtime

4.1 "profile/"

Contains shared native PowerShell profile modules.

These modules provide common shell functionality and are intended to be reused across supported operating systems.

Responsibilities include:

- Environment initialization.
- Editor configuration.
- Aliases and functions.
- Navigation and Git integration.
- Interactive input and completion.
- Prompt configuration.
- Optional CLI integrations.
- Help and diagnostics.

The numbered filenames indicate intended organization, but the actual loading sequence must be verified against the profile loader.

4.2 "profile.d/"

Contains operating-system-specific profile extensions.

File| Platform
"windows.ps1"| Windows
"linux.ps1"| Linux
"macOS.ps1"| macOS

Only the matching platform extension should be loaded for the current PowerShell session.

Shared functionality should remain in "profile/" rather than being duplicated across platform files.

5. Script Organization

The "scripts/" directory contains explicit workflows for installing and configuring external applications.

5.1 "scripts/config-tools/"

Contains scripts that configure external tools and applications.

Script| Responsibility
"bat-config.ps1"| bat configuration
"duckdb-config.ps1"| DuckDB configuration
"eza-config.ps1"| eza configuration
"fzf-config.ps1"| fzf configuration
"git-config.ps1"| Git configuration
"PowerShell-native.ps1"| Native PowerShell configuration
"starship-config.ps1"| Starship configuration
"tldr-config.ps1"| tldr / tlrc configuration
"win-terminal-cfg.ps1"| Windows Terminal configuration
"yazi-terminal-integration.ps1"| Yazi terminal integration
"yazi-terminal-integration-HETFS.ps1"| HETFS-specific Yazi terminal integration
"yt-dlp-config.ps1"| yt-dlp configuration
"zoxide-config.ps1"| zoxide configuration

These scripts should not be treated as profile modules. They perform explicit configuration operations outside normal shell startup.

5.2 "scripts/install-tools/"

Contains scripts that install or prepare external applications and dependencies.

Script| Responsibility
"bat-setup.ps1"| bat installation or preparation
"eza-setup.ps1"| eza installation or preparation
"fzf-setup.ps1"| fzf installation or preparation
"nerd-fonts-install.ps1"| Nerd Fonts installation
"usvg-win-64-install.ps1"| Windows x64 usvg installation
"yazi-alt-install.ps1"| Alternate Yazi environment installation
"yazi-dependencies-instal.ps1"| Yazi dependency preparation
"yazi-plugins-install.ps1"| Yazi plugin installation

Installation scripts should remain independent of normal profile initialization.

6. Application Configuration Directories

6.1 "starship/"

Contains Starship prompt configuration files.

File| Description
"default-starship.toml"| Default configuration
"01-starship.toml"| Additional configuration variant
"03-starship.toml"| Additional configuration variant

The actual configuration selection and deployment behavior are defined by "scripts/config-tools/starship-config.ps1".

The existence of multiple TOML files does not imply automatic merging or selection.

6.2 "yazi/"

Contains the repository's Yazi configuration source.

File| Responsibility
"init.lua"| Lua initialization
"keymap.toml"| Keybindings
"theme.toml"| Theme configuration
"yazi.toml"| Main Yazi configuration
"cspell.json"| Spell-check configuration

The repository currently contains these files at the root of "yazi/".

Nested "config/", "plugins/", and "flavors/" directories described in older documentation are not part of the current directory listing. Documentation must not present them as existing repository directories unless they are added later.

Yazi installation and terminal integration are handled by dedicated scripts.

6.3 "duckdb/"

Contains DuckDB startup configuration.

File| Responsibility
".duckdbrc"| DuckDB startup configuration

DuckDB configuration is maintained separately from the PowerShell profile runtime.

7. Documentation and Assets

7.1 "docs/"

Contains project architecture, usage, customization, tooling, and planning documentation.

The existing documents are:

File| Subject
"architecture.md"| Architecture and repository design
"HETFScustom.md"| Personal customization
"keybindings.md"| Keybinding reference
"pwsh-config-plan.md"| Project planning
"pwsh-config-tools.md"| External tools
"roadmap.md"| Project roadmap
"TODO.md"| Outstanding tasks
"Yazi-CLI-package-management.md"| Yazi CLI and package management
"yazi-plugins.md"| Yazi plugins
"yazi-terminal-integration.md"| Yazi terminal integration

The documentation refactor will reorganize these files into architecture, operations, guides, contributing, and planning sections.

The root "README.md" should remain the primary user entry point and link to detailed documentation.

7.2 "assets/"

Contains project resources used by the README and other documentation.

Current asset:

- "pwsh-config-banner.png"

Use repository-relative paths when referencing project assets.

8. Configuration Ownership

The repository separates configuration according to responsibility and ownership.

Area| Ownership
"profile/"| Project-managed shared runtime
"profile.d/"| Project-managed platform extensions
"HETFSCustom.ps1"| User customization
"starship/"| Project-maintained Starship source configuration
"yazi/"| Project-maintained Yazi source configuration
"duckdb/"| Project-maintained DuckDB source configuration
"scripts/"| Project-maintained installation and configuration workflows
Installed external application files| Depends on the deployment workflow and application

The repository source and installed application configuration are not necessarily the same location.

Documentation should identify which files are copied, generated, modified, or preserved by each installation workflow.

9. Repository Maintenance Rules

To keep the repository maintainable:

1. Keep shared profile functionality in "profile/".
2. Keep operating-system-specific behavior in "profile.d/".
3. Keep personal customization separate from managed runtime modules.
4. Keep external tool installation separate from profile startup.
5. Keep application configuration independent of PowerShell module loading.
6. Update this document when repository paths change.
7. Do not document planned directories as existing implementation.
8. Preserve the distinction between source configuration and deployed configuration.
9. Verify script behavior before documenting platform compatibility.
10. Keep documentation links relative where possible.

10. Related Architecture Documents

- "Architecture Overview" (overview.md)
- "Profile Runtime" (profile-runtime.md)
- "Platform Layer" (platform-layer.md)
- "Personalization" (personalization.md)
- "Deployment" (deployment.md)
- "Tooling" (tooling.md)
- "Diagnostics" (diagnostics.md)
