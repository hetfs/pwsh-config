Cross-platform support

"pwsh-config" provides a modular PowerShell environment for Windows, Linux, and macOS.

The project uses a shared profile runtime for common functionality and separate platform extensions for operating-system-specific commands. This keeps the core configuration consistent without pretending that every operating system provides the same utilities or system interfaces.

1. Supported platforms

Platform| PowerShell requirement| Platform extension
Windows| PowerShell 7.0+| "profile.d/windows.ps1"
Linux| PowerShell 7.0+| "profile.d/linux.ps1"
macOS| PowerShell 7.0+| "profile.d/macOS.ps1"

The shared runtime is designed for all three platforms.

Individual commands and external-tool integrations must still be evaluated against their operating-system requirements.

2. Architecture

The project separates profile functionality into three layers:

pwsh-config/
├── Microsoft.PowerShell_profile.ps1
├── profile/
│   ├── 00-core.ps1
│   ├── 01-environment.ps1
│   ├── 02-editor.ps1
│   ├── ...
│   └── 17-help.ps1
└── profile.d/
    ├── windows.ps1
    ├── linux.ps1
    └── macOS.ps1

Shared runtime

The "profile/" directory contains common profile functionality.

Examples include:

- Environment configuration.
- Editor integration.
- Aliases and utility functions.
- Navigation helpers.
- Git helpers.
- PowerShell completion.
- Prompt configuration.
- Optional developer-tool integrations.
- Profile help and diagnostics.

The shared modules are loaded in an explicit order by the main profile loader.

Platform extensions

The "profile.d/" directory contains operating-system-specific functionality.

The loader selects exactly one extension based on PowerShell's operating-system variables:

if ($IsWindows) {
    $PlatformProfileName = 'windows.ps1'
}
elseif ($IsLinux) {
    $PlatformProfileName = 'linux.ps1'
}
elseif ($IsMacOS) {
    $PlatformProfileName = 'macOS.ps1'
}

The selected extension loads after the shared modules.

Personal customization

"HETFSCustom.ps1" provides a separate personal configuration layer.

It loads after the shared runtime and platform extension. It is not a platform extension and is not managed as part of the runtime deployment.

See "Personalization" (../architecture/personalization.md).

3. Platform functionality

The three platform extensions provide comparable categories of functionality, but their implementations use native operating-system facilities.

Function| Windows| Linux| macOS
Move items to Trash| "Remove-ToRecycleBin"| "Remove-ToTrash"| "Remove-ToTrash"
System uptime| "Get-Uptime"| "Get-Uptime"| "Get-Uptime"
System information| "Get-SystemInfo"| "Get-SystemInfo"| "Get-SystemInfo"
DNS cache management| "Clear-DnsCache"| "Clear-DnsCache"| "Clear-DnsCache"
Elevated PowerShell| "Start-AdminShell"| "Start-AdminShell"| "Start-AdminShell"

These functions are not guaranteed to have identical implementations or dependencies.

Windows

The Windows extension provides:

- Recycle Bin operations.
- System uptime and system information.
- DNS cache management.
- Elevated PowerShell sessions.

The Recycle Bin functionality is Windows-specific. Use "Remove-ToRecycleBin" rather than "Remove-ToTrash" on Windows.

Linux

The Linux extension uses native Linux utilities and interfaces.

Function| Implementation or dependency
"Remove-ToTrash"| "gio trash" or "trash-put"
"Get-Uptime"| "/proc/uptime"
"Get-SystemInfo"| "/etc/os-release" and "uname"
"Clear-DnsCache"| "resolvectl", "systemd-resolve", or "nscd"
"Start-AdminShell"| "sudo" and "pwsh"

Linux distributions differ in their installed utilities and DNS resolver configuration.

For example, a minimal server installation might not have a desktop Trash utility. "Remove-ToTrash" requires "gio" or "trash-put".

The DNS cache function also depends on a supported resolver-management utility being available.

macOS

The macOS extension uses native macOS system utilities.

Function| Implementation or dependency
"Remove-ToTrash"| Finder through "osascript"
"Get-Uptime"| "sysctl kern.boottime"
"Get-SystemInfo"| "sw_vers" and "uname"
"Clear-DnsCache"| "dscacheutil" and "killall"
"Start-AdminShell"| "sudo" and "pwsh"

"Remove-ToTrash" uses Finder, so it depends on macOS GUI services.

DNS cache management may require administrative privileges.

4. Installation by platform

The runtime deployment script is separate from dependency installation.

"setprofile.ps1" deploys the managed profile runtime. "setup.ps1" handles Windows-oriented dependency setup.

Windows

Use PowerShell 7 and run the project bootstrap from a PowerShell session:

irm https://raw.githubusercontent.com/hetfs/pwsh-config/main/bootstrap.ps1 | iex

The bootstrap workflow is Windows-oriented and can invoke the dependency setup process.

Alternatively, clone the repository and deploy the runtime directly:

git clone https://github.com/hetfs/pwsh-config.git
Set-Location .\pwsh-config

.\setprofile.ps1

Run dependency setup separately when required:

.\setup.ps1

"setup.ps1" uses WinGet and Windows-specific configuration. It is not a cross-platform dependency installer.

Linux

Install PowerShell 7 using the supported instructions for your Linux distribution.

Clone the repository:

git clone https://github.com/hetfs/pwsh-config.git
Set-Location ./pwsh-config

Deploy the runtime:

pwsh ./setprofile.ps1

