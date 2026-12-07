Install pwsh-config

1. Overview

"pwsh-config" separates profile runtime deployment from external tool installation.

The project supports a shared PowerShell profile runtime for Windows, Linux, and macOS. Installation methods and dependency setup are platform-specific.

The installation workflow has three components:

Component| Responsibility| Platform support
"setprofile.ps1"| Deploys the profile loader and managed runtime files.| PowerShell 7+; designed for the current host.
"setup.ps1"| Installs developer tools and configures Windows-specific dependencies.| Windows only.
"bootstrap.ps1"| Downloads the repository and coordinates setup and profile deployment.| Windows only.

You can deploy the profile runtime without installing every optional developer tool.

2. Requirements

2.1 PowerShell

- PowerShell 7.0 or later.
- A valid current-host "$PROFILE" path.
- Permission to create or update files in the current-host profile directory.

Check the installed version:

$PSVersionTable.PSVersion

Inspect the current-host profile path:

$PROFILE

2.2 Optional dependencies

External tools are not prerequisites for deploying the profile runtime. Their corresponding profile features require the relevant executables or PowerShell modules.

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

3. Choose an installation method

3.1 Windows: Bootstrap installation

The bootstrap script provides a convenient Windows installation workflow.

Run:

irm https://raw.githubusercontent.com/hetfs/pwsh-config/main/bootstrap.ps1 | iex

The script:

1. Checks that the host is Windows and PowerShell 7.0 or later.
2. Downloads the selected GitHub branch archive.
3. Extracts the archive into a temporary directory.
4. Validates the extracted project structure.
5. Runs "setup.ps1" unless dependency installation is skipped.
6. Runs "setprofile.ps1" unless profile deployment is skipped.
7. Removes temporary files unless "-KeepDownload" is specified.

Git is not required for this bootstrap workflow because it downloads a repository archive.

3.2 Windows: Profile deployment only

If you already have the repository locally and want to deploy only the profile runtime, run:

.\setprofile.ps1

This avoids running the Windows dependency installer.

3.3 Linux and macOS: Profile deployment

For Linux and macOS, obtain the repository using Git or another supported download method.

For example:

git clone https://github.com/hetfs/pwsh-config.git
cd pwsh-config

Run the deployment script from PowerShell:

pwsh ./setprofile.ps1

This deploys the current-host profile runtime. It does not run the Windows-only dependency installer.

Install external tools using the package manager or installation method appropriate to your operating system.

«Platform boundary: Do not run "bootstrap.ps1" or "setup.ps1" on Linux or macOS. Both scripts explicitly reject non-Windows platforms.»

4. Bootstrap options

The Windows bootstrap script supports the following parameters.

Parameter| Description
"-Branch"| Selects the GitHub branch to download. Defaults to "main".
"-SkipDependencies"| Skips "setup.ps1".
"-SkipProfile"| Skips "setprofile.ps1".
"-KeepDownload"| Retains the downloaded archive and extracted project for inspection.
"-WhatIf"| Displays the planned bootstrap operations without downloading or installing.

Examples:

Skip dependency installation:

.\bootstrap.ps1 -SkipDependencies

Deploy dependencies without deploying the profile:

.\bootstrap.ps1 -SkipProfile

Download a different branch:

.\bootstrap.ps1 -Branch development

Retain temporary project files:

.\bootstrap.ps1 -KeepDownload

Preview the bootstrap workflow:

.\bootstrap.ps1 -WhatIf

The bootstrap script rejects a run in which both "-SkipDependencies" and "-SkipProfile" are specified because neither operation would remain to perform.

5. Profile deployment safeguards

"setprofile.ps1" manages the current-host PowerShell profile and its runtime files.

5.1 Deployment location

The installer uses the current host's "$PROFILE" path.

The runtime directory is created beside the profile file:

PowerShell profile directory/
├── Microsoft.PowerShell_profile.ps1
└── pwsh-config/
    ├── .pwsh-config-manifest.json
    ├── Microsoft.PowerShell_profile.ps1
    ├── profile/
    └── profile.d/

The exact profile directory depends on the current PowerShell host and operating system.

5.2 Managed files

The installer manages:

- The stable profile loader.
- Shared profile modules under "profile/".
- Platform extensions under "profile.d/".
- The runtime ownership manifest.

The installer does not manage "HETFSCustom.ps1", the user's "Modules" directory, the user's "Scripts" directory, or unrelated files in the profile directory.

5.3 Ownership manifest

The runtime includes:

.pwsh-config-manifest.json

The manifest records the project identity, manifest version, installation timestamp, source repository, and SHA-256 hashes of managed files.

The installer uses this information to identify files it owns and detect changes.

It refuses to overwrite:

- An existing runtime directory without an ownership manifest.
- Managed files that have changed since installation.
- Untracked files that conflict with managed destinations.
- An existing current-host profile that is not the recognized stable loader.

These checks protect existing user configuration from unintended replacement.

5.4 Backup and deployment transaction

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

Existing user customizations appended after a recognized stable loader are preserved.

5.5 Preview and confirmation

"setprofile.ps1" supports PowerShell's "ShouldProcess" behavior.

Preview deployment:

.\setprofile.ps1 -WhatIf

Request confirmation:

.\setprofile.ps1 -Confirm

Neither option should be treated as a substitute for reviewing the target profile directory and existing customizations.

6. Windows dependency installation

"setup.ps1" installs the project's selected Windows developer tools through WinGet and installs the "Terminal-Icons" PowerShell module for the current user.

It also configures the user-level "YAZI_FILE_ONE" environment variable for Yazi's MIME detection helper.

The script checks its platform, PowerShell version, connectivity, WinGet availability, existing installations, and installation results. It supports "-WhatIf" and "-Confirm".

Run:

.\setup.ps1

Preview:

.\setup.ps1 -WhatIf

Request confirmation:

.\setup.ps1 -Confirm

The setup script does not install Chocolatey or Nerd Fonts.

Its dependency list is Windows-specific. Linux and macOS users should install equivalent tools through their operating system's package management and installation workflows.

7. After installation

Restart PowerShell to load the deployed profile.

Inspect the runtime:

Get-ProfileStatus

Check the available profile help:

Get-ProfileHelp

Verify selected external commands:

Get-Command git, starship, yazi -ErrorAction SilentlyContinue

The profile can load successfully even when optional external tools are not installed. Missing dependencies may disable individual features without invalidating the entire runtime.

8. Installation limitations

Keep these distinctions in mind:

- "setprofile.ps1" deploys the runtime; it does not install every external dependency.
- "setup.ps1" is a Windows-only dependency installer.
- "bootstrap.ps1" is a Windows-only download and installation coordinator.
- The profile runtime uses platform-specific extensions for operating-system functionality.
- Installing the runtime does not guarantee that every optional command is available.
- "HETFSCustom.ps1" is a separate personalization layer and is not deployed by the runtime installer.

9. Related documentation

- "Architecture overview" (../architecture/overview.md)
- "Profile runtime" (../architecture/profile-runtime.md)
- "Platform layer" (../architecture/platform-layer.md)
- "Personalization" (../architecture/personalization.md)
- "Deployment architecture" (../architecture/deployment.md)
- "Tooling integration" (../architecture/tooling.md)
- "Update" (./update.md)
- "Uninstall" (./uninstall.md)
- "Troubleshooting" (./troubleshooting.md)
- "Cross-platform guide" (../guides/cross-platform.md)
