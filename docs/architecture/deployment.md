# Deployment Architecture

## 1. Overview

`pwsh-config` separates profile deployment from profile startup.

The deployment process installs a managed PowerShell profile runtime into a directory associated with the current host's profile. It uses a stable loader, a file ownership manifest, SHA-256 verification, staged file operations, backups, and rollback handling.

Deployment is explicit. Opening a PowerShell session does not download, install, or update the project.

The primary deployment entry point is:

```powershell
.\setprofile.ps1
```

The bootstrap entry point is:

```powershell
.\bootstrap.ps1
```

These scripts have distinct responsibilities.

| Component | Responsibility |
|---|---|
| `setprofile.ps1` | Deploys or updates the managed profile runtime. |
| `bootstrap.ps1` | Downloads the repository and optionally runs dependency setup and profile deployment. |
| `setup.ps1` | Installs supported developer dependencies. |
| `uninstall.ps1` | Removes the managed current-host profile loader while retaining the runtime. |

This separation keeps profile deployment independent from external tool installation and normal shell startup.

## 2. Deployment Targets

`setprofile.ps1` targets the current user's current-host PowerShell profile.

It uses the automatic `$PROFILE` variable to determine the profile path. The managed runtime is installed in a directory named `pwsh-config` beside that profile.

The resulting layout is:

```text
<CurrentHostProfileDirectory>/
├── Microsoft.PowerShell_profile.ps1
├── pwsh-config/
│   ├── .pwsh-config-manifest.json
│   ├── Microsoft.PowerShell_profile.ps1
│   ├── profile/
│   └── profile.d/
├── Modules/
└── Scripts/
```

The exact profile directory depends on the current PowerShell host and operating system.

The active user-owned `HETFSCustom.ps1` file is maintained separately from the managed runtime. Its location follows the shared profile customization design and the loader's resolution logic. It is not part of the managed runtime directory.

The deployment script requires PowerShell 7.0 or later.

The profile runtime supports Windows, Linux, and macOS. This does not make every setup or bootstrap operation cross-platform. In particular, `bootstrap.ps1` currently supports Windows only.

## 3. Deployment Ownership

The deployment process manages a defined set of files rather than taking ownership of the entire PowerShell profile directory.

The managed runtime includes:

- The installed `Microsoft.PowerShell_profile.ps1` runtime entry point.
- The explicitly listed shared modules under `profile/`.
- The platform-specific files under `profile.d/`.

The installer records managed paths and their SHA-256 hashes in `.pwsh-config-manifest.json`.

The following remain outside the managed deployment boundary:

- The active user-owned `HETFSCustom.ps1` file.
- PowerShell modules installed by the user.
- User scripts and unrelated profile files.
- The source repository.
- External developer tools and their configuration.

The installer does not deploy or overwrite the active `HETFSCustom.ps1` file. The runtime loads that file separately as the personal customization layer.

The repository's root-level `HETFSCustom.ps1` is a reference file. It is not the user's active customization file and is not part of the managed runtime deployment.

## 4. Deployment Lifecycle

The installer follows a staged deployment process designed to validate source files, protect existing user data, and verify the resulting installation.

### 4.1. Source Validation

Before changing the installed profile, `setprofile.ps1` validates the required source files.

The validation process:

1. Resolves the repository root.
2. Checks that every required managed source file exists.
3. Rejects unexpected reparse points in managed source paths.
4. Parses each PowerShell source file.
5. Stops deployment if a required file is missing or contains syntax errors.
6. Calculates a SHA-256 hash for each managed source file.
7. Validates the generated stable loader.

This prevents an incomplete or syntactically invalid source tree from being deployed.

### 4.2. Existing Installation Inspection

The installer checks the target runtime directory and its ownership manifest.

The manifest identifies:

- The owning project: `hetfs/pwsh-config`.
- The manifest format version.
- The installation timestamp.
- The source repository.
- The relative paths of managed files.
- The SHA-256 hash recorded for each managed file.