Install optional external tools through your distribution's package manager or their official installation instructions.

Do not run the Windows-specific "setup.ps1" as a Linux dependency installer.

macOS

Install PowerShell 7 using the official macOS installation instructions.

Clone the repository:

git clone https://github.com/hetfs/pwsh-config.git
Set-Location ./pwsh-config

Deploy the runtime:

pwsh ./setprofile.ps1

Install optional external tools using Homebrew or their official installation instructions.

Do not run the Windows-specific "setup.ps1" as a macOS dependency installer.

5. External-tool portability

The profile integrates with optional external applications.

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

The profile does not guarantee that every application is installed or available on every platform.

Check an executable before using it:

Get-Command git -CommandType Application -ErrorAction SilentlyContinue

Use the shared helper when checking external applications in profile code:

Test-ProfileCommand -Name 'git'

A missing optional application should be treated as a dependency availability issue, not automatically as a profile-loading failure.

Installation instructions and package names may differ between Windows, Linux distributions, and macOS.

6. Path and environment considerations

PowerShell provides portable APIs for many common operations, but filesystem paths and environment configuration still require care.

Use PowerShell path commands

Prefer:

Join-Path -Path $HOME -ChildPath '.config'

Avoid hardcoding platform-specific separators:

# Avoid
$ConfigPath = "$HOME/.config/tool"

For environment PATH entries, use the platform path separator:

$env:PATH -split [System.IO.Path]::PathSeparator

Respect filesystem case sensitivity

Windows filesystems are commonly case-insensitive, while Linux filesystems are commonly case-sensitive.

macOS filesystem behavior depends on how the volume is formatted.

Preserve the repository's exact filename casing, especially:

profile.d/macOS.ps1

Use exact casing in references and documentation even when the local filesystem does not enforce it.

Avoid Windows-only environment assumptions

Do not assume that all platforms provide:

- WinGet.
- Windows Terminal.
- The Windows Registry.
- Windows-specific executable paths.
- Windows-only system commands.

Place operating-system-specific behavior in the appropriate platform extension or a dedicated platform-aware implementation.

7. Writing portable profile modules

When adding shared functionality, prefer PowerShell APIs that work across Windows, Linux, and macOS.

For example:

function Get-ProfileConfigPath {
    [CmdletBinding()]
    param()

    Join-Path -Path $HOME -ChildPath '.config'
}

When a command requires an operating-system-specific implementation, check the platform explicitly:

if ($IsWindows) {
    # Windows implementation
}
elseif ($IsLinux) {
    # Linux implementation
}
elseif ($IsMacOS) {
    # macOS implementation
}
else {
    throw 'Unsupported operating system.'
}

For external dependencies, check availability before invocation:

$Command = Get-Command `
    -Name 'git' `
    -CommandType Application `
    -ErrorAction SilentlyContinue

if ($null -eq $Command) {
    Write-Warning 'Git is not installed or is not available on PATH.'
    return
}

Keep shared modules independent of platform-specific utilities wherever practical.

For additional development conventions, see "Contributing conventions" (../contributing/conventions.md).

8. Cross-platform verification

Test the runtime on each supported operating system.

Start by checking the PowerShell version:

$PSVersionTable.PSVersion

Deploy the runtime using the platform's supported workflow, then open a new PowerShell session.

Check profile status:

Get-ProfileStatus

Check help and command availability:

Get-ProfileHelp

Find-ProfileCommand git -CommandType Application

Test a shared helper:

Test-ProfileCommand -Name 'git'

Test platform-specific commands only on their intended operating systems.

For example:

Get-Uptime
Get-SystemInfo

Test potentially destructive or system-changing operations with their supported "-WhatIf" options before executing them:

Remove-ToTrash -Path './example.txt' -WhatIf
Clear-DnsCache -WhatIf

Not every platform function supports "-WhatIf". Check the function's help before relying on that parameter.

A useful verification matrix is:

Verification| Windows| Linux| macOS
PowerShell 7+| Required| Required| Required
Shared module loading| Test| Test| Test
Correct platform extension| Test| Test| Test
Personal customization| Test| Test| Test
Optional tool detection| Test| Test| Test
Platform utility behavior| Test| Test| Test
Clean startup with "-NoProfile"| Test| Test| Test

9. Support boundaries

Cross-platform support does not mean every feature has identical behavior on every operating system.

The project follows these boundaries:

- Shared profile modules should use portable PowerShell functionality.
- Operating-system-specific commands belong in platform extensions.
- Optional external tools must be detected rather than assumed.
- Dependency installation is platform-specific.
- Personal customization remains separate from managed runtime files.
- Platform-specific behavior must be tested on its target operating system.

The Windows dependency setup script is not a substitute for Linux or macOS package management.

Related documentation

- "Architecture overview" (../architecture/overview.md)
- "Platform layer" (../architecture/platform-layer.md)
- "Profile runtime" (../architecture/profile-runtime.md)
- "Tooling" (../architecture/tooling.md)
- "Personalization" (../architecture/personalization.md)
- "Installation" (../operations/install.md)
- "Troubleshooting" (../operations/troubleshooting.md)
- "Contributing conventions" (../contributing/conventions.md)

Repository: "hetfs/pwsh-config" (https://github.com/hetfs/pwsh-config)

Official PowerShell documentation: "Install PowerShell on Windows, Linux, and macOS" (https://learn.microsoft.com/powershell/scripting/install/installing-powershell).
