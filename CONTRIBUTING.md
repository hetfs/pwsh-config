# Contributing to pwsh-config

Thank you for your interest in contributing to **pwsh-config**.

`pwsh-config` is a modular PowerShell configuration project built around predictable startup behavior, explicit configuration ownership, and portable profile functionality across Windows, macOS, and Linux.

Its guiding principle is:

> Minimum installation. Compose the rest.

Contributions should keep the project modular, reliable, maintainable, and safe to install, update, and remove.d

## Before You Begin

Before starting work:

1. Read the [project README](docs/README.md).
2. Review the [documentation index](docs/README.md).
3. Understand the [architecture overview](docs/architecture/overview.md).
4. Review the [roadmap](docs/planning/roadmap.md) and [TODO list](docs/planning/todo.md).
5. Check existing issues and pull requests for related work.

For substantial changes, discuss the proposed approach before implementation.

Avoid introducing dependencies or changing installation and deployment behavior without explaining the architectural justification.

## Project Principles

Contributions should preserve the following principles:

- **Modularity:** Organize functionality into focused, independently maintainable modules.
- **Portability:** Support shared profile functionality across Windows, macOS, and Linux.
- **Native-first:** Prefer built-in PowerShell capabilities when they are sufficient.
- **Reliability:** Prevent optional integrations from breaking unrelated profile functionality.
- **Safety:** Preserve user data and existing configuration.
- **User control:** Keep installation, updates, configuration, and removal explicit.
- **Performance:** Avoid unnecessary work during profile startup.
- **Maintainability:** Use clear naming, consistent conventions, and useful documentation.

Optional tools must remain optional. The profile must not require every supported application to be installed.

## Development Environment

Use PowerShell 7.0 or later and Git.

| Component | Requirement |
|---|---|
| PowerShell | 7.0 or later |
| Git | Required for repository development |
| Windows | Supported |
| macOS | Supported |
| Linux | Supported |
| Neovim | Optional editor |

Check the installed PowerShell version:

```powershell
$PSVersionTable
```

Clone the repository:

```bash
git clone https://github.com/hetfs/pwsh-config.git
cd pwsh-config
```

Use `pwsh` to execute and validate project scripts.

### Cross-platform development

The shared profile runtime is designed for Windows, macOS, and Linux. Platform-specific functionality belongs in the appropriate platform extension.

Not every installation, configuration, or integration script supports all three operating systems.

In particular:

- `setup.ps1` is Windows-oriented and uses Windows package-management facilities.
- `bootstrap.ps1` is Windows-oriented.
- Shared profile modules should avoid unnecessary operating-system dependencies.
- Platform-specific behavior must account for the capabilities and available utilities of its target operating system.

See the [Cross-platform Guide](docs/operations/cross-platform.md) and [Platform Architecture](docs/architecture/platform-layer.md).

## Repository Organization

The repository separates runtime modules, platform extensions, lifecycle scripts, optional tool integrations, and documentation.

```text
pwsh-config/
├── profile/                 # Shared profile modules
├── profile.d/               # Platform-specific extensions
├── scripts/
│   ├── config-tools/        # Application configuration scripts
│   └── install-tools/       # Optional tool installation scripts
├── starship/                # Starship configuration files
├── yazi/                    # Yazi configuration files
├── duckdb/                  # DuckDB configuration
├── docs/
│   ├── architecture/
│   ├── operations/
│   ├── guides/
│   ├── contributing/
│   └── planning/
├── bootstrap.ps1
├── setup.ps1
├── setprofile.ps1
├── uninstall.ps1
├── HETFSCustom.ps1
├── Microsoft.PowerShell_profile.ps1
├── README.md
└── CONTRIBUTING.md
```

For the detailed file inventory and ownership boundaries, see [Repository Layout](docs/architecture/repository-layout.md).

## Contribution Workflow

Create a focused branch for your changes.

For new features:

```bash
git switch -c feature/short-description
```

For bug fixes:

```bash
git switch -c fix/short-description
```

Keep each change focused on one objective. Avoid combining unrelated features, fixes, and refactoring in a single pull request.

Review your changes before committing:

```bash
git status
git diff
```

Use clear commit messages that describe the change:

```bash
git add .
git commit -m "Improve profile startup diagnostics"
```

## PowerShell Coding Guidelines

### General conventions

