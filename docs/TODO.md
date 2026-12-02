# pwsh-config — Project TODO

## Project Objective

Complete `pwsh-config` as a modular, Windows-oriented PowerShell configuration that provides a stable installed profile, predictable startup, independent personal customization, and safe installation and removal.

The Git repository is the development and distribution source. PowerShell must load the installed profile from the user's PowerShell profile directory, not directly from the repository.

The project must preserve the modular architecture while restoring the reliable installation and customization behavior of the previous profile.

---

## 1. Profile Installation and Runtime

### Stable installation

- [ ] Use the current user's PowerShell profile directory as the installation target.
- [ ] Resolve the installation location from `$PROFILE` rather than hardcoding a user-specific path.
- [ ] Deploy the managed profile runtime into the stable installation directory.
- [ ] Ensure the installed profile does not depend on the repository's absolute path.
- [ ] Verify that the repository can be moved or renamed without breaking profile startup.
- [ ] Verify that the installed profile continues to work when the repository is unavailable or offline.

### Installed layout

- [ ] Confirm the final managed installation layout.
- [ ] Install `Microsoft.PowerShell_profile.ps1`.
- [ ] Install the complete `profile/` module directory.
- [ ] Create `HETFSCustom.ps1` only when it does not already exist.
- [ ] Keep the installed runtime separate from the Git working tree.
- [ ] Preserve unrelated files and directories under the user's PowerShell profile directory.

### Profile entry point

- [ ] Keep `Microsoft.PowerShell_profile.ps1` as the profile startup entry point.
- [ ] Resolve the installed runtime relative to the installed profile location.
- [ ] Load profile modules in the documented order.
- [ ] Load `HETFSCustom.ps1` after the managed modules.
- [ ] Ensure startup does not perform installation, downloads, or updates.
- [ ] Handle missing or failed modules without unnecessarily terminating the entire shell startup.
- [ ] Preserve profile loading diagnostics and error tracking.

---

## 2. Profile Module Architecture

Maintain the numbered modular structure under `profile/`.

- [ ] Review `00-core.ps1` for shared infrastructure and common helper functions.
- [ ] Review `01-environment.ps1` for environment configuration.
- [ ] Review `02-editor.ps1` for editor configuration.
- [ ] Review `03-aliases.ps1` for command aliases.
- [ ] Review `04-functions.ps1` for general-purpose functions.
- [ ] Review `05-navigation.ps1` for navigation functionality.
- [ ] Review `06-git.ps1` for Git integration.
- [ ] Review `07-psreadline.ps1` for PSReadLine configuration.
- [ ] Review `08-completions.ps1` for command completion.
- [ ] Review `09-prompt.ps1` for prompt initialization.
- [ ] Review `10-docker.ps1` for Docker integration.
- [ ] Review `11-help.ps1` for profile help and command discovery.

### Module standards

- [ ] Keep each module focused on its documented responsibility.
- [ ] Avoid duplicate functions and aliases across modules.
- [ ] Ensure dependent modules load after their prerequisites.
- [ ] Ensure shared helpers are available before dependent modules execute.
- [ ] Use consistent error handling and diagnostic messages.
- [ ] Ensure modules do not unexpectedly install or update external tools.
- [ ] Verify that modules can be safely loaded during repeated development sessions.

---

## 3. Profile Diagnostics and Help

Preserve and complete the profile's diagnostic features.

- [ ] Verify `$script:PwshProfileLoadErrors` initialization and error recording.
- [ ] Verify `Get-ProfileHelp`.
- [ ] Verify `Find-ProfileCommand`.
- [ ] Ensure help output reflects the current module structure.
- [ ] Ensure command discovery includes the intended profile functions and aliases.
- [ ] Provide useful warnings when optional tools or modules are unavailable.
- [ ] Avoid reporting successful initialization when required components have failed.

---

## 4. Personal Customization

`HETFSCustom.ps1` is a permanent part of the profile architecture.

