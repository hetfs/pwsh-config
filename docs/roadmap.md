# pwsh-config — Roadmap

## Project Vision

`pwsh-config` is a modular PowerShell configuration designed to provide a stable, maintainable, and customizable shell environment.

The project combines the reliability of an installed PowerShell profile with the flexibility of a modular configuration repository.

The long-term objective is to maintain a configuration that is:

- **Stable** — PowerShell startup does not depend on the repository location.
- **Modular** — Profile functionality is organized into focused components.
- **Customizable** — Personal settings remain separate from managed configuration.
- **Safe** — Installation, updates, and removal preserve user-owned data.
- **Maintainable** — Scripts and documentation follow consistent standards.
- **Offline-capable** — Normal profile startup requires no network access.
- **Platform-aware** — Shared profile modules are separated from platform-specific configuration.
- **Extensible** — Optional tool integrations can be added without complicating the core profile.

---

## Roadmap Overview

Milestones are ordered by dependency. Completion is determined by implementation and validation, not by a target date.

| Phase | Milestone | Priority |
|---|---|---|
| 1 | Stabilize the installed profile architecture | Critical |
| 2 | Complete safe installation and update workflows | Critical |
| 3 | Protect personal customization | Critical |
| 4 | Complete and validate the modular profile runtime | High |
| 5 | Validate platform-specific profile extensions | High |
| 6 | Standardize tool configuration and installation workflows | High |
| 7 | Complete documentation and developer experience | High |
| 8 | Establish lifecycle and regression testing | High |
| 9 | Establish release and maintenance practices | Medium |

---

## Current Project Status

### Validated progress

The following shared profile modules have been validated during development:

- `00-core.ps1`
- `01-environment.ps1`
- `02-editor.ps1`
- `03-aliases.ps1`
- `04-functions.ps1`
- `05-navigation.ps1`
- `06-git.ps1`

Validation has included module syntax and loading, runtime behavior, and relevant safety checks.

Additional verified work includes:

- Core shared helpers and profile paths were restored and runtime-tested.
- Alias behavior was reviewed to preserve existing PowerShell commands.
- General-purpose functions were syntax- and runtime-validated.
- Navigation functions were tested, including cleanup behavior.
- Git integration was revised to use repository validation and shared Git-root detection.
- Temporary Git repository cleanup was verified.

These results apply only to the modules and scenarios tested. They do not establish that the complete profile lifecycle or all platform extensions have been validated.

### Current module inventory

The current shared profile sequence is:

```text
00-core.ps1
01-environment.ps1
02-editor.ps1
03-aliases.ps1
04-functions.ps1
05-navigation.ps1
06-git.ps1
07-psreadline.ps1
08-completions.ps1
09-prompt.ps1
10-eza.ps1
11-docker.ps1
12-bat.ps1
13-ripgrep.ps1
14-delta.ps1
15-fzf.ps1
16-zoxide.ps1
17-help.ps1
```

The numbered module sequence is the source of truth for shared profile loading and documentation.

The modules following `06-git.ps1` are part of the current profile structure, but their presence in the repository should not be treated as proof that every module has completed runtime validation.

Platform-specific extensions are maintained separately under `profile.d/` and do not replace or renumber shared modules.

---

## Phase 1 — Stable Profile Architecture

**Objective:** Establish a reliable installed runtime that is independent of the Git repository.

### Planned work

- Define the current user's PowerShell profile directory as the installation target.
- Ensure the installed profile resolves managed modules relative to its own location.
- Remove dependencies on hardcoded repository paths.
- Keep the repository as the source of managed profile files.
- Preserve the numbered module architecture.
- Ensure profile startup does not install, download, or update software.
- Ensure startup remains functional when the repository is moved or unavailable.
- Keep the installed runtime separate from the repository's development structure.
- Keep normal startup lightweight, quiet, and suitable for offline use.

### Completion criteria

- The profile loads from the installed PowerShell profile directory.
- The repository can be moved without breaking startup.
- The installed profile works without network access.
- Profile startup performs no installation or update operations.
- Runtime paths are resolved from the installed profile location.

---

