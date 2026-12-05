# Yazi Plugins and Configuration

**Configuration:** `yazi-alt`
**Platform:** Windows
**Shell:** PowerShell 7+
**Plugin manager:** Yazi package manager (`ya pkg`)
**Configuration environment variable:** `YAZI_CONFIG_HOME`
**Theme:** Catppuccin Mocha

---

## 1. Overview

The `pwsh-config` repository maintains a modular PowerShell configuration with integrated command-line tools and an alternate Yazi configuration.

The Yazi configuration extends file management, navigation, file operations, metadata inspection, previews, Git integration, remote storage, and terminal workflows.

The repository maintains Yazi source configuration separately from the active configuration directory.

### Configuration directory

The active Yazi configuration directory is determined by:

```powershell
$env:YAZI_CONFIG_HOME
```

The alternate configuration defaults to:

```text
%USERPROFILE%\.config\yazi-alt
```

The installation scripts use the existing `YAZI_CONFIG_HOME` value when it is set. Otherwise, they use the alternate configuration directory.

The environment variable is configured for the current PowerShell process and persisted for future sessions by the installation script.

### Repository source

The repository's Yazi configuration is maintained under:

```text
yazi/
```

The active configuration is deployed separately to the directory resolved through `YAZI_CONFIG_HOME`.

---

## 2. Repository structure

The following tree reflects the current repository layout.

```text
pwsh-config/
│
├── .editorconfig
├── bootstrap.ps1
├── cliff.toml
├── CONTRIBUTING.md
├── HETFSCustom.ps1
├── LICENSE
├── Microsoft.PowerShell_profile.ps1
├── README.md
├── setprofile.ps1
├── setup.ps1
├── uninstall.ps1
│
├── assets/
│   └── pwsh-config-banner.png
│
├── docs/
│   ├── architecture.md
│   ├── HETFScustom.md
│   ├── keybindings.md
│   ├── pwsh-config-tools.md
│   ├── roadmap.md
│   ├── TODO.md
│   ├── Yazi-CLI-package-management.md
│   └── yazi-plugins.md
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
│   └── 11-help.ps1
│
├── scripts/
│   ├── config-tools/
│   │   ├── bat-config.ps1
│   │   ├── duckdb-config.ps1
│   │   ├── eza-config.ps1
│   │   ├── fzf-config.ps1
│   │   ├── git-config.ps1
│   │   ├── starship-config.ps1
│   │   ├── tldr-config.ps1
│   │   ├── win-terminal-cfg.ps1
│   │   ├── yt-dlp-config.ps1
│   │   └── zoxide-config.ps1
│   │
│   └── install-tools/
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
```

### Profile module responsibilities

| Module | Responsibility |
|---|---|
| `00-core.ps1` | Core profile infrastructure |
| `01-environment.ps1` | Environment variables and environment setup |
| `02-editor.ps1` | Default editor configuration |
| `03-aliases.ps1` | Command aliases |
| `04-functions.ps1` | Custom PowerShell functions |
| `05-navigation.ps1` | Directory and navigation utilities |
| `06-git.ps1` | Git integration |
| `07-psreadline.ps1` | PSReadLine configuration |
| `08-completions.ps1` | Shell completions |
| `09-prompt.ps1` | Prompt configuration |
| `10-docker.ps1` | Docker-related functionality |
| `11-help.ps1` | Help and documentation utilities |

The numbered profile modules define the intended loading order.

### Script directories

| Directory | Responsibility |
|---|---|
| `scripts/config-tools/` | Configuration deployment for command-line tools |
| `scripts/install-tools/` | Installation scripts for external tools and Yazi |

The Yazi installation scripts are maintained separately from the Yazi source configuration.

---

## 3. Yazi configuration files

| File | Responsibility |
|---|---|
| `yazi.toml` | General configuration, plugin fetchers, previewers, and preloaders |
| `keymap.toml` | Keyboard shortcuts and plugin actions |
| `init.lua` | Plugin initialization and custom behavior |
| `theme.toml` | Theme configuration |
| `cspell.json` | Spell-checking configuration |

The package manifest, `package.toml`, is generated or maintained in the active Yazi configuration directory.

The repository's Yazi source directory does not currently include `package.toml` in the supplied inventory.

### Active configuration directories

The default Yazi configuration typically uses:

```text
%USERPROFILE%\.config\yazi
```

The alternate configuration uses:

```text
%USERPROFILE%\.config\yazi-alt
```

The alternate configuration is selected through:

```powershell
$env:YAZI_CONFIG_HOME
```

