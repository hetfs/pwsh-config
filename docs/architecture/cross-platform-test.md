# Cross-Platform Profile Extension Test Plan

## 1. Purpose

This document defines the validation procedures for all three platform-specific PowerShell extensions in `pwsh-config`.

The objective is to verify that each extension:

- Parses without PowerShell syntax errors.
- Loads only on its intended operating system.
- Registers its expected functions and aliases.
- Returns valid platform-specific system information.
- Handles file removal operations safely.
- Manages DNS cache operations correctly.
- Supports repeat loading without introducing registration problems.
- Handles platform-specific permissions and elevation requirements.

Validation must be performed on the native operating system. Parser validation from another platform confirms syntax validity but does not establish native runtime compatibility.

## 2. Supported platforms

| Platform | Extension | Native environment |
|---|---|---|
| Windows | `profile.d/windows.ps1` | Windows with PowerShell 7+ |
| Linux | `profile.d/linux.ps1` | Linux with PowerShell 7+ |
| macOS | `profile.d/macOS.ps1` | macOS with PowerShell 7+ |

The extension filenames must match the repository exactly. This is particularly important on case-sensitive filesystems.

## 3. Test prerequisites

Before running the tests, confirm the following:

- PowerShell 7.0 or later is installed.
- The `pwsh-config` repository is available locally.
- The relevant platform extension exists.
- The test environment is running on the operating system being tested.
- Required native utilities are available.
- Elevated permissions are available for tests that require them.
- A temporary test directory is available for file operations.

### 3.1 Identify the test environment

Run:

```powershell
$PSVersionTable

[PSCustomObject]@{
    OperatingSystem = [System.Runtime.InteropServices.RuntimeInformation]::OSDescription
    Platform        = [System.Runtime.InteropServices.RuntimeInformation]::OSPlatform
    IsWindows       = $IsWindows
    IsLinux         = $IsLinux
    IsMacOS         = $IsMacOS
    ProcessArch     = [System.Runtime.InteropServices.RuntimeInformation]::ProcessArchitecture
}
```

Record the PowerShell version, operating system, architecture, and test date.

### 3.2 Resolve the platform extension

From the repository root:

```powershell
$ExtensionPaths = @{
    Windows = '.\profile.d\windows.ps1'
    Linux   = '.\profile.d\linux.ps1'
    macOS   = '.\profile.d\macOS.ps1'
}

$CurrentPlatform = if ($IsWindows) {
    'Windows'
}
elseif ($IsLinux) {
    'Linux'
}
elseif ($IsMacOS) {
    'macOS'
}
else {
    throw 'Unsupported operating system.'
}

$ExtensionPath = $ExtensionPaths[$CurrentPlatform]

if (-not (Test-Path -LiteralPath $ExtensionPath -PathType Leaf)) {
    throw "Platform extension not found: $ExtensionPath"
}

[PSCustomObject]@{
    Platform     = $CurrentPlatform
    Extension    = $ExtensionPath
    Exists       = $true
    ResolvedPath = (Resolve-Path -LiteralPath $ExtensionPath).Path
}
```

This test identifies the extension expected for the current operating system.

## 4. PowerShell syntax validation

Every platform extension must pass PowerShell parser validation.

### 4.1 Validate the current platform extension

Run:

```powershell
$Tokens = $null
$ParseErrors = $null

[System.Management.Automation.Language.Parser]::ParseFile(
    (Resolve-Path -LiteralPath $ExtensionPath).Path,
    [ref]$Tokens,
    [ref]$ParseErrors
) | Out-Null

if ($ParseErrors.Count -gt 0) {
    $ParseErrors | Format-List Message, Extent
    throw "Parser validation failed: $ExtensionPath"
}

'PASS: No PowerShell parser errors.'
```

### 4.2 Validate all platform extensions

This test can run on any supported operating system:

```powershell
$Extensions = @(
    '.\profile.d\windows.ps1'
    '.\profile.d\linux.ps1'
    '.\profile.d\macOS.ps1'
)

$Results = foreach ($Extension in $Extensions) {
    if (-not (Test-Path -LiteralPath $Extension -PathType Leaf)) {
        [PSCustomObject]@{
            Extension = $Extension
            Status    = 'MISSING'
            Errors    = 0
        }

        continue
    }

    $Tokens = $null
    $ParseErrors = $null

    [System.Management.Automation.Language.Parser]::ParseFile(
        (Resolve-Path -LiteralPath $Extension).Path,
        [ref]$Tokens,
        [ref]$ParseErrors
    ) | Out-Null

    [PSCustomObject]@{
        Extension = $Extension
        Status    = if ($ParseErrors.Count -eq 0) { 'PASS' } else { 'FAIL' }
        Errors    = $ParseErrors.Count
    }

    if ($ParseErrors.Count -gt 0) {
        $ParseErrors | Format-List Message, Extent
    }
}

$Results | Format-Table -AutoSize
```

**Acceptance criteria:**

- All three files exist.
- All three files pass parser validation.
- No syntax errors are reported.

Parser validation does not replace native runtime testing.

## 5. Platform isolation

Platform isolation ensures that an extension registers platform-specific commands only on its intended operating system.

### 5.1 Define expected platform commands

Record the platform-specific functions and aliases implemented by each extension.

Use the following table as the test inventory:

| Platform | Expected extension |
|---|---|
| Windows | `profile.d/windows.ps1` |
| Linux | `profile.d/linux.ps1` |
| macOS | `profile.d/macOS.ps1` |

The actual function and alias names must be taken from the corresponding extension files. Do not assume that similarly named functions have identical implementations across platforms.

### 5.2 Verify platform detection

Run:

```powershell
[PSCustomObject]@{
    Windows = $IsWindows
    Linux   = $IsLinux
    macOS   = $IsMacOS
}
```

**Acceptance criteria:**

- Exactly one supported platform indicator is true.
- The detected operating system matches the native test environment.

### 5.3 Verify extension isolation

Inspect the functions and aliases registered before and after loading the current platform extension.

Example:

```powershell
$BeforeFunctions = @(
    Get-Command -CommandType Function |
        Select-Object -ExpandProperty Name
)

$BeforeAliases = @(
    Get-Command -CommandType Alias |
        Select-Object -ExpandProperty Name
)

. $ExtensionPath

$AfterFunctions = @(
    Get-Command -CommandType Function |
        Select-Object -ExpandProperty Name
)

$AfterAliases = @(
    Get-Command -CommandType Alias |
        Select-Object -ExpandProperty Name
)

$NewFunctions = @(
    $AfterFunctions | Where-Object {
        $_ -notin $BeforeFunctions
    }
)

$NewAliases = @(
    $AfterAliases | Where-Object {
        $_ -notin $BeforeAliases
    }
)

[PSCustomObject]@{
    Platform         = $CurrentPlatform
    NewFunctions     = $NewFunctions -join ', '
    NewAliases       = $NewAliases -join ', '
    FunctionCount    = $NewFunctions.Count
    AliasCount       = $NewAliases.Count
}
```

Compare the registered commands with the expected inventory for the current platform.

Also verify that the extension does not register commands belonging exclusively to another platform.

**Acceptance criteria:**

- The expected platform extension loads successfully.
- Expected platform-specific functions and aliases are registered.
- No unintended platform-specific commands are registered.
- Shared profile commands remain available.

## 6. Function registration

Each platform extension must register its documented public functions and aliases.

### 6.1 Inspect registered commands

After loading the current extension, inspect its public commands:

```powershell
Get-Command -CommandType Function |
    Sort-Object Name |
    Format-Table Name, CommandType -AutoSize
```

Inspect aliases:

```powershell
Get-Command -CommandType Alias |
    Sort-Object Name |
    Format-Table Name, Definition -AutoSize
```

### 6.2 Verify expected commands

Create an expected command inventory from the actual extension implementation.

Example:

```powershell
$ExpectedFunctions = @(
    'Get-Uptime'
    'Get-SystemInfo'
)

$ExpectedAliases = @(
    'Start-AdminShell'
)

$FunctionResults = foreach ($Name in $ExpectedFunctions) {
    [PSCustomObject]@{
        Name   = $Name
        Exists = [bool](
            Get-Command -Name $Name -CommandType Function -ErrorAction SilentlyContinue
        )
    }
}

$AliasResults = foreach ($Name in $ExpectedAliases) {
    [PSCustomObject]@{
        Name   = $Name
        Exists = [bool](
            Get-Command -Name $Name -CommandType Alias -ErrorAction SilentlyContinue
        )
    }
}

$FunctionResults | Format-Table -AutoSize
$AliasResults | Format-Table -AutoSize
```