## Phase 2 — Safe Installation and Update Lifecycle

**Objective:** Make installation, updates, and uninstallation predictable and non-destructive.

### Planned work

- Define clear responsibilities for `bootstrap.ps1`, `setup.ps1`, and `setprofile.ps1`.
- Validate source files and installation prerequisites.
- Deploy only project-managed files.
- Back up existing managed files before replacement.
- Make installation repeatable.
- Verify the installed runtime after deployment.
- Implement ownership-aware uninstallation.
- Preserve unrelated files in the user's PowerShell profile directory.
- Ensure shared modules and platform extension files are deployed and managed consistently.
- Keep tool installation separate from profile deployment.

### Completion criteria

- Installation works from different repository locations.
- Repeated installation does not create unnecessary changes.
- Updates preserve user-owned configuration.
- Uninstallation removes only project-owned files.
- The user's PowerShell profile directory is never removed wholesale.
- Platform extension files are installed only to the intended managed location.
- Installation and update failures do not leave the profile in an inconsistent state.

---

## Phase 3 — Personal Customization Layer

**Objective:** Protect the independent personal customization system.

### Planned work

- Standardize on `HETFSCustom.ps1`.
- Create the file only when it does not already exist.
- Load it after shared modules and the matching platform extension.
- Preserve it during installation and updates.
- Exclude it from uninstallation.
- Document personal aliases, functions, environment variables, overrides, and optional imports.
- Remove inconsistent references to `HFCustom.ps1` and other obsolete filenames.
- Keep personal customizations independent of the managed repository runtime.

### Completion criteria

- Personal customization loads after the managed profile.
- Existing customizations survive updates.
- The customization file remains independent of the repository.
- Personal settings can override managed defaults where appropriate.
- Installation and uninstallation do not overwrite or delete the user's customization file.

---

## Phase 4 — Complete and Validate the Modular Profile Runtime

**Objective:** Finalize the numbered profile modules and their shared infrastructure.

### Validated modules

- `00-core.ps1` — shared infrastructure and foundational helpers
- `01-environment.ps1` — environment configuration
- `02-editor.ps1` — editor integration
- `03-aliases.ps1` — aliases with native-command preservation
- `04-functions.ps1` — general-purpose profile functions
- `05-navigation.ps1` — navigation functions
- `06-git.ps1` — Git integration

### Remaining validation and review

- Validate `07-psreadline.ps1`.
- Validate `08-completions.ps1`.
- Finalize and validate `09-prompt.ps1`.
- Validate `10-eza.ps1`.
- Validate `11-docker.ps1`.
- Validate `12-bat.ps1`.
- Validate `13-ripgrep.ps1`.
- Validate `14-delta.ps1`.
- Validate `15-fzf.ps1`.
- Validate `16-zoxide.ps1`.
- Validate `17-help.ps1`.
- Ensure shared helpers are available before dependent modules load.
- Standardize module error handling and diagnostics.
- Ensure module loading order is consistent and documented.
- Keep optional integrations from unnecessarily blocking startup.
- Confirm module responsibilities match the architecture documentation.

### Completion criteria

- All modules have clearly defined responsibilities.
- Shared helpers are available before dependent modules load.
- Module failures are reported accurately.
- Optional tools do not unnecessarily prevent shell startup.
- `Get-ProfileHelp` and `Find-ProfileCommand` work as documented.
- All numbered modules pass syntax and runtime validation.
- The shared module sequence is stable and documented.

---

## Phase 5 — Platform-Specific Profile Extensions

**Objective:** Separate platform-specific configuration from shared numbered profile modules.

### Planned structure

```text
profile/
    00-core.ps1
    01-environment.ps1
    02-editor.ps1
    03-aliases.ps1
    04-functions.ps1
    05-navigation.ps1
    06-git.ps1
    07-psreadline.ps1
    08-completions.ps1
    09-prompt.ps1
    10-eza.ps1
    11-docker.ps1
    12-bat.ps1
    13-ripgrep.ps1
    14-delta.ps1
    15-fzf.ps1
    16-zoxide.ps1
    17-help.ps1

profile.d/
    windows.ps1
    linux.ps1
    macOS.ps1
```