The standard and alternate configurations should be treated as separate configuration environments.

---

## 4. Remote plugin packages

The recorded remote package inventory contains **29 plugins** installed through Yazi's package manager.

The package revisions below are the revisions supplied by the current inventory.

### 4.1 Core and interface

| Package | Revision | Purpose |
|---|---|---|
| `Rolv-Apneseth/starship` | `ea92cf4` | Starship integration |
| `yazi-rs/plugins:full-border` | `97fc4fe` | Pane borders |
| `yazi-rs/plugins:types` | `97fc4fe` | File-type related functionality |
| `yazi-rs/plugins:zoom` | `97fc4fe` | Preview zoom |
| `barbanevosa/linemode-plus` | `4d0d034` | Extended line-mode information |
| `drekunia/detailed` | `f73e72d` | Detailed file information |

### 4.2 File operations

| Package | Revision | Purpose |
|---|---|---|
| `yazi-rs/plugins:chmod` | `97fc4fe` | File permission changes |
| `yazi-rs/plugins:compress` | `97fc4fe` | File and directory compression |
| `yazi-rs/plugins:diff` | `97fc4fe` | File comparison |
| `yazi-rs/plugins:smart-paste` | `97fc4fe` | Enhanced paste behavior |
| `goon/omni-trash` | `3c2a992` | System trash integration |
| `TKperson/yazip` | `2aca650` | Archive-related functionality |
| `yazi-rs/plugins:piper` | `97fc4fe` | External command preview workflows |
| `shafayetejaman/sduf` | `f43ba4a` | Disk usage functionality |

### 4.3 Navigation and interaction

| Package | Revision | Purpose |
|---|---|---|
| `yazi-rs/plugins:smart-enter` | `97fc4fe` | Enhanced Enter behavior |
| `yazi-rs/plugins:smart-filter` | `97fc4fe` | Enhanced filtering |
| `yazi-rs/plugins:mount` | `97fc4fe` | Filesystem mounting actions |
| `yazi-rs/plugins:toggle-pane` | `97fc4fe` | Pane visibility and switching |
| `ownself/search-leave` | `15242dc` | Exit search mode |
| `ourongxing/fast-enter` | `9fe77d8` | Fast navigation behavior |
| `XYenon/clipboard` | `4b4b6c5` | Clipboard integration |
| `XYenon/yafg` | `1202b2c` | YAFG editor integration |
| `XYenon/yafg` is installed as a remote package and should not be confused with a standalone local plugin directory. |

### 4.4 Git and repository integration

| Package | Revision | Purpose |
|---|---|---|
| `yazi-rs/plugins:git` | `97fc4fe` | Git-related information and actions |
| `yazi-rs/plugins:vcs-files` | `97fc4fe` | Version-control file navigation |
| `ShikherVerma/yazi-plugins:vscode-git-colors` | `88bccaf` | Git-related file coloring |

### 4.5 Metadata and media

| Package | Revision | Purpose |
|---|---|---|
| `AleMenon/exiftool` | `4c35573` | ExifTool metadata integration |
| `Sonico98/exifaudio` | `4506f9d` | Audio metadata functionality |
| `XYenon/yafg` | `1202b2c` | File opening through the configured editor |
| `XYenon/clipboard` | `4b4b6c5` | Clipboard-related file operations |
| `XYenon/yafg` | `1202b2c` | YAFG editor workflow |

### 4.6 Remote storage and additional tools

| Package | Revision | Purpose |
|---|---|---|
| `yazi-rs/plugins:rclone` | `97fc4fe` | rclone-related remote storage operations |
| `yazi-rs/plugins:smart-filter` | `97fc4fe` | Smart filtering |
| `XYenon/yafg` | `1202b2c` | Editor integration |

The package inventory should be reconciled against the active `package.toml` and `ya pkg list` output before treating it as a verified installed-package report.

---

## 5. Flavor

The recorded flavor inventory contains one theme.

| Flavor | Revision | Purpose |
|---|---|---|
| `yazi-rs/flavors:catppuccin-mocha` | `38c08d8` | Catppuccin Mocha theme |

The flavor is installed through Yazi's package manager and stored in the active configuration's `flavors/` directory.

---

## 6. Custom local plugins

The configuration also uses local plugins that are downloaded, generated, or maintained outside the remote package list.

