# Yazi CLI and Package Management

## 1. Overview

Yazi provides a command-line utility named `ya`. It supports package management, plugin and flavor installation, and Data Distribution Service (DDS) operations.

The `ya pkg` subcommand manages remote plugins and flavors for the active Yazi configuration.

In `pwsh-config`, Yazi package management works alongside PowerShell installation scripts that manage additional local plugins. These are separate installation mechanisms and must be maintained independently.

This guide covers:

- Yazi CLI requirements and version compatibility.
- Configuration directory selection.
- Remote plugin and flavor management.
- The `package.toml` manifest.
- Repository-managed local plugins.
- PowerShell installation workflows.
- Restoration, troubleshooting, and maintenance.

### Requirements

| Requirement | Purpose |
|---|---|
| Yazi (`yazi`) | Terminal file manager |
| Yazi CLI (`ya`) | Package and DDS operations |
| Matching versions | `yazi` and `ya` must have exactly matching versions |
| Git | Required by workflows that retrieve packages from GitHub |
| Network access | Required to retrieve remote packages |
| PowerShell 7+ | Required for the repository's PowerShell installation scripts |

Yazi itself does not require PowerShell. PowerShell 7 or later is required only for the repository's installation workflows.

See the official [Yazi installation guide](https://yazi-rs.github.io/docs/installation/) for platform-specific installation requirements and optional dependencies.

## 2. Configuration directory

Yazi selects its configuration directory through the `YAZI_CONFIG_HOME` environment variable.

The repository uses an alternate configuration directory:

```text
%USERPROFILE%\.config\yazi-alt
```

This keeps the repository's alternate configuration separate from Yazi's default configuration directory.

### 2.1 Set the active configuration directory

Set `YAZI_CONFIG_HOME` before running package commands:

```powershell
$env:YAZI_CONFIG_HOME = Join-Path $HOME '.config\yazi-alt'
```

This assignment affects the current PowerShell process and child processes.

To persist the setting for the current Windows user:

```powershell
[Environment]::SetEnvironmentVariable(
    'YAZI_CONFIG_HOME',
    (Join-Path $HOME '.config\yazi-alt'),
    [EnvironmentVariableTarget]::User
)
```

The user-level setting applies to newly started processes. Existing processes retain their current environment values.

### 2.2 Verify the active directory

Inspect the current value:

```powershell
$env:YAZI_CONFIG_HOME
```

Check the resolved path:

```powershell
if ([string]::IsNullOrWhiteSpace($env:YAZI_CONFIG_HOME)) {
    Write-Warning 'YAZI_CONFIG_HOME is not set.'
}
else {
    [PSCustomObject]@{
        ConfigHome = $env:YAZI_CONFIG_HOME
        Exists     = Test-Path -LiteralPath $env:YAZI_CONFIG_HOME
        Package    = Test-Path -LiteralPath (
            Join-Path $env:YAZI_CONFIG_HOME 'package.toml'
        )
    } | Format-List
}
```

**Important:** Package commands operate on the configuration selected by Yazi. Verify `YAZI_CONFIG_HOME` before adding, deleting, installing, or upgrading packages. An incorrect value can cause operations to affect a different configuration than intended.

## 3. Remote package management

Yazi uses `ya pkg` to manage remote plugins and flavors.

The package manager retrieves remote packages, installs them into the active configuration, and records package information in `package.toml`.

### 3.1 Add a package

Install a package hosted in its own GitHub repository:

```powershell
ya pkg add owner/my-plugin
```

Install a package from a subdirectory of the Yazi plugins repository:

```powershell
ya pkg add yazi-rs/plugins:git
```

The colon identifies the package subdirectory within the repository.

Multiple packages can be added in one command:

```powershell
ya pkg add owner/my-plugin yazi-rs/plugins:git
```

Adding a package updates the package manifest with its resolved revision and integrity information.

### 3.2 Install declared packages

Restore packages declared in the active configuration's `package.toml`:

```powershell
ya pkg install
```

Use this command when preparing a configuration on a new machine or restoring its remote package dependencies.

The manifest must already exist and contain valid package declarations. This command does not reconstruct a missing manifest or install local plugins managed by repository scripts.

### 3.3 List managed packages

Inspect packages managed by Yazi:

```powershell
ya pkg list
```

Use this command after installation or an upgrade to inspect the package manager's reported package state.

It should not be treated as a complete inventory of plugins installed separately by PowerShell scripts.

### 3.4 Upgrade packages

Upgrade managed packages:

```powershell
ya pkg upgrade
```

Review the resulting `package.toml` and test Yazi after upgrading.

Plugin and flavor updates can introduce configuration changes, compatibility issues, or changes in behavior. Upgrade deliberately rather than treating this command as an automatic maintenance operation.

### 3.5 Delete packages

Remove a package:

```powershell
ya pkg delete yazi-rs/plugins:git
```

Remove multiple packages:

```powershell
ya pkg delete owner/my-plugin yazi-rs/plugins:git
```

Deleting a package changes the managed package installation and its declarations.

Verify the active configuration directory before deleting packages.

## 4. The package manifest

The `package.toml` file records remote package dependencies and their locked revision information.

A simplified example:

```toml
[[plugin.deps]]
use = "owner/my-plugin"
rev = "0573024"
hash = "d81b64a39432fcd6224cd75d296e7510"

[[plugin.deps]]
use = "yazi-rs/plugins:git"
rev = "9a1129c"
hash = "a8e15d3c21c02a5af41d46ed04778a02"
```

The revision and hash values are illustrative. Use the values generated by `ya pkg`; do not invent or manually calculate them.

The manifest allows Yazi to restore the declared package revisions and their associated integrity information.

### 4.1 Pin a package revision

A package revision can be pinned by prefixing its `rev` value with `=`:

```toml
[[plugin.deps]]
use = "owner/my-plugin"
rev = "=9a1129c"
hash = "a8e15d3c21c02a5af41d46ed04778a02"
```

The `=` prefix prevents `ya pkg upgrade` from moving that package to a newer revision.

Use pins when a particular plugin revision is required for compatibility or stability.

### 4.2 Maintain the manifest

Recommended practices:

- Keep `package.toml` with the configuration when reproducible remote package installation is required.
- Use `ya pkg add` to introduce remote packages.
- Use `ya pkg delete` to remove remote packages.
- Use `ya pkg upgrade` deliberately.
- Review manifest changes before committing them.
- Preserve package revision and hash values generated by Yazi.
- Pin revisions when compatibility requirements justify it.
- Keep local plugin installation instructions separate from the remote package manifest.

## 5. Remote packages and local plugins

The repository uses two distinct plugin installation mechanisms.

| Type | Installation mechanism | Recorded in `package.toml` |
|---|---|---|
| Remote plugins | `ya pkg` | Yes |
| Remote flavors | `ya pkg` | Yes |
| Repository-managed local plugins | PowerShell installation scripts | Not necessarily |

### 5.1 Remote plugins and flavors

Remote packages are managed through `ya pkg`.

Their declarations and locked revision information are maintained in the active configuration's `package.toml`.

Use the Yazi package manager for adding, restoring, upgrading, and deleting these packages.

### 5.2 Repository-managed local plugins

The repository also provides PowerShell installation workflows for additional local plugins.

These workflows create or retrieve plugin files directly in the active configuration's `plugins/` directory.

Examples of local plugins used by the repository include:

- `custom-shell.yazi`
- `folder-rules.yazi`
- `smart-tab.yazi`
- `smart-switch.yazi`
- `parent-arrow.yazi`
- `duckdb.yazi`
- `glyphmark.yazi`
- `confirm-quit.yazi`

This list is illustrative, not a guaranteed complete inventory. Consult the current installation scripts for the authoritative plugin list.

Running `ya pkg install` does not recreate local plugins managed separately by PowerShell scripts.

### 5.3 Complete configuration restoration

A complete restoration may require both installation mechanisms:

1. Restore remote packages declared in `package.toml` using `ya pkg install`.
2. Run the appropriate repository PowerShell workflow to install local plugins.

Restoring remote packages alone does not guarantee that every repository-managed plugin is present.

See [Yazi Plugins](./yazi-plugins.md) for plugin-specific information.

## 6. Repository installation workflows

The repository contains dedicated Yazi installation scripts under:

```text
scripts/install-tools/
```

| Script | Responsibility |
|---|---|
| `yazi-dependencies-instal.ps1` | Installs Yazi and selected dependencies through the Windows setup workflow |
| `yazi-alt-install.ps1` | Prepares the alternate configuration and installs its configured packages and local plugins |
| `yazi-plugins-install.ps1` | Provides a focused plugin installation workflow |

These scripts are Windows-oriented installation workflows. They are not replacements for Yazi's cross-platform package manager.

### 6.1 Alternate configuration installer

The alternate installer resolves its target configuration directory from `YAZI_CONFIG_HOME`, falling back to the repository's alternate configuration path when no value is set.

The installer prepares the selected configuration and installs its configured remote packages, flavor, and local plugins.

**Destructive behavior:** The current alternate installer performs cleanup before installation. According to the documented workflow, it removes the existing:

- `plugins/` directory.
- `flavors/` directory.
- `package.toml` file.

This means the installer is a clean installation workflow, not a non-destructive update command.

Before running it, preserve any existing plugins, flavors, and package declarations that you need to retain. Review the script's current implementation before execution because its cleanup behavior can affect the active configuration.

### 6.2 Restore an existing package manifest

When a valid `package.toml` already exists, restore remote packages directly without running the clean installer:

```powershell
$env:YAZI_CONFIG_HOME = Join-Path $HOME '.config\yazi-alt'

ya pkg install
ya pkg list
```

This restores remote packages declared in the manifest.

It does not install repository-managed local plugins.

### 6.3 Choose the appropriate workflow

| Task | Recommended workflow |
|---|---|
| Restore remote packages | `ya pkg install` |
| Add a remote plugin | `ya pkg add` |
| Upgrade remote packages | `ya pkg upgrade` |
| Remove a remote package | `ya pkg delete` |
| Install repository-managed local plugins | `yazi-plugins-install.ps1` |
| Prepare the alternate configuration from scratch | `yazi-alt-install.ps1` |
| Install Yazi and selected dependencies | `yazi-dependencies-instal.ps1` |

Do not run the clean alternate installer merely to restore an existing package manifest.

## 7. Version compatibility

The `yazi` and `ya` executables must use exactly matching versions.

Inspect command resolution:

```powershell
Get-Command yazi, ya -All -ErrorAction SilentlyContinue
```

Check the installed versions:

```powershell
yazi --version
ya --version
```

If the executables resolve to different installations or report different versions, correct the installation before troubleshooting package operations.

Also check for multiple Yazi installations on `PATH`. PowerShell may resolve an executable from an unexpected installation directory.

## 8. Data Distribution Service

The `ya` CLI provides functionality beyond package management.

It also exposes operations related to Yazi's Data Distribution Service (DDS), which supports communication between Yazi instances and related tools.

DDS operations are separate from package management and are not required for routine plugin installation.

See the official [Yazi DDS documentation](https://yazi-rs.github.io/docs/dds/) for supported operations and usage.

## 9. Troubleshooting

### 9.1 Package commands use the wrong configuration

Inspect the active configuration path:

```powershell
$env:YAZI_CONFIG_HOME
```

Set it explicitly before running package commands:

```powershell
$env:YAZI_CONFIG_HOME = Join-Path $HOME '.config\yazi-alt'
```

Confirm the value again before proceeding.

### 9.2 `ya` is not recognized

Check command discovery:

```powershell
Get-Command ya -All -ErrorAction SilentlyContinue
```

Install or repair the Yazi distribution and confirm that the directory containing `ya` is available through `PATH`.

The `ya` executable is an essential part of the Yazi distribution.

### 9.3 Package installation fails

Check:

- Network connectivity.
- Git availability.
- The package identifier.
- Compatibility between `yazi` and `ya`.
- Access to the selected configuration directory.
- The existence and validity of `package.toml`, when restoring declared packages.
- The package manager's reported error.

Check Git availability:

```powershell
Get-Command git -ErrorAction SilentlyContinue
git --version
```

Run the package command directly to inspect its output:

```powershell
ya pkg add yazi-rs/plugins:git
```

### 9.4 Packages are missing after restoration

Inspect the manifest:

```powershell
$PackageFile = Join-Path $env:YAZI_CONFIG_HOME 'package.toml'

Test-Path -LiteralPath $PackageFile
```

If the file exists, run:

```powershell
ya pkg install
ya pkg list
```

Remember that these commands restore remote packages only. Local plugins require their separate PowerShell installation workflow.

### 9.5 A package upgrade breaks Yazi

Review the manifest changes and identify the affected package.

If a known compatible revision is available, pin it in `package.toml` and reinstall the declared packages:

```powershell
ya pkg install
```

Test the configuration before committing the manifest changes.

### 9.6 Local plugins are missing

Check the active configuration directory:

```powershell
$PluginDirectory = Join-Path $env:YAZI_CONFIG_HOME 'plugins'

Test-Path -LiteralPath $PluginDirectory
Get-ChildItem -LiteralPath $PluginDirectory -ErrorAction SilentlyContinue
```

If repository-managed plugins are missing, use the appropriate local plugin installation script rather than expecting `ya pkg install` to recreate them.

### 9.7 The alternate installer removes existing packages

The alternate installer is intended to prepare a clean configuration.

If you need to preserve existing package declarations or local plugins, do not run the clean installer without first reviewing its cleanup behavior.

For an existing manifest, use `ya pkg install` instead.

## 10. Related documentation

- [Yazi Integration](./yazi.md)
- [Yazi Terminal Integration](./yazi-terminal.md)
- [Yazi Plugins](./yazi-plugins.md)
- [Yazi official installation guide](https://yazi-rs.github.io/docs/installation/)
- [Yazi CLI documentation](https://yazi-rs.github.io/docs/cli/)
- [Yazi configuration overview](https://yazi-rs.github.io/docs/configuration/overview/)
- [Yazi DDS documentation](https://yazi-rs.github.io/docs/dds/)
