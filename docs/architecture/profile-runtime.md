Profile Runtime

1. Purpose

The profile runtime is the startup layer responsible for loading the shared PowerShell configuration, selecting the operating-system extension, applying personal customization, and recording startup diagnostics.

The entry point is "Microsoft.PowerShell_profile.ps1".

The runtime targets PowerShell 7.0 or later and supports Windows, Linux, and macOS through platform-specific extensions.

2. Runtime loading sequence

The loader follows an explicit sequence:

1. Initialize runtime paths and diagnostic state.
2. Load the required core module.
3. Load shared profile modules in a declared order.
4. Detect the operating system and load one platform extension.
5. Load personal customization, if present.
6. Report startup errors and warnings.

Microsoft.PowerShell_profile.ps1
          |
          v
   Initialize paths
          |
          v
    Initialize diagnostics
          |
          v
     Load 00-core.ps1
          |
          v
   Core initialized?
      /       \
    Yes        No
     |          |
     v          v
Load shared   Skip shared
 modules       modules
     |          |
     +-----+----+
           |
           v
   Detect operating system
           |
           v
   Load one platform extension
           |
           v
   Load HETFSCustom.ps1
   when the file exists
           |
           v
   Report startup diagnostics

The loader uses an explicit module list. It does not discover and load every ".ps1" file in the profile directory automatically.

This makes module ordering predictable and prevents unrelated scripts from being loaded accidentally.

3. Runtime paths

The loader derives its paths from "$PSScriptRoot".

Path variable| Purpose
"$script:PwshProfileRuntimeRoot"| Root directory containing the installed profile loader.
"$script:PwshProfileModuleDirectory"| Location of shared modules under "profile/".
"$script:PwshProfilePlatformDirectory"| Location of platform extensions under "profile.d/".
"$script:PwshProfilePersonalDirectory"| Parent directory of the runtime root, where "HETFSCustom.ps1" is located.

The personal customization file is resolved as:

<runtime-parent>/
└── HETFSCustom.ps1

The loader does not require the current working directory to be the repository or runtime directory.

4. Core initialization

"profile/00-core.ps1" is the required foundation of the shared profile runtime.

It establishes:

- "$script:PwshConfigRoot", the project root.
- "$script:PwshProfileDirectory", the shared module directory.
- "Test-ProfileCommand", for checking whether an external application is available.
- "Get-ProfilePath", for resolving paths relative to the project root.
- "Write-ProfileMessage", for writing consistently tagged information messages.

"Get-ProfilePath" rejects rooted paths and normalized paths that escape the project root. Its containment check is lexical; it does not resolve symbolic links.

The core module is loaded before all shared modules. If it is missing or fails, the loader skips the shared modules because their required foundation is unavailable.

5. Shared modules

Shared modules provide configuration and functions that are not limited to one operating system.

The loader uses this explicit order:

Order| Module| Primary responsibility
1| "01-environment.ps1"| Session environment and PATH management.
2| "02-editor.ps1"| Editor configuration and related commands.
3| "03-aliases.ps1"| Shared aliases.
4| "04-functions.ps1"| General-purpose profile functions.
5| "05-navigation.ps1"| Directory navigation.
6| "06-git.ps1"| Git-related functions and integration.
7| "07-psreadline.ps1"| PSReadLine configuration.
8| "08-completions.ps1"| Command completion configuration.
9| "09-prompt.ps1"| Prompt configuration.
10| "10-eza.ps1"| Eza integration.
11| "11-docker.ps1"| Docker integration.
12| "12-bat.ps1"| Bat integration.
13| "13-ripgrep.ps1"| Ripgrep integration.
14| "14-delta.ps1"| Delta integration.
15| "15-fzf.ps1"| Fzf integration.
16| "16-zoxide.ps1"| Zoxide integration.
17| "17-help.ps1"| Profile help and diagnostic commands.

Each shared module is loaded independently.

If a module is missing, the loader records it as skipped and continues. If a module throws an error, the loader records the failure and continues with the remaining modules.

