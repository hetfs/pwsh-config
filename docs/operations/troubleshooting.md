Troubleshooting pwsh-config

This guide covers common installation, startup, module-loading, platform, and external-tool issues in "pwsh-config".

The project separates shared profile functionality from operating-system extensions and optional developer tools. A missing optional tool does not necessarily indicate a profile failure.

1. Start with basic diagnostics

Open a new PowerShell 7 session and check the version:

$PSVersionTable.PSVersion

The project requires PowerShell 7.0 or later.

Check the current-host profile path:

$PROFILE

Check whether the profile file exists:

Test-Path -LiteralPath $PROFILE

Check the installed runtime directory:

$RuntimePath = Join-Path `
    -Path (Split-Path -Path $PROFILE -Parent) `
    -ChildPath 'pwsh-config'

Test-Path -LiteralPath $RuntimePath

If the profile loader is active, run:

Get-ProfileStatus

You can also use the short alias:

pss

The status command reports:

- Profile directory availability.
- Shared module status.
- Platform extension status.
- Personal customization status.
- Recorded load errors and warnings.
- Available profile command groups.
- Optional external tools.

For the command inventory, run:

Get-ProfileHelp

Or use:

ph

2. Profile does not load

If profile commands are unavailable, first determine whether PowerShell is loading the expected profile.

Check the profile path

$PROFILE

PowerShell supports multiple profile locations and scopes. "pwsh-config" deploys the loader to the current user's current-host profile.

Check the file:

if (Test-Path -LiteralPath $PROFILE) {
    Get-Content -LiteralPath $PROFILE
}
else {
    Write-Warning 'The current-host profile does not exist.'
}

The managed loader should reference the installed runtime directory:

$ProfileRuntimeRoot = Join-Path `
    -Path (Split-Path -Path $PROFILE -Parent) `
    -ChildPath 'pwsh-config'

$ProfileEntryPoint = Join-Path `
    -Path $ProfileRuntimeRoot `
    -ChildPath 'Microsoft.PowerShell_profile.ps1'

Test-Path -LiteralPath $ProfileEntryPoint

If the runtime entry point is missing, verify that deployment completed successfully and that the runtime directory contains the expected files.

Check the installed loader

Inspect the profile:

Get-Content -LiteralPath $PROFILE

If it contains personal commands or other custom content, preserve those changes before modifying the file.

Do not replace the entire profile with the managed loader without reviewing its contents.

Test without profile loading

Start a clean session:

pwsh -NoProfile

If the problem disappears, investigate the profile loader, its modules, or personal customization.

If the problem remains, investigate PowerShell itself, the operating system, or the external application involved.

3. Core module failure

The required core module is:

profile/00-core.ps1

It initializes shared profile infrastructure and defines common helper functions.

If the core module is missing or fails:

- Shared profile modules are skipped.
- The platform extension is skipped.
- The loader records an error.
- Personal customization is still attempted.

Check that the file exists:

$CoreModule = Join-Path `
    -Path $RuntimePath `
    -ChildPath 'profile/00-core.ps1'

Test-Path -LiteralPath $CoreModule

Inspect the file:

Get-Content -LiteralPath $CoreModule

If the file is missing or damaged, compare the installed runtime with the repository source and redeploy through the supported deployment process.

Do not copy individual files into the runtime without checking the deployment manifest and file ownership.

4. Shared module failure

Shared modules load in an explicit order. Each module is loaded independently.

A missing or failed optional module does not automatically prevent later shared modules from loading.

Run:

Get-ProfileStatus

Look for these module states:

Status| Meaning
"LOADED"| The module loaded successfully.
"SKIPPED"| The loader skipped the module.
"FAILED"| The module raised an error during loading.
"MISSING"| The expected module file does not exist.
"PRESENT / NOT REPORTED LOADED"| The file exists, but the loader did not record it as loaded.

Check a specific module:

$ModulePath = Join-Path `
    -Path $RuntimePath `
    -ChildPath 'profile/09-prompt.ps1'

Test-Path -LiteralPath $ModulePath

Inspect the source:

Get-Content -LiteralPath $ModulePath

Use the recorded error message to identify the failing command, dependency, or configuration.

Avoid assuming that a missing external executable is the cause of every module failure. Optional tools and module-loading errors are separate diagnostic categories.

