# Troubleshooting pwsh-config

This guide covers common installation, startup, module-loading, platform, and external-tool issues in `pwsh-config`.

The project separates shared profile functionality from operating-system extensions and optional developer tools. A missing optional tool does not necessarily indicate a profile failure.

## 1. Start with basic diagnostics

Open a new PowerShell 7 session and check the version:

```powershell
$PSVersionTable.PSVersion
```

The project requires PowerShell 7.0 or later.

Check the current-host profile path:

```powershell
$PROFILE
```

Check whether the profile file exists:

```powershell
Test-Path -LiteralPath $PROFILE
```

Determine the installed runtime directory:

```powershell
$RuntimePath = Join-Path `
    -Path (Split-Path -Path $PROFILE -Parent) `
    -ChildPath 'pwsh-config'

Test-Path -LiteralPath $RuntimePath
```

If the profile loader is active, inspect the profile status:

```powershell
Get-ProfileStatus
```

Inspect the available profile commands:

```powershell
Get-ProfileHelp
```

The status and help commands provide information about the profile configuration and available commands. Their output depends on which modules loaded successfully.

## 2. Profile does not load

If profile commands are unavailable, first determine whether PowerShell is loading the expected profile.

### Check the profile path

```powershell
$PROFILE
```

PowerShell supports multiple profile locations and scopes. `pwsh-config` deploys its loader to the current user's current-host profile.

Check whether the profile exists and inspect its contents:

```powershell
if (Test-Path -LiteralPath $PROFILE) {
    Get-Content -LiteralPath $PROFILE
}
else {
    Write-Warning 'The current-host profile does not exist.'
}
```

The installed runtime directory should be alongside the profile loader:

```powershell
$RuntimePath = Join-Path `
    -Path (Split-Path -Path $PROFILE -Parent) `
    -ChildPath 'pwsh-config'

Test-Path -LiteralPath $RuntimePath
```

If the runtime directory is missing, verify that deployment completed successfully and that the expected runtime files exist.

### Check the installed loader

Inspect the profile:

```powershell
Get-Content -LiteralPath $PROFILE
```

If it contains personal commands or other custom content, preserve those changes before modifying the file.

Do not replace the entire profile with the managed loader without reviewing its contents.

### Test without profile loading

Start a clean session:

```powershell
pwsh -NoProfile
```

If the problem disappears, investigate the profile loader, its modules, or personal customization.

If the problem remains, investigate PowerShell itself, the operating system, or the external application involved.

## 3. Core module failure

The required core module is:

```text
profile/00-core.ps1
```

It initializes shared profile infrastructure and defines common helper functions.

If the core module is missing or fails, dependent profile initialization may not complete as expected.

Check that the file exists:

```powershell
$CoreModule = Join-Path `
    -Path $RuntimePath `
    -ChildPath 'profile/00-core.ps1'

Test-Path -LiteralPath $CoreModule
```

Inspect the file:

```powershell
Get-Content -LiteralPath $CoreModule
```

If the file is missing or damaged, compare the installed runtime with the repository source and redeploy through the supported deployment process.

Do not copy individual files into the runtime without checking the deployment manifest and file ownership.

## 4. Shared module failure

Shared modules load in an explicit order. The loader handles module-loading attempts independently where possible.

Run:

```powershell
Get-ProfileStatus
```

Review the module states reported by the command. Depending on the diagnostic implementation, these may include:

| Status | Meaning |
|---|---|
| `LOADED` | The module loaded successfully. |
| `SKIPPED` | The loader skipped the module. |
| `FAILED` | The module raised an error during loading. |
| `MISSING` | The expected module file does not exist. |
| `PRESENT / NOT REPORTED LOADED` | The file exists, but the diagnostic output does not report it as loaded. |

Check a specific module:

```powershell
$ModulePath = Join-Path `
    -Path $RuntimePath `
    -ChildPath 'profile/09-prompt.ps1'

Test-Path -LiteralPath $ModulePath
```

Inspect the source:

```powershell
Get-Content -LiteralPath $ModulePath
```

Use the recorded error message to identify the failing command, dependency, or configuration.

Avoid assuming that a missing external executable is the cause of every module failure. Optional tools and module-loading errors are separate diagnostic categories.

## 5. Platform extension not loaded

The loader selects a platform extension based on the operating system.

| Operating system | Expected file |
|---|---|
| Windows | `profile.d/windows.ps1` |
| Linux | `profile.d/linux.ps1` |
| macOS | `profile.d/macos.ps1` |

Check the platform detected by PowerShell:

```powershell
$PSVersionTable.Platform
```

Determine the expected extension:

```powershell
$PlatformFile = if ($IsWindows) {
    'windows.ps1'
}
elseif ($IsLinux) {
    'linux.ps1'
}
elseif ($IsMacOS) {
    'macos.ps1'
}
else {
    $null
}
```

Check whether the file exists:

```powershell
if ($PlatformFile) {
    $PlatformPath = Join-Path `
        -Path $RuntimePath `
        -ChildPath "profile.d/$PlatformFile"

    Test-Path -LiteralPath $PlatformPath
}
```

Inspect the profile status:

```powershell
Get-ProfileStatus
```

### Platform-specific dependencies

Some platform functions depend on operating-system utilities or services.

A function may be available even when one of its external dependencies is missing. In that case, the function may report the dependency problem when invoked.

When investigating a platform-specific failure:

1. Identify the function that failed.
2. Read its implementation to identify the external commands it invokes.
3. Check whether those commands are available.
4. Verify that the current user has the required permissions.
5. Test the function again after resolving the dependency.