Shared modules are dot-sourced into the loader's scope. This allows their functions and configuration to participate in the interactive profile session.

6. Platform extensions

The runtime detects the operating system using PowerShell's built-in platform variables and selects one extension.

Operating system| Extension
Windows| "profile.d/windows.ps1"
Linux| "profile.d/linux.ps1"
macOS| "profile.d/macOS.ps1"

Only one platform extension is selected during startup.

Platform extensions provide operating-system-specific commands and integrations. They are loaded after the shared modules so they can complement the shared profile without making the common modules responsible for every platform-specific behavior.

If the operating system is unsupported, the runtime records an error and does not load a platform extension.

If the selected extension is missing or fails, the runtime records the corresponding status and continues to personal customization.

7. Personal customization

"HETFSCustom.ps1" provides a separate location for personal configuration.

The loader checks for this file in the parent directory of the runtime root and loads it after the shared modules and platform extension.

This ordering allows personal customization to override or extend functions and settings established earlier in startup.

Personal customization is optional. If the file does not exist, the runtime retains the "NotFound" status without treating its absence as a startup error.

If the file exists but fails to load, the runtime records the failure.

The customization step is attempted independently of core and platform loading success.

8. Error handling and diagnostics

The runtime maintains diagnostic collections and status values during startup.

Diagnostic collections

Variable| Description
"$script:PwshProfileLoadedModules"| Successfully loaded modules and customization files.
"$script:PwshProfileSkippedModules"| Modules skipped because they were missing or their prerequisites were unavailable.
"$script:PwshProfileFailedModules"| Modules and customization files that failed during loading.
"$script:PwshProfileLoadErrors"| Startup errors.
"$script:PwshProfileLoadWarnings"| Startup warnings.

Runtime status

Variable| Purpose
"$script:PwshProfileCoreInitialized"| Indicates whether core initialization succeeded.
"$script:PwshProfilePlatform"| Detected operating system or unsupported status.
"$script:PwshProfilePlatformStatus"| Result of platform extension loading.
"$script:PwshProfileCustomizationStatus"| Result of personal customization discovery and loading.

The loader temporarily sets "$ErrorActionPreference" to "Stop" while dot-sourcing each file. It restores the previous preference in a "finally" block, including when loading fails.

This makes non-terminating errors raised during module loading catchable without permanently changing the user's preference.

The runtime distinguishes between:

- Loaded: The file was loaded successfully.
- Skipped: The file was not loaded because it was missing or a prerequisite was unavailable.
- Failed: An error occurred while loading the file.
- Unsupported: No platform extension was selected for the current operating system.

The loader displays a startup warning summary when errors or warnings have been recorded.

9. Startup behavior and side effects

The entry-point loader does not download software, install dependencies, create directories, or persistently modify environment variables.

However, the modules it loads can configure the current PowerShell session. For example, "01-environment.ps1" can add existing user tool directories to the process PATH.

The distinction is important:

- Startup: Loads configuration and applies session-level behavior.
- Setup: Installs or prepares dependencies.
- Deployment: Installs or updates the managed runtime and profile loader.
- Uninstallation: Removes the managed loader from the PowerShell profile.

These operations have separate responsibilities and should not be treated as interchangeable.

10. Maintenance rules

When changing the runtime:

1. Keep "00-core.ps1" as the required foundation.
2. Declare shared modules explicitly in the loader.
3. Preserve the intended shared module order.
4. Keep operating-system-specific behavior in "profile.d/".
5. Load no more than one platform extension per startup.
6. Keep personal customization separate from managed shared configuration.
7. Record loading failures and skipped modules through the diagnostic collections.
8. Restore temporary preference changes in "finally" blocks.
9. Do not introduce installation or network operations into profile startup.
10. Update this document when the loading sequence, module inventory, or diagnostic contract changes.

Related documentation

- "Architecture overview" (./overview.md)
- "Repository layout" (./repository-layout.md)
- "Platform layer" (./platform-layer.md)
- "Personalization" (./personalization.md)
- "Deployment" (./deployment.md)