The current manifest format is version `1`.

If the runtime directory exists without a valid ownership manifest, deployment stops. The installer does not assume that an existing directory belongs to this project.

For an existing managed installation, the installer validates the manifest structure and recorded hashes. If a managed file has been modified since installation, the installer refuses to overwrite it.

This protects local changes and prevents the installer from silently taking ownership of unrelated files.

### 4.3. Loader Inspection

The installer also inspects the current-host profile.

It recognizes the stable loader generated by `setprofile.ps1`. It also recognizes a stable loader followed by additional user content.

When user content follows the recognized loader, the installer preserves it during an update.

An unrelated or modified profile is not replaced automatically. Deployment stops instead.

This protects profile content that the installer cannot safely identify as project-managed.

### 4.4. Destination Snapshots

Before committing changes, the installer records the current state of every managed destination and the current-host profile.

Each snapshot records whether the destination exists and, when present, its SHA-256 hash.

The installer uses these snapshots to detect destination changes before the commit begins.

It also rejects existing runtime files that are not recorded in the ownership manifest. These files are treated as unmanaged content.

### 4.5. Backup Creation

If existing destination files need to be replaced, the installer creates a timestamped backup directory beside the runtime.

The backup includes existing managed files, the manifest, and the current-host profile when present.

Each copied file is checked against its source using SHA-256.

A `BACKUP-VERIFIED.txt` marker records successful backup verification. If backup creation fails, the installer stops before changing destination files and records an incomplete backup marker when possible.

A backup is not required for a completely new installation with no existing destination files.

### 4.6. Staging

The installer creates a temporary staging directory beside the runtime.

It then:

1. Copies the managed source files into staging.
2. Calculates hashes for the staged files.
3. Builds a new ownership manifest.
4. Writes the manifest into staging.
5. Verifies every staged file against its source and recorded hash.

Staging keeps the new deployment separate from the active runtime until validation is complete.

### 4.7. Commit

After staging, the installer rechecks the destination snapshots and verifies that the source files have not changed.

It then commits the deployment in this order:

1. Managed runtime files.
2. Ownership manifest.
3. Stable current-host loader.

The loader is installed last so that it does not point to an incomplete runtime during deployment.

File writes use temporary files and atomic replacement operations where supported by the underlying filesystem.

### 4.8. Post-Deployment Verification

After committing, the installer verifies:

- The stable loader exists and has the expected content.
- Existing customization appended after the stable loader remains intact.
- Every managed runtime file matches its staged SHA-256 hash.
- The installed manifest has the expected project identity and version.
- Every managed file has a matching manifest entry and hash.

The deployment is considered successful only after these checks pass.

### 4.9. Rollback

If a commit operation or post-deployment verification fails, the installer attempts to restore the previous state.

It processes committed destinations in reverse order:

- Existing files are restored from their verified backups.
- Files that did not exist before deployment are removed.
- Rollback errors are collected and reported.

A successful rollback leaves the previous installation in place.

If rollback encounters errors, the installer reports them and identifies the backup directory for recovery.

The staging directory is removed during final cleanup when possible. A cleanup failure produces a warning rather than silently hiding the problem.

## 5. Idempotency

The installer checks whether the installed runtime already matches the source.

It compares:

- Managed source hashes.
- Installed file hashes.
- Manifest entries.
- Stable loader content.

If everything matches, it reports that the runtime is already up to date and exits without performing another deployment.

This makes repeated deployment safe when the installed state has not changed.

## 6. WhatIf and Confirmation

`setprofile.ps1` supports PowerShell's `ShouldProcess` behavior.

Preview a deployment with:

```powershell
.\setprofile.ps1 -WhatIf
```

Request confirmation:

```powershell
.\setprofile.ps1 -Confirm
```

The deployment operation is subject to PowerShell's confirmation and `WhatIf` mechanisms.

