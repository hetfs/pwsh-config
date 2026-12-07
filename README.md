pwsh-config

<div align="center"><p align="center">
  <img
    src="assets/pwsh-config-banner.png"
    alt="pwsh-config HETFS LTD Edition"
    width="100%"
  />
</p>HETFS LTD Edition

A modular, developer-focused PowerShell profile for a consistent, reliable, and customizable shell experience across Windows, Linux, and macOS.

Minimum installation. Compose the rest.

""PowerShell" (https://img.shields.io/badge/PowerShell-7.0%2B-blue?logo=powershell&logoColor=white)" (https://learn.microsoft.com/powershell/)
""Windows" (https://img.shields.io/badge/Windows-supported-0078D4?logo=windows&logoColor=white)" (https://www.microsoft.com/windows)
""Linux" (https://img.shields.io/badge/Linux-supported-FCC624?logo=linux&logoColor=black)" (https://www.linux.org/)
""macOS" (https://img.shields.io/badge/macOS-supported-000000?logo=apple&logoColor=white)" (https://www.apple.com/macos/)
""License" (https://img.shields.io/badge/License-MIT-green.svg)" (LICENSE)

</div>---

Overview

"pwsh-config" is a modular PowerShell profile that enhances the default shell with developer utilities, productivity functions, Git integration, navigation helpers, command-line completions, and prompt customization.

The project follows a native-first, modular architecture. Each profile module has a focused responsibility, making the configuration easier to maintain, extend, and troubleshoot.

The repository and installed runtime have separate responsibilities:

- Repository: Contains source files, configuration, documentation, and installation scripts.
- Installed runtime: Contains the managed profile files loaded by PowerShell.
- Personal customization: Holds user-owned settings outside the managed runtime.

The installed profile does not depend on the location of the Git repository. You can move or rename your checkout without changing the runtime's installation path.

Features

- Modular profile: Focused PowerShell modules with a defined loading order.
- Cross-platform runtime: Shared profile functionality for Windows, Linux, and macOS.
- Platform extensions: Operating-system-specific functions and integrations.
- Developer productivity: Aliases, functions, navigation helpers, and command-line enhancements.
- Git integration: Practical Git shortcuts and helper functions.
- Prompt customization: Starship integration.
- Tool integration: Support for bat, eza, fzf, ripgrep, delta, zoxide, Docker, and Yazi.
- Personal customization: A separate "HETFSCustom.ps1" layer for user-owned settings.
- Startup diagnostics: Module-loading status, errors, and warnings.
- Managed deployment: Source validation, installation manifests, backups, and protection for user-owned configuration.

Profile startup does not automatically download or install external tools.

Platform Support

The shared profile runtime targets PowerShell 7.0 or newer on:

Platform| Runtime
Windows| Shared modules and Windows-specific extensions
Linux| Shared modules and Linux-specific extensions
macOS| Shared modules and macOS-specific extensions

Cross-platform runtime support does not mean every installation script, external dependency, or application integration supports all three operating systems.

For example, "setup.ps1" is Windows-oriented and uses WinGet. Platform-specific requirements and limitations are documented separately.

See the "cross-platform documentation" (docs/operations/cross-platform.md) for details.

Requirements

Requirement| Description
PowerShell| 7.0 or newer
Operating system| Windows, Linux, or macOS
Git| Required for manual repository cloning and updates
External tools| Optional, depending on the features you use

Some profile features depend on external command-line tools. Missing optional dependencies should not prevent unrelated profile modules from loading.

Install PowerShell using the "official installation guide" (https://learn.microsoft.com/powershell/scripting/install/installing-powershell).

Installation

The recommended manual installation method gives you control over the repository location and update process.

1. Clone the repository

git clone https://github.com/hetfs/pwsh-config.git
Set-Location ./pwsh-config

You can store the repository in any suitable directory.

2. Deploy the profile

pwsh ./setprofile.ps1

The installer deploys the managed runtime for the current PowerShell host.

The deployment process validates managed source files, tracks installed files through a SHA-256 manifest, and uses backups and verification during deployment. It also protects managed files that have been modified outside the installer.

3. Install optional dependencies

On Windows, run the setup script if you want to install the project's supported developer tools:

./setup.ps1

"setup.ps1" is Windows-oriented and uses WinGet. It is not required to deploy the shared profile runtime on Linux or macOS.

4. Restart PowerShell and verify

Open a new PowerShell session and run:

Get-ProfileStatus
Get-ProfileHelp

For additional installation and troubleshooting guidance, start with the "documentation index" (docs/README.md).

«Note: The online bootstrap is Windows-oriented. Review its current implementation and requirements before using it. Manual installation is the recommended starting point.»

Architecture

The project separates shared profile functionality from platform-specific behavior and personal customization.

pwsh-config/
├── profile/       # Shared PowerShell profile modules
├── profile.d/     # Platform-specific extensions
├── scripts/       # Tool installation and configuration scripts
├── starship/      # Starship configuration
├── yazi/          # Yazi configuration
├── duckdb/        # DuckDB configuration
├── docs/          # Project documentation
├── HETFSCustom.ps1
├── setprofile.ps1
├── setup.ps1
├── bootstrap.ps1
└── uninstall.ps1

Profile loading order

The profile follows a predictable loading sequence:

1. Core profile infrastructure.
2. Shared numbered modules.
3. The matching platform extension.
4. User-owned personal customization.

The loader tracks module-loading outcomes and reports errors and warnings. Optional module failures should not unnecessarily prevent unrelated modules from loading.

Configuration ownership

Component| Responsibility
Repository| Source configuration and project scripts
Installed runtime| Managed profile loaded by PowerShell
"profile/"| Shared profile functionality
"profile.d/"| Platform-specific functionality
"HETFSCustom.ps1"| User-owned personal customization
"scripts/"| Explicit installation and configuration operations

The installer manages the runtime without taking ownership of unrelated user files, modules, scripts, or personal customization.

For the complete design, see the "architecture overview" (docs/architecture/overview.md) and "repository layout" (docs/architecture/repository-layout.md).

Personal Customization

Personal settings belong outside the managed runtime.

The installed customization file is:

HETFSCustom.ps1

It is located alongside the installed runtime in the current user's PowerShell profile directory.

Use it for:

- Personal environment variables.
- Custom aliases and functions.
- Machine-specific settings.
- Optional module imports.
- Personal prompt preferences.
- Other user-owned shell behavior.

Example:

# Personal editor preference
$env:EDITOR = 'nvim'
$env:VISUAL = 'nvim'

# Personal alias
Set-Alias -Name 'nv' -Value 'nvim' -Scope Global -Force

# Personal function
function Get-MyProjects {
    Get-ChildItem -Path "$HOME/Projects" -Directory
}

The repository's root-level "HETFSCustom.ps1" is a reference configuration. It is not the same file as the user-owned customization file in the installed profile directory.

The installer does not manage or overwrite the installed personal customization file.

See the "personalization architecture" (docs/architecture/personalization.md) for ownership and loading details.

Tool Integrations

The repository includes configuration and installation scripts for supported command-line applications.

Examples include:

Tool| Purpose
bat| Syntax-highlighted file viewing
DuckDB| Analytical database
eza| Directory listing
fzf| Fuzzy finding
Git| Version control
ripgrep| Recursive text search
delta| Git diff presentation
Starship| Shell prompt
Yazi| Terminal file management
zoxide| Directory navigation

Tool installation and configuration are explicit operations. They are separate from profile startup.

Some integrations and installation scripts are platform-specific. Consult the relevant guide before running them.

See "Tooling Architecture" (docs/architecture/tooling.md) and the "tool guides" (docs/README.md).

Updating

If you installed from a Git checkout, update the repository and redeploy the managed runtime:

git pull --ff-only
pwsh ./setprofile.ps1

The installer checks managed-file ownership and protects modified files. Personal customization remains outside the managed runtime.

External tools and their configurations are updated separately.

See the "documentation index" (docs/README.md) for update procedures.

Uninstallation

Run the uninstaller from the repository:

pwsh ./uninstall.ps1

The uninstaller is designed to remove the managed profile loader when its contents match the expected generated loader.

It does not remove the entire PowerShell profile directory or automatically delete:

- Personal customization.
- User-installed PowerShell modules.
- User-installed PowerShell scripts.
- Existing profile backups.
- The Git repository.
- External developer tools.

Review the uninstallation behavior before removing an existing installation.

Contributing

Contributions, improvements, and bug reports are welcome.

Before contributing:

- Keep modules focused on a single responsibility.
- Follow the existing module naming and loading conventions.
- Use PowerShell 7-compatible syntax.
- Keep installation and update operations out of profile startup.
- Preserve the boundary between managed runtime files and personal configuration.
- Identify platform-specific behavior and dependencies.
- Update documentation when implementation behavior changes.

See "CONTRIBUTING.md" (CONTRIBUTING.md) and the "contributor documentation" (docs/README.md).

Acknowledgments

This project builds on the PowerShell ecosystem and the work of developers who maintain the tools used in modern terminal environments.

- "PowerShell" (https://github.com/PowerShell/PowerShell)
- "PSReadLine" (https://github.com/PowerShell/PSReadLine)
- "Starship" (https://github.com/starship/starship)
- "zoxide" (https://github.com/ajeetdsouza/zoxide)
- "Yazi" (https://github.com/sxyazi/yazi)
- "Terminal-Icons" (https://github.com/devblackops/Terminal-Icons)

Support

- "GitHub Issues" (https://github.com/hetfs/pwsh-config/issues)
- "Project Repository" (https://github.com/hetfs/pwsh-config)

---

<div align="center">Built for a productive, modular, and maintainable PowerShell experience.

</div>Star History

""Star History Chart" (https://api.star-history.com/svg?repos=hetfs/pwsh-config&type=date&legend=top-left)" (https://www.star-history.com/#hetfs/pwsh-config&type=date&legend=top-left)
