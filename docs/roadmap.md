# pwsh-config — Roadmap

## Project Vision

`pwsh-config` is a modular, Windows-oriented PowerShell configuration designed to provide a stable, maintainable, and customizable shell environment.

The project combines the reliability of a permanently installed PowerShell profile with the flexibility of a modular configuration repository.

The long-term objective is to maintain a configuration that is:

- **Stable** — PowerShell startup does not depend on the repository location.
- **Modular** — Profile functionality is organized into focused components.
- **Customizable** — Personal settings remain separate from managed configuration.
- **Safe** — Installation, updates, and removal preserve user-owned data.
- **Maintainable** — Scripts and documentation follow consistent standards.
- **Offline-capable** — Normal profile startup requires no network access.
- **Platform-aware** — Shared profile modules are separated from platform-specific configuration.

---

## Roadmap Overview

Milestones are ordered by dependency. Completion is determined by implementation and validation, not by a target date.

| Phase | Milestone | Priority |
|---|---|---|
| 1 | Stabilize the installed profile architecture | Critical |
| 2 | Complete safe installation and update workflows | Critical |
| 3 | Restore and protect personal customization | Critical |
| 4 | Complete the modular profile runtime | High |
| 5 | Integrate platform-specific profile extensions | High |
| 6 | Standardize tool configuration | High |
| 7 | Complete documentation and validation | High |
| 8 | Establish release and maintenance practices | Medium |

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

These validation results apply to the modules and scenarios tested. They do not imply that the entire profile lifecycle or all platform-specific extensions have been validated.

### Current development sequence

The next profile module is:

`07-psreadline.ps1`

The remaining numbered modules follow the established load order:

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
10-docker.ps1
11-help.ps1
```

The numbered module sequence is the source of truth for shared profile loading and documentation.

Platform-specific extensions are maintained separately under `profile.d/` and do not replace or renumber the shared modules.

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
- Ensure platform extension files are deployed and managed consistently with the runtime.

### Completion criteria

- Installation works from different repository locations.
- Repeated installation does not create unnecessary changes.
- Updates preserve user-owned configuration.
- Uninstallation removes only project-owned files.
- The user's PowerShell profile directory is never removed wholesale.
- Platform extension files are installed only to the intended managed location.

---

## Phase 3 — Personal Customization Layer

**Objective:** Restore and protect the independent personal customization system.

### Planned work

- Standardize on `HETFSCustom.ps1`.
- Create the file only when it does not already exist.
- Load it after all managed profile modules and platform extensions.
- Preserve it during installation and updates.
- Exclude it from uninstallation.
- Document personal aliases, functions, environment variables, overrides, and optional imports.
- Remove inconsistent references to `HFCustom.ps1` and other obsolete filenames.

### Completion criteria

- Personal customization loads after the managed profile.
- Existing customizations survive updates.
- The customization file remains independent of the repository.
- Personal settings can override managed defaults where appropriate.
- Installation and uninstallation do not overwrite or delete the user's customization file.

---

## Phase 4 — Complete the Modular Profile Runtime

**Objective:** Finalize the numbered profile modules and their shared infrastructure.

### Completed and validated

- `00-core.ps1` — shared infrastructure and foundational helpers
- `01-environment.ps1` — environment configuration
- `02-editor.ps1` — editor integration
- `03-aliases.ps1` — aliases with native-command preservation
- `04-functions.ps1` — general-purpose profile functions
- `05-navigation.ps1` — navigation functions
- `06-git.ps1` — Git integration

### Planned work

- Complete `07-psreadline.ps1`.
- Complete `08-completions.ps1`.
- Finalize `09-prompt.ps1`.
- Review and complete `10-docker.ps1`.
- Complete `11-help.ps1`.
- Ensure shared helpers are available before dependent modules load.
- Standardize module error handling and diagnostics.
- Ensure module loading order is consistent and documented.
- Keep optional integrations from unnecessarily blocking startup.
- Confirm the final module responsibilities match the architecture documentation.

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

**Objective:** Separate platform-specific configuration from the shared numbered profile modules.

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
    10-docker.ps1
    11-help.ps1

profile.d/
    linux.ps1
    macos.ps1
```

### Planned work

- Maintain shared PowerShell functionality in the numbered `profile/` modules.
- Maintain Linux-specific settings in `profile.d/linux.ps1`.
- Maintain macOS-specific settings in `profile.d/macos.ps1`.
- Keep platform-specific configuration out of shared modules when it is not appropriate for other platforms.
- Load only the platform extension that matches the current operating system.
- Ensure platform extensions load after the shared modules they depend on.
- Load `HETFSCustom.ps1` after managed modules and platform extensions.
- Guard platform-specific commands and external tools.
- Ensure platform extensions do not perform installation, network, or destructive maintenance operations during startup.
- Keep platform extensions optional and safe when a required application is unavailable.

