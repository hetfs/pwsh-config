# Install pwsh-config

## 1. Overview

`pwsh-config` separates PowerShell profile runtime deployment from external tool installation.

The project provides a shared PowerShell profile runtime for Windows, Linux, and macOS. The runtime supports all three platforms, while installation methods and dependency setup depend on the operating system.

The installation workflow has three components:

| Component | Responsibility | Platform support |
|---|---|---|
| `setprofile.ps1` | Deploys the profile loader and managed runtime files. | PowerShell 7+; supported platforms |
| `setup.ps1` | Installs developer tools through WinGet and the `Terminal-Icons` PowerShell module. | Windows only |
| `bootstrap.ps1` | Downloads the repository and coordinates dependency installation and profile deployment. | Windows only |

The profile runtime can be deployed independently of external developer tools. Users can install only the tools required by their workflows.

## 2. Requirements

### 2.1 PowerShell

Profile deployment requires:

- PowerShell 7.0 or later.
- A valid current-host `$PROFILE` path.
- Permission to create or update files in the current-host profile directory.

Check the installed PowerShell version:

```powershell
$PSVersionTable.PSVersion
```

Inspect the current-host profile path:

```powershell
$PROFILE
```

The installer uses the current host's profile path to determine where to deploy the profile loader.

### 2.2 Optional dependencies

External tools are not prerequisites for deploying the profile runtime. Individual profile features require their corresponding executables or PowerShell modules.

Examples include:

- Git
- Starship
- eza
- Docker
- bat
- ripgrep
- Delta
- fzf
- zoxide
- Yazi

Install only the tools required by your workflow.

The profile checks for optional dependencies when their functionality is needed. Missing external tools should not prevent the shared runtime from loading.

## 3. Choose an installation method

### 3.1 Windows: Bootstrap installation

The bootstrap script provides a convenient Windows installation workflow.

Run the following command from PowerShell:

```powershell
irm https://raw.githubusercontent.com/hetfs/pwsh-config/main/bootstrap.ps1 | iex
```

The bootstrap workflow:

1. Checks that the host is Windows and PowerShell 7.0 or later.
2. Downloads the selected GitHub branch archive.
3. Extracts the archive into a temporary directory.
4. Validates the extracted project structure.
5. Runs `setup.ps1` unless dependency installation is skipped.
6. Runs `setprofile.ps1` unless profile deployment is skipped.
7. Removes temporary files unless `-KeepDownload` is specified.

Git is not required for this bootstrap workflow because it downloads a repository archive.

The bootstrap script coordinates installation. The underlying scripts remain responsible for their respective operations.

### 3.2 Windows: Profile deployment only

If the repository is already available locally and you want to deploy only the profile runtime, run:

```powershell
.\setprofile.ps1
```

This deploys the profile runtime without running the Windows dependency installer.

### 3.3 Linux and macOS: Profile deployment

For Linux and macOS, obtain the repository using Git or another supported download method.

For example:

```bash
git clone https://github.com/hetfs/pwsh-config.git
cd pwsh-config
```

Run the deployment script using PowerShell:

```bash
pwsh ./setprofile.ps1
```

This deploys the current-host profile runtime. It does not run the Windows-only dependency installer.

Install external tools using the package manager or installation method appropriate to your operating system.

> **Platform boundary:** Do not run `bootstrap.ps1` or `setup.ps1` on Linux or macOS. Both scripts explicitly reject non-Windows platforms.

## 4. Bootstrap options

The Windows bootstrap script supports the following parameters:

| Parameter | Description |
|---|---|
| `-Branch` | Selects the GitHub branch to download. Defaults to `main`. |
| `-SkipDependencies` | Skips `setup.ps1`. |
| `-SkipProfile` | Skips `setprofile.ps1`. |
| `-KeepDownload` | Retains the downloaded archive and extracted project for inspection. |
| `-WhatIf` | Previews the planned bootstrap operations without performing the download or installation workflow. |

### 4.1 Skip dependency installation

Deploy the profile without installing external tools:

```powershell
.\bootstrap.ps1 -SkipDependencies
```

### 4.2 Skip profile deployment

Run the dependency installation workflow without deploying the profile:

```powershell
.\bootstrap.ps1 -SkipProfile
```

### 4.3 Download a different branch

```powershell
.\bootstrap.ps1 -Branch development
```

### 4.4 Retain temporary project files

```powershell
.\bootstrap.ps1 -KeepDownload
```

### 4.5 Preview the bootstrap workflow

```powershell
.\bootstrap.ps1 -WhatIf
```

