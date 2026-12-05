# Yazi Terminal Integration

## 1. Overview

The `pwsh-config` project provides PowerShell integration for Yazi, a terminal-based file manager.

The integration supports two configuration variants:

- **Default** — the standard Yazi configuration.
- **Alternate** — a separate Yazi configuration managed by the project.

The configuration is Windows-first and targets PowerShell 7 or later.

It provides two main functions:

- Selects the Yazi configuration directory through `YAZI_CONFIG_HOME`.
- Defines a PowerShell `y` function that launches Yazi and returns the shell to the directory selected when Yazi exits.

Repository:

https://github.com/hetfs/pwsh-config

---

## 2. Configuration Variants

The integration supports two Yazi configuration directories.

| Variant | Configuration directory |
|---|---|
| `default` | `%USERPROFILE%\.config\yazi` |
| `alternate` | `%USERPROFILE%\.config\yazi-alt` |

The selected variant is controlled by:

```powershell
$YaziConfigVariant = 'default'
```

To use the alternate configuration:

```powershell
$YaziConfigVariant = 'alternate'
```

The value must be either `default` or `alternate`.

An unsupported value causes the configuration to throw an error rather than silently selecting an unintended directory.

### 2.1 Configuration directory selection

The configuration script resolves the selected variant to its corresponding directory.

For example, when the default variant is selected:

```powershell
$YaziConfigHome = Join-Path $env:USERPROFILE '.config\yazi'
```

When the alternate variant is selected:

```powershell
$YaziConfigHome = Join-Path $env:USERPROFILE '.config\yazi-alt'
```

The resolved directory is assigned to `YAZI_CONFIG_HOME`.

---

## 3. Environment Configuration

The integration uses the `YAZI_CONFIG_HOME` environment variable to tell Yazi which configuration directory to use.

### 3.1 Current PowerShell session

The selected configuration is applied immediately to the current PowerShell process:

```powershell
$env:YAZI_CONFIG_HOME = $YaziConfigHome
```

This allows Yazi launched from the current session to use the selected configuration directory.

### 3.2 Persistent user environment

The integration also stores the selected path in the current user's environment:

```powershell
[Environment]::SetEnvironmentVariable(
    'YAZI_CONFIG_HOME',
    $YaziConfigHome,
    [EnvironmentVariableTarget]::User
)
```

Before writing the value, the script checks whether the persisted user environment already contains the selected path.

If the value differs, it updates the user-level environment variable.

This allows the selected Yazi configuration to remain active in future PowerShell sessions and other applications that inherit the updated user environment.

### 3.3 Environment behavior

| Environment | Behavior |
|---|---|
| Current PowerShell process | Updated immediately. |
| Current user's persistent environment | Updated when the stored value differs. |
| Other already-running applications | Not automatically updated. |
| New processes | Normally inherit the updated user environment. |

Changing the selected variant in the script does not automatically update the environment of applications that are already running.

---

## 4. PowerShell Shell Integration

The integration defines a PowerShell function named `y`.

```powershell
function y {
    $tmp = (New-TemporaryFile).FullName

    try {
        yazi.exe @args --cwd-file="$tmp"

        if ([IO.File]::Exists($tmp)) {
            $cwd = [IO.File]::ReadAllText(
                $tmp,
                [Text.Encoding]::UTF8
            ).Trim()

            if (
                -not [string]::IsNullOrWhiteSpace($cwd) -and
                $cwd -ne $PWD.Path -and
                (Test-Path -LiteralPath $cwd -PathType Container)
            ) {
                Set-Location -LiteralPath $cwd
            }
        }
    }
    finally {
        Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
    }
}
```

The function provides a convenient way to launch Yazi from PowerShell while preserving the directory selected inside the file manager.

### 4.1 Why a PowerShell function is used

Launching Yazi directly from PowerShell does not automatically change the parent shell's working directory when Yazi exits.

The `y` function handles this by using a temporary file to communicate the final directory back to PowerShell.

### 4.2 Directory return workflow

The function follows this sequence:

1. Creates a temporary file.
2. Launches `yazi.exe` with the arguments supplied to `y`.
3. Passes the temporary file path to Yazi through `--cwd-file`.
4. Waits for Yazi to exit.
5. Reads the directory written to the temporary file.
6. Validates that the returned path is not empty and points to an existing directory.
7. Changes the PowerShell working directory when the returned directory differs from the current location.
8. Removes the temporary file.

