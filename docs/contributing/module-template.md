PowerShell Module Template

Overview

This document defines the standard structure for adding or modifying PowerShell runtime modules in "pwsh-config".

Runtime modules should be focused, predictable, and safe to load during PowerShell startup.

The template applies primarily to shared modules under "profile/". Platform-specific implementations belong in "profile.d/" and should follow the platform extension conventions described below.

Module design principles

Every runtime module should follow these principles:

- Single responsibility: Each module should own one clearly defined area of functionality.
- Optional dependencies: Missing external tools should not prevent unrelated modules from loading.
- Safe initialization: Avoid destructive or expensive operations during startup.
- Cross-platform compatibility: Shared modules should work on Windows, Linux, and macOS.
- Consistent naming: Use approved PowerShell verbs and descriptive function names.
- Independent loading: A failure in an optional module should not unnecessarily prevent other modules from loading.
- Clear ownership: Do not duplicate functionality already owned by another module.

Shared module location

Shared runtime modules belong in:

profile/

The existing module naming convention uses a numeric prefix followed by a descriptive name:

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

The numeric prefix represents the module's position in the managed startup sequence. It does not automatically determine execution order. The profile loader owns that order through its explicit module list.

When introducing a module:

1. Choose a filename that reflects its responsibility.
2. Check the existing loader's module list.
3. Select an appropriate startup position.
4. Update the loader explicitly.
5. Review deployment and manifest ownership.
6. Update architecture and user documentation where necessary.

Do not assume that creating a ".ps1" file automatically registers it with the runtime.

Standard module template

Use this template as a starting point for a new shared runtime module.

<#
.SYNOPSIS
    Initializes the module's runtime functionality.

.DESCRIPTION
    Provides optional functionality for the pwsh-config
    PowerShell runtime.

.NOTES
    Keep initialization lightweight and safe.
    External dependencies must be checked before use.
#>

# Module initialization
try {
    # Check optional dependencies.
    $requiredCommand = Get-Command `
        -Name 'example-tool' `
        -ErrorAction SilentlyContinue

    if (-not $requiredCommand) {
        Write-Verbose 'Example tool is unavailable. Skipping integration.'
        return
    }

    # Initialize module functionality.
}
catch {
    Write-Warning (
        'Module initialization failed: {0}' -f
        $_.Exception.Message
    )
}

This is a structural example, not a replacement for the loader's error-reporting mechanism. The existing loader already tracks module failures and warnings. Avoid swallowing exceptions inside a module when doing so would hide a failure from that mechanism.

Function template

Use advanced functions when a module exposes reusable commands.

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

    $command = Get-Command `
        -Name 'example-tool' `
        -ErrorAction SilentlyContinue

    return [bool]$command
}

Functions should:

- Have descriptive names.
- Use approved PowerShell verbs.
- Declare parameters explicitly.
- Return useful objects or values.
- Avoid unnecessary console output.
- Handle missing dependencies clearly.

Optional dependency checks

External commands must not be assumed to exist.

Check command availability before using an executable:

$tool = Get-Command `
    -Name 'git' `
    -ErrorAction SilentlyContinue

if ($tool) {
    # Git-dependent functionality.
}

For a required command inside a specific operation, report the missing dependency clearly:

function Invoke-ExampleOperation {
    [CmdletBinding()]
    param()

    $command = Get-Command `
        -Name 'example-tool' `
        -ErrorAction SilentlyContinue

    if (-not $command) {
        throw 'The example-tool executable is required for this operation.'
    }

    & $command.Source
}

Do not make an optional tool a mandatory startup dependency unless the module's purpose requires it.

Error handling

Use targeted error handling.

For commands that should enter a "catch" block when they fail, use "-ErrorAction Stop":

try {
    Get-Item -LiteralPath $Path -ErrorAction Stop
}
catch {
    Write-Warning (
        'Unable to access the requested path: {0}' -f
        $_.Exception.Message
    )
}

Avoid:

- Empty "catch" blocks.
- Broad exception suppression.
- Repeated warnings for the same underlying problem.
- Catching errors without providing useful context.
- Returning success when an operation failed.

