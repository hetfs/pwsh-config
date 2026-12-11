# Profile Runtime Diagnostics

## 1. Overview

`pwsh-config` provides runtime diagnostics to help identify profile startup problems, inspect module-loading results, and verify the availability of profile commands.

The diagnostic system collects information during profile initialization. It helps distinguish between:

- Modules that loaded successfully.
- Modules that were skipped because they were unavailable or their prerequisites were not met.
- Modules that failed during initialization.
- Errors and warnings reported by the profile runtime.

The diagnostic model preserves visibility into startup problems without allowing an optional module failure to prevent unrelated modules from loading.

Diagnostics describe the current PowerShell session. They are intended to support investigation and troubleshooting, not to provide persistent monitoring or historical records.

## 2. Diagnostic Model

The profile runtime exposes diagnostic state through PowerShell variables.

| Variable | Purpose |
|---|---|
| `$PwshProfileLoadedModules` | Modules that loaded successfully |
| `$PwshProfileSkippedModules` | Modules that were skipped |
| `$PwshProfileFailedModules` | Modules that failed during initialization |
| `$PwshProfileLoadErrors` | Errors recorded during profile initialization |
| `$PwshProfileLoadWarnings` | Warnings recorded during profile initialization |

These variables represent the diagnostic state of the current PowerShell session.

They are not persistent logs and should not be treated as historical records across sessions. Their contents may be reset or rebuilt during profile initialization.

## 3. Module-Loading Outcomes

The runtime tracks module initialization using three primary outcomes: loaded, skipped, and failed.

### 3.1. Loaded

A module is recorded as loaded after its initialization completes successfully.

The loaded-module collection helps verify which parts of the profile became active in the current session.

A successful load indicates that the module's initialization completed without a recorded initialization failure. It does not guarantee that every external command or application used by the module is available throughout the session.

### 3.2. Skipped

A module may be skipped when:

- Its source file is unavailable.
- A required prerequisite is missing.
- Core initialization failed, preventing dependent shared modules from loading safely.

A skipped module is not necessarily a runtime failure. Optional modules may be unavailable by design, particularly when their external dependencies are not installed.

The reason for skipping a module should be considered when interpreting the diagnostic state.

### 3.3. Failed

A module is recorded as failed when its initialization encounters an exception.

Shared modules are loaded independently. A failure in an optional module is recorded without automatically preventing subsequent independent modules from loading.

Core initialization is different. If the core module fails, dependent shared modules are skipped because the runtime cannot safely assume that their required initialization state is available.

## 4. Error and Warning Collection

The runtime provides two internal recording functions:

- `Add-PwshProfileLoadError`
- `Add-PwshProfileLoadWarning`

These functions collect diagnostic information during profile initialization.

Errors and warnings have different meanings.

| Diagnostic | Meaning |
|---|---|
| Error | An initialization operation failed or could not complete |
| Warning | An issue was detected that may affect functionality but does not necessarily prevent initialization |

A warning does not automatically mean that a module failed.

Likewise, a module recorded as successfully loaded may still depend on an external application or executable that is unavailable later in the session.

The diagnostic collections should be interpreted together. For example, a module may load successfully while a warning records that an optional feature or dependency is unavailable.

## 5. Diagnostic Commands

The profile provides commands for inspecting runtime behavior.

### 5.1. Inspect Profile Status

Use `Get-ProfileStatus` to inspect the current profile's loading state.

```powershell
Get-ProfileStatus
```

This is the primary command for reviewing loaded, skipped, and failed modules, along with recorded diagnostic information.

### 5.2. Find Profile Commands

Use `Find-ProfileCommand` to search for commands provided by the profile.

```powershell
Find-ProfileCommand
```

This helps identify profile-provided functionality and determine whether expected commands are available.

### 5.3. Display Profile Help

Use `Get-ProfileHelp` to inspect the profile's available help information.

```powershell
Get-ProfileHelp
```

These commands are provided by the profile's help module. If that module did not load, the commands may not be available.

## 6. Verify Command Availability

A profile module can load successfully while an external dependency remains unavailable.

Use PowerShell command discovery to check whether an executable or command is accessible in the current session.

```powershell
Get-Command git -ErrorAction SilentlyContinue
Get-Command starship -ErrorAction SilentlyContinue
Get-Command yazi -ErrorAction SilentlyContinue
```

To check a profile-provided command, use:

```powershell
Get-Command Find-ProfileCommand -ErrorAction SilentlyContinue
```

The profile also provides `Test-ProfileCommand` for reusable availability checks.

```powershell
Test-ProfileCommand -Name git
```

Command availability depends on the current session's `PATH`, installed dependencies, and platform-specific configuration.

A successful availability check confirms that PowerShell can resolve the specified command at the time of the check. It does not verify that every feature of the application works correctly.

## 7. Isolate Profile Startup

PowerShell supports starting a session without loading profile scripts.

```powershell
pwsh -NoProfile
```

Use this option to determine whether unexpected behavior originates from profile initialization or from the PowerShell host and its environment.

Compare the isolated session with a normal session:

```powershell
pwsh
```

If a problem occurs only in a normal session, inspect the profile runtime diagnostics before changing configuration.

This comparison helps narrow the investigation to profile initialization, but it does not identify the exact cause. Inspect the relevant module, platform extension, or dependency to determine the underlying problem.

## 8. Platform Considerations

The diagnostic model is shared across Windows, Linux, and macOS when running a compatible PowerShell version.

However, command availability and platform-specific functionality depend on the operating system and installed dependencies.

Examples include:

- A command may be available on Windows but absent on Linux or macOS.
- A platform extension may be skipped when its prerequisites are unavailable.
- A profile module may load successfully even when an optional external application is not installed.
- A command may resolve successfully while its application-specific functionality remains unavailable.

Interpret diagnostic results in the context of the current operating system and PowerShell session.

## 9. Diagnostic Ownership and Limitations

The profile runtime diagnostic system is responsible for reporting profile initialization outcomes.

It does not provide:

- Persistent startup logs.
- Historical comparisons between PowerShell sessions.
- Automatic installation or repair of missing dependencies.
- A guarantee that external applications remain available after profile startup.
- A replacement for PowerShell's own error records and debugging facilities.

Use runtime diagnostics to identify the affected component. Then investigate the relevant shared module, platform extension, customization file, or external dependency.

For problems that occur outside profile initialization, use the appropriate PowerShell debugging and operating-system diagnostic tools.

## 10. Related Documentation

- [Architecture overview](./overview.md)
- [Repository layout](./repository-layout.md)
- [Profile runtime](./profile-runtime.md)
- [Platform layer](./platform-layer.md)
- [Tooling integration](./tooling.md)
- [Troubleshooting](../operations/troubleshooting.md)