### Intended loading order

The intended profile initialization sequence is:

1. Load shared numbered modules in their documented order.
2. Load the matching platform extension, if one exists.
3. Load `HETFSCustom.ps1` last.

The loader should use PowerShell's platform indicators to select the appropriate extension:

- `$IsLinux` — load `profile.d/linux.ps1`.
- `$IsMacOS` — load `profile.d/macos.ps1`.

The platform extension mechanism must be verified against the actual loader implementation before it is considered complete.

### Completion criteria

- Shared modules remain platform-independent where practical.
- Linux and macOS settings are isolated in their respective extension files.
- Only the matching platform extension is loaded.
- Platform-specific commands are guarded appropriately.
- Platform extensions do not break startup when optional tools are missing.
- The loader and architecture documentation agree on the initialization sequence.
- Platform-specific behavior is validated on the corresponding operating systems before being described as supported.

---

## Phase 6 — Tool Configuration System

**Objective:** Standardize external tool configuration as independent, repeatable workflows.

### Planned tool configurations

Review and maintain configuration scripts for:

- bat
- eza
- fzf
- Git
- Starship
- tlrc / tldr
- Windows Terminal
- yt-dlp
- zoxide

### Configuration standards

- Validate required applications and paths.
- Avoid unnecessary changes when configuration is already correct.
- Preserve existing user configuration where appropriate.
- Back up files before destructive modifications.
- Provide consistent status and error messages.
- Keep tool configuration separate from profile startup.
- Ensure each configuration script can be run independently.
- Keep operating-system-specific configuration behavior explicit.

### Starship configuration

- Document the purpose of each configuration variant.
- Define deployment or selection behavior in `starship-config.ps1`.
- Validate prompt integration with the profile runtime.
- Preserve user-owned Starship configuration where required.
- Ensure the profile can start safely when Starship is unavailable.

### Completion criteria

- Each tool configuration script can be run independently.
- Repeated execution is safe.
- Missing tools are handled clearly.
- Configuration changes affect only intended files.
- Tool configuration remains separate from normal profile startup.

---

## Phase 7 — Documentation and Developer Experience

**Objective:** Make the project understandable, installable, and maintainable through accurate documentation.

### Planned work

- Complete `README.md` as the main project entry point.
- Maintain `docs/architecture.md` as the architecture reference.
- Complete `docs/HETFScustom.md`.
- Review `docs/pwsh-config-tools.md`.
- Keep `docs/TODO.md` focused on actionable work.
- Maintain this roadmap as the milestone-level plan.
- Document prerequisites and supported PowerShell versions.
- Document installation, updates, and uninstallation.
- Document the installed runtime and repository relationship.
- Document the numbered profile module sequence.
- Document `profile.d/` and platform-specific extension behavior.
- Document personal customization behavior.
- Remove outdated instructions from the previous profile.

### Completion criteria

- Documentation matches the actual repository.
- Installation instructions can be followed without relying on conversation history.
- Personal customization behavior is clearly explained.
- Platform extension behavior is documented accurately.
- Architecture, roadmap, and TODO documents have distinct purposes.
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
- Validate platform extension loading on Linux and macOS.
- Test that the wrong platform extension is not loaded.
- Test startup behavior when a platform extension is missing or contains an optional dependency failure.

### Completion criteria

- The profile lifecycle is validated from installation through removal.
- User-owned files remain intact.
- Startup is predictable under normal and degraded conditions.
- Scripts report errors accurately and do not silently ignore critical failures.
- Platform-specific behavior is validated separately from Windows behavior.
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

### Completion criteria

- Releases have clear version information.
- Changes are documented.
- Installation and upgrade behavior is understood.
- Platform compatibility and limitations are documented.
- The repository remains clean and maintainable.

---

## Future Considerations

The following items may be considered after the core architecture and lifecycle are stable.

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

The project should remain straightforward to install, update, move, customize, and maintain without compromising the user's existing PowerShell environment.

---

## Guiding Principle

**The repository is the source. The installed profile is the runtime. Personal customization belongs to the user.**

Shared profile modules provide the common foundation. Platform extensions provide operating-system-specific behavior. Personal customization remains the final user-controlled layer.

Every future change should preserve this separation.