5. Platform extension not loaded

The loader selects one platform extension based on the operating system:

Operating system| Expected file
Windows| "profile.d/windows.ps1"
Linux| "profile.d/linux.ps1"
macOS| "profile.d/macOS.ps1"

Check the platform detected by PowerShell:

$PSVersionTable.Platform

Check the expected extension:

$PlatformFile = if ($IsWindows) {
    'windows.ps1'
}
elseif ($IsLinux) {
    'linux.ps1'
}
elseif ($IsMacOS) {
    'macOS.ps1'
}
else {
    $null
}

if ($PlatformFile) {
    $PlatformPath = Join-Path `
        -Path $RuntimePath `
        -ChildPath "profile.d/$PlatformFile"

    Test-Path -LiteralPath $PlatformPath
}

Then inspect the loader status:

Get-ProfileStatus

Linux and macOS filename casing

On case-sensitive filesystems, filenames must match exactly.

For macOS, the expected filename is:

macOS.ps1

Do not rename it to "macos.ps1" or "MacOS.ps1".

Platform-specific dependencies

Some platform functions depend on operating-system utilities.

Examples include:

Function| Platform| Dependency
"Remove-ToTrash"| Linux| "gio" or "trash-put"
"Remove-ToTrash"| macOS| "osascript" and Finder
"Get-Uptime"| Linux| "/proc/uptime"
"Get-Uptime"| macOS| "sysctl"
"Get-SystemInfo"| Linux| "uname" and "/etc/os-release"
"Get-SystemInfo"| macOS| "sw_vers" and "uname"
"Clear-DnsCache"| Linux| "resolvectl", "systemd-resolve", or "nscd"
"Clear-DnsCache"| macOS| "dscacheutil" and "killall"

A platform function can be available even when a required external utility is missing. In that case, the function reports the dependency problem when invoked.

For Linux servers and headless environments, desktop Trash utilities may not be installed. Install a compatible utility or avoid using "Remove-ToTrash" in that environment.

6. Personal customization fails

The optional personal customization file is:

HETFSCustom.ps1

It is located in the parent directory of the installed runtime directory and loads after the shared modules and platform extension.

Check whether it exists:

$CustomProfile = Join-Path `
    -Path (Split-Path -Path $RuntimePath -Parent) `
    -ChildPath 'HETFSCustom.ps1'

Test-Path -LiteralPath $CustomProfile

Inspect the file:

Get-Content -LiteralPath $CustomProfile

Check its status:

Get-ProfileStatus

Look for:

HETFSCustom.ps1: Failed

If customization fails, temporarily move the file outside the profile directory and start a new PowerShell session. Preserve a copy before doing so.

If the profile loads successfully without the customization file, investigate its commands and dependencies.

Keep personal configuration separate from the managed runtime.

7. External commands are unavailable

Many profile features depend on optional external applications.

A missing executable does not necessarily indicate a failed profile module.

Check whether an application is available:

Get-Command git -CommandType Application -ErrorAction SilentlyContinue

Use the profile's command discovery helper:

Find-ProfileCommand git -CommandType Application

Or search with the short alias:

pc git -CommandType Application

Check the current process PATH:

$env:PATH -split [System.IO.Path]::PathSeparator

Check multiple tools:

$Tools = @(
    'git',
    'starship',
    'eza',
    'docker',
    'bat',
    'rg',
    'delta',
    'fzf',
    'zoxide',
    'yazi'
)