For Linux servers and headless environments, desktop utilities may not be installed. Do not assume that a desktop-oriented operation is available on every Linux installation.

## 6. Personal customization fails

The optional personal customization file is:

```text
HETFSCustom.ps1
```

It is located in the parent directory of the installed runtime directory and loads after the shared modules and platform extension.

Check whether it exists:

```powershell
$CustomProfile = Join-Path `
    -Path (Split-Path -Path $RuntimePath -Parent) `
    -ChildPath 'HETFSCustom.ps1'

Test-Path -LiteralPath $CustomProfile
```

Inspect the file:

```powershell
if (Test-Path -LiteralPath $CustomProfile) {
    Get-Content -LiteralPath $CustomProfile
}
```

Inspect the profile status:

```powershell
Get-ProfileStatus
```

If the diagnostic output reports a customization failure, temporarily move the file outside the profile directory and start a new PowerShell session. Preserve a copy before doing so.

If the profile loads successfully without the customization file, investigate its commands and dependencies.

Keep personal configuration separate from the managed runtime.

## 7. External commands are unavailable

Many profile features depend on optional external applications.

A missing executable does not necessarily indicate a failed profile module.

Check whether an application is available:

```powershell
Get-Command git `
    -CommandType Application `
    -ErrorAction SilentlyContinue
```

Use the profile's command discovery helper when available:

```powershell
Find-ProfileCommand git -CommandType Application
```

Check the current process PATH:

```powershell
$env:PATH -split [System.IO.Path]::PathSeparator
```

Check multiple tools:

```powershell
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
```

If an application is installed but unavailable:

1. Confirm its installation path.
2. Check whether that path is included in the current process PATH.
3. Open a new PowerShell session after changing persistent environment variables.
4. Verify the executable with `Get-Command` again.

The profile does not automatically install missing tools during startup.

## 8. Startup warnings and errors

The loader records module and platform loading information in the current session.

Run:

```powershell
Get-ProfileStatus
```

Review the error and warning sections.

Common causes include:

- Missing required core module.
- Missing shared module file.
- Syntax or runtime error in a profile module.
- Missing platform extension.
- Unsupported operating system.
- Error in `HETFSCustom.ps1`.

The loader manages error handling during module loading so that independent modules can be attempted where possible.

Diagnostic state is session-local. Do not assume that errors are written to persistent startup logs or that the project automatically repairs failed modules.

## 9. PowerShell profile and runtime paths do not match

The project deploys the runtime relative to the current-host profile directory.

Inspect both paths:

```powershell
$PROFILE

Split-Path -Path $PROFILE -Parent

Join-Path `
    -Path (Split-Path -Path $PROFILE -Parent) `
    -ChildPath 'pwsh-config'
```

If you use multiple PowerShell hosts, remember that `$PROFILE` can resolve to different files.

A loader installed for one host does not automatically configure every other host.

Run the deployment script from the intended PowerShell host and repository directory:

```powershell
.\setprofile.ps1
```

On Linux or macOS:

```powershell
pwsh ./setprofile.ps1
```

Review the deployment output and manifest before attempting another installation.

## 10. Installation and update problems

If installation or update fails, do not immediately delete the runtime directory or manifest.

The deployment process uses the manifest to identify files managed by the project.

Check the manifest:

```powershell
$ManifestPath = Join-Path `
    -Path $RuntimePath `
    -ChildPath '.pwsh-config-manifest.json'

if (Test-Path -LiteralPath $ManifestPath) {
    Get-Content -LiteralPath $ManifestPath -Raw
}
```

Review the deployment error and check whether:

- The runtime directory exists without a manifest.
- A managed file has been modified.
- An untracked file conflicts with a managed destination.
- The existing profile contains unrelated commands or customizations.
- The source repository is incomplete.

Use the deployment and uninstall scripts according to their supported options. Preserve personal files and review the manifest before removing or replacing managed files.

## 11. Cross-platform troubleshooting

The shared runtime targets Windows, Linux, and macOS, but installation and external-tool setup are not identical across operating systems.

| Area | Windows | Linux | macOS |
|---|---|---|---|
| Shared profile modules | Supported | Supported | Supported |
| Platform extension | `windows.ps1` | `linux.ps1` | `macos.ps1` |
| PowerShell | PowerShell 7+ | PowerShell 7+ | PowerShell 7+ |
| Dependency setup | `setup.ps1` uses WinGet | Use platform package managers as needed | Use platform package managers as needed |
| Platform utilities | Windows-specific commands | Linux utilities | macOS system utilities |

`setup.ps1` is Windows-oriented. Do not use it as a universal dependency installer on Linux or macOS.

For platform-specific behavior, see [Cross-Platform Support](../guides/tools/cross-platform.md).

## 12. Minimal diagnostic report

When reporting a problem, include the following information:

```powershell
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
```

Also include:

- The command that triggered the problem.
- The complete error message.
- The affected operating system.
- Whether the issue occurs with `pwsh -NoProfile`.
- Any relevant changes to personal customization or external tools.

Remove usernames, private paths, tokens, and other sensitive information before sharing diagnostic output publicly.

## 13. Related Documentation

- [Architecture Overview](../architecture/overview.md)
- [Profile Runtime](../architecture/profile-runtime.md)
- [Platform Layer](../architecture/platform-layer.md)
- [Diagnostics](../architecture/diagnostics.md)
- [Tooling Architecture](../architecture/tooling.md)
- [Cross-Platform Support](../guides/tools/cross-platform.md)
- [Customization](./customization.md)
- [Updating](./update.md)
- [Uninstallation](./uninstall.md)

Repository: [hetfs/pwsh-config](https://github.com/hetfs/pwsh-config)
