# PowerShell Module Template

## Overview

This document defines the standard structure for adding or modifying PowerShell runtime modules in `pwsh-config`.

Runtime modules should be focused, predictable, and safe to load during PowerShell startup.

The template applies primarily to shared modules under `profile/`. Platform-specific implementations belong in `profile.d/` and must follow the platform extension conventions described below.

## Module Design Principles

Every runtime module should follow these principles:

- **Single responsibility:** Each module owns one clearly defined area of functionality.
- **Optional dependencies:** Missing external tools must not prevent unrelated modules from loading.
- **Safe initialization:** Avoid destructive or expensive operations during startup.
- **Cross-platform compatibility:** Shared modules should work on Windows, Linux, and macOS.
- **Consistent naming:** Use approved PowerShell verbs and descriptive function names.
- **Independent loading:** A failure in an optional module should not unnecessarily prevent other modules from loading.
- **Clear ownership:** Do not duplicate functionality already owned by another module.

## Shared Module Location

Shared runtime modules belong in:

```text
profile/
```

The existing module naming convention uses a numeric prefix followed by a descriptive name:

```text
profile/
├── 00-core.ps1
├── 01-environment.ps1
├── 02-editor.ps1
├── 03-aliases.ps1
├── 04-functions.ps1
├── 05-navigation.ps1
├── 06-git.ps1
├── 07-psreadline.ps1
├── 08-completions.ps1
├── 09-prompt.ps1
├── 10-eza.ps1
├── 11-docker.ps1
├── 12-bat.ps1
├── 13-ripgrep.ps1
├── 14-delta.ps1
├── 15-fzf.ps1
├── 16-zoxide.ps1
└── 17-help.ps1
```

The numeric prefix identifies the module within the project's naming convention. It does not automatically determine execution order. The profile loader owns execution order through its explicit module list.

When introducing a module:

1. Choose a filename that reflects its responsibility.
2. Check the existing loader's module list.
3. Select an appropriate startup position.
4. Update the loader explicitly.
5. Review deployment and manifest ownership.
6. Update architecture and user documentation where necessary.

Do not assume that creating a `.ps1` file automatically registers it with the runtime.

## Standard Module Template

Use this template as a starting point for a new shared runtime module:

```powershell
<#
.SYNOPSIS
    Initializes the module's runtime functionality.

.DESCRIPTION
    Provides optional functionality for the pwsh-config
    PowerShell runtime.

.NOTES
    Keep initialization lightweight and safe.
    Check external dependencies before use.
#>

# Module initialization
$ExampleCommand = Get-Command `
    -Name 'example-tool' `
    -ErrorAction SilentlyContinue

if (-not $ExampleCommand) {
    Write-Verbose 'Example tool is unavailable. Skipping integration.'
    return
}

# Initialize module functionality.
```

This is a structural example, not a replacement for the loader's error-reporting mechanism.

Avoid broad exception handling around the entire module. Allow unexpected initialization failures to reach the loader so its diagnostics can record them.

Use local error handling only when the module can recover safely or needs to provide additional context.

## Function Template

Use advanced functions when a module exposes reusable commands.

```powershell
function Get-ExampleStatus {
    <#
    .SYNOPSIS
        Returns the status of the example integration.

    .DESCRIPTION
        Checks whether the example command is available.

    .OUTPUTS
        System.Boolean
    #>

    [CmdletBinding()]
    param()

    $Command = Get-Command `
        -Name 'example-tool' `
        -ErrorAction SilentlyContinue

    return [bool]$Command
}
```

Functions should:

- Have descriptive names.
- Use approved PowerShell verbs.
- Declare parameters explicitly.
- Return useful objects or values.
- Avoid unnecessary console output.
- Handle missing dependencies clearly.

Use structured objects when callers need more information than a simple Boolean result.

## Optional Dependency Checks

External commands must not be assumed to exist.

Check command availability before using an executable:

```powershell
$GitCommand = Get-Command `
    -Name 'git' `
    -ErrorAction SilentlyContinue

if ($GitCommand) {
    # Git-dependent functionality.
}
```

For a required command inside a specific operation, report the missing dependency clearly:

```powershell
function Invoke-ExampleOperation {
    [CmdletBinding()]
    param()

    $Command = Get-Command `
        -Name 'example-tool' `
        -CommandType Application `
        -ErrorAction SilentlyContinue

    if (-not $Command) {
        throw 'The example-tool executable is required for this operation.'
    }

    & $Command.Source
}
```

Use `-CommandType Application` when the operation specifically requires an external executable rather than a PowerShell function, alias, or cmdlet.

Do not make an optional tool a mandatory startup dependency unless the module's purpose requires it.

## Error Handling

Use targeted error handling.

For commands that should enter a `catch` block when they fail, use `-ErrorAction Stop`:

```powershell
try {
    Get-Item -LiteralPath $Path -ErrorAction Stop
}
catch {
    Write-Warning (
        'Unable to access the requested path: {0}' -f
        $_.Exception.Message
    )
}
```

Avoid:

- Empty `catch` blocks.
- Broad exception suppression.
- Repeated warnings for the same underlying problem.
- Catching errors without providing useful context.
- Returning success when an operation failed.

Let the profile loader record uncaught module initialization failures.

Use local error handling when a module can recover safely or when it needs to provide a more useful diagnostic.

Follow the project's existing diagnostic conventions, including `Write-PwshConfigDiagnostic` where appropriate.

## Environment and PATH Handling

Shared modules should avoid persistent changes to the user's environment.

When a module needs to modify `PATH`, prefer a process-scoped change.

For example:

```powershell
$ToolDirectory = Join-Path $HOME '.local/bin'

