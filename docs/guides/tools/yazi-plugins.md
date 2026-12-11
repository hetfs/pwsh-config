# Yazi Plugins and Extensions

## 1. Overview

The `pwsh-config` repository extends [Yazi](https://yazi-rs.github.io/) through remote packages, local Lua plugins, flavors, and external tools.

These extensions provide additional functionality for:

- File operations and navigation.
- Git integration.
- Previewers and metadata inspection.
- Archive management.
- Media and structured-data previews.
- Tab and pane management.
- Remote storage workflows.
- Terminal and editor integration.

Yazi extensions are maintained separately from the PowerShell profile runtime. Their installation and configuration are managed through Yazi's package manager and the repository's dedicated PowerShell installation scripts.

This separation keeps Yazi-specific dependencies and configuration outside the PowerShell startup process.

## 2. Plugin architecture

The project uses three plugin-management approaches.

| Component | Management method | Active configuration location |
|---|---|---|
| Remote plugins | Yazi package manager (`ya pkg`) | `plugins/` |
| Local plugins | Repository PowerShell installation scripts | `plugins/` |
| Flavors | Yazi package manager (`ya pkg`) | `flavors/` |

Remote packages and flavors are declared and versioned through `package.toml`. Local plugins are installed or generated separately by PowerShell scripts.

These approaches are not interchangeable. Running `ya pkg install` restores packages declared in the manifest. It does not recreate local plugins maintained outside the package manager.

## 3. Configuration ownership

The repository maintains its Yazi source configuration under:

```text
yazi/
├── cspell.json
├── init.lua
├── keymap.toml
├── theme.toml
└── yazi.toml
```

These files are maintained in the Git repository. They are distinct from the active configuration files used by a running Yazi installation.

### 3.1 Active configuration directory

Yazi selects its configuration directory through the `YAZI_CONFIG_HOME` environment variable.

The repository supports the default and alternate configuration locations. The active directory must be checked before installing or modifying plugins.

Inspect the current value:

```powershell
$env:YAZI_CONFIG_HOME
```

A typical active configuration contains:

```text
yazi-config/
├── package.toml
├── init.lua
├── keymap.toml
├── theme.toml
├── yazi.toml
├── plugins/
└── flavors/
```

The exact contents depend on the installed packages, local plugins, and configuration files.

### 3.2 Configuration responsibilities

| Location | Responsibility |
|---|---|
| Repository `yazi/` | Source configuration maintained by `pwsh-config` |
| Active `package.toml` | Remote package declarations and revision information |
| Active `plugins/` | Installed remote and local plugins |
| Active `flavors/` | Installed Yazi flavors |
| Active configuration files | Runtime initialization, keybindings, theme, and application settings |

Do not assume that changing a repository source file automatically updates the corresponding file in the active configuration directory. Follow the appropriate deployment or installation workflow.

## 4. Remote packages

Remote plugins and flavors are managed through the `ya` CLI.

### 4.1 Install remote packages

Examples:

```powershell
ya pkg add yazi-rs/plugins:git
ya pkg add yazi-rs/plugins:full-border
ya pkg add yazi-rs/flavors:catppuccin-mocha
```

The package manager records remote package declarations and their resolved revisions in `package.toml`.

### 4.2 Inspect and restore packages

List managed packages:

```powershell
ya pkg list
```

Install packages declared in the active manifest:

```powershell
ya pkg install
```

Upgrade packages deliberately:

```powershell
ya pkg upgrade
```

Remove a specific package:

```powershell
ya pkg delete yazi-rs/plugins:git
```

Consult the official [Yazi CLI documentation](https://yazi-rs.github.io/docs/cli/) for the syntax supported by the installed version.

### 4.3 Package ownership

The repository's package and local plugin installation workflow is:

```text
scripts/install-tools/yazi-plugins-install.ps1
```

Its package definitions and installation logic are maintained inside the script. The active `package.toml` records the package manager's state.

For reproducible installations:

- Keep the intended package manifest under version control.
- Review changes to package revisions.
- Use `ya pkg` to manage remote package declarations.
- Avoid duplicating package inventories across documentation.
- Do not use an old package inventory as proof that a package is currently installed.

The installation script and active manifest have different responsibilities. The script defines the repository's installation workflow; the manifest records the remote package state for a particular configuration.

## 5. Local plugins

Local plugins are maintained separately from remote packages.

The current `yazi-plugins-install.ps1` workflow creates or downloads local plugin files, including:

| Plugin | Installation approach | Responsibility |
|---|---|---|
| `custom-shell.yazi` | Downloads Lua source | Custom shell integration |
| `folder-rules.yazi` | Generates Lua source | Directory-specific sorting |
| `duckdb.yazi` | Downloads Lua source | Structured-data integration |
| `glyphmark.yazi` | Downloads Lua source | Glyphmark integration |
| `smart-tab.yazi` | Generates Lua source | Creates a tab from the hovered directory |
| `smart-switch.yazi` | Generates Lua source | Creates and switches to a requested tab |
| `parent-arrow.yazi` | Generates Lua source | Parent-directory cursor navigation |

The installation script is the source of truth for the local plugins it currently creates.

This inventory may change as the installer evolves. Check the script before treating the table as a complete list.

### 5.1 Verify local plugin files

A plugin's presence in `keymap.toml` or `init.lua` does not prove that its files are installed.

Inspect the active plugin directory:

```powershell
$PluginDirectory = Join-Path $env:YAZI_CONFIG_HOME 'plugins'

Test-Path -LiteralPath $PluginDirectory

Get-ChildItem -LiteralPath $PluginDirectory -Directory
```

For an individual plugin, inspect its directory and expected Lua entry point.

## 6. Plugin initialization and configuration

Yazi configuration responsibilities are distributed across three primary files:

- `init.lua`
- `keymap.toml`
- `yazi.toml`

Each file has a separate role.

### 6.1 `init.lua`

The repository's `yazi/init.lua` initializes plugins that require setup or extend Yazi behavior.

Examples of configured integrations include:

- Git integration.
- Full-border.
- Starship.
- Custom shell.
- Folder rules.
- YAFG.
- DuckDB.

Not every plugin requires an initialization call. Some plugins are invoked directly through keybindings or configured as previewers, preloaders, or fetchers.

When plugin initialization changes, update the repository's `init.lua` and deploy the corresponding configuration through the appropriate workflow.

### 6.2 `keymap.toml`

The repository's `yazi/keymap.toml` defines keyboard shortcuts and plugin actions.

Configured examples include:

- Smart Enter.
- Smart tab creation.
- File compression.
- Permission changes.
- Git changed-file navigation.
- Pane management.
- Mount management.
- Rclone operations.
- DuckDB actions.

The keymap is the source of truth for the repository's configured shortcuts and plugin commands.

When plugin actions or shortcuts change, update `keymap.toml` and verify that the referenced plugin commands are available.

### 6.3 `yazi.toml`

The repository's `yazi/yazi.toml` configures Yazi behavior, including plugin previewers, preloaders, and fetchers.

Current integration examples include:

- Git fetcher.
- ExifTool executable metadata preview.
- Audio metadata preview.
- DuckDB structured-data preview.

A plugin configured in `yazi.toml` must also be installed and available in the active configuration.

When previewers, preloaders, or fetchers change, update `yazi.toml` and verify the associated plugin and external executable dependencies.

## 7. Flavors

The repository installs the Catppuccin Mocha flavor through Yazi's package manager.

Example:

```powershell
ya pkg add yazi-rs/flavors:catppuccin-mocha
```

The flavor is installed under the active configuration's `flavors/` directory.

Theme selection and appearance settings belong to Yazi's theme configuration, not to the PowerShell profile runtime.

The repository's flavor installation workflow is maintained in `yazi-plugins-install.ps1`.

## 8. External dependencies

Some plugins and integrations require external executables.

| Dependency | Integration |
|---|---|
| Git | Repository status and Git operations |
| ExifTool | File metadata inspection |
| rclone | Remote storage |
| DuckDB CLI | Structured-data querying |
| Neovim | YAFG editor workflow |
| Starship | Prompt integration |

Installing a Yazi plugin does not necessarily install its external dependency.

Check command availability independently:

```powershell
Get-Command git, exiftool, rclone, duckdb, nvim, starship `
    -ErrorAction SilentlyContinue
```

Install missing tools through their appropriate installation workflows.

Do not add external tool installation to the PowerShell profile startup process.

## 9. Installation and destructive operations

The repository's plugin installation script is:

```text
scripts/install-tools/yazi-plugins-install.ps1
```

<badge color="danger">Destructive installation</badge>

The current script performs a clean installation. Before installing packages, it removes the existing:

```text
plugins/
flavors/
package.toml
```

It then installs remote packages, a flavor, and the local plugins defined by the script.

### 9.1 Data-loss implications

Existing plugins, flavors, and package manifests are deleted without a backup by this script.

Manually maintained plugins that the script does not recreate will be lost.

The script does not currently provide a `-WhatIf` or `-Confirm` safety interface. Review its implementation and preserve any required files before running it.

Do not treat this script as a non-destructive update operation.

### 9.2 Configuration target

The script also sets and persists `YAZI_CONFIG_HOME`.

Its current implementation resolves the configuration directory to:

```text
%USERPROFILE%\.config\yazi
```

Do not assume it targets `yazi-alt` merely because older documentation describes it as an alternate-configuration installer.

Verify the target path before execution:

```powershell
$env:YAZI_CONFIG_HOME

[Environment]::GetEnvironmentVariable(
    'YAZI_CONFIG_HOME',
    [EnvironmentVariableTarget]::User
)
```

The first command inspects the current process value. The second inspects the persisted user-level value.

### 9.3 Before running the installer

Before executing the script:

1. Inspect its current implementation.
2. Confirm the target configuration directory.
3. Identify manually maintained plugins and flavors.
4. Preserve any required package manifest.
5. Back up files that the cleanup operation will remove.
6. Confirm that the intended remote packages and local plugins are defined by the installer.

Only run the clean installation when the target configuration can safely be replaced.

## 10. Verification

After installation, verify the active configuration directory:

```powershell
$env:YAZI_CONFIG_HOME
```

List installed packages:

```powershell
ya pkg list
```

Check the package manifest:

```powershell
Test-Path -LiteralPath (
    Join-Path $env:YAZI_CONFIG_HOME 'package.toml'
)
```

Inspect local plugins:

```powershell
Get-ChildItem -LiteralPath (
    Join-Path $env:YAZI_CONFIG_HOME 'plugins'
) -Directory
```

Inspect installed flavors:

```powershell
Get-ChildItem -LiteralPath (
    Join-Path $env:YAZI_CONFIG_HOME 'flavors'
) -Directory
```

Finally, launch Yazi and verify that its configured plugins, keybindings, previewers, preloaders, and fetchers work.

A successful package installation does not guarantee that every local plugin or external integration is functional.

## 11. Maintenance rules

When changing the plugin configuration:

1. Update remote package declarations through `ya pkg`.
2. Review the resulting `package.toml`.
3. Update local plugin installation logic when adding or removing generated plugins.
4. Update `init.lua` when plugin initialization changes.
5. Update `keymap.toml` when plugin actions or shortcuts change.
6. Update `yazi.toml` when previewers, preloaders, or fetchers change.
7. Verify external dependencies independently.
8. Test a clean installation only after preserving manually maintained files.
9. Keep documentation aligned with the actual installer and active package manifest.

Avoid duplicating package revisions and installed-package claims across documentation files.

The installation script defines the repository's installation behavior. The active manifest and configuration directory describe the state of a particular installation.

## 12. Related documentation

- [Yazi overview](./yazi.md)
- [Yazi CLI and package management](./yazi-cli.md)
- [Yazi terminal integration](./yazi-terminal.md)
- [Tooling architecture](../../architecture/tooling.md)
- [Yazi official documentation](https://yazi-rs.github.io/docs/)

## 13. Summary

The Yazi extension architecture combines remote packages, local Lua plugins, flavors, and external dependencies.

Use `ya pkg` to manage remote packages and flavors. Use the repository's PowerShell installation scripts to manage local plugins. Keep plugin initialization, keybindings, and preview configuration in their respective Yazi configuration files.

Always verify the active configuration directory and protect manually maintained plugins before running the clean-install workflow.
