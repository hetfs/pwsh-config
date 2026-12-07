Profile Runtime Diagnostics

1. Overview

"pwsh-config" provides runtime diagnostics to help identify profile startup problems, inspect module-loading results, and verify the availability of profile commands.

Diagnostics are collected during profile initialization. They help distinguish between:

- Successfully loaded modules.
- Modules skipped because they are unavailable or their prerequisites were not met.
- Modules that failed during initialization.
- Errors and warnings reported by the profile runtime.

The diagnostic system is designed to preserve startup visibility without allowing an optional module failure to prevent unrelated modules from loading.

2. Diagnostic model

The profile runtime exposes diagnostic state through PowerShell variables.

Variable| Purpose
"$PwshProfileLoadedModules"| Modules that loaded successfully.
"$PwshProfileSkippedModules"| Modules that were skipped.
"$PwshProfileFailedModules"| Modules that failed during initialization.
"$PwshProfileLoadErrors"| Errors recorded during profile initialization.
"$PwshProfileLoadWarnings"| Warnings recorded during profile initialization.

These variables describe the current PowerShell session. They are not persistent logs and should not be treated as historical records across sessions.

3. Module-loading outcomes

The runtime tracks module initialization using three primary outcomes.

3.1 Loaded

A module is recorded as loaded after its initialization completes successfully.

The loaded-module collection helps verify which parts of the profile became active in the current session.

3.2 Skipped

A module may be skipped when:

- Its file is unavailable.
- A required prerequisite is missing.
- The core initialization stage failed, preventing dependent shared modules from loading.

A skipped module is not necessarily a runtime failure. Optional modules may be absent by design.

3.3 Failed

A module is recorded as failed when its initialization encounters an exception.

Shared modules are loaded independently. A failure in one optional module is recorded without automatically preventing subsequent shared modules from loading.

The core module is different. If core initialization fails, dependent shared modules are skipped because the runtime cannot safely assume that their prerequisites are available.

4. Error and warning collection

The runtime provides two internal recording functions:

- "Add-PwshProfileLoadError"
- "Add-PwshProfileLoadWarning"

These functions collect diagnostic information during profile initialization.

Errors and warnings have different meanings:

Diagnostic| Meaning
Error| An initialization operation failed or could not complete.
Warning| An issue was detected that may affect functionality but does not necessarily prevent initialization.

A warning does not automatically mean that a module failed. Likewise, a successfully loaded module does not guarantee that every external command it uses will remain available throughout the session.

5. Diagnostic commands

The profile includes commands for inspecting runtime behavior.

5.1 Inspect profile status

Use "Get-ProfileStatus" to inspect the current profile's loading state.

Get-ProfileStatus

This is the primary command for reviewing loaded, skipped, and failed modules, along with recorded diagnostic information.

5.2 Find profile commands

Use "Find-ProfileCommand" to search for commands provided by the profile.

Find-ProfileCommand

This helps determine whether a command is available and identify profile-provided functionality.

5.3 Display profile help

Use "Get-ProfileHelp" to inspect the profile's available help information.

Get-ProfileHelp

These commands are provided by the profile's help module. If that module did not load, the commands may not be available.

6. Verify command availability

A profile module can load successfully while an external dependency remains unavailable.

Use PowerShell command discovery to check whether a required executable or command is accessible:

Get-Command git -ErrorAction SilentlyContinue
Get-Command starship -ErrorAction SilentlyContinue
Get-Command yazi -ErrorAction SilentlyContinue

To check a profile-provided command, use:

Get-Command Find-ProfileCommand -ErrorAction SilentlyContinue

For a reusable availability check, the profile also provides "Test-ProfileCommand":

Test-ProfileCommand -Name git

Command availability depends on the current session's "PATH", installed dependencies, and platform-specific configuration.

7. Isolate profile startup

PowerShell supports starting a session without loading profile scripts.

pwsh -NoProfile

Use this to determine whether unexpected behavior originates from profile initialization or from the PowerShell host and its environment.

Compare the isolated session with a normal session:

pwsh

If a problem occurs only in the normal session, inspect the profile runtime diagnostics before changing configuration.

8. Platform considerations

The diagnostic model is shared across Windows, Linux, and macOS when running a compatible PowerShell version.

However, command availability and platform-specific functionality depend on the operating system and installed dependencies.

For example:

- A command may be available on Windows but absent on Linux or macOS.
- A platform extension may be skipped when its prerequisites are unavailable.
- A profile module may load successfully even when an optional external application is not installed.

Diagnostics should therefore be interpreted in the context of the current operating system and session.

9. Diagnostic ownership and limitations

The runtime diagnostic system is responsible for reporting profile initialization outcomes.

It does not provide:

- Persistent startup logs.
- Historical comparisons between PowerShell sessions.
- Automatic installation or repair of missing dependencies.
- A guarantee that external applications remain available after profile startup.
- A replacement for PowerShell's own error records and debugging facilities.

Use the runtime diagnostics to identify the affected component, then investigate the relevant module, platform extension, or external dependency.

10. Related documentation

- "Architecture overview" (./overview.md)
- "Repository layout" (./repository-layout.md)
- "Profile runtime" (./profile-runtime.md)
- "Platform layer" (./platform-layer.md)
- "Tooling integration" (./tooling.md)
- "Troubleshooting" (../operations/troubleshooting.md)