### Planned work

- Maintain shared PowerShell functionality in numbered `profile/` modules.
- Maintain Windows-specific settings in `profile.d/windows.ps1`.
- Maintain Linux-specific settings in `profile.d/linux.ps1`.
- Maintain macOS-specific settings in `profile.d/macOS.ps1`.
- Keep platform-specific configuration out of shared modules when it is not appropriate for other platforms.
- Load only the platform extension that matches the current operating system.
- Ensure platform extensions load after the shared modules they depend on.
- Load `HETFSCustom.ps1` last.
- Guard platform-specific commands and external tools.
- Ensure platform extensions do not perform installation, network, or destructive maintenance operations during startup.
- Keep platform extensions safe when a required application is unavailable.

### Intended loading order

The intended profile initialization sequence is:

1. Load shared numbered modules in their documented order.
2. Load the matching platform extension, if one exists.
3. Load `HETFSCustom.ps1` last.

The loader should use PowerShell's platform indicators to select the appropriate extension:

- `$IsWindows` — load `profile.d/windows.ps1`.
- `$IsLinux` — load `profile.d/linux.ps1`.
- `$IsMacOS` — load `profile.d/macOS.ps1`.

The platform extension mechanism must be verified against the actual loader implementation before it is considered complete.

### Completion criteria

- Shared modules remain platform-independent where practical.
- Windows, Linux, and macOS settings are isolated in their respective extension files.
- Only the matching platform extension is loaded.
- Platform-specific commands are guarded appropriately.
- Platform extensions do not break startup when optional tools are missing.
- The loader and architecture documentation agree on the initialization sequence.
- Platform-specific behavior is validated on the corresponding operating systems before being described as supported.

---

## Phase 6 — Tool Configuration and Installation System

**Objective:** Standardize external tool configuration and installation as independent, repeatable workflows.

### Configuration scripts

Maintain and review configuration scripts for:

- bat
- DuckDB
- eza
- fzf
- Git
- PowerShell-native settings
- Starship
- tldr / tlrc
- Windows Terminal
- Yazi terminal integration
- yt-dlp
- zoxide

### Installation scripts

Maintain dedicated installation and setup scripts for tools and dependencies, including:

- bat
- eza
- fzf
- Nerd Fonts
- Yazi
- Yazi dependencies
- Yazi plugins
- Windows-specific utilities such as usvg

The main Windows `setup.ps1` developer-tool inventory must remain distinct from tools managed by dedicated installation scripts.

### Configuration standards

- Validate required applications and paths.
- Avoid unnecessary changes when configuration is already correct.
- Preserve existing user configuration where appropriate.
- Back up files before destructive modifications.
- Provide consistent status and error messages.
- Keep tool configuration separate from profile startup.
- Ensure each configuration script can be run independently.
- Keep operating-system-specific behavior explicit.
- Avoid treating tool installation and tool configuration as the same operation.

### Starship configuration

- Document the purpose of each configuration variant.
- Define deployment or selection behavior in `starship-config.ps1`.
- Validate prompt integration with the profile runtime.
- Preserve user-owned Starship configuration where required.
- Copy the project configuration only when the destination does not already exist.
- Ensure the profile can start safely when Starship is unavailable.
- Keep Native PowerShell prompt behavior as the default when no prompt mode is selected.

### Completion criteria

- Each tool configuration script can be run independently.
- Repeated execution is safe.
- Missing tools are handled clearly.
- Configuration changes affect only intended files.
- Tool configuration remains separate from normal profile startup.
- Dedicated installers remain separate from the main setup inventory.

---

## Phase 7 — Documentation and Developer Experience

**Objective:** Make the project understandable, installable, and maintainable through accurate documentation.

### Planned work