Validation and inspection can still occur before the installer reaches an operation that requires approval. A `-WhatIf` run should therefore be understood as a preview of deployment changes, not as a guarantee that the script performs no reads or validation.

## 7. Bootstrap Workflow

`bootstrap.ps1` provides a convenience workflow for Windows systems.

It downloads a GitHub branch archive, extracts it into a temporary directory, validates the expected project layout, and optionally invokes dependency setup and profile deployment.

Example:

```powershell
irm https://raw.githubusercontent.com/hetfs/pwsh-config/main/bootstrap.ps1 | iex
```

The bootstrap process supports these parameters:

| Parameter | Purpose |
|---|---|
| `-Branch` | Selects the GitHub branch to download. |
| `-SkipDependencies` | Skips `setup.ps1`. |
| `-SkipProfile` | Skips `setprofile.ps1`. |
| `-KeepDownload` | Retains the downloaded archive and extracted project. |
| `-WhatIf` | Previews the planned bootstrap operations without performing the download or installation workflow. |

The bootstrap script does not require Git. It uses the GitHub archive endpoint.

The temporary download and extraction directory is removed after the operation unless `-KeepDownload` is specified.

The bootstrap script is Windows-only.

For Linux and macOS, use a supported PowerShell 7 installation, obtain the repository through Git or another supported download method, and deploy the runtime from the local repository:

```powershell
pwsh ./setprofile.ps1
```

Do not use the Windows bootstrap workflow as a cross-platform installation method.

## 8. Uninstallation Boundary

`uninstall.ps1` removes the managed current-host profile loader. It does not delete the installed runtime directory.

By default, it verifies that the current profile matches the expected stable loader before removing it.

If the profile contains modified, empty, or unrecognized content, the script refuses normal removal. The `-Force` option permits removal after the script's required backup and safety checks.

Preview removal with:

```powershell
.\uninstall.ps1 -WhatIf
```

For a modified or unrecognized profile, preview the forced operation with:

```powershell
.\uninstall.ps1 -Force -WhatIf
```

Confirm removal explicitly with:

```powershell
.\uninstall.ps1 -Confirm
```

The following remain in place after uninstallation:

- The installed `pwsh-config` runtime.
- The source repository.
- The active user-owned `HETFSCustom.ps1` file.
- Existing profile backups.
- Developer tools and PowerShell modules.
- User scripts and other data.

Uninstallation is a loader-removal operation, not a complete project cleanup.

## 9. Deployment Guarantees and Limitations

The deployment design aims to provide:

- Explicit installation and update operations.
- A defined ownership boundary.
- Protection against overwriting modified managed files.
- SHA-256 integrity checks.
- Verified backups before replacement.
- Staged deployment.
- Post-commit verification.
- Rollback attempts after commit failures.
- Preservation of personal customization and unrelated files.

These safeguards reduce the risk of partial or destructive updates. They do not guarantee recovery from every possible filesystem, hardware, permission, or process failure.

Keep verified backups when making significant changes to a profile environment.

## 10. Related Documentation

- [Architecture overview](./overview.md)
- [Repository layout](./repository-layout.md)
- [Profile runtime](./profile-runtime.md)
- [Platform layer](./platform-layer.md)
- [Personalization](./personalization.md)
- [Tooling architecture](./tooling.md)
- [Diagnostics](./diagnostics.md)
- [Installation design](./installation-design.md)
- [Cross-platform operations](../operations/cross-platform.md)
- [Update guide](../operations/update.md)
- [Uninstallation guide](../operations/uninstall.md)

## 11. Implementation References

- [`setprofile.ps1`](https://github.com/hetfs/pwsh-config/blob/main/setprofile.ps1)
- [`bootstrap.ps1`](https://github.com/hetfs/pwsh-config/blob/main/bootstrap.ps1)
- [`setup.ps1`](https://github.com/hetfs/pwsh-config/blob/main/setup.ps1)
- [`uninstall.ps1`](https://github.com/hetfs/pwsh-config/blob/main/uninstall.ps1)
