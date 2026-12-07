Contribution Conventions

Overview

This document defines the conventions for contributing to "pwsh-config".

The goal is to keep the project consistent, maintainable, predictable, and portable across Windows, Linux, and macOS.

Contributions should preserve the separation between the shared PowerShell runtime, platform-specific behavior, personal customization, and installation tooling.

Project principles

Contributions should follow these principles:

- Cross-platform by design: Keep shared runtime behavior compatible with Windows, Linux, and macOS.
- Explicit platform boundaries: Place operating-system-specific behavior in the appropriate platform extension or platform-specific script.
- Single ownership: Avoid implementing the same responsibility in multiple layers.
- Predictable startup: Keep profile initialization fast and avoid unnecessary startup work.
- Safe changes: Avoid destructive operations without clear safeguards.
- Minimal dependencies: Prefer PowerShell capabilities and existing project utilities over unnecessary dependencies.
- Backward compatibility: Preserve existing user configuration and unrelated profile content.
- Clear documentation: Document behavior, dependencies, platform limitations, and operational risks.

Repository organization

Place new files in the directory that owns their responsibility.

Directory| Responsibility
"profile/"| Shared PowerShell runtime modules
"profile.d/"| Platform-specific runtime extensions
"scripts/config-tools/"| Configuration management scripts
"scripts/install-tools/"| Tool installation scripts
"starship/"| Starship configuration assets
"yazi/"| Yazi configuration assets
"duckdb/"| DuckDB configuration assets
"docs/architecture/"| Architecture and design documentation
"docs/operations/"| Installation, update, uninstall, and troubleshooting
"docs/guides/"| User-facing configuration and tool guides
"docs/contributing/"| Contributor documentation
"docs/planning/"| Roadmaps and project planning

Do not place installation scripts inside the runtime module directory.

Do not introduce new top-level directories without a clear ownership reason and corresponding documentation.

PowerShell conventions

Compatibility

- Target PowerShell 7.0 or later unless a script explicitly documents another requirement.
- Use PowerShell-native APIs where practical.
- Avoid Windows-only APIs in shared runtime modules.
- Use platform-specific implementations when operating-system behavior differs.
- Do not assume that external executables are installed.

Use platform variables when conditional behavior is necessary:

if ($IsWindows) {
    # Windows-specific behavior.
}
elseif ($IsLinux) {
    # Linux-specific behavior.
}
elseif ($IsMacOS) {
    # macOS-specific behavior.
}

Keep platform-specific code out of shared modules when it can be implemented in "profile.d/".

Naming

Follow standard PowerShell naming conventions:

- Use approved PowerShell verbs for functions.
- Use PascalCase for function names.
- Use descriptive parameter names.
- Use meaningful variable names.
- Use consistent casing for file and directory references.

Examples:

function Get-ProfileStatus {
    [CmdletBinding()]
    param()

    # Implementation.
}

function Set-ProfileOption {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    # Implementation.
}

Use singular or plural names according to the data being represented. Avoid unclear abbreviations.

Functions and parameters

Functions should:

- Have a single, clearly defined responsibility.
- Use "[CmdletBinding()]" when advanced function behavior is needed.
- Declare parameters explicitly.
- Validate user input where appropriate.
- Provide useful error messages.
- Avoid unnecessary global state.
- Support pipeline input only when it provides meaningful value.

Use parameter validation attributes where appropriate:

param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$Path
)

Error handling

Use explicit error handling for operations that can fail.

Prefer targeted "try"/"catch" blocks over broad exception suppression.

try {
    Get-Item -LiteralPath $Path -ErrorAction Stop
}
catch {
    Write-Warning "Unable to access the requested path: $($_.Exception.Message)"
}

Do not use empty "catch" blocks.

Do not suppress errors unless the behavior is intentional and documented.

Use "-ErrorAction Stop" when a command must enter the terminating error path for reliable exception handling.

Output behavior

Use output streams consistently:

- "Write-Output" for pipeline data.
- "Write-Information" for informational messages when appropriate.
- "Write-Verbose" for optional diagnostic details.
- "Write-Debug" for debugging information.
- "Write-Warning" for recoverable problems.
- "Write-Error" for errors that should be reported to the caller.

Avoid using "Write-Host" for data that callers may need to capture or process.

Runtime module conventions

Shared runtime modules belong in "profile/".

Each module should have a focused responsibility and should not depend on unrelated optional tools.

Keep module initialization lightweight.

Avoid:

- Installing packages during profile startup.
- Downloading files during profile startup.
- Starting interactive applications automatically.
- Performing expensive filesystem scans.
- Replacing the user's entire "PATH".
- Modifying persistent environment variables without an explicit configuration operation.
- Introducing unnecessary network requests.

Check whether external commands exist before invoking them:

if (Get-Command git -ErrorAction SilentlyContinue) {
    # Git-dependent functionality.
}

A missing optional dependency should not prevent unrelated runtime modules from loading.

Follow the loader's existing error-reporting conventions when adding modules or changing initialization behavior.

Do not change the loader's managed module order without reviewing the runtime architecture and deployment manifest.

Platform extension conventions

Platform-specific runtime functionality belongs in "profile.d/".

Use the existing filenames:

profile.d/
├── windows.ps1
├── linux.ps1
└── macOS.ps1

The loader selects the appropriate extension for the current operating system.

Contributors should:

- Keep shared function names consistent where functionality is equivalent.
- Use native platform commands where appropriate.
- Check whether external dependencies are available.
- Provide clear behavior when a dependency is missing.
- Avoid assuming a graphical desktop is available on Linux.
- Avoid assuming Finder or other graphical macOS services are available in every execution environment.
- Document differences between platform implementations.