- Complete `README.md` as the main project entry point.
- Maintain `docs/architecture.md` as the architecture reference.
- Complete `docs/HETFScustom.md`.
- Review `docs/pwsh-config-tools.md`.
- Maintain `docs/pwsh-config-plan.md` as the project plan.
- Keep `docs/roadmap.md` focused on milestones and completion criteria.
- Keep `docs/TODO.md` focused on actionable work.
- Document prerequisites and supported PowerShell versions.
- Document installation, updates, and uninstallation.
- Document the installed runtime and repository relationship.
- Document the numbered profile module sequence.
- Document `profile.d/` and platform-specific extension behavior.
- Document personal customization behavior.
- Remove outdated instructions from previous profile designs.

### Completion criteria

- Documentation matches the actual repository.
- Installation instructions can be followed without relying on conversation history.
- Personal customization behavior is clearly explained.
- Platform extension behavior is documented accurately.
- Architecture, roadmap, plan, and TODO documents have distinct purposes.
- Documentation does not claim unverified features or validation results.

---

## Phase 8 — Testing and Reliability

**Objective:** Validate the complete profile lifecycle and reduce regression risk.

### Completed validation

- Syntax and runtime validation for modules `00-core.ps1` through `06-git.ps1`.
- Navigation behavior and cleanup validation.
- General-purpose function validation.
- Git integration checks.
- Temporary Git repository cleanup verification.

### Planned work

- Test installation into a clean profile directory.
- Test installation over an existing profile.
- Test preservation of an existing `HETFSCustom.ps1`.
- Test repeated installation and updates.
- Test repository relocation.
- Test offline profile startup.
- Test startup with missing optional tools.
- Test module and customization error handling.
- Test uninstallation and preservation of user data.
- Validate all tool configuration scripts.
- Validate the remaining profile modules.
- Review PowerShell syntax and error handling.
- Validate platform extension loading on Windows, Linux, and macOS.
- Test that the wrong platform extension is not loaded.
- Test startup behavior when a platform extension is missing or has an optional dependency failure.

### Completion criteria

- The profile lifecycle is validated from installation through removal.
- User-owned files remain intact.
- Startup is predictable under normal and degraded conditions.
- Scripts report errors accurately and do not silently ignore critical failures.
- Platform-specific behavior is validated separately.
- Validation claims correspond to tests that were actually performed.

---

## Phase 9 — Release and Maintenance

**Objective:** Establish a consistent process for maintaining and distributing the project.

### Planned work

- Define versioning conventions.
- Review `cliff.toml` and changelog generation.
- Establish release notes and upgrade guidance.
- Identify breaking changes to profile modules or installation behavior.
- Keep managed file ownership and installation metadata consistent.
- Review obsolete scripts and configuration files.
- Establish a routine for updating documentation alongside implementation.
- Include platform compatibility changes in release notes.
- Review the setup and installation inventory whenever package declarations change.

### Completion criteria

- Releases have clear version information.
- Changes are documented.
- Installation and upgrade behavior is understood.
- Platform compatibility and limitations are documented.
- The repository remains clean and maintainable.

---

## Future Considerations

The following items may be considered after the core architecture and lifecycle are stable:

- Automated validation of PowerShell scripts.
- Automated tests for profile loading and installation.
- A structured configuration backup and recovery workflow.
- Improved installation diagnostics.
- Optional profile components that can be enabled or disabled.
- Additional tool configuration modules.
- More comprehensive release automation.
- Expanded platform support and automated cross-platform testing.

These are future possibilities rather than commitments. They should be added to the active TODO list only when their scope and implementation requirements are defined.

---

## Project Completion Definition

The foundational roadmap is complete when `pwsh-config` provides:

- A stable installed profile.
- A repository-independent runtime.
- Safe installation and removal.
- Preserved personal customization.
- A validated modular startup sequence.
- Clearly separated shared and platform-specific profile configuration.
- Independent and repeatable tool configuration.
- Accurate and maintainable documentation.
- A tested lifecycle that protects user-owned data.

The project should remain straightforward to install, update, move, customize, and maintain without compromising the user's existing PowerShell environment.

---

## Guiding Principle

**The repository is the source. The installed profile is the runtime. Personal customization belongs to the user.**

Shared profile modules provide the common foundation. Platform extensions provide operating-system-specific behavior. Optional tool modules extend the profile without making the core dependent on every installed application. Personal customization remains the final user-controlled layer.

Every future change should preserve this separation.