The bootstrap script rejects a run in which both `-SkipDependencies` and `-SkipProfile` are specified because neither operation would remain to perform.

## 5. Profile deployment safeguards

`setprofile.ps1` manages the current-host PowerShell profile and its managed runtime files.

### 5.1 Deployment location

The installer uses the current host's `$PROFILE` path.

The runtime directory is created beside the profile file.

A typical installation has the following structure:

```text
Current-host profile directory/
├── <CurrentHostProfileFile>
└── pwsh-config/
    ├── .pwsh-config-manifest.json
    ├── Microsoft.PowerShell_profile.ps1
    ├── profile/
    └── profile.d/
```

The exact profile directory and profile filename depend on the current PowerShell host and operating system.

The installed profile loader resolves the managed runtime from the runtime directory. The runtime directory contains the shared modules and platform-specific extensions.

### 5.2 Managed files

The installer manages:

- The stable current-host profile loader.
- Shared profile modules under `profile/`.
- Platform extensions under `profile.d/`.
- The runtime ownership manifest.

The installer does not manage:

- `HETFSCustom.ps1`.
- The user's PowerShell `Modules` directory.
- The user's `Scripts` directory.
- Unrelated files in the PowerShell profile directory.

Personal customization remains outside the managed runtime.

### 5.3 Ownership manifest

The runtime includes:

```text
.pwsh-config-manifest.json
```

The manifest records the project identity, manifest version, installation timestamp, source repository, and SHA-256 hashes of managed files.

The installer uses this information to identify files it owns and detect changes to managed files.

It refuses to overwrite:

- An existing runtime directory without an ownership manifest.
- Managed files that have changed since installation.
- Untracked files that conflict with managed destinations.
- An existing current-host profile that is not the recognized stable loader.

These checks protect existing user configuration from unintended replacement.

### 5.4 Backup and deployment transaction

The deployment process uses staging, backups, verification, and rollback safeguards.

At a high level, it:

1. Validates the source files and their PowerShell syntax.
2. Inspects the existing runtime and ownership manifest.
3. Checks the current-host profile loader.
4. Captures destination snapshots.
5. Creates and verifies backups where existing destinations need protection.
6. Stages the new runtime files and manifest.
7. Commits the managed runtime and loader.
8. Verifies installed files and manifest entries.
9. Attempts rollback if the commit fails.

Existing user content appended after a recognized stable loader is preserved.

The deployment process is designed to prevent unrelated profile files and user-owned customizations from becoming managed runtime content.

### 5.5 Preview and confirmation

`setprofile.ps1` supports PowerShell's `ShouldProcess` behavior.

Preview deployment:

```powershell
.\setprofile.ps1 -WhatIf
```

Request confirmation:

```powershell
.\setprofile.ps1 -Confirm
```

Neither option replaces the need to review the target profile directory, existing customizations, and deployment changes.

## 6. Windows dependency installation

`setup.ps1` installs 15 selected developer tools through WinGet and installs the `Terminal-Icons` PowerShell module from PowerShell Gallery for the current user.

It does not install Yazi or configure Yazi-related environment variables. Yazi installation and configuration are handled separately.

### 6.1 WinGet packages

The current WinGet package list is:

| Tool | WinGet package ID | Purpose |
|---|---|---|
| gsudo | `gerardog.gsudo` | Elevation utility |
| Git | `Git.Git` | Version control |
| Lazygit | `JesseDuffield.lazygit` | Terminal Git interface |
| Wget2 | `GNU.Wget2` | HTTP downloader |
| cURL | `cURL.cURL` | HTTP client |
| GNU Tar | `GnuWin32.Tar` | Archive utility |
| UnZip | `GnuWin32.UnZip` | ZIP extraction utility |
| fzf | `junegunn.fzf` | Fuzzy finder |
| bat | `sharkdp.bat` | Enhanced `cat` replacement |
| fd | `sharkdp.fd` | File finder |
| ripgrep | `BurntSushi.ripgrep.MSVC` | Fast text search |
| delta | `dandavison.delta` | Git diff viewer |
| eza | `eza-community.eza` | Modern directory listing |
| zoxide | `ajeetdsouza.zoxide` | Directory navigation |
| Starship | `Starship.Starship` | Cross-shell prompt |

### 6.2 Terminal-Icons

The script installs `Terminal-Icons` using PowerShell Gallery with `-Scope CurrentUser`.

The module is not imported into the current PowerShell session by the installer. Profile configuration is responsible for importing it when appropriate.

### 6.3 Installation checks and verification

The setup script:

