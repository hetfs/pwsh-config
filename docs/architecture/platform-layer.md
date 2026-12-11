# Platform Layer

## 1. Purpose

The platform layer provides operating-system-specific PowerShell functions without placing platform-dependent implementation details in the shared profile modules.

It lives in `profile.d/` and contains one extension for each supported operating system:

| Platform | Extension |
|---|---|
| Windows | `windows.ps1` |
| Linux | `linux.ps1` |
| macOS | `macos.ps1` |

The runtime selects and dot-sources one platform extension during startup, after the shared profile modules have loaded successfully.

It does not load every platform extension or select an extension based on the current working directory.

## 2. Platform detection and loading

The main profile loader uses PowerShell's automatic platform variables:

- `$IsWindows`
- `$IsLinux`
- `$IsMacOS`

It selects the corresponding extension and loads it after the shared modules.

Platform loading depends on successful initialization of the core profile module. If core initialization fails, the runtime does not proceed with shared module and platform extension loading.

Each extension also checks its corresponding automatic platform variable before defining its functions. This prevents platform-specific functions from being registered when an extension is dot-sourced on an unsupported operating system.

The runtime records platform loading outcomes through its diagnostic status information. These outcomes distinguish successful loading, failure, missing extensions, skipped loading, and unsupported platforms.

## 3. Platform command surface

The extensions provide a common set of primary function names where equivalent operations exist.

| Function | Windows | Linux | macOS |
|---|---|---|---|
| `Get-Uptime` | Supported | Supported | Supported |
| `Get-SystemInfo` | Supported | Supported | Supported |
| `Clear-DnsCache` | Supported | Supported | Supported |
| `Remove-ToRecycleBin` / `Remove-ToTrash` | Recycle Bin | Trash | Trash |
| `Start-AdminPowerShell` | Supported | Supported | Supported |
| `Start-AdminShell` | Conditional compatibility alias | Conditional compatibility alias | Conditional compatibility alias |

The file-removal function has a different name on Windows because it targets the Windows Recycle Bin. Linux and macOS use `Remove-ToTrash`.

`Start-AdminPowerShell` is the primary administrative function on all three platforms. Each extension conditionally registers `Start-AdminShell` as a backward-compatible alias when that command name is not already occupied.

The extensions preserve existing commands rather than replacing user-defined functions, aliases, or commands from other modules.

The common command names do not imply identical parameters, output properties, native dependencies, or operational behavior.

## 4. Windows extension

**File:** `profile.d/windows.ps1`

The Windows extension provides system information, uptime, Recycle Bin operations, DNS cache management, and elevated PowerShell access.

### Functions

| Function | Responsibility |
|---|---|
| `Remove-ToRecycleBin` | Moves filesystem items to the Windows Recycle Bin. |
| `Get-Uptime` | Retrieves Windows system uptime. |
| `Get-SystemInfo` | Reports computer, operating system, PowerShell, and user information. |
| `Clear-DnsCache` | Clears the Windows DNS client cache. |
| `Start-AdminPowerShell` | Opens an elevated PowerShell 7 process. |

### Native integration

The extension uses Windows-specific facilities:

| Facility | Purpose |
|---|---|
| `Microsoft.VisualBasic.FileIO` | Moves files and directories to the Recycle Bin. |
| `Win32_OperatingSystem` | Retrieves operating system information and last boot time through CIM. |
| `Win32_ComputerSystem` | Retrieves manufacturer and computer model information through CIM. |
| `Clear-DnsClientCache` | Clears the Windows DNS client cache. |
| `ipconfig.exe /flushdns` | Provides a fallback when `Clear-DnsClientCache` is unavailable. |
| `Start-Process -Verb RunAs` | Starts PowerShell with Windows administrator privileges. |

### Implementation details

`Remove-ToRecycleBin`:

- Accepts filesystem paths through pipeline input and the `FullName` property.
- Processes each resolved filesystem item individually.
- Skips duplicate paths within the same invocation.
- Uses `ShouldProcess` to support `-WhatIf` and `-Confirm`.
- Reports individual failures without intentionally stopping the remaining items.