Adjust the expected command lists for each platform. The example names are not a substitute for inspecting the complete public command inventory.

**Acceptance criteria:**

- Every documented public function is registered.
- Every documented alias is registered.
- Aliases point to the intended functions.
- No unexpected registration failures occur.

## 7. System information and uptime

Test system information and uptime independently on each native platform.

### 7.1 Uptime

Run:

```powershell
Get-Uptime
```

**Acceptance criteria:**

- The command completes without an error.
- The result represents the current system uptime.
- The returned value is valid and meaningful.
- The result is consistent with the native operating system.

### 7.2 System information

Run:

```powershell
Get-SystemInfo | Format-List *
```

**Acceptance criteria:**

- The command completes without an error.
- Operating system information is returned.
- Hardware or host information is returned where supported.
- Platform-specific fields contain valid values.
- Unsupported fields are handled without causing command failure.

Do not require identical output properties across platforms. Each extension may expose information appropriate to its operating system.

## 8. File removal and DNS cache operations

These tests verify safe operation, including preview behavior and actual execution.

Use temporary test resources. Do not test destructive operations against important user files or production system resources.

### 8.1 File removal with WhatIf

Create a temporary test file:

```powershell
$TestDirectory = Join-Path ([System.IO.Path]::GetTempPath()) 'pwsh-config-tests'

New-Item -Path $TestDirectory -ItemType Directory -Force | Out-Null

$TestFile = Join-Path $TestDirectory 'remove-test.txt'

'pwsh-config test file' |
    Set-Content -LiteralPath $TestFile

Test-Path -LiteralPath $TestFile
```

Expected result:

```text
True
```

Run the platform's file removal function with `-WhatIf`:

```powershell
Remove-ToRecycleBin -LiteralPath $TestFile -WhatIf
```

Verify that the file remains:

```powershell
Test-Path -LiteralPath $TestFile
```

Expected result:

```text
True
```

**Acceptance criteria:**

- The command displays the proposed operation.
- The file remains present.
- No destructive operation occurs during the preview.

### 8.2 Actual file removal

Run the actual operation:

```powershell
Remove-ToRecycleBin -LiteralPath $TestFile -Confirm:$false
```

Verify the result:

```powershell
Test-Path -LiteralPath $TestFile
```

Expected result:

```text
False
```

**Acceptance criteria:**

- The file is moved to the platform's intended Trash or Recycle Bin mechanism.
- The original path no longer exists.
- The operation does not silently fall back to permanent deletion.
- Errors are reported clearly when the native removal mechanism is unavailable.

The function name is shared in this test plan. The underlying implementation may differ by platform.

If the operating system or environment does not support the intended Trash mechanism, record the test as unsupported or failed according to the documented function contract. Do not substitute permanent deletion and mark it as a pass.

### 8.3 DNS cache WhatIf

Run:

```powershell
Clear-DnsCache -WhatIf
```

**Acceptance criteria:**

- The command displays the proposed DNS cache operation.
- No DNS cache clearing command is executed.
- The function respects PowerShell's `ShouldProcess` behavior.

### 8.4 DNS cache integration

Run:

```powershell
Clear-DnsCache -Confirm:$false
```

Verify the result using the platform's native DNS cache management mechanism.

Expected native mechanisms include:

| Platform | Native mechanism |
|---|---|
| Windows | `ipconfig.exe /flushdns` |
| Linux | Depends on the active resolver or DNS cache service |
| macOS | Native DNS cache management commands supported by the tested macOS version |

**Acceptance criteria:**

- The platform-specific implementation uses an appropriate native mechanism.
- The required utility or service is available.
- The operation completes successfully.
- Native command failures are reported.
- The function does not report success merely because a command was invoked.

For Linux, record the resolver or DNS cache service used by the test environment. Systems using different resolver configurations may require different implementations.