- Validates that it is running on Windows.
- Requires PowerShell 7.0 or later.
- Checks that WinGet is available.
- Queries WinGet to detect existing packages.
- Skips packages that WinGet reports as already installed.
- Installs missing packages.
- Refreshes the current process `PATH` after successful package installation.
- Verifies that installed executables can be discovered.
- Verifies that the `Terminal-Icons` module is available.
- Records structured results and displays an installation summary.

A package reported as installed by WinGet is not considered fully verified until its expected executable can be discovered. The setup script reports verification failures in its final results.

The script requires internet connectivity when an installation must be performed. It does not perform a separate connectivity preflight check.

### 6.4 Run the dependency installer

Run the installer:

```powershell
.\setup.ps1
```

Preview installation:

```powershell
.\setup.ps1 -WhatIf
```

Request confirmation:

```powershell
.\setup.ps1 -Confirm
```

The script supports PowerShell's `ShouldProcess` behavior and reports installation outcomes, including installed, already installed, failed, skipped, and previewed operations.

The setup script does not install Chocolatey or Nerd Fonts.

Its dependency list is Windows-specific. Linux and macOS users should install equivalent tools through their operating system's package management and installation workflows.

Installing a tool separately does not automatically configure every optional integration. Refer to the relevant tool guide for configuration requirements.

## 7. Personal customization

Personal configuration is separate from the managed profile runtime.

The repository provides `New-HETFSCustom.ps1` to create the user's customization file.

Run it from the repository root:

```powershell
.\New-HETFSCustom.ps1
```

The generator creates `HETFSCustom.ps1` in the PowerShell profile directory, beside the shared all-hosts profile file.

The generator does not overwrite an existing customization file.

The installed profile loader discovers and loads the file from the parent directory of the installed runtime root.

The repository's `HETFSCustom.ps1` is a reference configuration. It is not part of the managed runtime manifest and is not automatically deployed or updated.

For customization examples, loading behavior, and maintenance guidance, see [Personalization](./personalization.md).

## 8. After installation

Restart PowerShell to load the deployed profile.

### 8.1 Inspect the runtime

Run:

```powershell
Get-ProfileStatus
```

This displays the profile runtime status, including module loading and diagnostic information.

### 8.2 Inspect profile help

Run:

```powershell
Get-ProfileHelp
```

This displays the available profile help information.

### 8.3 Verify external commands

Check selected external tools:

```powershell
Get-Command git, starship, yazi -ErrorAction SilentlyContinue
```

Commands that are not installed or available through the current session's `PATH` will not appear in the result.

### 8.4 Verify the active profile

Inspect the current-host profile path:

```powershell
$PROFILE
```

Inspect the installed runtime directory:

```powershell
$RuntimeRoot = Join-Path `
    -Path (Split-Path -Path $PROFILE -Parent) `
    -ChildPath 'pwsh-config'

Test-Path -LiteralPath $RuntimeRoot -PathType Container
```

The runtime can load successfully even when optional external tools are missing. Missing dependencies may disable individual features without invalidating the entire runtime.

## 9. Installation limitations

Keep these distinctions in mind:

- `setprofile.ps1` deploys the managed profile runtime. It does not install external dependencies.
- `setup.ps1` installs the 15 listed WinGet packages and the `Terminal-Icons` PowerShell module on Windows.
- `setup.ps1` does not install Yazi or configure `YAZI_FILE_ONE`.
- `bootstrap.ps1` is a Windows-only download and installation coordinator.
- The profile runtime uses platform-specific extensions for operating system functionality.
- Installing the runtime does not guarantee that every optional command is available.
- `HETFSCustom.ps1` is a separate personalization layer and is not deployed or managed by the runtime installer.
- `New-HETFSCustom.ps1` creates the personal customization file but does not replace an existing file.
- External tools must be installed and configured according to their respective platform requirements.

## 10. Related documentation

### Architecture

- [Architecture overview](./overview.md)
- [Repository layout](./repository-layout.md)
- [Profile runtime](./profile-runtime.md)
- [Platform layer](./platform-layer.md)
- [Personalization](./personalization.md)
- [Deployment architecture](./deployment.md)
- [Tooling integration](./tooling.md)
- [Cross-platform test plan](./cross-platform-test.md)

### Operations

- [Customization](../operations/customization.md)
- [Update](../operations/update.md)
- [Uninstall](../operations/uninstall.md)
- [Troubleshooting](../operations/troubleshooting.md)
- [Cross-platform operations](../operations/cross-platform.md)

### Guides

- [Cross-platform tool guide](../guides/tools/cross-platform.md)
- [Starship](../guides/tools/starship.md)
- [Yazi](../guides/tools/yazi.md)
