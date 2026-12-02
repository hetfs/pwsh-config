# Contributing to pwsh-config

Thank you for your interest in contributing to **pwsh-config**.

`pwsh-config` is a Windows-first, modular PowerShell profile designed to provide a clean, reliable, and customizable terminal experience.

The project follows one guiding principle:

> **Minimum installation. Compose the rest.**

Contributions should preserve this philosophy by keeping the profile lightweight, modular, predictable, and safe to install or update.

## Table of Contents

- [Project Goals](#project-goals)
- [Before You Begin](#before-you-begin)
- [Development Environment](#development-environment)
- [Repository Structure](#repository-structure)
- [Contribution Workflow](#contribution-workflow)
- [PowerShell Coding Guidelines](#powershell-coding-guidelines)
- [Profile Architecture](#profile-architecture)
- [Configuration Script Guidelines](#configuration-script-guidelines)
- [Documentation Guidelines](#documentation-guidelines)
- [Testing and Validation](#testing-and-validation)
- [Submitting a Pull Request](#submitting-a-pull-request)
- [Reporting Bugs](#reporting-bugs)
- [Suggesting Features](#suggesting-features)

## Project Goals

Contributions should support the following goals:

- **Modularity:** Keep functionality organized into focused modules.
- **Native-first:** Prefer built-in PowerShell capabilities when they are sufficient.
- **Reliability:** Avoid unnecessary startup failures and unpredictable behavior.
- **Safety:** Preserve user data and existing configuration.
- **Portability:** Avoid dependencies on a specific repository checkout path.
- **Maintainability:** Use clear naming, consistent structure, and useful documentation.
- **User control:** Keep installation, updates, configuration, and removal explicit.
- **Performance:** Keep profile startup responsive and free from unnecessary work.

The profile should remain useful without requiring every optional tool or integration.

## Before You Begin

Before contributing:

1. Read the project README.
2. Review the architecture and roadmap documentation.
3. Check existing issues and pull requests for related work.
4. Confirm that your proposed change fits the project's goals.
5. For substantial changes, open an issue or discussion before implementation.

Avoid introducing a new dependency or changing the installation architecture without explaining why it is necessary.

## Development Environment

The project is developed primarily for Windows using PowerShell 7 or later.

Recommended environment:

| Component | Requirement |
|---|---|
| Operating system | Windows |
| PowerShell | 7.0 or later |
| Git | Required for repository development |
| Neovim | Recommended editor, not required |

Check your PowerShell version:

```powershell
$PSVersionTable
```

Clone the repository:

```powershell
git clone https://github.com/hetfs/pwsh-config.git
Set-Location pwsh-config
```

Use PowerShell 7 (`pwsh`) when running or validating project scripts.

## Repository Structure

The repository is organized into profile modules, lifecycle scripts, documentation, and optional tool configuration scripts.

```text
pwsh-config/
├── bootstrap.ps1
├── setup.ps1
├── setprofile.ps1
├── uninstall.ps1
├── HETFSCustom.ps1
├── Microsoft.PowerShell_profile.ps1
├── profile/
│   ├── 00-core.ps1
│   ├── 01-environment.ps1
│   ├── 02-editor.ps1
│   ├── 03-aliases.ps1
│   ├── 04-functions.ps1
│   ├── 05-navigation.ps1
│   ├── 06-git.ps1
│   ├── 07-psreadline.ps1
│   ├── 08-completions.ps1
│   ├── 09-prompt.ps1
│   ├── 10-docker.ps1
│   └── 11-help.ps1
├── scripts/
│   └── toots-config/
├── starship/
├── docs/
├── README.md
├── TODO.md
└── CONTRIBUTING.md
```

This structure describes the project's intended organization. If a file or directory has been renamed or removed in the current branch, follow the actual repository contents.

## Contribution Workflow

Create a branch for your change:

```powershell
git switch -c feature/short-description
```

For bug fixes:

```powershell
git switch -c fix/short-description
```

Make focused changes and avoid combining unrelated fixes, refactoring, and features in one pull request.

Before committing, review the changes:

```powershell
git status
git diff
```

Commit with a clear message:

```powershell
git add .
git commit -m "Improve profile startup diagnostics"
```

Use descriptive commit messages that explain the change.

## PowerShell Coding Guidelines

### General conventions

- Use PowerShell 7+ syntax and features.
- Use consistent indentation.
- Prefer descriptive variable and function names.
- Use approved PowerShell verbs for functions.
- Use single quotes for literal strings when interpolation is unnecessary.
- Use double quotes when variable expansion or escape sequences are needed.
- Avoid unnecessary global variables.
- Avoid duplicating shared functionality.
- Keep functions focused on one responsibility.
- Use comments to explain non-obvious decisions, not to narrate every line.

### Script requirements

Where appropriate, scripts should begin with:

```powershell
#Requires -Version 7.0

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
```

Use these settings consistently with the script's purpose. If a script intentionally handles errors locally, document and implement that behavior explicitly.

### Error handling

Use `try` / `catch` when an operation can fail and the script needs to recover, provide context, or clean up.

Avoid silently swallowing errors:

```powershell
try {
    Invoke-SomeOperation
}
catch {
    Write-Warning "Operation failed: $($_.Exception.Message)"
}
```

Do not use broad error suppression to make a script appear successful.

### Idempotency

Installation and configuration scripts should be safe to run more than once.

Prefer checking the current state before changing it. Repeated execution should not create duplicate entries, duplicate configuration blocks, or unnecessary backups.

## Profile Architecture

The profile is modular and loads its managed modules in a defined order.

| Module | Responsibility |
|---|---|
| `00-core.ps1` | Shared infrastructure and helpers |
| `01-environment.ps1` | Environment configuration |
| `02-editor.ps1` | Editor configuration |
| `03-aliases.ps1` | Aliases |
| `04-functions.ps1` | General functions |
| `05-navigation.ps1` | Navigation |
| `06-git.ps1` | Git integration |
| `07-psreadline.ps1` | PSReadLine configuration |
| `08-completions.ps1` | Command completions |
| `09-prompt.ps1` | Prompt configuration |
| `10-docker.ps1` | Docker integration |
| `11-help.ps1` | Profile help and discovery |

When adding profile functionality:

- Place it in the module that owns the relevant responsibility.
- Keep shared helpers in the core module.
- Preserve the existing load order.
- Avoid creating a new module for a small function that clearly belongs in an existing module.
- Do not make optional integrations mandatory unless there is a strong architectural reason.
- Do not perform downloads, installations, updates, or other network operations during profile startup.

### Installed profile and repository

The repository is the source of the configuration. The installed profile is the runtime.

The installed profile must not depend on the absolute path of a developer's repository checkout.

Use paths relative to the installed profile or script location when resolving managed files. Do not hardcode paths such as:

```powershell
C:\Users\Administrator\Desktop\project\pwsh-config
```

### Personal customization

`HETFSCustom.ps1` is intended for user-owned customization.

Contributions to installation or update scripts must preserve this file when it already exists. Managed updates must not overwrite personal customizations.

Do not add personal machine-specific settings to managed modules.

## Configuration Script Guidelines

Scripts under `scripts/toots-config/` configure optional tools and applications.

Examples include configuration for:

- bat
- eza
- fzf
- Git
- Starship
- tldr / tlrc
- Windows Terminal
- yt-dlp
- zoxide

When modifying these scripts:

- Keep each script focused on its target application.
- Check whether the required application is installed.
- Validate paths before modifying files.
- Preserve existing user configuration whenever possible.
- Back up files before destructive changes.
- Make repeated execution safe.
- Do not run configuration scripts automatically during profile startup.
- Provide clear output describing what was changed.

Do not assume a configuration file belongs exclusively to this project unless the installation process explicitly manages it.

## Documentation Guidelines

Documentation is part of the project and should be updated alongside behavior changes.

Use clear, concise Markdown and include practical examples where they help users understand or execute a task.

When changing installation behavior, update the relevant installation documentation and README instructions.

When changing module responsibilities, update the architecture documentation.

When adding or completing planned functionality, update the roadmap or TODO list as appropriate.

Documentation should distinguish between:

- Current implemented behavior
- Planned behavior
- Optional functionality
- Requirements and limitations

Do not document a feature as available until it has been implemented and tested.

## Testing and Validation

Before submitting a contribution, validate the affected scripts in PowerShell 7.

At minimum:

1. Review the diff for unintended changes.
2. Check script syntax.
3. Run the modified script in a suitable test environment.
4. Verify error handling.
5. Verify repeated execution where applicable.
6. Confirm that existing user configuration is preserved.

For syntax validation, you can use:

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
    throw "Syntax validation failed."
}

Write-Host "Syntax validation passed."
```

For broader validation, run the project's available tests and checks. Do not claim tests passed unless they were actually executed.

### Installation and update testing

Changes to lifecycle scripts should be tested carefully.

Verify that:

- Installation targets the current user's PowerShell profile location.
- The installed loader resolves managed files from the installed runtime.
- Updates preserve `HETFSCustom.ps1`.
- Existing unrelated profile files remain untouched.
- Uninstallation removes only files owned by the project.
- Profile startup works without network access.

Use a test account or isolated environment for destructive installation and uninstall tests whenever possible.

## Submitting a Pull Request

Before opening a pull request:

- [ ] The change has a clear purpose.
- [ ] The implementation follows the project architecture.
- [ ] No unrelated changes are included.
- [ ] PowerShell syntax has been validated.
- [ ] Relevant scripts have been tested.
- [ ] Documentation has been updated where necessary.
- [ ] User data and existing configuration are preserved.
- [ ] The diff has been reviewed.

A pull request should include:

**Summary**

Explain what changed and why.

**Implementation**

Describe the important implementation decisions.

**Testing**

List the commands or scenarios used to validate the change.

**Compatibility**

Mention any requirements, behavior changes, or migration steps.

Keep pull requests focused and reasonably small. If a change is large, explain why it cannot be divided into smaller contributions.

## Reporting Bugs

When reporting a bug, include:

- PowerShell version
- Windows version, when relevant
- The command or action that triggered the issue
- Expected behavior
- Actual behavior
- Relevant error output
- Steps to reproduce the problem

Remove personal paths, credentials, tokens, and other sensitive information before sharing logs.

## Suggesting Features

Feature requests should explain:

- The problem the feature solves
- Why the current profile does not adequately solve it
- The proposed behavior
- Whether the feature should be core or optional
- Any additional dependencies or maintenance costs

The project prioritizes practical improvements that preserve a minimal and reliable profile.

A feature should not become part of the core profile merely because it is useful to one workflow. Optional functionality should remain modular whenever possible.

## Code of Conduct

Contributors are expected to communicate respectfully and constructively.

Be considerate of different experience levels, focus discussion on technical decisions, and accept feedback professionally.

Harassment, personal attacks, and discriminatory behavior are not acceptable.

## License

By submitting a contribution, you agree that it may be distributed under the project's applicable license.

Review the repository's `LICENSE` file for the exact licensing terms.

---

Thank you for helping improve **pwsh-config**.

Contributions that make the profile simpler, safer, more reliable, and easier to maintain are especially welcome.