`Get-Uptime` retrieves `LastBootUpTime` through `Win32_OperatingSystem` and calculates elapsed time.

`Get-SystemInfo` combines CIM information with the current Windows identity. Both diagnostic functions return structured objects and issue warnings when retrieval fails.

`Clear-DnsCache` prefers `Clear-DnsClientCache`. If the cmdlet is unavailable, it uses `ipconfig.exe /flushdns` and validates the native process exit code.

`Start-AdminPowerShell`:

- Requires `pwsh.exe`.
- Starts a new process using the Windows `RunAs` elevation mechanism.
- Preserves the current filesystem working directory.
- Supports an optional command through PowerShell's encoded-command mechanism.
- Opens an interactive elevated session when no command is supplied.

The extension targets PowerShell 7 or later on Windows.

## 5. Linux extension

**File:** `profile.d/linux.ps1`

The Linux extension provides system information, uptime, Trash operations, DNS cache management, and elevated PowerShell access.

### Functions

| Function | Responsibility |
|---|---|
| `Remove-ToTrash` | Moves filesystem items to the user's Trash. |
| `Get-Uptime` | Reads system uptime from `/proc/uptime`. |
| `Get-SystemInfo` | Retrieves distribution, kernel, and architecture information. |
| `Clear-DnsCache` | Flushes or invalidates a supported resolver cache. |
| `Start-AdminPowerShell` | Opens an elevated PowerShell 7 process through `sudo`. |

### Native integration

| Utility or file | Purpose |
|---|---|
| `gio` | Preferred desktop Trash integration. |
| `trash-put` | Alternative command-line Trash integration. |
| `/proc/uptime` | Provides system uptime. |
| `/etc/os-release` | Provides Linux distribution information. |
| `uname` | Retrieves kernel and machine information. |
| `resolvectl` | Flushes the systemd-resolved cache. |
| `systemd-resolve` | Supports older systemd-resolved installations. |
| `nscd` | Invalidates the NSCD hosts cache. |
| `sudo` | Runs PowerShell with elevated privileges. |

### Implementation details

`Remove-ToTrash` prefers `gio trash` and falls back to `trash-put`.

The function:

- Accepts filesystem paths through pipeline input and the `FullName` property.
- Skips duplicate paths within the same invocation.
- Uses `ShouldProcess` to support `-WhatIf` and `-Confirm`.
- Validates native process exit codes.
- Reports individual failures without intentionally stopping the remaining items.

At least one supported Trash utility must be installed. The function does not install missing dependencies.

`Get-Uptime` reads `/proc/uptime`, validates the returned value, and converts elapsed seconds into a `TimeSpan`.

`Get-SystemInfo` reads distribution metadata from `/etc/os-release` and retrieves the kernel name, release, and architecture through `uname`.

Distribution information may be incomplete when `/etc/os-release` is unavailable.

`Clear-DnsCache` selects the first available supported utility in this order:

1. `resolvectl flush-caches`
2. `systemd-resolve --flush-caches`
3. `nscd -i hosts`

The selected utility's native exit code is checked.

These utilities do not manage the same cache. The systemd commands flush the systemd-resolved cache, while `nscd -i hosts` invalidates the NSCD hosts cache.

Linux distributions do not share one universal DNS cache implementation. The command only affects the cache managed by the selected service.

`Start-AdminPowerShell`:

- Requires `pwsh` and `sudo`.
- Starts PowerShell through `sudo`.
- Preserves the current filesystem working directory.
- Supports an optional encoded PowerShell command.
- Opens an interactive elevated session when no command is supplied.
- Reports a nonzero elevated process exit code as a warning.

The function does not read, store, or forward the user's `sudo` password.

## 6. macOS extension

**File:** `profile.d/macos.ps1`

The macOS extension provides system information, uptime, Trash operations, DNS cache management, and elevated PowerShell access.

### Functions

| Function | Responsibility |
|---|---|
| `Remove-ToTrash` | Moves filesystem items to the user's Trash. |
| `Get-Uptime` | Calculates uptime from the system boot timestamp. |
| `Get-SystemInfo` | Retrieves macOS product, build, kernel, and architecture information. |
| `Clear-DnsCache` | Refreshes supported macOS resolver caches. |
| `Start-AdminPowerShell` | Opens an elevated PowerShell 7 process through `sudo`. |