For macOS, record the macOS version and the native DNS cache operation used.

## 9. Elevated PowerShell

Elevation behavior must be tested independently on each platform.

### 9.1 Verify the elevation command

Inspect the registered function:

```powershell
Get-Command Start-AdminPowerShell -ErrorAction SilentlyContinue
```

If the platform provides the compatibility alias, inspect it:

```powershell
Get-Alias Start-AdminShell -ErrorAction SilentlyContinue
```

### 9.2 Windows elevation

On Windows, run:

```powershell
Start-AdminPowerShell
```

Inside the elevated session, verify administrator identity:

```powershell
$isAdministrator = (
    [Security.Principal.WindowsPrincipal]::new(
        [Security.Principal.WindowsIdentity]::GetCurrent()
    )
).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator
)

$isAdministrator
```

Expected result:

```text
True
```

Also verify the PowerShell version:

```powershell
$PSVersionTable.PSVersion
```

**Acceptance criteria:**

- An elevated PowerShell session opens.
- The session uses the expected PowerShell executable.
- Administrator identity verification returns `True`.

### 9.3 Linux elevation

On Linux, verify the documented elevation implementation, such as its use of `sudo`.

If the extension provides an administrative shell command, test it in a controlled environment.

Inside the elevated session:

```powershell
$id = & id -u

$id
```

Expected result:

```text
0
```

**Acceptance criteria:**

- The elevation command uses the documented mechanism.
- The elevated process runs with the expected privileges.
- Failure to obtain elevation is reported clearly.

### 9.4 macOS elevation

On macOS, verify the documented elevation implementation, such as its use of `sudo`.

Inside the elevated session:

```powershell
$id = & id -u

$id
```

Expected result:

```text
0
```

**Acceptance criteria:**

- The elevation command uses the documented mechanism.
- The elevated process runs with the expected privileges.
- Failure to obtain elevation is reported clearly.

Do not assume that Windows administrator checks apply to Linux or macOS.

## 10. Re-sourcing and compatibility

The platform extension should be safe to load more than once.

### 10.1 Re-source the extension

Run:

```powershell
. $ExtensionPath
. $ExtensionPath
```

Check the expected commands:

```powershell
Get-Command -Name Get-Uptime -CommandType Function
Get-Command -Name Get-SystemInfo -CommandType Function
```

Check the compatibility alias where supported:

```powershell
Get-Alias -Name Start-AdminShell -ErrorAction SilentlyContinue
```

**Acceptance criteria:**

- Re-sourcing completes without errors.
- Functions remain registered.
- Aliases retain their intended definitions.
- No duplicate registration warnings or unexpected command behavior occur.
- Re-sourcing does not introduce unwanted global state changes.

### 10.2 Compatibility alias

If the extension defines `Start-AdminShell` as a compatibility alias, verify its target:

```powershell
$Alias = Get-Alias -Name Start-AdminShell -ErrorAction Stop

[PSCustomObject]@{
    Name       = $Alias.Name
    Definition = $Alias.Definition
    Expected   = 'Start-AdminPowerShell'
    Matches    = $Alias.Definition -eq 'Start-AdminPowerShell'
}
```

Expected result:

```text
Matches : True
```

Only run this test on platforms where the alias is part of the documented public interface.

## 11. Final test record

Record actual results rather than marking tests successful based only on syntax validation.

Use the following status values consistently:

| Status | Meaning |
|---|---|
| PASS | Test executed and acceptance criteria satisfied |
| FAIL | Test executed and one or more acceptance criteria failed |
| PARTIAL | Some criteria passed, but the test is incomplete |
| PENDING | Test has not been executed |
| N/A | Test does not apply to the platform, with a documented reason |
| BLOCKED | Test could not be executed because of an external dependency or environment limitation |

### 11.1 Validation results

The following table records the current known results. Update it only when new test evidence is available.

