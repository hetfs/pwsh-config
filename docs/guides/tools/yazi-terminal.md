# Yazi Terminal Integration

## 1. Overview

`pwsh-config` provides PowerShell integration for [Yazi](https://yazi-rs.github.io/), a terminal-based file manager.

The integration connects Yazi with the active PowerShell session through:

- A `y` function that launches Yazi.
- A temporary file that returns the selected directory to PowerShell.
- The `YAZI_CONFIG_HOME` environment variable.
- Default and alternate Yazi configuration variants.

The current implementation is Windows-oriented and requires PowerShell 7 or later. It relies on `yazi.exe`, `$env:USERPROFILE`, and Windows-specific environment-variable persistence.

This integration is not currently a cross-platform shell integration. The cross-platform support of the shared `pwsh-config` runtime does not imply that the Yazi integration scripts or generated function work on Linux and macOS.

## 2. Integration Responsibilities

The integration manages terminal behavior and PowerShell session interaction. It does not manage Yazi's application configuration.

| Responsibility | Description |
|---|---|
| Configuration selection | Selects the default or alternate configuration directory. |
| Environment | Sets `YAZI_CONFIG_HOME` for the current process. |
| Persistence | Stores the selected path in the current user's environment. |
| Shell integration | Defines the `y` function. |
| Directory handoff | Returns PowerShell to the directory selected in Yazi. |
| Cleanup | Removes the temporary directory-handoff file. |

Yazi's application settings, keybindings, plugins, and themes remain in its own configuration files.

## 3. Configuration Variants

The integration supports two configuration variants.

| Variant | Configuration directory |
|---|---|
| `default` | `%USERPROFILE%\.config\yazi` |
| `alternate` | `%USERPROFILE%\.config\yazi-alt` |

The installers accept the `-Variant` parameter.

Install the default variant:

```powershell
.\scripts\config-tools\yazi-terminal-integration.ps1 -Variant default
```

Select the alternate variant:

```powershell
.\scripts\config-tools\yazi-terminal-integration.ps1 -Variant alternate
```

Only `default` and `alternate` are accepted.

The integration assigns the selected directory to `YAZI_CONFIG_HOME`. When the persisted user-level value differs, the integration updates it.

### Environment scope

| Scope | Behavior |
|---|---|
| Current PowerShell process | Updated when the integration code executes. |
| Current user's environment | Updated when the stored value differs. |
| Already-running applications | Not updated automatically. |
| New processes | Normally inherit the updated user environment. |

Changing the variant requires loading the updated integration. Restarting PowerShell is the recommended way to apply profile changes consistently.

## 4. The `y` Function

The integration defines a function named `y` to launch Yazi from PowerShell.

Run Yazi with:

```powershell
y
```

The function uses Yazi's `--cwd-file` option to communicate the final working directory back to PowerShell.

### Directory handoff

The workflow is:

1. Create a temporary file.
2. Launch `yazi.exe` and pass the temporary file path through `--cwd-file`.
3. Wait for Yazi to exit.
4. Read the directory written to the temporary file.
5. Verify that the returned path is non-empty and identifies an existing directory.
6. Change the PowerShell working directory when the returned directory differs from the current location.
7. Remove the temporary file.

The `finally` block ensures that temporary-file cleanup is attempted even when execution encounters an error.

### Passing arguments

Arguments supplied to `y` are forwarded to Yazi.

Open the current directory:

```powershell
y .
```

Open a specific directory:

```powershell
y C:\Users\Administrator\Downloads
```

Use arguments supported by the installed Yazi version.

### Directory validation

The integration validates the returned directory before calling `Set-Location`.

PowerShell does not change location when the returned path is empty, invalid, or does not identify an existing directory.

## 5. Integration Scripts

The repository provides two integration installers. Both support configuration selection but target different PowerShell files.

### 5.1 Standard PowerShell profile integration

**Script:**

```text
scripts/config-tools/yazi-terminal-integration.ps1
```

This installer adds or updates a managed Yazi section in `Microsoft.PowerShell_profile.ps1`.

Run it from the repository root:

```powershell
.\scripts\config-tools\yazi-terminal-integration.ps1
```

Select the alternate configuration:

```powershell
.\scripts\config-tools\yazi-terminal-integration.ps1 -Variant alternate
```

The `-ProfilePath` parameter allows a different target file:

```powershell
.\scripts\config-tools\yazi-terminal-integration.ps1 `
    -ProfilePath 'C:\Users\Administrator\Documents\PowerShell\Microsoft.PowerShell_profile.ps1'
```

The target profile file must already exist.

The installer replaces an existing managed Yazi section or appends one when no matching section exists.

### 5.2 Personal customization integration

**Script:**

```text
scripts/config-tools/yazi-terminal-integration-HETFS.ps1
```

This installer adds or updates the integration in `HETFSCustom.ps1`.

Run it from the repository root:

```powershell
.\scripts\config-tools\yazi-terminal-integration-HETFS.ps1
```

Select the alternate configuration:

```powershell
.\scripts\config-tools\yazi-terminal-integration-HETFS.ps1 -Variant alternate
```

The `-CustomProfilePath` parameter allows a different target file:

```powershell
.\scripts\config-tools\yazi-terminal-integration-HETFS.ps1 `
    -CustomProfilePath 'C:\Users\Administrator\Documents\PowerShell\HETFSCustom.ps1'
```

Unlike the standard profile installer, this script creates the target's parent directory when necessary and creates the customization file if it does not exist.

### Script comparison

| Feature | Standard integration | Personal integration |
|---|---|---|
| Script | `yazi-terminal-integration.ps1` | `yazi-terminal-integration-HETFS.ps1` |
| Default target | Repository `Microsoft.PowerShell_profile.ps1` | Repository `HETFSCustom.ps1` |
| Custom target parameter | `-ProfilePath` | `-CustomProfilePath` |
| Creates missing target | No | Yes |
| Managed section | Yazi Terminal Integration | Yazi Terminal Integration |
| Supports variants | Yes | Yes |
| Supports `-WhatIf` and `-Confirm` | Yes | Yes |

Both installers replace the existing managed section rather than intentionally appending duplicate sections.

Neither installer manages Yazi's application configuration files.

## 6. Profile Ownership

Choose the integration target according to the intended ownership boundary.

### Standard profile

Use the standard integration when the Yazi function should be maintained directly in `Microsoft.PowerShell_profile.ps1`.

This is a separate profile integration from the `pwsh-config` runtime loader. Review the target file before running the installer to avoid conflicting profile ownership.

### Personal customization

Use the HETFSCustom integration when the Yazi function should belong to the personal customization layer.

`HETFSCustom.ps1` is loaded by the `pwsh-config` runtime after shared and platform-specific profile modules. This keeps personal functions separate from the managed runtime.

The repository's `HETFSCustom.ps1` is a reference file. The runtime deployment process does not automatically deploy or manage it.

**Recommendation:** Prefer the HETFSCustom integration when using the project's personal customization layer. Avoid installing the same `y` function into both files.

## 7. Safe Installation and Updates

Both scripts support PowerShell's `ShouldProcess` behavior.

Preview the standard integration:

```powershell
.\scripts\config-tools\yazi-terminal-integration.ps1 -WhatIf
```

Preview the personal integration:

```powershell
.\scripts\config-tools\yazi-terminal-integration-HETFS.ps1 -WhatIf
```

Use `-Confirm` to request confirmation before the write operation:

```powershell
.\scripts\config-tools\yazi-terminal-integration-HETFS.ps1 -Confirm
```

The scripts update the selected profile file. The generated integration code may also persist `YAZI_CONFIG_HOME` when it is subsequently executed.

`-WhatIf` previews the profile-file operation. It does not execute the generated profile code or apply its environment changes.

After installation or an update, restart PowerShell or reload the relevant profile configuration.

## 8. Cross-Platform Considerations

The shared `pwsh-config` runtime supports PowerShell 7 on Windows, Linux, and macOS. This Yazi terminal integration is currently Windows-oriented.

The implementation relies on:

- `yazi.exe`.
- `$env:USERPROFILE`.
- Windows-style `.config` paths.
- The Windows user environment-variable target.

These assumptions must be addressed before using the integration on Linux or macOS.

A cross-platform implementation would need to account for platform-specific executable resolution, home-directory discovery, configuration paths, and environment-variable persistence.

Do not interpret the runtime's cross-platform support as confirmation that these two installer scripts or the generated `y` function are portable.

For the broader runtime compatibility model, see [Cross-platform support](./cross-platform.md).

## 9. Troubleshooting

### Yazi opens the wrong configuration

Inspect the current process value:

```powershell
$env:YAZI_CONFIG_HOME
```

Inspect the persistent user-level value:

```powershell
[Environment]::GetEnvironmentVariable(
    'YAZI_CONFIG_HOME',
    [EnvironmentVariableTarget]::User
)
```

Confirm that the selected variant points to the intended configuration directory.

### The `y` function is unavailable

Check whether the integration section exists in the intended profile file.

Check the active profile path and whether the file exists:

```powershell
$PROFILE
Test-Path -LiteralPath $PROFILE
```

Confirm that the profile containing the integration is loaded. Restart PowerShell after changing the profile.

### Yazi cannot be launched

Check whether the executable is available:

```powershell
Get-Command yazi.exe -CommandType Application
```

If the command is unavailable, install Yazi or correct the executable's `PATH` entry.

### PowerShell does not change directory

Check that the installed Yazi version supports `--cwd-file` and that Yazi writes a valid directory to the handoff file.

The function only changes location when the returned path identifies an existing directory.

### The selected variant does not persist

Inspect the user-level environment value and compare it with the current process value.

Remember that existing applications do not automatically receive environment changes made after they started. Restart PowerShell after changing the persisted configuration.

## 10. Related Documentation

### Yazi guides

- [Yazi overview](./yazi.md)
- [Yazi CLI and package management](./yazi-cli.md)
- [Yazi plugins and extensions](./yazi-plugins.md)

### PowerShell documentation

- [Customization guide](../../operations/customization.md)
- [Cross-platform support](./cross-platform.md)
- [Personalization architecture](../../architecture/personalization.md)
- [Tooling architecture](../../architecture/tooling.md)
- [Installation design](../../architecture/installation-design.md)

### External documentation

- [Yazi official documentation](https://yazi-rs.github.io/docs/)
- [Yazi installation](https://yazi-rs.github.io/docs/installation/)
- [Yazi CLI](https://yazi-rs.github.io/docs/cli/)

## 11. Summary

The Yazi terminal integration provides a PowerShell `y` function, configuration-variant selection, persistent `YAZI_CONFIG_HOME` configuration, and directory handoff after Yazi exits.

Use the standard integration for direct profile configuration or the HETFSCustom integration to keep the function within the personal customization layer.

Do not install both integrations unless you have a deliberate reason to manage the same function in two places.
