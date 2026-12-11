# Cross-Platform Support

## 1. Overview

`pwsh-config` provides a modular PowerShell environment for Windows, Linux, and macOS.

The project uses a shared profile runtime for common functionality and separate platform extensions for operating-system-specific commands. This keeps the core configuration consistent without assuming that every operating system provides the same utilities or system interfaces.

The project requires PowerShell 7.0 or later.

## 2. Supported Platforms

| Platform | PowerShell requirement | Platform extension |
|---|---|---|
| Windows | PowerShell 7.0+ | `profile.d/windows.ps1` |
| Linux | PowerShell 7.0+ | `profile.d/linux.ps1` |
| macOS | PowerShell 7.0+ | `profile.d/macos.ps1` |

The shared runtime is designed for all three platforms. Individual commands and external-tool integrations must still be evaluated against their operating-system requirements.

## 3. Architecture

The project separates profile functionality into three layers:

```text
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
    └── macos.ps1
```

### Shared runtime

The `profile/` directory contains common profile functionality.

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

The main profile loader loads shared modules in an explicit order.

### Platform extensions

The `profile.d/` directory contains operating-system-specific functionality.

The loader selects the appropriate extension using PowerShell's automatic operating-system variables:

```powershell
if ($IsWindows) {
    $PlatformProfileName = 'windows.ps1'
}
elseif ($IsLinux) {
    $PlatformProfileName = 'linux.ps1'
}
elseif ($IsMacOS) {
    $PlatformProfileName = 'macos.ps1'
}
```

The selected extension loads after the shared modules.

Only the extension for the current operating system should be loaded.

### Personal customization

`HETFSCustom.ps1` provides a separate personal configuration layer.

It loads after the shared runtime and platform extension. It is not a platform extension and is not managed as part of the runtime deployment.

## 4. Platform Functionality

The platform extensions provide comparable categories of functionality, but their implementations use native operating-system facilities.

| Functionality | Windows | Linux | macOS |
|---|---|---|---|
| Move items to Trash | `Remove-ToRecycleBin` | `Remove-ToTrash` | `Remove-ToTrash` |
| System uptime | `Get-Uptime` | `Get-Uptime` | `Get-Uptime` |
| System information | `Get-SystemInfo` | `Get-SystemInfo` | `Get-SystemInfo` |
| DNS cache management | `Clear-DnsCache` | `Clear-DnsCache` | `Clear-DnsCache` |
| Elevated PowerShell | `Start-AdminShell` | `Start-AdminShell` | `Start-AdminShell` |

These functions are not guaranteed to have identical implementations, dependencies, or behavior across operating systems.

### Windows

The Windows extension provides:

- Recycle Bin operations.
- System uptime and system information.
- DNS cache management.
- Elevated PowerShell sessions.

Recycle Bin functionality is Windows-specific. Use `Remove-ToRecycleBin` on Windows rather than the Unix-style `Remove-ToTrash` command.

### Linux

The Linux extension uses native Linux utilities and interfaces.

| Function | Implementation or dependency |
|---|---|
| `Remove-ToTrash` | `gio trash` or `trash-put` |
| `Get-Uptime` | `/proc/uptime` |
| `Get-SystemInfo` | `/etc/os-release` and `uname` |
| `Clear-DnsCache` | `resolvectl`, `systemd-resolve`, or `nscd` |
| `Start-AdminShell` | `sudo` and `pwsh` |

Linux distributions differ in their installed utilities and DNS resolver configurations.

For example, a minimal server installation might not include a desktop Trash utility. `Remove-ToTrash` therefore requires a supported command such as `gio` or `trash-put`.

DNS cache management also depends on the resolver-management utility available on the system.

### macOS

The macOS extension uses native macOS system utilities.

| Function | Implementation or dependency |
|---|---|
| `Remove-ToTrash` | Finder through `osascript` |
| `Get-Uptime` | `sysctl kern.boottime` |
| `Get-SystemInfo` | `sw_vers` and `uname` |
| `Clear-DnsCache` | `dscacheutil` and `killall` |
| `Start-AdminShell` | `sudo` and `pwsh` |

`Remove-ToTrash` uses Finder, so it depends on macOS GUI services.

DNS cache management may require administrative privileges.

## 5. Installation by Platform

Runtime deployment is separate from external dependency installation.

- `setprofile.ps1` deploys the managed profile runtime.
- `setup.ps1` handles Windows-oriented dependency installation and configuration.

### Windows

Install PowerShell 7 or later, then run the project bootstrap from a PowerShell session:

```powershell
irm https://raw.githubusercontent.com/hetfs/pwsh-config/main/bootstrap.ps1 | iex
```

The bootstrap workflow is Windows-oriented and can invoke the dependency setup process.

Alternatively, clone the repository and deploy the runtime directly:

```powershell
git clone https://github.com/hetfs/pwsh-config.git
Set-Location .\pwsh-config

.\setprofile.ps1
```

Run dependency setup separately when required:

```powershell
.\setup.ps1
```

`setup.ps1` uses WinGet and Windows-specific configuration. It is not a cross-platform dependency installer.