### Native integration

| Utility | Purpose |
|---|---|
| `trash` | Preferred command-line Trash integration. |
| `osascript` | Uses AppleScript and Finder as the Trash fallback. |
| `sysctl` | Retrieves the system boot timestamp. |
| `sw_vers` | Retrieves macOS product and build information. |
| `uname` | Retrieves kernel and machine information. |
| `dscacheutil` | Flushes the directory service cache. |
| `killall` | Sends a hang-up signal to `mDNSResponder`. |
| `sudo` | Runs PowerShell with elevated privileges. |

### Implementation details

`Remove-ToTrash` prefers the `trash` executable and falls back to `osascript`.

The Finder fallback uses AppleScript to move the resolved filesystem item to Finder's Trash.

The function:

- Accepts filesystem paths through pipeline input and the `FullName` property.
- Skips duplicate paths within the same invocation.
- Uses `ShouldProcess` to support `-WhatIf` and `-Confirm`.
- Validates native process exit codes.
- Reports individual failures without intentionally stopping the remaining items.

At least one supported Trash mechanism must be available. The Finder fallback requires `osascript` and an environment in which Finder operations are available.

`Get-Uptime` retrieves `kern.boottime` through `sysctl`, converts the boot timestamp, and calculates elapsed time.

`Get-SystemInfo` combines:

- `sw_vers` product name, product version, and build version.
- `uname` kernel name, kernel release, and architecture.
- PowerShell version and current user information.

Both diagnostic functions return structured objects and issue warnings when retrieval fails.

`Clear-DnsCache` performs two operations:

1. Runs `dscacheutil -flushcache`.
2. Sends `HUP` to `mDNSResponder` through `killall`.

When `sudo` is available, the second operation is invoked through `sudo`. Otherwise, the extension attempts to invoke `killall` directly.

The implementation attempts both operations and collects failures. A successful result requires both operations to complete successfully. If one operation fails, the other may still have completed.

The `mDNSResponder` operation may require administrative privileges.

`Start-AdminPowerShell`:

- Requires `pwsh` and `sudo`.
- Starts PowerShell through `sudo`.
- Preserves the current filesystem working directory.
- Supports an optional encoded PowerShell command.
- Opens an interactive elevated session when no command is supplied.
- Reports a nonzero elevated process exit code as a warning.

The function does not read, store, or forward the user's `sudo` password.

## 7. Safety and operational behavior

### File removal

The platform-specific removal functions move filesystem items to the operating system's Recycle Bin or Trash rather than intentionally performing permanent deletion.

| Platform | Function | Destination | Implementation |
|---|---|---|---|
| Windows | `Remove-ToRecycleBin` | Windows Recycle Bin | `Microsoft.VisualBasic.FileIO` |
| Linux | `Remove-ToTrash` | User's Trash | `gio` or `trash-put` |
| macOS | `Remove-ToTrash` | User's Trash | `trash` or Finder through `osascript` |

All three implementations use `SupportsShouldProcess` and support `-WhatIf` and `-Confirm`.

They resolve filesystem paths, reject non-filesystem providers, and handle individual item failures.

Trash and Recycle Bin behavior depends on the operating system, filesystem, permissions, and available integration utilities. Moving an item to Trash should not be treated as a guarantee that it can always be restored.

### DNS cache management

DNS cache operations are platform-specific and may require elevated privileges.

A successful PowerShell invocation should not be treated as proof that every resolver, application cache, or upstream DNS cache has been flushed.

The underlying operating system and resolver determine the actual scope of each operation.

The Linux implementation selects one supported resolver utility. The macOS implementation attempts two sequential operations and collects failures. The Windows implementation uses the DNS client cmdlet or its `ipconfig.exe` fallback.

### Administrative shells

`Start-AdminPowerShell` is the primary administrative command on all three platforms.

| Platform | Elevation mechanism | PowerShell executable |
|---|---|---|
| Windows | `Start-Process -Verb RunAs` | `pwsh.exe` |
| Linux | `sudo` | `pwsh` |
| macOS | `sudo` | `pwsh` |

