pwsh-config

<div align="center">
  <p>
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

Project status

"pwsh-config" is in active development.

The project has an established modular architecture, shared runtime structure, and managed deployment workflow. Some functionality and platform-specific integrations are still undergoing validation.

For current implementation status, outstanding work, and planned milestones, see:

- "Implementation tasks" (docs/planning/todo.md)
- "Project roadmap" (docs/planning/roadmap.md)
- "Implementation plan" (docs/planning/plan.md)

A documented feature should not be assumed to have passed runtime validation on every supported operating system.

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
- Git integration: Practical Git shortcuts and helper functions, including optional Lazygit and Delta routing.
- Prompt customization: Native PowerShell prompt by default, with optional Starship integration.
- Tool integrations: Support for bat, eza, fzf, ripgrep, delta, zoxide, Docker, Yazi, tre, tdf, and DuckDB.
- Personal customization: A separate "HETFSCustom.ps1" layer for user-owned settings.
- Startup diagnostics: Module-loading status, errors, and warnings.
- Managed deployment: Source validation, installation manifests, backups, and protection for user-owned configuration.

Profile startup does not automatically download, install, or update external tools.

Platform support

The shared profile runtime targets PowerShell 7.0 or newer on the following operating systems:

Platform| Runtime
Windows| Shared modules and Windows-specific extensions
Linux| Shared modules and Linux-specific extensions
macOS| Shared modules and macOS-specific extensions

Cross-platform runtime support does not mean every installation script, external dependency, or application integration supports all three operating systems.

For example, "setup.ps1" is Windows-oriented and uses WinGet. It is not a universal Linux or macOS dependency installer.

See the "cross-platform guide" (docs/guides/cross-platform.md) for platform requirements and limitations.

Requirements

Requirement| Description
PowerShell| 7.0 or newer
Operating system| Windows, Linux, or macOS
Git| Required for manual repository cloning and updates
External tools| Optional, depending on the features you use

Some profile features depend on external command-line tools. Missing optional dependencies should not prevent unrelated profile modules from loading.

