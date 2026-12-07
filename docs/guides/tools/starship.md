Starship

Overview

"Starship" (https://starship.rs/) is an optional, cross-shell prompt engine that provides a customizable command prompt with information about the current directory, Git state, language runtimes, and other development tools.

In "pwsh-config", Starship is an optional prompt provider. The native PowerShell prompt remains the fallback when Starship is unavailable or disabled.

The integration separates three responsibilities:

- Runtime integration: "profile/09-prompt.ps1" controls prompt initialization and fallback behavior.
- Configuration: Starship reads its TOML configuration from the path selected through "STARSHIP_CONFIG" or its default configuration location.
- Installation and configuration management: dedicated scripts handle tool installation and optional user-level configuration.

Architecture

Runtime integration

The shared prompt module is:

profile/
└── 09-prompt.ps1

The module is responsible for:

- Reading the "PWSH_CONFIG_PROMPT" setting to determine the prompt mode.
- Checking whether the Starship executable is available.
- Resolving the Starship configuration path.
- Initializing Starship for the current PowerShell session.
- Falling back to the native PowerShell prompt when Starship cannot be initialized.
- Preventing duplicate initialization through the global "$PwshConfigStarshipInitialized" guard.

The runtime does not install Starship. It detects and initializes an existing installation.

Prompt selection

The "PWSH_CONFIG_PROMPT" environment variable controls prompt selection.

The supported modes are:

Mode| Behavior
"native"| Uses the native PowerShell prompt.
"starship"| Attempts to initialize Starship.

If Starship is selected but its executable is unavailable or initialization fails, the runtime uses the native prompt instead.

Set the mode for the current session:

$env:PWSH_CONFIG_PROMPT = 'starship'

To use the native prompt:

$env:PWSH_CONFIG_PROMPT = 'native'

These assignments affect only the current PowerShell process. Persistent configuration belongs in the user's environment or personal customization layer.

Configuration ownership

Starship configuration is stored separately from the PowerShell runtime.

The runtime recognizes "STARSHIP_CONFIG" and uses the configured file when available. It does not require Starship configuration to live inside the repository.

The documented default configuration path used by this project is:

~/.config/starship/starship.toml

On Windows, this resolves relative to the user's home directory.

The repository contains these Starship configuration files:

starship/
├── 01-starship.toml
├── 03-starship.toml
└── default-starship.toml

These files are configuration assets, not automatically selected runtime profiles. The runtime does not choose between them based on their filenames.

If you want to use one of these files, configure "STARSHIP_CONFIG" to point to the intended file or manage the configuration through the dedicated configuration script.

Environment variable

Starship supports "STARSHIP_CONFIG" to select a non-default TOML configuration file.

For the current PowerShell session:

$env:STARSHIP_CONFIG = Join-Path $HOME '.config/starship/starship.toml'

To inspect the active value:

$env:STARSHIP_CONFIG

The runtime does not persistently change the user's "STARSHIP_CONFIG" environment variable.

Installation boundaries

Windows

The repository's "setup.ps1" includes Starship in its Windows dependency installation workflow through WinGet.

The package identifier is:

Starship.Starship

This installation path is Windows-specific. It should not be treated as the universal installation mechanism for every supported operating system.

Linux and macOS

Install Starship using the installation method appropriate for the operating system and package manager.

Official installation instructions:

https://starship.rs/guide/#%F0%9F%9A%80-installation

The shared PowerShell runtime can initialize Starship on Windows, Linux, and macOS when the executable is installed and available through "PATH".

Runtime and installation are separate

Responsibility| Owner
Install Starship| OS package manager or installation script
Detect Starship| "profile/09-prompt.ps1"
Initialize the prompt| "profile/09-prompt.ps1"
Select the prompt mode| "PWSH_CONFIG_PROMPT"
Select the TOML configuration| "STARSHIP_CONFIG"
Manage user-level Starship configuration| "scripts/config-tools/starship-config.ps1"

Configuration management script

The repository provides:

scripts/config-tools/starship-config.ps1

This script manages user-level Starship configuration.

Its responsibilities include:

- Preparing the user's Starship configuration.
- Managing the "STARSHIP_CONFIG" environment variable.
- Supporting updates to an existing configuration through "-UpdateExisting".
- Backing up an existing configuration before an update.
- Optionally adding a managed initialization block to the PowerShell profile.
- Supporting "-SkipProfile", "-WhatIf", and "-Confirm".

The script is separate from the shared runtime loader. Running it is an explicit configuration-management operation, not a requirement for loading "pwsh-config".

Review its changes before running it against an existing PowerShell profile. In particular, avoid creating duplicate Starship initialization when "profile/09-prompt.ps1" already owns runtime initialization.

Startup behavior and ownership

Keep the following boundaries clear:

- "profile/09-prompt.ps1" owns Starship initialization during profile startup.
- "scripts/config-tools/starship-config.ps1" manages user-level Starship configuration and can modify the user's PowerShell profile.
- "HETFSCustom.ps1" is the appropriate place for personal prompt preferences that should remain outside the managed runtime.
- Starship TOML files define prompt appearance and module behavior. They do not replace the PowerShell runtime loader.

Do not add a second unconditional "Invoke-Expression (&starship init powershell)" block to the personal profile when the shared runtime already initializes Starship. Doing so can cause duplicate initialization and unclear ownership.

Troubleshooting

Starship is not active

Check whether the executable is available:

Get-Command starship -ErrorAction SilentlyContinue

Check the selected prompt mode:

$env:PWSH_CONFIG_PROMPT

If Starship is installed but unavailable to the current session, verify that its installation directory is included in "PATH".

Configuration changes are not applied

Inspect the selected configuration path:

$env:STARSHIP_CONFIG

Verify that the file exists:

Test-Path $env:STARSHIP_CONFIG

Ask Starship to print its effective configuration:

starship print-config

If "STARSHIP_CONFIG" is empty, Starship uses its default configuration location.

Prompt initialization fails

Check the runtime status:

Get-ProfileStatus

Confirm that "09-prompt.ps1" loaded successfully and that the Starship executable is available.

The runtime should fall back to the native PowerShell prompt when Starship cannot be initialized.

Inspect prompt rendering

Use Starship's built-in diagnostic command:

starship explain

This explains the prompt segments and reports the time taken to render them.

Cross-platform considerations

The Starship integration belongs to the shared PowerShell runtime. It is not restricted to Windows.

Platform| Runtime integration| Installation
Windows| Shared PowerShell module| WinGet through "setup.ps1", or another supported method
Linux| Shared PowerShell module| Distribution package manager or official installer
macOS| Shared PowerShell module| Homebrew or official installer

The executable must be available to the PowerShell process on each platform. Configuration paths and installation methods should follow the conventions of the host operating system.

References

- "Starship documentation" (https://starship.rs/)
- "Starship installation guide" (https://starship.rs/guide/#%F0%9F%9A%80-installation)
- "Starship configuration" (https://starship.rs/config/)
- "Starship PowerShell integration" (https://starship.rs/guide/#powershell)
- "PowerShell profile documentation" (https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_profiles)
- "pwsh-config repository" (https://github.com/hetfs/pwsh-config)