| Plugin | Installation method | Purpose |
|---|---|---|
| `custom-shell.yazi` | Downloaded by the installer | Custom shell integration |
| `folder-rules.yazi` | Generated by the installer | Directory-specific sorting behavior |
| `smart-tab.yazi` | Generated by the installer | Creates a tab from the hovered directory |
| `smart-switch.yazi` | Generated by the installer | Creates and switches to a requested tab |
| `parent-arrow.yazi` | Generated by the installer | Custom parent-directory navigation |
| `duckdb.yazi` | Downloaded by the installer | DuckDB structured-data preview integration |

These plugins are separate from the packages installed through `ya pkg`.

### 6.1 `custom-shell.yazi`

Source:

```text
https://raw.githubusercontent.com/AnirudhG07/custom-shell.yazi/main/main.lua
```

Installation location:

```text
plugins/custom-shell.yazi/main.lua
```

The plugin is initialized in `init.lua` and configured for the custom shell workflow.

### 6.2 `folder-rules.yazi`

The plugin applies custom sorting rules:

- The `Downloads` directory is sorted by modification time, newest first.
- Other directories use natural sorting.
- Directories are placed before files.

### 6.3 `smart-tab.yazi`

Creates a new tab using the hovered directory when the hovered item is a directory.

If the hovered item is not a directory, it uses the current directory.

### 6.4 `smart-switch.yazi`

Creates the tabs needed to reach a requested tab index and then switches to that tab.

### 6.5 `parent-arrow.yazi`

Provides custom parent-directory navigation through the configured arrow-key behavior.

### 6.6 `duckdb.yazi`

Source:

```text
https://raw.githubusercontent.com/wylie102/duckdb.yazi/main/main.lua
```

Installation location:

```text
plugins/duckdb.yazi/main.lua
```

The installer validates the downloaded Lua source before installation. Validation includes checking expected DuckDB plugin identifiers and confirming that the resulting file exists and is not empty.

This is a local plugin installation. It is not installed through `ya pkg`.

The DuckDB Yazi plugin and the DuckDB CLI are separate components.

---

## 7. Manually maintained plugins

The following plugin is not currently recreated by the clean-install script.

| Plugin | Installation method | Purpose |
|---|---|---|
| `confirm-quit.yazi` | Manually maintained | Custom quit-confirmation behavior |

### `confirm-quit.yazi`

The current clean-install script does not create or download this plugin.

If `keymap.toml` invokes it, the plugin directory and implementation must be provided separately.

Because the clean installer removes the existing `plugins/` directory, a manually installed copy will be deleted unless the installer is updated to recreate it.

Do not assume manually installed plugins survive a clean installation.

---

## 8. Plugin initialization

The following plugins are referenced by the documented `init.lua` configuration:

| Plugin | Initialization responsibility |
|---|---|
| `smart-enter` | Enhanced Enter behavior |
| `git` | Git integration and display order |
| `full-border` | Pane borders |
| `starship` | Starship integration |
| `custom-shell` | Custom shell behavior |
| `session` | Session behavior |
| `folder-rules` | Custom directory sorting |
| `yafg` | Editor integration |
| `duckdb` | Structured-data preview behavior |

Plugins that only provide actions do not necessarily require a setup call in `init.lua`. They can be invoked directly from `keymap.toml`.

A plugin referenced in `init.lua` should be checked against the installed package or local plugin files before relying on it.

### Session plugin verification

`session` is referenced in `init.lua`, but it is not included in the supplied remote package inventory or the local plugin inventory.

Its source and availability should be verified before treating it as an installed plugin.

---

## 9. Plugin keybindings

Plugin shortcuts are defined in:

```text
yazi/keymap.toml
```

The custom keymap includes bindings for:

- Custom shell commands and shell history
- Compression
- Smart paste
- Permission changes
- File comparison
- Archive operations
- Trash operations
- Metadata inspection
- Smart Enter
- Custom tab creation and switching
- Git repository navigation
- Version-control file navigation
- Pane toggling
- Parent-directory navigation
- YAFG editor integration
- Search exit
- Mount and rclone actions
- Preview zoom
- DuckDB actions
- Quit confirmation

The keymap is the authoritative source for exact key sequences and plugin command arguments.

A keybinding should be considered functional only when the corresponding plugin is installed and Yazi successfully loads it.

---

## 10. Preview and metadata integrations

Some plugins are configured through `yazi.toml` rather than through keybindings.

### 10.1 Piper

`piper` is used for external command-based preview workflows.

Its rules belong in the plugin previewer configuration in `yazi.toml`.

### 10.2 ExifTool

`exiftool` is used to inspect metadata for supported file types.

It is configured as a preview integration rather than only as a standalone keyboard action.

The external ExifTool executable must be installed and available in `PATH`.

### 10.3 DuckDB