### Linux

Install PowerShell 7 or later using the supported instructions for your Linux distribution.

Clone the repository:

```bash
git clone https://github.com/hetfs/pwsh-config.git
cd pwsh-config
```

Deploy the runtime:

```bash
pwsh ./setprofile.ps1
```

Install optional external tools through your distribution's package manager or their official installation instructions.

Do not use the Windows-specific `setup.ps1` as a Linux dependency installer.

### macOS

Install PowerShell 7 or later using the official macOS installation instructions.

Clone the repository:

```bash
git clone https://github.com/hetfs/pwsh-config.git
cd pwsh-config
```

Deploy the runtime:

```bash
pwsh ./setprofile.ps1
```

Install optional external tools using Homebrew or their official installation instructions.

Do not use the Windows-specific `setup.ps1` as a macOS dependency installer.

## 6. External-Tool Portability

The profile integrates with optional external applications, including:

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

Check whether an executable is available before using it:

```powershell
Get-Command git -CommandType Application -ErrorAction SilentlyContinue
```

Use the shared helper when checking external applications in profile code:

```powershell
Test-ProfileCommand -Name 'git'
```

A missing optional application should be treated as a dependency availability issue, not automatically as a profile-loading failure.

Installation instructions, package names, and executable paths may differ between Windows, Linux distributions, and macOS.

## 7. Path and Environment Considerations

PowerShell provides portable APIs for many common operations, but filesystem paths and environment configuration still require care.

### Use PowerShell path commands

Prefer:

```powershell
Join-Path -Path $HOME -ChildPath '.config'
```

Avoid hardcoding platform-specific path separators:

```powershell
# Avoid
$ConfigPath = "$HOME/.config/tool"
```

For environment `PATH` entries, use the platform-specific path separator:

```powershell
$env:PATH -split [System.IO.Path]::PathSeparator
```

### Respect filesystem case sensitivity

Windows filesystems are commonly case-insensitive, while Linux filesystems are commonly case-sensitive. macOS filesystem behavior depends on how the volume is formatted.

Preserve the repository's exact filename casing in references and documentation. In particular, use the actual filenames:

- `profile.d/windows.ps1`
- `profile.d/linux.ps1`
- `profile.d/macos.ps1`

### Avoid Windows-only environment assumptions

Do not assume that all platforms provide:

- WinGet.
- Windows Terminal.
- The Windows Registry.
- Windows-specific executable paths.
- Windows-only system commands.

Place operating-system-specific behavior in the appropriate platform extension or a dedicated platform-aware implementation.

## 8. Writing Portable Profile Modules

When adding shared functionality, prefer PowerShell APIs that work across Windows, Linux, and macOS.

For example:

```powershell
function Get-ProfileConfigPath {
    [CmdletBinding()]
    param()

    Join-Path -Path $HOME -ChildPath '.config'
}
```

When a command requires an operating-system-specific implementation, check the platform explicitly:

```powershell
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
```

For external dependencies, check availability before invocation:

```powershell
$Command = Get-Command `
    -Name 'git' `
    -CommandType Application `
    -ErrorAction SilentlyContinue

if ($null -eq $Command) {
    Write-Warning 'Git is not installed or is not available on PATH.'
    return
}
```
## 9. Cross-Platform Verification

Test the runtime on each supported operating system.

Start by checking the PowerShell version:

```powershell
$PSVersionTable.PSVersion
```

Deploy the runtime using the appropriate workflow, then open a new PowerShell session.

Check profile status:

```powershell
Get-ProfileStatus
```

Check help and command availability:

```powershell
Get-ProfileHelp

Find-ProfileCommand git -CommandType Application
```

Test a shared helper:

```powershell
Test-ProfileCommand -Name 'git'
```

Test platform-specific commands only on their intended operating systems.

For example:

```powershell
Get-Uptime
Get-SystemInfo
```

Test potentially destructive or system-changing operations with their supported `-WhatIf` options before executing them:

```powershell
Remove-ToTrash -Path './example.txt' -WhatIf
Clear-DnsCache -WhatIf
```

Not every platform function supports `-WhatIf`. Check the function's help before relying on that parameter.

A useful verification matrix is:

| Verification | Windows | Linux | macOS |
|---|---|---|---|
| PowerShell 7+ | Required | Required | Required |
| Shared module loading | Test | Test | Test |
| Correct platform extension | Test | Test | Test |
| Personal customization | Test | Test | Test |
| Optional tool detection | Test | Test | Test |
| Platform utility behavior | Test | Test | Test |

## 10. Support Boundaries

Cross-platform support does not mean every feature has identical behavior on every operating system.

The project follows these boundaries:

- Shared profile modules should use portable PowerShell functionality.
- Operating-system-specific commands belong in platform extensions.
- Optional external tools must be detected rather than assumed.
- Dependency installation is platform-specific.
- Personal customization remains separate from managed runtime files.
- Platform-specific behavior must be tested on its target operating system.
- Platform-specific dependencies and limitations should be documented.

The Windows dependency setup script is not a substitute for Linux or macOS package management.