| Validation | Windows | Linux | macOS |
|---|---|---|---|
| Script exists | PASS | Pending | Pending |
| Parser validation | PASS | PASS* | PASS* |
| Platform detection | PASS | Pending | Pending |
| Function registration | PASS | Pending | Pending |
| Platform isolation | Partial | Pending | Pending |
| System uptime | PASS | Pending | Pending |
| System information | PASS | Pending | Pending |
| File removal WhatIf | PASS | Pending | Pending |
| Actual file removal | PASS | Pending | Pending |
| DNS WhatIf | PASS | Pending | Pending |
| DNS integration | PASS | Pending | Pending |
| Elevated PowerShell | PASS | Pending | Pending |
| Compatibility alias | PASS | Pending | Pending |
| Re-sourcing | Pending | Pending | Pending |

\* Linux and macOS parser validation was performed from Windows. These results confirm PowerShell syntax validity only. They do not establish native Linux or macOS runtime compatibility.

### 11.2 Windows validation evidence

**Environment**

| Property | Value |
|---|---|
| Operating system | Windows 11 Pro |
| Computer manufacturer | Dell Inc. |
| Computer model | Latitude E6220 |
| PowerShell version | 7.6.9 |
| Architecture | 64-bit |

**Confirmed results**

- `profile.d/windows.ps1` passed PowerShell parser validation.
- The Windows extension loaded successfully.
- `Get-Uptime` returned valid uptime information.
- `Get-SystemInfo` returned valid operating system and hardware information.
- `Remove-ToRecycleBin -WhatIf` correctly preserved the test file.
- The actual Recycle Bin operation successfully moved the test file.
- `Test-Path` confirmed that the original test file no longer existed.
- `Clear-DnsCache -WhatIf` correctly displayed the proposed operation without executing it.
- Actual DNS cache clearing succeeded through `ipconfig.exe /flushdns`.
- `Start-AdminPowerShell` opened an elevated PowerShell 7.6.9 session.
- Administrator identity verification returned `True`.
- `Start-AdminShell` was registered as an alias to `Start-AdminPowerShell`.

**Windows validation status:** Functionally validated for the tests listed above.

**Remaining Windows checks:**

- Explicitly verify that re-sourcing the extension does not introduce registration problems.
- Verify that the Windows extension does not register Windows-specific functions on Linux or macOS.

### 11.3 Linux validation status

The Linux extension passed parser validation when checked from Windows.

Native Linux runtime testing remains outstanding.

The following tests are pending:

- Native platform detection.
- Function and alias registration.
- Platform isolation.
- System information.
- Uptime.
- Trash integration and file removal.
- DNS cache preview and integration.
- Elevated PowerShell behavior.
- Compatibility alias behavior, where applicable.
- Re-sourcing.

Do not mark these tests as passed until they have been executed on a native Linux environment.

### 11.4 macOS validation status

The macOS extension passed parser validation when checked from Windows.

Native macOS runtime testing remains outstanding.

The following tests are pending:

- Native platform detection.
- Function and alias registration.
- Platform isolation.
- System information.
- Uptime.
- Trash integration and file removal.
- DNS cache preview and integration.
- Elevated PowerShell behavior.
- Compatibility alias behavior, where applicable.
- Re-sourcing.

Do not mark these tests as passed until they have been executed on a native macOS environment.

### 11.5 Overall validation status

| Platform | Syntax | Native runtime | Overall status |
|---|---|---|---|
| Windows | PASS | PASS for executed tests | Functionally validated |
| Linux | PASS* | Pending | Not yet validated |
| macOS | PASS* | Pending | Not yet validated |

The cross-platform implementation is not fully validated until Linux and macOS native integration tests also pass.

## 12. Validation maintenance rules

1. Execute native runtime tests on the operating system being validated.
2. Do not treat parser validation as proof of platform compatibility.
3. Record the PowerShell version and operating system for every test run.
4. Record actual command output or other reproducible evidence for important results.
5. Use temporary resources for file removal tests.
6. Test `-WhatIf` before performing actual operations.
7. Verify the resulting system state after destructive or administrative operations.
8. Document native dependencies and environment-specific limitations.
9. Keep unsupported behavior distinct from failed behavior.
10. Update the final test record only when evidence supports the status change.

## Related documentation

- [Architecture overview](./overview.md)
- [Repository layout](./repository-layout.md)
- [Profile runtime](./profile-runtime.md)
- [Platform layer](./platform-layer.md)
- [Personalization](./personalization.md)
- [Deployment](./deployment.md)