- [ ] Standardize the customization filename as `HETFSCustom.ps1`.
- [ ] Remove inconsistent references to `HFCustom.ps1`.
- [ ] Document the customization file's purpose and loading behavior.
- [ ] Load the customization file after all managed profile modules.
- [ ] Preserve the file during installation and updates.
- [ ] Exclude the file from uninstallation.
- [ ] Ensure personal aliases, functions, environment variables, and overrides can be defined independently.
- [ ] Ensure the customization file remains independent of the repository location.
- [ ] Handle customization errors without preventing the rest of the shell from starting.

Documentation: `docs/HETFScustom.md`

---

## 5. Installation Scripts

### `bootstrap.ps1`

- [ ] Define and document the bootstrap script's exact responsibility.
- [ ] Validate the environment and required prerequisites.
- [ ] Ensure bootstrap invokes the appropriate setup workflow.
- [ ] Avoid duplicating profile deployment logic.

### `setup.ps1`

- [ ] Define the setup workflow and its relationship to bootstrap.
- [ ] Keep dependency installation separate from profile startup.
- [ ] Ensure setup operations are explicit and repeatable.
- [ ] Provide clear status, warning, and error messages.

### `setprofile.ps1`

- [ ] Validate the source repository and required project files.
- [ ] Resolve the installation target from the current user's `$PROFILE`.
- [ ] Back up existing managed files before replacing them.
- [ ] Deploy the profile entry point and managed modules.
- [ ] Create `HETFSCustom.ps1` only if it is missing.
- [ ] Preserve existing personal customization.
- [ ] Preserve unrelated PowerShell profiles, modules, and scripts.
- [ ] Verify the installed files after deployment.
- [ ] Ensure the installer does not embed the repository's absolute path.
- [ ] Ensure installation can be repeated safely.

### `uninstall.ps1`

- [ ] Identify project-owned files before removal.
- [ ] Verify ownership before deleting managed files.
- [ ] Remove only files installed and managed by `pwsh-config`.
- [ ] Preserve `HETFSCustom.ps1`.
- [ ] Preserve profile backups.
- [ ] Preserve unrelated PowerShell profile files.
- [ ] Preserve user-installed modules and scripts.
- [ ] Preserve the Git repository and installed developer tools.
- [ ] Never remove the entire PowerShell profile directory.
- [ ] Provide clear confirmation and removal results.

---

## 6. Tool Configuration

Maintain independent configuration scripts under `scripts/toots-config/`.

- [ ] Review and validate `bat-config.ps1`.
- [ ] Review and validate `eza-config.ps1`.
- [ ] Review and validate `fzf-config.ps1`.
- [ ] Review and validate `git-config.ps1`.
- [ ] Review and validate `starship-config.ps1`.
- [ ] Review and validate `tldr-config.ps1`.
- [ ] Review and validate `win-terminal-cfg.ps1`.
- [ ] Review and validate `yt-dlp-config.ps1`.
- [ ] Review and validate `zoxide-config.ps1`.

### Tool configuration standards

- [ ] Validate required commands and configuration paths.
- [ ] Make configuration operations repeatable.
- [ ] Preserve existing user configuration where required.
- [ ] Back up files before destructive changes.
- [ ] Avoid overwriting unrelated settings.
- [ ] Provide consistent logging and error handling.
- [ ] Keep tool configuration separate from profile startup.

### Directory naming

- [ ] Decide whether `scripts/toots-config/` should remain as-is or be renamed to `scripts/tools-config/`.
- [ ] If renamed, update all references in scripts and documentation consistently.

---

## 7. Starship Configuration

Review the Starship configuration files under `starship/`.

- [ ] Validate `default-starship.toml`.
- [ ] Validate `01-starship.toml`.
- [ ] Validate `03-starship.toml`.
- [ ] Document the purpose of each configuration variant.
- [ ] Define how the Starship setup script selects or deploys the configuration.
- [ ] Ensure configuration deployment preserves user-owned settings where appropriate.
- [ ] Verify the prompt integration with `09-prompt.ps1`.

---

## 8. Documentation

### README

- [ ] Keep `README.md` as the primary project entry point.
- [ ] Document the project purpose and architecture at a high level.
- [ ] Document prerequisites and supported PowerShell version.
- [ ] Explain the installation workflow.
- [ ] Explain the stable installed profile and repository independence.
- [ ] Link to detailed tool and customization documentation.
- [ ] Remove outdated instructions from the previous profile implementation.

