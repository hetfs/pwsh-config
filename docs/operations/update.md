# Updating pwsh-config

## 1. Overview

Updating `pwsh-config` involves two separate operations:

1. Updating the local project source.
2. Deploying the updated profile runtime to the current PowerShell host.

The project does not automatically update itself during profile startup. Run the deployment script explicitly when you want to apply a new version.

The update process uses the runtime ownership manifest and SHA-256 hashes to identify managed files and protect local modifications.

## 2. Update requirements

Before updating, verify that:

- PowerShell 7.0 or later is installed.
- You have access to the project source.
- The current-host profile directory is accessible.
- Existing managed files have not been modified unexpectedly.
- You have reviewed personal changes made to the project or installed runtime.

Check the PowerShell version:

```powershell
$PSVersionTable.PSVersion
```

Inspect the current profile path:

```powershell
$PROFILE
```

## 3. Update the project source

### 3.1. Update an existing Git checkout

Navigate to the local repository:

```powershell
Set-Location .\pwsh-config
```

Fetch and review upstream changes:

```powershell
git fetch origin
git status
git pull --ff-only
```

Using `--ff-only` prevents Git from creating an unexpected merge commit during a routine update.

If the working tree contains local changes, review and resolve them before updating. Do not discard personal changes simply to make the update succeed.

### 3.2. Obtain a fresh project copy

If you do not use Git, download the latest repository archive from:

[Download pwsh-config from GitHub](https://github.com/hetfs/pwsh-config)

Extract the archive and use the resulting project directory as the source for deployment.

Keep personal modifications separate from the downloaded source so they are not lost when replacing the checkout.

## 4. Deploy the updated runtime

After updating the project source, run the deployment script from the repository root.

On Windows:

```powershell
.\setprofile.ps1
```

On Linux or macOS:

```powershell
pwsh ./setprofile.ps1
```

The deployment script updates the current host's managed runtime files and stable profile loader.

It does not automatically install or update all external developer tools.

### 4.1. Preview the update

Use `-WhatIf` to inspect the proposed operation without applying changes.

On Windows:

```powershell
.\setprofile.ps1 -WhatIf
```

On Linux or macOS:

```powershell
pwsh ./setprofile.ps1 -WhatIf
```

### 4.2. Request confirmation

Use `-Confirm` when you want PowerShell to request confirmation before the deployment operation.

On Windows:

```powershell
.\setprofile.ps1 -Confirm
```

On Linux or macOS:

```powershell
pwsh ./setprofile.ps1 -Confirm
```

## 5. How update protection works

The installer uses `.pwsh-config-manifest.json` inside the deployed runtime directory.

The manifest records managed files and their SHA-256 hashes.

Before updating, the installer checks the existing installation against this ownership information.

### 5.1. Modified managed files

If a managed file differs from its recorded hash, the installer refuses to overwrite it.

This prevents an update from silently replacing local changes.

Review the affected file and decide whether to:

- Preserve the local modification outside the managed runtime.
- Reconcile the modification with the upstream version.
- Restore the managed file to its expected contents before retrying.

Do not manually edit the manifest to bypass the integrity check.

### 5.2. Missing ownership manifest

If the runtime directory exists without a valid ownership manifest, the installer refuses to treat the directory as a managed installation.

This protects files whose ownership cannot be established.

Inspect the directory and determine whether it contains an earlier installation or unrelated user files before taking corrective action.

### 5.3. Untracked destination files

The installer also refuses to overwrite files that conflict with managed destinations but are not recorded in the existing manifest.

Move or reconcile conflicting files only after reviewing their contents and ownership.

### 5.4. Existing profile customizations

The installer recognizes its stable loader and preserves customizations appended after that loader.

It refuses to replace an unrelated or unrecognized current-host profile.

Keep personal profile configuration in `HETFSCustom.ps1` rather than editing the managed loader directly.

## 6. Backup and rollback

The deployment process protects existing destinations before committing changes.

When existing destination files require protection, the installer:

1. Creates a unique backup directory.
2. Copies existing destination files.
3. Verifies the backups.
4. Stages the new runtime files.
5. Commits the runtime and manifest.
6. Installs or preserves the stable loader.
7. Verifies the deployed files and manifest.

If the commit fails, the installer attempts to restore the previous destination state from the verified backups.

A successful rollback means the installer restored the destinations it changed. If rollback also encounters errors, the installer reports those errors and the backup location.

### 6.1. Locate backups

The installer reports the backup directory after a successful deployment when a backup was created.

Keep that directory until you have verified the updated profile and no longer need the previous files.

Do not delete a backup while investigating a failed deployment.

## 7. Update on Windows

The Windows bootstrap script can download the latest project archive and run profile deployment.

To update the runtime without rerunning dependency installation:

```powershell
.\bootstrap.ps1 -SkipDependencies
```

This uses the bootstrap workflow to download the project and invoke `setprofile.ps1`.

The bootstrap script is Windows-only. On Linux and macOS, update the project source using Git or another download method and invoke `setprofile.ps1` directly.

## 8. Update external tools separately

The profile runtime and external developer tools have separate update lifecycles.

Updating the repository and deploying the runtime does not guarantee that installed applications are updated.

Check and update external tools using the package manager or installation method appropriate to the operating system.

Examples include:

- Git
- Starship
- eza
- Docker
- bat
- ripgrep
- delta
- fzf
- zoxide
- Yazi

On Windows, `setup.ps1` provides the project's dependency installation workflow. It is not a general cross-platform update manager.

## 9. Verify the updated profile

After deployment, restart PowerShell.

Inspect the runtime status:

```powershell
Get-ProfileStatus
```

Check profile help:

```powershell
Get-ProfileHelp
```

Verify selected commands:

```powershell
Get-Command git, starship, yazi -ErrorAction SilentlyContinue
```

If a command is unavailable, check whether its executable is installed and accessible through the current session's `PATH`.

For an isolated comparison, start PowerShell without loading profiles:

```powershell
pwsh -NoProfile
```

## 10. Update limitations

Keep these points in mind:

- Updating the project source does not automatically update the installed runtime.
- Profile startup does not download or install updates.
- Modified managed files are protected from automatic replacement.
- Unrecognized profile loaders are not overwritten.
- `HETFSCustom.ps1` is not managed by the runtime installer.
- External tools have independent update mechanisms.
- `bootstrap.ps1` and `setup.ps1` are Windows-only.
- `setprofile.ps1` deploys the runtime for the current PowerShell host.

## 11. Related documentation

- [Installation design](../architecture/installation-design.md)
- [Uninstalling pwsh-config](./uninstall.md)
- [Troubleshooting pwsh-config](./troubleshooting.md)
- [Deployment architecture](../architecture/deployment.md)
- [Profile runtime](../architecture/profile-runtime.md)
- [Personalization](../architecture/personalization.md)
- [Tooling integration](../architecture/tooling.md)