- Use PowerShell 7 or later.
- Use approved PowerShell verbs for functions.
- Prefer descriptive variable and function names.
- Keep functions focused on one responsibility.
- Avoid unnecessary global variables.
- Reuse existing helpers where appropriate.
- Use single-quoted strings when interpolation is unnecessary.
- Use double-quoted strings when variable expansion is required.
- Explain non-obvious implementation decisions with comments.

### Script requirements

Use appropriate version requirements and error-handling settings:

```powershell
#Requires -Version 7.0

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
```

Apply strict mode and terminating-error behavior according to the script's purpose. Handle expected errors explicitly rather than suppressing them.

### Error handling

Use `try` and `catch` when an operation needs recovery, cleanup, or useful error reporting.

```powershell
try {
    Invoke-SomeOperation
}
catch {
    Write-Warning "Operation failed: $($_.Exception.Message)"
}
```

Do not silently swallow errors or report success when an operation has failed.

Use `finally` when cleanup must occur regardless of whether an operation succeeds or fails.

### Idempotency

Installation and configuration scripts should be safe to run repeatedly.

Where practical:

- Check the current state before modifying it.
- Avoid duplicate configuration entries.
- Preserve unrelated user settings.
- Validate paths before writing files.
- Back up files before destructive operations.
- Support `-WhatIf` and `-Confirm` for appropriate state-changing commands.

## Profile Architecture

The profile loader uses an explicit module list. Adding a file to `profile/` does not automatically register it.

The current managed load order is:

1. `00-core.ps1`
2. `01-environment.ps1`
3. `02-editor.ps1`
4. `03-aliases.ps1`
5. `04-functions.ps1`
6. `05-navigation.ps1`
7. `06-git.ps1`
8. `07-psreadline.ps1`
9. `08-completions.ps1`
10. `09-prompt.ps1`
11. `10-eza.ps1`
12. `11-docker.ps1`
13. `12-bat.ps1`
14. `13-ripgrep.ps1`
15. `14-delta.ps1`
16. `15-fzf.ps1`
17. `16-zoxide.ps1`
18. `17-help.ps1`

The loader initializes the core module first, loads shared modules independently, selects the appropriate platform extension, and attempts personal customization last.

When adding or changing a module:

- Keep its responsibility focused.
- Preserve the established load order unless a change is necessary.
- Register new managed modules explicitly in the loader.
- Keep optional integrations independent wherever possible.
- Avoid downloads, installations, or network operations during profile startup.
- Record and handle failures without unnecessarily interrupting unrelated modules.

See [Profile Runtime](docs/architecture/profile-runtime.md) for the loader contract and module behavior.

### Platform extensions

Platform-specific functionality belongs in `profile.d/`.

| File | Target |
|---|---|
| `windows.ps1` | Windows |
| `linux.ps1` | Linux |
| `macOS.ps1` | macOS |

Do not place operating-system-specific commands in shared modules when they can be isolated in a platform extension.

Use PowerShell platform variables such as `$IsWindows`, `$IsLinux`, and `$IsMacOS` when runtime platform detection is necessary.

### Personal customization

`HETFSCustom.ps1` is the user-owned customization layer.

It must remain separate from managed runtime files. Installation and update operations must preserve an existing customization file and must not overwrite personal settings.

Do not add machine-specific paths, personal credentials, or user-specific preferences to shared modules.

See [Personalization Architecture](docs/architecture/personalization.md) and the [Customization Guide](docs/operations/customization.md).

## Configuration and Installation Scripts

Scripts under `scripts/` have distinct responsibilities:

- `scripts/install-tools/` installs optional applications and dependencies.
- `scripts/config-tools/` configures applications and integrations.

Keep these responsibilities separate from profile startup.

When modifying installation or configuration scripts:

- Check whether the target application is available.
- Validate input paths and destination files.
- Preserve existing user configuration whenever possible.
- Avoid destructive changes without explicit user control.
- Provide clear output describing the operation.
- Document platform and dependency requirements.
- Do not assume a script is portable simply because it uses PowerShell.

Application configuration must have a clearly defined owner. Avoid modifying files that are also managed by another installer or profile component without documenting the interaction.

See [Tooling Architecture](docs/architecture/tooling.md).

## Documentation Guidelines

Update documentation alongside relevant behavior changes.

Use clear, concise Markdown, meaningful headings, valid relative links, and practical examples.

Document:

- Implemented behavior and tested capabilities.
- Requirements and external dependencies.
- Platform-specific limitations.
- Installation, update, and removal implications.
- Configuration ownership and user-data preservation.
- Known issues and migration requirements.

Do not describe planned functionality as implemented.

Keep the root `README.md` focused on the project introduction and essential usage. Put detailed architecture, operational procedures, guides, and contributor references in `docs/`.

Start with the [Documentation Index](docs/README.md). Follow the conventions in [Documentation and Contribution Conventions](docs/contributing/conventions.md).

## Testing and Validation

Validate affected functionality before submitting a pull request.

At minimum:

1. Review the diff for unintended changes.
2. Check PowerShell syntax.
3. Execute modified code in an appropriate test environment.
4. Verify error handling and cleanup.
5. Check repeated execution for state-changing scripts.
6. Confirm that existing user configuration is preserved.
7. Update documentation where necessary.

### Syntax validation

Use the PowerShell parser to check a modified script:

```powershell
$Path = '.\profile\00-core.ps1'

$Tokens = $null
$ParseErrors = $null

[System.Management.Automation.Language.Parser]::ParseFile(
    (Resolve-Path $Path).Path,
    [ref]$Tokens,
    [ref]$ParseErrors
) | Out-Null

if ($ParseErrors.Count -gt 0) {
    $ParseErrors | Format-List
    throw 'Syntax validation failed.'
}

Write-Host 'Syntax validation passed.'
```

### Cross-platform validation

Test shared runtime changes on the operating systems they are intended to support.

| Validation area | Windows | Linux | macOS |
|---|---|---|---|
| Shared profile loading | Required | Required | Required |
| Platform extension | Required | Required | Required |
| Personal customization | Required | Required | Required |
| External tool integration | Where supported | Where supported | Where supported |
| Windows-specific installers | Required for applicable changes | Not applicable | Not applicable |

Use isolated environments or test accounts for installation, update, and uninstall testing.

### Lifecycle script validation

Changes to `setprofile.ps1`, `bootstrap.ps1`, `setup.ps1`, or `uninstall.ps1` require particular care.

Verify that:

- Installation targets the intended PowerShell profile.
- The installed loader resolves files from the installed runtime.
- Updates preserve `HETFSCustom.ps1`.
- Unrelated profile content remains untouched.
- Uninstallation removes only content owned by the project.
- Startup does not depend on network access.
- Failure and rollback behavior are handled correctly.

Do not claim a test passed unless it was actually executed.

## Submitting a Pull Request

Before opening a pull request, verify the following:

- [ ] The change has a clear purpose.
- [ ] The implementation follows the project architecture.
- [ ] No unrelated changes are included.
- [ ] PowerShell syntax has been validated.
- [ ] Relevant behavior has been tested.
- [ ] Cross-platform impact has been considered.
- [ ] User data and existing configuration are preserved.
- [ ] Documentation has been updated.
- [ ] The diff has been reviewed.

Include the following details in your pull request.

### Summary

Explain what changed and why.

### Implementation

Describe the important implementation decisions.

### Testing

List the commands, operating systems, and scenarios used for validation.

### Compatibility

Mention requirements, platform limitations, behavior changes, and migration steps.

Keep pull requests focused and reasonably small. Explain why a larger scope is necessary when the work cannot be divided safely.

## Reporting Bugs

Include the following information when reporting a bug:

- PowerShell version.
- Operating system and version.
- Command or action that triggered the issue.
- Expected behavior.
- Actual behavior.
- Relevant error output.
- Steps to reproduce the problem.

Remove personal paths, credentials, access tokens, and other sensitive information before sharing logs.

## Suggesting Features

A useful feature request explains:

- The problem being solved.
- Why existing functionality is insufficient.
- The proposed behavior.
- Whether the feature belongs in the core profile or an optional integration.
- Additional dependencies and maintenance costs.
- Expected platform support.

Prefer focused improvements that preserve the project's minimal and reliable design.

## Code of Conduct

Contributors are expected to communicate respectfully and constructively.

Keep discussions focused on technical decisions, respect different experience levels, and respond professionally to feedback. Harassment, personal attacks, and discriminatory behavior are not acceptable.

## License

Contributions are distributed under the terms of the project's [LICENSE](LICENSE).

---

Thank you for helping improve **pwsh-config**. Contributions that make the project simpler, safer, more portable, and easier to maintain are especially welcome.
