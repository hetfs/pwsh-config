Yazi Integration Guide

1. Overview

"Yazi" (https://yazi-rs.github.io/) is a terminal-based file manager focused on fast navigation, file operations, previews, and extensibility.

The "pwsh-config" repository maintains Yazi configuration and PowerShell integration as separate components.

The integration provides:

- Repository-managed Yazi configuration files.
- Default and alternate configuration directories.
- Plugin and flavor installation workflows.
- A PowerShell "y" function for launching Yazi.
- Automatic return to the directory selected inside Yazi.
- Windows-specific MIME-type detection support through "YAZI_FILE_ONE".

Yazi is an external application. The PowerShell profile does not install its executable during startup.

2. Configuration ownership

The repository separates Yazi configuration from the active configuration directory.

Component| Location| Responsibility
Source configuration| "yazi/"| Repository-managed Yazi settings
Active default configuration| "%USERPROFILE%\.config\yazi"| Standard configuration
Active alternate configuration| "%USERPROFILE%\.config\yazi-alt"| Project-managed alternate configuration
Plugin installation| Active configuration's "plugins/" directory| Yazi plugins
Flavor installation| Active configuration's "flavors/" directory| Yazi themes
Package manifest| Active configuration's "package.toml"| Yazi package definitions
PowerShell integration| "HETFSCustom.ps1" or "Microsoft.PowerShell_profile.ps1"| Configuration selection and shell navigation

The repository's "yazi/" directory is the source configuration. It should not be confused with the active configuration directory used by the Yazi executable.

3. Repository configuration files

The repository currently maintains these Yazi configuration files:

yazi/
├── cspell.json
├── init.lua
├── keymap.toml
├── theme.toml
└── yazi.toml

File| Responsibility
"yazi.toml"| General settings, file fetchers, previewers, and preloaders
"keymap.toml"| Keyboard shortcuts and plugin actions
"init.lua"| Plugin initialization and custom Lua behavior
"theme.toml"| Theme configuration
"cspell.json"| Spell-checking configuration

Keep each concern in its corresponding file.

- General application settings belong in "yazi.toml".
- Keyboard shortcuts belong in "keymap.toml".
- Plugin setup and Lua extensions belong in "init.lua".
- Theme settings belong in "theme.toml".

Do not place PowerShell functions or environment-variable setup in Yazi's Lua or TOML configuration.

4. Configuration variants

The PowerShell integration supports two configuration variants.

Variant| Directory| Purpose
"default"| "%USERPROFILE%\.config\yazi"| Standard Yazi configuration
"alternate"| "%USERPROFILE%\.config\yazi-alt"| Separate project-managed configuration

The active directory is selected through "YAZI_CONFIG_HOME".

For example, select the alternate configuration in the current PowerShell session:

$env:YAZI_CONFIG_HOME = Join-Path $HOME '.config\yazi-alt'

Select the default configuration:

$env:YAZI_CONFIG_HOME = Join-Path $HOME '.config\yazi'

The integration scripts support the values "default" and "alternate".

The alternate configuration keeps its package manifest, plugins, and flavors separate from the standard configuration.

5. Installation boundaries

Yazi installation is separate from PowerShell profile deployment.

The repository contains dedicated installation scripts:

Script| Responsibility
"scripts/install-tools/yazi-dependencies-instal.ps1"| Installs Yazi and optional dependencies through WinGet, then invokes the DuckDB CLI installer
"scripts/install-tools/yazi-alt-install.ps1"| Prepares the alternate configuration and installs packages, plugins, and a flavor
"scripts/install-tools/yazi-plugins-install.ps1"| Dedicated plugin installation workflow

These scripts are Windows-oriented and require PowerShell 7 or later. The dependency installer requires WinGet. The alternate installer requires Yazi's "ya" CLI and Git.

The main "setup.ps1" also includes Yazi in its Windows WinGet package inventory. It attempts to configure "YAZI_FILE_ONE" using the "file.exe" executable supplied by Git for Windows.

5.1 Important: alternate installation is destructive

The alternate installation script performs a clean package installation.

It removes the existing alternate configuration's:

- "plugins/" directory.
- "flavors/" directory.
- "package.toml" file.

It does not create a backup of those items before removal.

Review and back up any existing alternate configuration before running the script.

Do not assume that running the installer is a non-destructive update.

5.2 External dependencies

Yazi plugins can require additional command-line tools.

Examples in the repository's configuration include:

Dependency| Purpose
Git| Git status and repository integration
fzf| Fuzzy search workflows
ripgrep| File and content search
bat| Syntax-highlighted file previews
Neovim| Editor integration
DuckDB CLI| Structured-data preview and database inspection
ExifTool| File and media metadata
rclone| Remote storage workflows
Starship| Prompt integration

Install dependencies separately and ensure their executables are available through "PATH".

The presence of a plugin configuration does not mean its external executable is installed.

6. PowerShell terminal integration

The repository provides two integration scripts:

Script| Target| Purpose
"scripts/config-tools/yazi-terminal-integration.ps1"| "Microsoft.PowerShell_profile.ps1"| Adds or updates a managed integration section in the PowerShell profile
"scripts/config-tools/yazi-terminal-integration-HETFS.ps1"| "HETFSCustom.ps1"| Adds or updates the integration in the personal customization file

The second script is the preferred ownership boundary when using the "HETFSCustom.ps1" customization layer.

Both scripts support:

- "-Variant default"
- "-Variant alternate"
- "-WhatIf"
- "-Confirm"

The integration selects the configuration directory, sets "YAZI_CONFIG_HOME", and defines a PowerShell function named "y".

6.1 Configure the alternate variant

From the repository root:

.\scripts\config-tools\yazi-terminal-integration-HETFS.ps1 `
    -Variant alternate

To preview the changes:

.\scripts\config-tools\yazi-terminal-integration-HETFS.ps1 `
    -Variant alternate `
    -WhatIf

The script updates the managed Yazi integration section instead of appending duplicate sections.

It also persists the selected "YAZI_CONFIG_HOME" value at the current user's environment scope.

Restart PowerShell or reload the customization file to apply the updated integration.

6.2 Launch Yazi

After the integration is loaded:

y

The function:

1. Creates a temporary file.
2. Starts "yazi.exe" and passes the temporary file through "--cwd-file".
3. Waits for Yazi to exit.
4. Reads the directory returned by Yazi.
5. Validates that the directory exists.
6. Changes the PowerShell working directory when appropriate.
7. Removes the temporary file.

This allows PowerShell to continue in the directory selected inside Yazi.

The current implementation explicitly looks for "yazi.exe". Do not assume this shell function is portable to Linux or macOS without adapting and validating the executable lookup.

7. Windows MIME-type detection

Yazi uses file-type detection to select appropriate previews and operations.

The Windows setup workflow attempts to locate:

Git\usr\bin\file.exe

When the executable is available, the setup script configures "YAZI_FILE_ONE" for the current user and the active PowerShell process.

Check the current value:

$env:YAZI_FILE_ONE

Check whether the executable exists:

if ($env:YAZI_FILE_ONE) {
    Test-Path -LiteralPath $env:YAZI_FILE_ONE
}

This configuration is specific to the Windows setup workflow. Linux and macOS environments must use their own supported file-type detection dependencies.

8. Plugin configuration responsibilities

Yazi plugin behavior is divided between its configuration files.

Configuration location| Responsibility
"init.lua"| Initializes plugins that expose setup functions and custom Lua extensions
"keymap.toml"| Binds interactive plugin actions to keyboard shortcuts
"yazi.toml"| Configures fetchers, previewers, and preloaders
"package.toml"| Records packages managed by Yazi's package manager
"plugins/"| Contains installed plugin implementations
"flavors/"| Contains installed themes

A plugin may be configured in more than one place.

For example, a plugin can be initialized in "init.lua" and also require a fetcher rule in "yazi.toml".

A plugin that is only invoked by a keybinding may not need a "setup()" call.

Check the plugin's documentation before adding initialization or configuration entries.

9. Updating Yazi configuration

Treat source configuration changes and package installation as separate operations.

Recommended workflow:

1. Update the relevant file under "yazi/".
2. Review the corresponding active configuration file.
3. Validate the TOML or Lua syntax.
4. Confirm required plugins and external commands are installed.
5. Launch Yazi and test the affected behavior.
6. Keep the default and alternate configuration directories consistent only where that is intentional.

Do not run the clean alternate installer merely to apply a small configuration change. It removes the existing alternate plugin and flavor directories.

Keep personal configuration changes separate from repository-managed files when they should not be distributed to other users.

10. Cross-platform support

The Yazi application supports multiple operating systems, but the repository's current installation and shell integration scripts are Windows-oriented.

Component| Windows| Linux| macOS
Yazi application| Supported by Yazi| Supported by Yazi| Supported by Yazi
Repository TOML/Lua configuration| Shared source| Shared source, validate dependencies| Shared source, validate dependencies
WinGet installation scripts| Supported workflow| Not supported| Not supported
Alternate installer| Windows-oriented| Not currently supported| Not currently supported
PowerShell "y" integration| Uses "yazi.exe"| Requires adaptation| Requires adaptation
"YAZI_FILE_ONE" setup| Configured through Git for Windows| Configure separately| Configure separately

The shared PowerShell profile's cross-platform support does not make every external-tool installer or shell integration script cross-platform.

For Linux and macOS, install Yazi and its dependencies using the appropriate platform-specific method. Configure "YAZI_CONFIG_HOME" and adapt the shell integration to the executable and shell environment.

11. Troubleshooting

Yazi is not found

Check command discovery:

Get-Command yazi, ya -ErrorAction SilentlyContinue

If the commands are missing, install Yazi and ensure its executable directory is available through "PATH".

Yazi loads the wrong configuration

Inspect the active configuration path:

$env:YAZI_CONFIG_HOME

Inspect the persisted user-level value:

[Environment]::GetEnvironmentVariable(
    'YAZI_CONFIG_HOME',
    [EnvironmentVariableTarget]::User
)

Confirm that the selected path matches the intended configuration variant.

The "y" function is unavailable

Check whether the function exists:

Get-Command y -ErrorAction SilentlyContinue

If it is missing, confirm that the integration was installed into the expected profile file and that the file was loaded.

PowerShell does not change directory after Yazi exits

Check that:

- "yazi.exe" is available.
- Yazi exits normally.
- The installed Yazi version supports "--cwd-file".
- The temporary file contains a valid directory.
- The returned directory still exists.

Plugins are missing

Inspect the active configuration directory:

$env:YAZI_CONFIG_HOME

Check its package files:

Get-ChildItem -LiteralPath $env:YAZI_CONFIG_HOME -Force

Use Yazi's package commands to inspect or manage installed packages:

ya pkg --help

Do not run the clean alternate installer until you have backed up any plugin or flavor files that must be retained.

12. Related documentation

- "Yazi official documentation" (https://yazi-rs.github.io/docs/installation/)
- "Yazi package manager" (https://yazi-rs.github.io/docs/cli/)
- "PowerShell customization" (../customization.md)
- "Cross-platform support" (../cross-platform.md)
- "Tooling architecture" (../../architecture/tooling.md)
- "PowerShell terminal integration" (../../architecture/tooling.md)
- "Installation" (../../operations/install.md)