foreach ($Tool in $Tools) {
    $Command = Get-Command `
        -Name $Tool `
        -CommandType Application `
        -ErrorAction SilentlyContinue

    [PSCustomObject]@{
        Tool      = $Tool
        Available = $null -ne $Command
        Path      = if ($Command) { $Command.Source } else { $null }
    }
}

If an application is installed but unavailable:

1. Confirm its installation path.
2. Check whether that path is included in the current process PATH.
3. Open a new PowerShell session after changing persistent environment variables.
4. Verify the executable with "Get-Command" again.

The profile does not automatically install missing tools during startup.

8. Startup warnings and errors

The loader records module and platform loading information in the current session.

Run:

Get-ProfileStatus

Review the "LOAD ERRORS" and warning sections.

Common causes include:

- Missing required core module.
- Missing shared module file.
- Syntax or runtime error in a profile module.
- Missing platform extension.
- Unsupported operating system.
- Error in "HETFSCustom.ps1".

The loader temporarily sets "$ErrorActionPreference" to "Stop" while dot-sourcing each module. It restores the previous value after each loading attempt.

This helps the loader catch terminating errors and continue with independent modules where possible.

The diagnostic state is session-local. The project does not provide persistent startup logs or automatic repair.

9. PowerShell profile and runtime paths do not match

The project deploys the runtime relative to the current-host profile directory.

Inspect both paths:

$PROFILE

Split-Path -Path $PROFILE -Parent

Join-Path `
    -Path (Split-Path -Path $PROFILE -Parent) `
    -ChildPath 'pwsh-config'

If you use multiple PowerShell hosts, remember that "$PROFILE" can resolve to different files.

A loader installed for one host does not automatically configure every other host.

Run the deployment script from the intended PowerShell host:

.\setprofile.ps1

On Linux or macOS, from the repository directory:

pwsh ./setprofile.ps1

Review the deployment output and manifest before attempting another installation.

10. Installation and update problems

If installation or update fails, do not immediately delete the runtime directory or manifest.

The deployment process uses the manifest to identify files managed by the project.

Check the manifest:

$ManifestPath = Join-Path `
    -Path $RuntimePath `
    -ChildPath '.pwsh-config-manifest.json'

if (Test-Path -LiteralPath $ManifestPath) {
    Get-Content -LiteralPath $ManifestPath -Raw
}

Review the deployment error and check whether:

- The runtime directory exists without a manifest.
- A managed file has been modified.
- An untracked file conflicts with a managed destination.
- The existing profile contains an unrelated loader.
- The source repository is incomplete.

Use the deployment guide for recovery and update procedures.

- "Installation" (install.md)
- "Updating" (update.md)
- "Uninstalling" (uninstall.md)

Bootstrap limitation: "bootstrap.ps1" currently has a project-root validation file list that differs from the managed file list used by "setprofile.ps1". If bootstrap rejects the current repository contents, use the direct deployment workflow while this consistency issue remains unresolved. Do not assume the bootstrap path is working until that validation is corrected.

11. Cross-platform troubleshooting

The shared runtime targets Windows, Linux, and macOS, but installation and external-tool setup are not identical across operating systems.

Area| Windows| Linux| macOS
Shared profile modules| Supported| Supported| Supported
Platform extension| "windows.ps1"| "linux.ps1"| "macOS.ps1"
PowerShell| PowerShell 7+| PowerShell 7+| PowerShell 7+
Project dependency setup| "setup.ps1" uses WinGet| Use platform package managers as needed| Use platform package managers as needed
Platform utilities| Windows-specific commands| Linux utilities| macOS system utilities

"setup.ps1" is Windows-oriented. Do not use it as a universal dependency installer on Linux or macOS.

For platform-specific installation guidance, see "Cross-platform support" (../guides/cross-platform.md).

12. Minimal diagnostic report

When reporting a problem, include the following information:

Write-Host 'PowerShell version:'
$PSVersionTable.PSVersion

Write-Host "`nOperating system:"
$PSVersionTable.OS

Write-Host "`nCurrent-host profile:"
$PROFILE

Write-Host "`nRuntime directory:"
$RuntimePath

Write-Host "`nProfile status:"
Get-ProfileStatus

Also include:

- The command that triggered the problem.
- The complete error message.
- The affected operating system.
- Whether the issue occurs with "pwsh -NoProfile".
- Any relevant changes to personal customization or external tools.

Remove usernames, private paths, tokens, and other sensitive information before sharing diagnostic output publicly.

Related documentation

- "Architecture overview" (../architecture/overview.md)
- "Profile runtime" (../architecture/profile-runtime.md)
- "Platform layer" (../architecture/platform-layer.md)
- "Diagnostics" (../architecture/diagnostics.md)
- "Tooling" (../architecture/tooling.md)
- "Cross-platform support" (../guides/cross-platform.md)
- "Installation" (install.md)
- "Updating" (update.md)
- "Uninstalling" (uninstall.md)

Repository: "hetfs/pwsh-config" (https://github.com/hetfs/pwsh-config)