Install PowerShell using the "official installation guide" (https://learn.microsoft.com/powershell/scripting/install/installing-powershell).

What works out of the box

After deploying the profile, the following functionality is available without installing additional external tools, subject to the capabilities of the host operating system:

- Native PowerShell prompt: Optional path display, exit-code indicator, and Git branch information. Configure its format through "$env:PWSH_CONFIG_NATIVE_PROMPT_FORMAT".
- PSReadLine: Editing mode, history, key bindings, and prediction.
- Git shortcuts: Commands such as "gst", "gbr", "glog", "gdiff", "gds", and "groot".
- Navigation helpers: General-purpose navigation and filesystem functions.
- Platform-specific utilities: "Remove-ToRecycleBin" on Windows, "Remove-ToTrash" where supported, "Get-Uptime", "Get-SystemInfo", "Clear-DnsCache", and "Start-AdminPowerShell".

Some commands depend on operating-system capabilities or external utilities. Their availability may vary by platform.

Optional tool integrations activate when their required executables are available on "PATH". Missing optional tools should not prevent unrelated profile functionality from loading.

Installation

The recommended manual installation method gives you control over the repository location and update process.

1. Clone the repository

git clone https://github.com/hetfs/pwsh-config.git
Set-Location ./pwsh-config

You can store the repository in any suitable directory.

2. Deploy the profile

pwsh ./setprofile.ps1

The deployment script installs the managed runtime for the current PowerShell host.

The deployment workflow validates managed source files, tracks installed files through a SHA-256 manifest, and uses backups and verification during deployment. It is also designed to protect managed files that have been modified outside the installer.

Review the deployment output before proceeding, particularly when an existing profile or managed destination is detected.

3. Install optional dependencies

On Windows, run the setup script if you want to install the project's supported developer tools:

./setup.ps1

"setup.ps1" is Windows-oriented and uses WinGet. It is not required to deploy the shared profile runtime on Linux or macOS.

Additional focused tool installers are available under "scripts/install-tools/". For example:

# Windows: tree viewer and editor-aliasing wrapper
./scripts/install-tools/tre-setup.ps1

# Windows: terminal PDF viewer
# Requires the documented Rust, MSVC, LLVM, and fontconfig dependencies.
./scripts/install-tools/tdf-setup.ps1

These are optional, tool-specific workflows. Review their requirements before running them.

4. Restart PowerShell and verify

Open a new PowerShell session and run:

Get-ProfileStatus
Get-ProfileHelp

These commands belong to the project's diagnostics and discovery interface. Their availability depends on the version deployed. If either command is unavailable, consult the "current TODO list" (docs/planning/todo.md) for implementation and validation status.

For additional installation and troubleshooting guidance, see the "documentation index" (docs/README.md).

«Note: The online bootstrap workflow is Windows-oriented. Review its current implementation and requirements before using it. Manual installation is the recommended starting point.»

Architecture

The project separates shared profile functionality from platform-specific behavior, personal customization, and external tool management.

Repository structure

pwsh-config/
├── profile/                 # Shared PowerShell profile modules
├── profile.d/               # Platform-specific extensions
├── scripts/
│   ├── config-tools/        # Tool configuration scripts
│   └── install-tools/       # Tool installation scripts
├── starship/                # Starship configuration
├── yazi/                    # Yazi configuration
├── duckdb/                  # DuckDB configuration
├── docs/                    # Project documentation
├── assets/                  # Images and static assets
├── HETFSCustom.ps1          # Reference personal customization
├── Microsoft.PowerShell_profile.ps1
├── setprofile.ps1           # Managed runtime deployment
├── setup.ps1                # Windows dependency installation
├── bootstrap.ps1            # Optional online bootstrap
├── uninstall.ps1            # Managed loader removal
├── CONTRIBUTING.md
├── LICENSE
├── README.md
├── cliff.toml
└── .editorconfig

This is a simplified view. See the "repository layout" (docs/architecture/repository-layout.md) for the complete structure, including individual profile modules, platform extensions, and tool scripts.

Profile loading order

The profile follows a predictable loading sequence:

1. Core profile infrastructure: "00-core.ps1".
2. Shared numbered modules: "01-environment.ps1" through "17-help.ps1".
3. The matching platform extension:
   - "profile.d/windows.ps1"
   - "profile.d/linux.ps1"
   - "profile.d/macos.ps1"
4. User-owned personal customization: "HETFSCustom.ps1".

The loader tracks module-loading outcomes and reports errors and warnings. Optional module failures should not unnecessarily prevent unrelated modules from loading.

Configuration ownership

Component| Responsibility
Repository| Source configuration and project scripts
Installed runtime| Managed profile loaded by PowerShell
"profile/"| Shared profile functionality
"profile.d/"| Platform-specific functionality
"HETFSCustom.ps1"| User-owned personal customization
"scripts/"| Explicit installation and configuration operations

The installer manages the project runtime without taking ownership of unrelated user files, modules, scripts, or personal customization.

For the complete design, see:

- "Architecture overview" (docs/architecture/overview.md)
- "Repository layout" (docs/architecture/repository-layout.md)
- "Profile runtime" (docs/architecture/profile-runtime.md)
- "Deployment architecture" (docs/architecture/deployment.md)

Personal customization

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

Tool integrations

The repository includes configuration and installation workflows for supported command-line applications.

Tools are organized by how they integrate with the profile.

Tools with a profile module

These tools have dedicated shared profile modules. Their integrations are optional and depend on the corresponding executable being available.

Tool| Purpose| Profile module
bat| Syntax-highlighted file viewing| "profile/12-bat.ps1"
Delta| Git diff presentation| "profile/14-delta.ps1"
eza| Directory listing| "profile/10-eza.ps1"
fzf| Fuzzy finding| "profile/15-fzf.ps1"
ripgrep| Recursive text search| "profile/13-ripgrep.ps1"
Starship| Shell prompt| "profile/09-prompt.ps1"
zoxide| Directory navigation| "profile/16-zoxide.ps1"

Tools integrated through an existing module

These tools are handled by an existing profile module rather than having a dedicated module of their own.

Tool| Integration| Profile module
Docker| Docker CLI wrappers and shortcuts| "profile/11-docker.ps1"
Git| Git shortcuts, with optional Lazygit and Delta routing| "profile/06-git.ps1"

Standalone tools and configuration workflows

Some tools are installed or configured through focused scripts rather than shared profile modules.

Tool| Purpose| Configuration or installation
DuckDB| Analytical database| "scripts/config-tools/duckdb-config.ps1"
tre| Tree viewer with editor-aliasing wrapper| "scripts/install-tools/tre-setup.ps1"
tdf| Terminal PDF viewer| "scripts/install-tools/tdf-setup.ps1"
Yazi| Terminal file manager| "scripts/config-tools/" and "scripts/install-tools/" workflows

Additional configuration scripts under "scripts/config-tools/" cover:

- bat
- DuckDB
- eza
- fzf
- Git
- PowerShell-native settings
- Starship
- tldr / tlrc
- Windows Terminal
- Yazi terminal integration
- yt-dlp
- zoxide

Tool installation and configuration are explicit operations. They are separate from profile startup.

Some integrations and installation scripts are platform-specific. Consult the relevant guide before running them.

See the "tooling architecture" (docs/architecture/tooling.md) and "tool guides" (docs/guides/tools/).

Updating

If you installed from a Git checkout, update the repository and redeploy the managed runtime:

git pull --ff-only
pwsh ./setprofile.ps1

The deployment script checks managed-file ownership and protects modified files according to its conflict-handling rules.

Personal customization remains outside the managed runtime. External tools and their configurations are updated separately.

See the "documentation index" (docs/README.md) for update procedures.

Uninstallation

Run the uninstaller from the repository:

pwsh ./uninstall.ps1

The uninstaller is designed to remove the managed profile loader when its contents match the expected managed version.

It does not remove the entire PowerShell profile directory or automatically delete:

- Personal customization.
- User-installed PowerShell modules.
- User-installed PowerShell scripts.
- Existing profile backups.
- The Git repository.
- External developer tools.

Review the uninstallation behavior and its handling of modified files before removing an existing installation.

See the "uninstallation guide" (docs/operations/uninstall.md) for details.

Contributing

Contributions, improvements, and bug reports are welcome.

Before contributing:

- Keep modules focused on a single responsibility.
- Follow existing module naming and loading conventions.
- Use PowerShell 7-compatible syntax.
- Keep installation and update operations out of profile startup.
- Preserve the boundary between managed runtime files and personal configuration.
- Identify platform-specific behavior and dependencies.
- Update documentation when implementation behavior changes.
- Validate changes before describing them as complete.

See "CONTRIBUTING.md" (CONTRIBUTING.md) and the "contributor documentation" (docs/contributing/).

Acknowledgments

This project builds on the PowerShell ecosystem and the work of developers who maintain the tools used in modern terminal environments.

- "PowerShell" (https://github.com/PowerShell/PowerShell)
- "PSReadLine" (https://github.com/PowerShell/PSReadLine)
- "Starship" (https://starship.rs/)
- "zoxide" (https://github.com/ajeetdsouza/zoxide)
- "Yazi" (https://github.com/sxyazi/yazi)
- "Terminal-Icons" (https://github.com/devblackops/Terminal-Icons)

Support

- "GitHub Issues" (https://github.com/hetfs/pwsh-config/issues)
- "Project Repository" (https://github.com/hetfs/pwsh-config)

Star History

""Star History Chart" (https://api.star-history.com/svg?repos=hetfs/pwsh-config&type=date&legend=top-left)" (https://star-history.com/#hetfs/pwsh-config&type=date)

---

<div align="center">Built for a productive, modular, and maintainable PowerShell experience.

</div>