The DuckDB Yazi plugin supports structured-data preview workflows, including formats such as:

- CSV
- TSV
- JSON
- Parquet
- Text
- Excel workbooks
- Database files

The DuckDB CLI and the Yazi DuckDB plugin are separate components.

Installing the DuckDB CLI does not install the Yazi plugin. The plugin must be installed separately into:

```text
plugins/duckdb.yazi/main.lua
```

The combined installer downloads and installs the plugin source, but does not install the DuckDB CLI or deploy `.duckdbrc`.

The repository's DuckDB configuration is maintained separately at:

```text
duckdb/.duckdbrc
```

---

## 11. External dependencies

Some plugins rely on external programs being available in `PATH`.

| Dependency | Used for |
|---|---|
| Starship | Prompt integration |
| ExifTool | Metadata inspection |
| rclone | Remote storage operations |
| DuckDB CLI | Structured-data querying and preview |
| Neovim (`nvim`) | YAFG editor integration |
| Git | Repository status and Git actions |

External dependencies are managed separately from Yazi packages.

The Yazi plugin installer does not install these external programs unless explicitly implemented in the relevant installation script.

Configuration deployment scripts and dependency installation scripts are maintained under:

```text
scripts/config-tools/
scripts/install-tools/
```

---

## 12. Installation and maintenance

The Yazi installation workflow is maintained through the scripts under:

```text
scripts/install-tools/
```

The combined plugin installer performs the following operations, as documented by the current installation workflow:

1. Resolves the active Yazi configuration directory.
2. Uses the existing `YAZI_CONFIG_HOME` value or defaults to `%USERPROFILE%\.config\yazi-alt`.
3. Sets and persists `YAZI_CONFIG_HOME`.
4. Removes the existing package installation.
5. Installs the remote plugin packages.
6. Installs the Catppuccin Mocha flavor.
7. Downloads and installs `custom-shell.yazi`.
8. Creates the local Lua plugins handled by the installer.
9. Downloads and installs `duckdb.yazi`.
10. Runs `ya pkg list`.
11. Verifies the expected plugin files and directories.

The installer does not install the DuckDB CLI, deploy `.duckdbrc`, or recreate `confirm-quit.yazi`.

### 12.1 Clean-install behavior

A clean installation removes the existing:

```text
plugins/
flavors/
package.toml
```

It then recreates the package installation and installs the local plugins handled by the script.

Any plugin not included in the installer must be backed up or reinstalled separately.

### 12.2 Network handling

The installer temporarily configures Git to use HTTP/1.1 through process-scoped environment variables.

It also retries failed package installations with increasing delays.

The original Git environment values are restored after package installation. No global Git configuration change is required.

---

## 13. Known configuration checks

The following entries should be verified against the active package inventory and local plugin files.

| Plugin or integration | Verification |
|---|---|
| `session` | Referenced in `init.lua`; not present in the supplied package inventory |
| `duckdb.yazi` | Installed locally by the combined installer; verify source file and preview configuration |
| `confirm-quit.yazi` | Expected by the keymap, but not created by the current clean-install script |
| `custom-shell.yazi` | Downloaded by the installer; verify that the plugin loads correctly |
| `rclone` | Verify the installed plugin's current API and action names |
| `yafg` | Verify the package installation and editor command configuration |
| `exiftool` | Verify both the plugin and external executable |
| `smart-filter` | Verify the package and configured action names |
| `fast-enter` | Verify the package and configured action names |
| `linemode-plus` | Verify its configured line-mode integration |
| `detailed` | Verify its configured actions and display behavior |
| `sduf` | Verify its external dependencies and action configuration |
| `vscode-git-colors` | Verify its integration with the current Git status configuration |

A plugin should be considered available only when its package or local plugin files are present and Yazi loads it successfully.

---

## 14. Updating the plugin inventory

To update this document:

1. Review `package.toml` for remote packages and flavors.
2. Review `plugins/` for custom local plugins.
3. Review the installer for plugins downloaded or generated during installation.
4. Review `init.lua` for plugin setup calls.
5. Review `keymap.toml` for plugin actions and shortcuts.
6. Review `yazi.toml` for fetchers, previewers, and preloaders.
7. Review `duckdb/.duckdbrc` and the DuckDB configuration deployment script.
8. Verify external dependencies separately.
9. Run `ya pkg list` in the active Yazi configuration.
10. Verify that the installed plugins load successfully.

This document records the Yazi plugin architecture and installation inventory.

The configuration files and installer remain the source of truth for package declarations, exact commands, plugin revisions, and keybindings.