Let the profile loader record uncaught module initialization failures. Use local error handling when a module can recover safely or when it needs to provide a more useful diagnostic.

Environment and PATH handling

Shared modules should avoid persistent changes to the user's environment.

When a module needs to modify "PATH", prefer a process-scoped change:

$toolDirectory = Join-Path $HOME '.local/bin'

if (
    (Test-Path -LiteralPath $toolDirectory -PathType Container) -and
    ($env:PATH -notlike "*$toolDirectory*")
) {
    $env:PATH = "$toolDirectory$([System.IO.Path]::PathSeparator)$env:PATH"
}

Use the platform path separator provided by .NET rather than hardcoding ";" or ":".

Do not replace the entire "PATH" value. Preserve existing entries.

Persistent environment configuration belongs in an explicit configuration or installation operation, not ordinary profile initialization.

Platform-specific behavior

Use "profile.d/" when functionality depends on operating-system-specific commands or APIs.

profile.d/
├── windows.ps1
├── linux.ps1
└── macOS.ps1

The loader selects the appropriate extension for the current operating system.

For equivalent functionality across platforms, keep public function names and behavior consistent where practical.

For example, the project provides platform-specific trash operations:

- Windows: "Remove-ToRecycleBin"
- Linux: "Remove-ToTrash"
- macOS: "Remove-ToTrash"

Do not add platform-specific code to a shared module simply because it is convenient. Keep the shared layer portable and the platform layer explicit.

Startup performance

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

Naming and organization

Use the following conventions:

Element| Convention| Example
Module file| Numeric prefix and kebab-case| "10-example-tool.ps1"
Function| Approved verb and PascalCase| "Get-ExampleStatus"
Variable| Descriptive camelCase| "$exampleCommand"
Environment variable| Uppercase project-specific name| "PWSH_CONFIG_PROMPT"
Parameter| Descriptive PascalCase| "$ConfigPath"

Avoid generic names that can conflict with existing PowerShell commands or other modules.

Before adding a function, check whether the name already exists:

Get-Command -Name 'Get-ExampleStatus' -ErrorAction SilentlyContinue

Loader integration checklist

A new shared module is not complete until its loading and deployment behavior are reviewed.

- [ ] File is placed under "profile/".
- [ ] Filename follows the existing naming convention.
- [ ] Module has one clear responsibility.
- [ ] External dependencies are checked before use.
- [ ] Initialization is lightweight.
- [ ] Shared functionality works on Windows, Linux, and macOS.
- [ ] Platform-specific behavior is placed in "profile.d/".
- [ ] Errors are handled consistently.
- [ ] Module is added to the loader's explicit module list.
- [ ] Module ordering and core dependencies are reviewed.
- [ ] Deployment manifest includes the file where required.
- [ ] Diagnostics report loading behavior correctly.
- [ ] Related documentation is updated.

Validation

PowerShell syntax

Parse the new module:

$tokens = $null
$errors = $null

[System.Management.Automation.Language.Parser]::ParseFile(
    (Resolve-Path './profile/10-example-tool.ps1').Path,
    [ref]$tokens,
    [ref]$errors
) | Out-Null

if ($errors.Count -gt 0) {
    $errors
    throw 'PowerShell syntax validation failed.'
}

Runtime validation

Start a clean session:

pwsh -NoProfile

Load the project profile in the test environment and inspect:

Get-ProfileStatus

Confirm that the new module appears in the expected loading state.

Dependency validation

Test both conditions:

1. The optional executable is installed and available.
2. The optional executable is unavailable.

The module should behave predictably in both cases.

Platform validation

Test shared modules on Windows, Linux, and macOS.

If a platform cannot be tested, document that limitation instead of claiming validation is complete.

Related documentation

- "Contribution conventions" (./conventions.md)
- "Architecture overview" (../architecture/overview.md)
- "Repository layout" (../architecture/repository-layout.md)
- "Profile runtime" (../architecture/profile-runtime.md)
- "Platform layer" (../architecture/platform-layer.md)
- "Diagnostics" (../architecture/diagnostics.md)
- "Cross-platform guide" (../guides/cross-platform.md)