The temporary file is removed in the `finally` block so cleanup is attempted even if an error occurs during execution.

### 4.3 Directory validation

Before changing the shell's working directory, the function checks that:

- The returned path is not empty.
- The returned path differs from the current directory.
- The returned path exists.
- The returned path is a directory.

If these conditions are not satisfied, PowerShell remains in its current location.

---

## 5. Usage

After the integration has been loaded into the PowerShell session, launch Yazi with:

```powershell
y
```

Yazi opens using the selected configuration variant.

When Yazi exits, PowerShell changes to the directory selected inside Yazi, provided the returned path is valid.

### 5.1 Passing arguments

The function forwards arguments supplied to `y` to `yazi.exe`.

For example:

```powershell
y .
```

or:

```powershell
y C:\Users\Administrator\Downloads
```

The arguments are forwarded to Yazi before the `--cwd-file` option is appended by the function.

Use arguments supported by the installed Yazi version.

---

## 6. Selecting the Default Configuration

To use the standard Yazi configuration, set:

```powershell
$YaziConfigVariant = 'default'
```

The integration resolves the configuration directory to:

```text
%USERPROFILE%\.config\yazi
```

The corresponding environment variable becomes:

```text
YAZI_CONFIG_HOME=%USERPROFILE%\.config\yazi
```

This variant is intended for the standard Yazi configuration environment.

---

## 7. Selecting the Alternate Configuration

To use the project-managed alternate configuration, set:

```powershell
$YaziConfigVariant = 'alternate'
```

The integration resolves the configuration directory to:

```text
%USERPROFILE%\.config\yazi-alt
```

The corresponding environment variable becomes:

```text
YAZI_CONFIG_HOME=%USERPROFILE%\.config\yazi-alt
```

The alternate configuration allows the project to maintain its own Yazi configuration, package manifest, plugins, and flavors separately from the default configuration.

The alternate configuration is prepared through the project's Yazi installation and plugin scripts.

---

## 8. Configuration Maintenance

The PowerShell integration should remain separate from Yazi's application configuration.

The integration is responsible for:

- Selecting the configuration variant.
- Setting `YAZI_CONFIG_HOME`.
- Persisting the selected configuration path.
- Providing the `y` shell function.
- Returning the PowerShell session to Yazi's final directory.

Yazi-specific settings should remain in the appropriate Yazi configuration files.

The project maintains Yazi configuration and package documentation in:

- `docs/Yazi-CLI-package-management.md`
- `docs/yazi-plugins.md`
- `docs/keybindings.md`

The alternate configuration installation workflow is maintained by:

`scripts/install-tools/yazi-alt-install.ps1`

The plugin installation workflow is maintained by:

`scripts/install-tools/yazi-plugins-install.ps1`

---

## 9. Troubleshooting

### Yazi opens the wrong configuration

Check the selected variant:

```powershell
$YaziConfigVariant
```

Check the current process environment:

```powershell
$env:YAZI_CONFIG_HOME
```

Check the persisted user environment:

```powershell
[Environment]::GetEnvironmentVariable(
    'YAZI_CONFIG_HOME',
    [EnvironmentVariableTarget]::User
)
```

Ensure the selected variant matches the intended configuration directory.

### The `y` function is not available

Confirm that the PowerShell profile loads the script containing the Yazi terminal integration.

After modifying the profile, open a new PowerShell session or reload the relevant profile configuration.

### PowerShell does not change directory after Yazi exits

Check that:

- `yazi.exe` is available.
- Yazi exits normally.
- The `--cwd-file` option is supported by the installed Yazi version.
- The returned directory exists.

The function only changes location when the temporary file contains a valid existing directory.

---

## 10. Summary

The Yazi terminal integration connects Yazi's configuration selection and directory navigation behavior with PowerShell.

It provides:

- A `default` configuration variant.
- An `alternate` configuration variant.
- Current-session and persistent `YAZI_CONFIG_HOME` configuration.
- A `y` PowerShell function for launching Yazi.
- Automatic return to the directory selected inside Yazi.
- Temporary-file cleanup after the Yazi session ends.

This integration keeps Yazi's application configuration separate from the PowerShell profile while providing a consistent terminal workflow.