### Architecture

- [ ] Maintain `docs/architecture.md` as the authoritative architecture document.
- [ ] Keep the documented repository structure synchronized with the actual project.
- [ ] Document the profile module loading order.
- [ ] Document installation, customization, and uninstallation boundaries.
- [ ] Document managed versus user-owned configuration.

### Tool documentation

- [ ] Review `docs/pwsh-config-tools.md`.
- [ ] Ensure tool names and configuration paths match the repository.
- [ ] Document installation and configuration commands accurately.
- [ ] Remove obsolete tool instructions.

### Customization documentation

- [ ] Review `docs/HETFScustom.md`.
- [ ] Document supported customization patterns.
- [ ] Explain loading order and override behavior.
- [ ] Explain how the file is preserved during updates and uninstallation.

### Project maintenance

- [ ] Review `docs/TODO.md` periodically.
- [ ] Remove completed items.
- [ ] Keep unresolved decisions separate from implementation tasks.
- [ ] Update documentation when project behavior changes.

---

## 9. Testing and Validation

### Installation tests

- [ ] Test installation into a clean PowerShell profile directory.
- [ ] Test installation when an existing profile is present.
- [ ] Test installation when `HETFSCustom.ps1` already exists.
- [ ] Test repeated installation.
- [ ] Test update deployment with existing backups.
- [ ] Test installation after moving the repository.
- [ ] Test installation from a different repository location.

### Startup tests

- [ ] Verify normal PowerShell startup.
- [ ] Verify startup with the repository unavailable.
- [ ] Verify startup without an internet connection.
- [ ] Verify startup when optional tools are missing.
- [ ] Verify startup when a profile module fails.
- [ ] Verify startup when `HETFSCustom.ps1` contains an error.
- [ ] Verify that startup performs no installation or update operations.

### Uninstallation tests

- [ ] Test removal of an installed profile.
- [ ] Verify personal customization remains intact.
- [ ] Verify unrelated profile files remain intact.
- [ ] Verify user modules and scripts remain intact.
- [ ] Verify backups are preserved.
- [ ] Verify the repository remains untouched.

### Tool configuration tests

- [ ] Test each tool configuration script independently.
- [ ] Test repeated execution.
- [ ] Test missing-tool handling.
- [ ] Test backup and recovery behavior.
- [ ] Verify configuration changes affect only intended files.

---

## 10. Repository Quality

- [ ] Review `.editorconfig` for consistent formatting.
- [ ] Ensure scripts target PowerShell 7 or later.
- [ ] Review scripts for syntax and parser errors.
- [ ] Apply consistent naming conventions.
- [ ] Review error handling and strict-mode compatibility.
- [ ] Remove obsolete files and references.
- [ ] Ensure all scripts have appropriate help documentation.
- [ ] Review `cliff.toml` for changelog generation.
- [ ] Keep the repository structure and documentation synchronized.

---

## 11. Final Acceptance Criteria

The project is considered ready when:

- [ ] The profile installs into the current user's PowerShell profile directory.
- [ ] The installed runtime does not depend on the Git repository location.
- [ ] The repository can be moved without breaking PowerShell startup.
- [ ] The profile loads its modules in the documented order.
- [ ] `HETFSCustom.ps1` is created when absent and preserved when present.
- [ ] Profile startup works offline and performs no installation or update operations.
- [ ] Installation and updates modify only project-managed files.
- [ ] Uninstallation removes only project-owned files.
- [ ] User modules, scripts, backups, and personal configuration are preserved.
- [ ] Profile diagnostics and help commands work as documented.
- [ ] Tool configuration scripts are independently executable and safe to repeat.
- [ ] Documentation accurately reflects the implemented behavior.

---

## Core Design Principle

**The repository is the source; the installed profile is the runtime; `HETFSCustom.ps1` is the personal customization layer.**

The repository should be movable. The installed profile should remain stable. Updates should affect managed files only. Personal customization and unrelated PowerShell data must survive installation, updates, and uninstallation.