Do not rename platform extension files without updating the loader and all relevant documentation.

Installation and configuration scripts

Installation and configuration scripts belong in their respective "scripts/" directories.

Keep installation separate from runtime initialization.

Installation scripts

Scripts under "scripts/install-tools/" should clearly identify:

- The tool being installed.
- Supported operating systems.
- Installation source.
- Required permissions.
- External dependencies.
- Whether an existing installation can be affected.

Configuration scripts

Scripts under "scripts/config-tools/" should clearly identify:

- The configuration being managed.
- The target file or environment variable.
- Whether changes are temporary or persistent.
- Whether existing user configuration is preserved.
- Whether backups are created.
- Whether the operation supports "-WhatIf" and "-Confirm".

For operations that modify files or system state, use PowerShell's "ShouldProcess" pattern where appropriate:

[CmdletBinding(SupportsShouldProcess)]
param()

if ($PSCmdlet.ShouldProcess($TargetPath, 'Update configuration')) {
    # Perform the operation.
}

Do not claim that a script supports "-WhatIf" or "-Confirm" unless its implementation actually provides that behavior.

Destructive operations must clearly communicate what they remove or replace. Preserve unrelated files and user-owned configuration.

Configuration ownership

Keep ownership boundaries explicit.

Configuration| Owner
Shared PowerShell runtime| "profile/"
Operating-system extensions| "profile.d/"
Personal PowerShell customization| "HETFSCustom.ps1"
Starship configuration| "starship/" and user configuration
Yazi configuration| "yazi/" and user configuration
DuckDB configuration| "duckdb/" and user configuration
Runtime deployment| "setprofile.ps1"
Dependency installation| Installation scripts

Do not make the runtime deployment process responsible for files it does not own.

Do not silently overwrite personal configuration or unrelated profile content.

Documentation conventions

Documentation belongs under "docs/", organized by purpose.

Use descriptive filenames in lowercase kebab-case:

profile-runtime.md
cross-platform.md
yazi-terminal.md

Use semantic Markdown headings:

- One H1 heading per document.
- H2 headings for major sections.
- H3 headings for subsections.
- Do not skip heading levels without a structural reason.

Prefer concise paragraphs, meaningful lists, and tables when they improve clarity.

Use fenced code blocks with language identifiers:

```powershell
Get-ProfileStatus
```

Use relative links for documents within the repository.

Use official project documentation for external references.

Documentation must reflect implemented behavior. Distinguish current functionality from planned functionality and known limitations.

When a script changes, review its related documentation and update it when necessary.

Cross-platform validation

Contributions that affect shared runtime behavior must consider all three supported operating systems.

Validation area| Windows| Linux| macOS
PowerShell startup| Required| Required| Required
Shared module loading| Required| Required| Required
Platform extension selection| Required| Required| Required
External command availability| Verify| Verify| Verify
Path handling| Verify| Verify| Verify
Personal customization| Verify| Verify| Verify

A Windows-only installation script does not make the shared runtime Windows-only.

Likewise, shared runtime compatibility does not mean every installation or configuration script supports all three platforms.

Document any platform-specific limitation rather than implying universal support.

Validation before submitting

Run the checks relevant to the files changed.

PowerShell syntax

Parse modified PowerShell files:

$files = Get-ChildItem -Path . -Recurse -Filter '*.ps1'

foreach ($file in $files) {
    $tokens = $null
    $errors = $null

    [System.Management.Automation.Language.Parser]::ParseFile(
        $file.FullName,
        [ref]$tokens,
        [ref]$errors
    ) | Out-Null

    if ($errors.Count -gt 0) {
        Write-Error "Syntax errors in $($file.FullName)"

        $errors | ForEach-Object {
            Write-Error $_.Message
        }
    }
}

For a focused change, limit the check to the modified files.

Runtime validation

Start a clean PowerShell session:

pwsh -NoProfile

Load the project profile in the intended test environment and inspect its status:

Get-ProfileStatus

Verify that optional dependencies do not prevent unrelated modules from loading.

Script behavior

For scripts that support simulation, test:

.\script.ps1 -WhatIf

For scripts that modify existing files, test against temporary fixtures before using real user configuration.

Documentation validation

Before submitting documentation changes:

- Check relative links.
- Check code fence balance and language identifiers.
- Verify filenames and paths against the repository.
- Confirm that platform support statements are accurate.
- Run the repository's configured documentation linting tools when available.

Pull request conventions

Keep pull requests focused on a single logical change.

A pull request should include:

- A clear description of the problem.
- The intended behavior change.
- The affected runtime or tooling layers.
- Relevant validation performed.
- Platform-specific limitations.
- Documentation updates where necessary.

Do not combine unrelated refactors with functional changes unless there is a clear dependency.

Avoid committing generated files, temporary test artifacts, downloaded installers, or local environment data.

Change safety

Before changing deployment or uninstall behavior, review:

- The managed file manifest.
- Existing profile loader ownership.
- Backup and rollback behavior.
- User customization preservation.
- Existing installation compatibility.

Changes to the managed runtime inventory must remain consistent across the loader, deployment script, manifest, and documentation.

Do not weaken validation or overwrite protections merely to make an installation succeed.

Related documentation

- "Architecture overview" (../architecture/overview.md)
- "Repository layout" (../architecture/repository-layout.md)
- "Profile runtime" (../architecture/profile-runtime.md)
- "Platform layer" (../architecture/platform-layer.md)
- "Deployment" (../architecture/deployment.md)
- "Cross-platform guide" (../guides/cross-platform.md)
- "Customization guide" (../guides/customization.md)
- "Installation guide" (../operations/install.md)
- "Troubleshooting guide" (../operations/troubleshooting.md)