The optional `-Command` parameter runs a command in the elevated PowerShell process. Omitting it opens an interactive session.

`Start-AdminShell` is retained as a conditional compatibility alias. An existing command with that name is preserved.

Administrative access should be used only when the operation requires it.

## 8. Platform support boundaries

The presence of an extension does not guarantee that every operation is available in every environment.

| Environment | Considerations |
|---|---|
| Windows desktop | Requires the Windows facilities used by the extension, including CIM and PowerShell elevation support. |
| Linux desktop | Trash integration requires `gio` or `trash-put`. DNS management depends on an available supported resolver utility. |
| Linux server | Desktop Trash integration may be unavailable. DNS management depends on the configured resolver and its management utility. |
| macOS desktop | Trash integration requires `trash` or Finder through `osascript`. |
| macOS server or headless session | Finder-dependent Trash operations may be unavailable. DNS management may require administrative privileges. |

The extensions detect optional utilities when their functions execute. They do not install missing utilities or modify persistent system configuration.

A function may be defined even when its required external utility is unavailable. In that case, the operation reports the dependency or execution failure.

## 9. Validation status

Platform validation distinguishes PowerShell syntax checks from execution on the target operating system.

### Windows

**Status: Functionally validated for the operations listed below.**

The Windows extension was tested on Windows 11 Pro with PowerShell 7.6.9.

| Test | Result |
|---|---|
| Windows platform detection | Passed |
| Windows extension parsing | Passed |
| Extension dot-sourcing | Passed |
| `Get-Uptime` | Passed |
| `Get-SystemInfo` | Passed |
| `Remove-ToRecycleBin -WhatIf` | Passed |
| Actual Recycle Bin operation | Passed |
| `Clear-DnsCache -WhatIf` | Passed |
| Actual DNS cache operation | Passed |
| Elevated PowerShell launch | Passed |
| Administrator identity verification | Passed |
| `Start-AdminShell` compatibility alias | Passed |

The elevated process was verified to run with administrator privileges. The actual file-removal test confirmed that the test file was moved out of its original location.

Re-sourcing behavior and negative platform-isolation checks remain outstanding.

### Linux

**Status: Parser validation passed; native runtime validation pending.**

The Linux extension passed PowerShell parser validation on Windows. Its Linux-specific commands, filesystem behavior, Trash integration, DNS integration, and elevation workflow have not yet been validated on a native Linux host.

### macOS

**Status: Parser validation passed; native runtime validation pending.**

The macOS extension passed PowerShell parser validation on Windows. Its macOS-specific commands, Finder integration, DNS operations, and elevation workflow have not yet been validated on a native macOS host.

### Overall status

The Windows extension has been functionally validated for the operations listed above. Linux and macOS have only passed syntax validation.

Parser validation on Windows does not establish native runtime compatibility on Linux or macOS. The platform layer should not be described as fully cross-platform validated until native tests have been completed on all supported operating systems.

## 10. Maintenance rules

When changing a platform extension:

1. Keep operating-system-specific implementation details inside the appropriate extension.
2. Preserve common function names where equivalent behavior exists.
3. Keep platform-specific differences explicit rather than forcing identical implementations.
4. Use native operating-system facilities where appropriate.
5. Check external command availability before invoking optional utilities.
6. Capture native process exit codes immediately after execution.
7. Validate exit codes when the operation depends on successful native execution.
8. Use `SupportsShouldProcess` for operations that modify system state or move filesystem items.
9. Keep file-removal behavior distinct from permanent deletion.
10. Preserve existing user-defined commands when registering compatibility aliases.
11. Document platform-specific prerequisites and operational limitations.
12. Do not add dependency installation or persistent configuration changes to profile startup.
13. Update the validation record when platform tests are executed.
14. Update this document whenever platform commands, utilities, or requirements change.

## Related documentation

- [Architecture overview](./overview.md)
- [Repository layout](./repository-layout.md)
- [Profile runtime](./profile-runtime.md)
- [Personalization](./personalization.md)
- [Deployment](./deployment.md)
- [Cross-platform operations](../operations/cross-platform.md)