$PathEntries = @(
    $env:PATH -split [regex]::Escape(
        [System.IO.Path]::PathSeparator
    )
)

if (
    (Test-Path -LiteralPath $ToolDirectory -PathType Container) -and
    ($ToolDirectory -notin $PathEntries)
) {
    $env:PATH = @(
        $ToolDirectory
        $env:PATH
    ) -join [System.IO.Path]::PathSeparator
}
```

Use the platform path separator provided by .NET rather than hardcoding `;` or `:`.

Do not replace the entire `PATH` value. Preserve existing entries.

Persistent environment configuration belongs in an explicit configuration or installation operation, not ordinary profile initialization.

Only add a directory to `PATH` when the runtime has a clear reason to make its executables available.

## Platform-Specific Behavior

Use `profile.d/` when functionality depends on operating-system-specific commands or APIs.

```text
profile.d/
├── windows.ps1
├── linux.ps1
└── macos.ps1
```

The loader selects the appropriate extension for the current operating system.

For equivalent functionality across platforms, keep public function names and behavior consistent where practical.

For example, platform-specific trash operations may expose:

- Windows: `Remove-ToRecycleBin`
- Linux: `Remove-ToTrash`
- macOS: `Remove-ToTrash`

Do not assume these operations have identical implementation details or guarantees across platforms.

Do not add platform-specific code to a shared module simply because it is convenient. Keep the shared layer portable and the platform layer explicit.

## Startup Performance

PowerShell profile startup should remain lightweight.

Avoid:

- Network requests.
- Package installation.
- Large recursive directory scans.
- Automatic application launches.
- Interactive prompts.
- Long-running background processes.
- Repeated executable discovery.
- Unnecessary module imports.

Initialize only what the user's shell needs.

Move expensive work into functions that execute when the user explicitly invokes them.

Cache dependency discovery within a module when repeated checks would otherwise add unnecessary startup overhead.

## Naming and Organization

Use the following conventions:

| Element | Convention | Example |
| --- | --- | --- |
| Module file | Numeric prefix and kebab-case | `10-example-tool.ps1` |
| Function | Approved verb and PascalCase | `Get-ExampleStatus` |
| Variable | Descriptive camelCase | `$exampleCommand` |
| Environment variable | Uppercase project-specific name | `PWSH_CONFIG_PROMPT` |
| Parameter | Descriptive PascalCase | `$ConfigPath` |

Avoid generic names that can conflict with existing PowerShell commands or other modules.

Before adding a function, check whether the name already exists:

```powershell
Get-Command `
    -Name 'Get-ExampleStatus' `
    -ErrorAction SilentlyContinue
```

Do not unintentionally replace existing user-defined functions, aliases, or cmdlets.

## Loader Integration Checklist

A new shared module is not complete until its loading and deployment behavior have been reviewed.

- [ ] File is placed under `profile/`.
- [ ] Filename follows the existing naming convention.
- [ ] Module has one clear responsibility.
- [ ] External dependencies are checked before use.
- [ ] Initialization is lightweight.
- [ ] Shared functionality works on Windows, Linux, and macOS.
- [ ] Platform-specific behavior is placed in `profile.d/`.
- [ ] Errors are handled consistently.
- [ ] Module is added to the loader's explicit module list.
- [ ] Module ordering and core dependencies are reviewed.
- [ ] Deployment manifest includes the file where required.
- [ ] Diagnostics report loading behavior correctly.
- [ ] Existing commands and user configuration are preserved.
- [ ] Related documentation is updated.

## Validation

Run the checks relevant to the module being introduced or modified.

### PowerShell Syntax

Parse the new module:

```powershell
$ModulePath = Resolve-Path -LiteralPath './profile/10-example-tool.ps1'

$Tokens = $null
$Errors = $null

[System.Management.Automation.Language.Parser]::ParseFile(
    $ModulePath.Path,
    [ref]$Tokens,
    [ref]$Errors
) | Out-Null

if ($Errors.Count -gt 0) {
    $Errors | ForEach-Object {
        Write-Error $_.Message
    }

    throw 'PowerShell syntax validation failed.'
}
```

Replace the example path with the actual module path.

### Runtime Validation

Start a clean session:

```powershell
pwsh -NoProfile
```

Load the project profile in the test environment and inspect:

```powershell
Get-ProfileStatus
```

Confirm that the new module appears in the expected loading state.

Also verify that:

- The module registers its expected functions.
- Existing commands remain available.
- Optional dependencies do not prevent unrelated modules from loading.
- Initialization does not perform unexpected installation or configuration operations.
- Re-sourcing the module does not create duplicate definitions or unwanted side effects.

### Dependency Validation

Test both conditions:

1. The optional executable is installed and available.
2. The optional executable is unavailable.

The module should behave predictably in both cases.

When the dependency is unavailable, unrelated runtime functionality must continue to work.

### Platform Validation

Test shared modules on Windows, Linux, and macOS.

Verify platform-specific behavior in the corresponding native environment.

If a platform cannot be tested, document that limitation instead of claiming validation is complete.

## Related Documentation

- [Contribution conventions](./conventions.md)
- [Architecture overview](../architecture/overview.md)
- [Repository layout](../architecture/repository-layout.md)
- [Profile runtime](../architecture/profile-runtime.md)
- [Platform layer](../architecture/platform-layer.md)
- [Diagnostics](../architecture/diagnostics.md)
- [Cross-platform guide](../guides/tools/cross-platform.md)
