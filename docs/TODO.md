# pwsh-config — Project TODO

## Project Objective

Complete `pwsh-config` as a modular, native PowerShell configuration that provides a stable installed profile, predictable startup, independent personal customization, and safe installation and removal.

The project is actively maintained. The objective is to **audit, complete, and improve the existing implementation without breaking working behavior**.

The Git repository is the development and distribution source. PowerShell loads the installed profile from the user's PowerShell profile directory, not directly from the repository.

The project uses a shared native PowerShell profile architecture with operating-system-specific extensions:

- `profile/` contains shared PowerShell functionality.
- `profile.d/windows.ps1` contains Windows-specific configuration.
- `profile.d/linux.ps1` contains Linux-specific configuration.
- `profile.d/macOS.ps1` contains macOS-specific configuration.
- `HETFSCustom.ps1` contains personal customization and overrides.

The project is Windows-oriented, but shared profile modules should remain compatible with PowerShell 7+ on Windows, Linux, and macOS wherever functionality is supported.

The project must preserve its modular architecture while retaining useful productivity, customization, diagnostics, and system utility features from the previous profile.

The legacy profile is a feature reference. Each feature must be audited individually and retained, redesigned, replaced by an external tool configuration, or intentionally dropped with a documented reason.

Do not replace the current module structure with an alternative profile layout. Preserve existing filenames and responsibilities unless a change is explicitly approved.

---

## Status Legend

- [x] **PASS** — Implemented and verified from available source or successful testing.
- [ ] **VERIFY** — Inspect the current implementation and test its behavior.
- [ ] **ADD** — Implement a confirmed missing feature.
- [ ] **IMPROVE** — Enhance an existing feature without unnecessarily replacing working behavior.
- [ ] **REVIEW** — Evaluate legacy behavior before deciding whether to retain it.
- [ ] **REMOVE** — Intentionally remove an obsolete, unsafe, or redundant feature and document why.

Do not mark a feature PASS merely because it is mentioned in documentation or exists as a file.

---

## 1. Profile Installation and Runtime

### Stable installation

- [x] Resolve the current user's profile path from `$PROFILE`.
- [x] Keep the installed profile separate from the Git working tree.
- [x] Use a stable installed runtime location.
- [x] Avoid embedding the repository's absolute path in the installed runtime.
- [x] Keep the installed profile independent of the repository's availability.
- [ ] VERIFY the repository can be moved or renamed without affecting startup.
- [ ] VERIFY the installed profile works offline.

### Installed layout

- [x] Install `Microsoft.PowerShell_profile.ps1`.
- [x] Install the managed `profile/` module directory.
- [x] Keep the installed runtime separate from the Git working tree.
- [x] Create `HETFSCustom.ps1` only when it does not already exist.
- [x] Preserve unrelated files under the user's PowerShell profile directory.
- [ ] VERIFY the final installed layout against the current installer.
- [ ] VERIFY the installed runtime includes `profile.d/`.
- [ ] VERIFY all expected platform modules are deployed when present in the repository.
- [ ] VERIFY the installed loader resolves platform modules relative to the installed runtime.
- [ ] VERIFY platform modules are treated as managed files.
- [ ] VERIFY updates preserve personal customization and unrelated platform files.
- [ ] VERIFY installation does not deploy a second or alternative profile architecture.

### Profile entry point

- [x] Keep `Microsoft.PowerShell_profile.ps1` as the startup entry point.
- [x] Resolve the installed runtime relative to the installed profile location.
- [x] Load shared profile modules in the documented order.
- [x] Load `HETFSCustom.ps1` after managed modules.
- [x] Keep installation and updates out of profile startup.
- [x] Preserve profile loading diagnostics and error tracking.
- [x] Avoid destructive maintenance during startup.
- [x] Avoid network access during normal startup.
- [ ] IMPROVE missing-module diagnostics while allowing remaining modules to load.
- [ ] VERIFY startup remains lightweight when optional tools are unavailable.
- [ ] VERIFY shared modules load before platform-specific configuration.
- [ ] VERIFY platform detection selects exactly one matching file.
- [ ] VERIFY Windows loads `profile.d/windows.ps1`.
- [ ] VERIFY Linux loads `profile.d/linux.ps1`.
- [ ] VERIFY macOS loads `profile.d/macOS.ps1`.
- [ ] VERIFY unsupported or unknown platform conditions are handled safely.
- [ ] VERIFY missing platform files are reported without preventing shared modules from loading.
- [ ] VERIFY `HETFSCustom.ps1` loads after shared and platform-specific modules.
- [ ] VERIFY platform module errors are recorded in profile diagnostics.

---

## 2. Profile Module Architecture

Maintain the existing numbered modular structure under `profile/`.

### Shared modules

- [x] `00-core.ps1` — shared infrastructure and common helpers.
- [x] `01-environment.ps1` — environment configuration.
- [x] `02-editor.ps1` — editor configuration.
- [x] `03-aliases.ps1` — command aliases.
- [x] `04-functions.ps1` — general-purpose functions.
- [x] `05-navigation.ps1` — navigation functionality.
- [x] `06-git.ps1` — Git integration.
- [ ] VERIFY `07-psreadline.ps1` — PSReadLine configuration.
- [ ] VERIFY `08-completions.ps1` — command completion.
- [ ] VERIFY `09-prompt.ps1` — prompt initialization.
- [ ] VERIFY `10-eza.ps1` — eza integration.
- [ ] VERIFY `11-docker.ps1` — Docker integration.
- [ ] VERIFY `12-bat.ps1` — bat integration.
- [ ] VERIFY `13-ripgrep.ps1` — ripgrep integration.
- [ ] VERIFY `14-delta.ps1` — delta integration.
- [ ] VERIFY `15-fzf.ps1` — fzf integration.
- [ ] VERIFY `16-zoxide.ps1` — zoxide integration.
- [ ] VERIFY `17-help.ps1` — profile help and command discovery.

The current module sequence is:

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

The existing module names and responsibilities are the current architecture. Do not replace them with another numbered layout.

### Platform-specific modules

Use `profile.d/` for operating-system-specific configuration.

- [ ] VERIFY `profile.d/windows.ps1` — Windows-specific configuration.
- [ ] VERIFY `profile.d/linux.ps1` — Linux-specific configuration.
- [ ] VERIFY `profile.d/macOS.ps1` — macOS-specific configuration.
- [ ] VERIFY each platform file contains only configuration appropriate to its operating system.
- [ ] VERIFY exactly one platform file is loaded during startup.
- [ ] VERIFY platform detection uses PowerShell 7 platform variables.
- [ ] VERIFY platform files are optional and safely handled if missing.
- [ ] VERIFY platform-specific commands are detected before use.
- [ ] VERIFY shared modules do not contain unnecessary platform-specific behavior.

### Shared module responsibilities

Shared functionality belongs in `profile/`:

- Environment variables and common process-level PATH configuration.
- Editor selection and fallback behavior.
- Common aliases and utility functions.
- Navigation and Git workflows.
- PSReadLine and command completions.
- Prompt initialization and shared prompt behavior.
- Optional tool integrations isolated in dedicated modules.
- Profile help and command discovery.

### Platform-specific responsibilities

#### Windows — `profile.d/windows.ps1`

- [ ] VERIFY Windows-specific environment variables.
- [ ] VERIFY Windows-specific PATH entries.
- [ ] VERIFY Windows Terminal integration.
- [ ] VERIFY Windows application and executable paths.
- [ ] VERIFY Windows-specific aliases and functions.
- [ ] VERIFY Windows-only CLI integrations.
- [ ] VERIFY Windows-specific system utilities.
- [ ] VERIFY no Windows-only commands are loaded on Linux or macOS.

#### Linux — `profile.d/linux.ps1`

- [ ] VERIFY Linux-specific environment variables.
- [ ] VERIFY Linux-specific PATH entries.
- [ ] VERIFY Linux terminal integration.
- [ ] VERIFY Linux-specific application and executable paths.
- [ ] VERIFY Linux package-manager helpers if retained.
- [ ] VERIFY Linux-specific aliases and functions.
- [ ] VERIFY Linux-only CLI integrations.
- [ ] VERIFY no Linux-only commands are loaded on Windows or macOS.

#### macOS — `profile.d/macOS.ps1`

- [ ] VERIFY Homebrew environment initialization.
- [ ] VERIFY macOS-specific environment variables.
- [ ] VERIFY macOS-specific PATH entries.
- [ ] VERIFY macOS application paths.
- [ ] VERIFY macOS terminal integration.
- [ ] VERIFY macOS-specific aliases and functions.
- [ ] VERIFY macOS-only CLI integrations.
- [ ] VERIFY no macOS-only commands are loaded on Windows or Linux.

### Platform module standards

- [ ] VERIFY platform files are safe to load only on their intended operating system.
- [ ] VERIFY platform files do not duplicate shared functionality unnecessarily.
- [ ] VERIFY platform files do not install or update external tools.
- [ ] VERIFY platform files do not perform destructive maintenance.
- [ ] VERIFY optional commands are checked before configuration.
- [ ] VERIFY environment setup is repeatable.
- [ ] VERIFY PATH additions do not create duplicate entries.
- [ ] VERIFY platform-specific failures are recorded accurately.
- [ ] VERIFY platform configuration remains separate from personal customization.

### Module standards

- [ ] VERIFY each module stays within its documented responsibility.
- [ ] VERIFY there are no unintended duplicate functions or aliases.
- [ ] VERIFY dependent modules load after prerequisites.
- [ ] VERIFY shared helpers are available before dependent modules execute.
- [ ] VERIFY consistent error handling and diagnostic messages.
- [ ] VERIFY modules do not install or update external tools.
- [ ] VERIFY repeated profile loading does not create duplicate initialization.
- [ ] VERIFY optional integrations are conditional on command availability.
- [ ] VERIFY no module-level early return prevents later modules from loading.
- [ ] VERIFY profile commands do not unintentionally shadow essential PowerShell commands.

---

## 3. Profile Diagnostics and Help

### Existing features

- [x] `$script:PwshProfileLoadErrors` — profile load error tracking.
- [ ] VERIFY `Get-ProfileHelp`.
- [ ] VERIFY `Find-ProfileCommand`.

### Audit and improvements

- [ ] VERIFY help reflects the actual module structure.
- [ ] VERIFY command discovery includes intended functions and aliases.
- [ ] VERIFY optional tool warnings are useful and not excessive.
- [ ] VERIFY required component failures are reported accurately.
- [ ] VERIFY module load status can be inspected without restarting.
- [ ] VERIFY profile load errors can be inspected without restarting.
- [ ] IMPROVE missing-module reporting.
- [ ] ADD a profile status command if not already available.
- [ ] ADD optional tool availability diagnostics if not already available.
- [ ] Ensure help includes commands restored from the legacy profile.
- [ ] VERIFY platform module status is included in profile diagnostics.
- [ ] VERIFY platform module failures can be inspected without restarting.

---

## 4. Personal Customization

`HETFSCustom.ps1` is a permanent part of the profile architecture.

- [x] Standardize the customization filename as `HETFSCustom.ps1`.
- [x] Load customization after managed modules.
- [x] Preserve the file during installation and updates.
- [x] Exclude the file from uninstallation.
- [x] Keep personal customization independent of the repository.
- [ ] VERIFY no inconsistent references to `HFCustom.ps1` remain.
- [ ] VERIFY personal aliases, functions, environment variables, and overrides work.
- [ ] VERIFY customization errors are reported clearly.
- [ ] VERIFY personal functions can intentionally replace or extend managed functions.
- [ ] Document supported override patterns and naming conventions.
- [ ] VERIFY personal customization loads after all shared modules.
- [ ] VERIFY personal customization loads after the matching platform module.
- [ ] VERIFY personal overrides can intentionally extend or replace shared functions.
- [ ] VERIFY personal customization can add platform-specific preferences without modifying managed modules.
- [ ] VERIFY customization remains independent of the repository.

Documentation: `docs/HETFScustom.md`

---

## 5. Legacy Feature Migration

Audit the previous profile and retain its useful capabilities in the current modular architecture.

For each legacy feature:

- [ ] Identify its original behavior.
- [ ] Check whether the current project already implements it.
- [ ] Decide whether it belongs in the profile, a separate script, or an external tool configuration.
- [ ] Identify dependencies and prerequisites.
- [ ] Implement or document the replacement if missing.
- [ ] Add it to help and command discovery where appropriate.
- [ ] Test it independently.
- [ ] Document intentionally dropped features.

### 5.1 Profile management and updates

- [ ] VERIFY whether a manual profile update command exists.
- [ ] VERIFY managed profile files are compared before replacement.
- [ ] VERIFY hash or file comparison is used appropriately.
- [ ] VERIFY update operations remain separate from startup.
- [ ] VERIFY update status and errors are reported clearly.
- [ ] VERIFY updates preserve personal customization and backups.
- [ ] REVIEW configurable update-check intervals.
- [ ] REVIEW separate profile and PowerShell update schedules.
- [ ] REVIEW legacy debug mode and update-check suppression.
- [ ] VERIFY update behavior can be customized through `HETFSCustom.ps1`.
- [ ] REVIEW legacy `Update-Profile` assumptions.
- [ ] REVIEW legacy `Update-PowerShell` as an explicit maintenance command.
- [ ] Never automatically install or upgrade PowerShell during startup.
- [ ] Never overwrite the installed profile without validating source and target.

### 5.2 Editor and profile shortcuts

- [ ] VERIFY automatic editor selection.
- [ ] VERIFY Neovim preference when available.
- [ ] VERIFY configurable editor selection.
- [ ] VERIFY fallback editors.
- [ ] VERIFY `$EDITOR` consistency.
- [ ] REVIEW legacy `vim` alias behavior.
- [ ] VERIFY `Edit-Profile` or current equivalent.
- [ ] VERIFY `ep` shortcut if retained.
- [ ] VERIFY profile reload command.
- [ ] VERIFY profile editing targets the installed profile.

### 5.3 General file and text utilities

- [ ] VERIFY `touch` — create a file or update its timestamp without truncating existing content.
- [ ] VERIFY `ff` — recursive filename search.
- [ ] VERIFY `unzip` — archive extraction with clear destination handling.
- [ ] VERIFY `grep` — regular expression text search.
- [ ] VERIFY `sed` — safe text replacement.
- [ ] VERIFY `which` — command and executable resolution.
- [ ] VERIFY `head` — first lines of a file.
- [ ] VERIFY `tail` — last lines and follow mode.
- [ ] VERIFY `nf` — create a new file.
- [ ] VERIFY `mkcd` — create directory and navigate.
- [ ] VERIFY `trash` — move files to the Recycle Bin.
- [ ] REVIEW legacy `hb` file-to-paste service.
- [ ] Implement or remove `hb` if it does not perform its advertised operation.
- [ ] VERIFY paths containing spaces, relative paths, and pipeline input.
- [ ] VERIFY destructive operations have predictable behavior and confirmation where needed.

### 5.4 System and process utilities

- [ ] VERIFY `uptime`.
- [ ] VERIFY `sysinfo`.
- [ ] VERIFY `df` or equivalent volume information.
- [ ] VERIFY `k9` or equivalent process termination shortcut if retained.
- [ ] VERIFY `pkill` and `pgrep` equivalents where useful.
- [ ] REVIEW `admin` elevated terminal launcher.
- [ ] REVIEW `su` alias.
- [ ] VERIFY elevated command argument quoting.
- [ ] VERIFY missing-process handling.
- [ ] Avoid overriding native commands without a clear reason.

### 5.5 Network and clipboard utilities

- [ ] VERIFY public IP lookup command.
- [ ] VERIFY DNS cache flushing.
- [ ] VERIFY clipboard copy.
- [ ] VERIFY clipboard retrieval.
- [ ] VERIFY clear command names and parameter handling.
- [ ] VERIFY network and clipboard errors are handled gracefully.
- [ ] Ensure network utilities run only when explicitly invoked.

### 5.6 Windows maintenance and WinUtil

- [ ] REVIEW legacy `Clear-Cache`.
- [ ] If retained, make cache cleanup explicit.
- [ ] Identify cleanup targets before deletion.
- [ ] Require appropriate elevation for protected system locations.
- [ ] Avoid deleting files outside intended cache directories.
- [ ] Add preview or confirmation for destructive cleanup.
- [ ] REVIEW WinUtil full release launcher.
- [ ] REVIEW WinUtil development release launcher.
- [ ] REVIEW remote script execution behavior.
- [ ] Prefer a documented download, inspection, and execution workflow.
- [ ] Keep maintenance commands out of automatic startup.

### 5.7 Navigation

- [ ] VERIFY Documents and Desktop shortcuts.
- [ ] VERIFY GitHub or project directory navigation if retained.
- [ ] Use environment variables or known-folder APIs rather than hardcoded user paths.
- [ ] VERIFY zoxide integration.
- [ ] VERIFY interactive directory selection.
- [ ] VERIFY zoxide add, query, list, and remove commands if retained.
- [ ] VERIFY database clearing is explicit.
- [ ] REVIEW zoxide environment variables and user-specific paths.
- [ ] Document relationship with `scripts/config-tools/zoxide-config.ps1`.

### 5.8 Git workflows

- [ ] VERIFY Git status shortcut.
- [ ] VERIFY Git add shortcut.
- [ ] VERIFY Git commit shortcut.
- [ ] VERIFY Git push and pull shortcuts.
- [ ] VERIFY Git clone convenience function.
- [ ] VERIFY add-and-commit workflow.
- [ ] REVIEW add-commit-push workflow.
- [ ] VERIFY shortcut naming and conflicts.
- [ ] VERIFY commit messages containing spaces.
- [ ] VERIFY no unexpected commit or push occurs.
- [ ] Document staging scope for each shortcut.
- [ ] Keep Git shortcuts in `profile/06-git.ps1`.

### 5.9 PSReadLine

- [ ] VERIFY current editing mode.
- [ ] VERIFY history deduplication.
- [ ] VERIFY history search behavior.
- [ ] VERIFY prediction source and view style.
- [ ] VERIFY syntax highlighting.
- [ ] VERIFY word movement and deletion bindings.
- [ ] VERIFY undo and redo.
- [ ] VERIFY Tab menu completion.
- [ ] VERIFY configurable prediction source.
- [ ] VERIFY maximum history count.
- [ ] REVIEW sensitive-command history filtering.
- [ ] VERIFY filter behavior is case-insensitive.
- [ ] VERIFY common secret patterns are considered.
- [ ] Document that keyword filtering cannot guarantee secrets are excluded.
- [ ] VERIFY configuration is conditional on PSReadLine availability.
- [ ] Keep PSReadLine settings in `profile/07-psreadline.ps1`.

### 5.10 Command completions

- [ ] VERIFY Git completion.
- [ ] VERIFY npm completion.
- [ ] VERIFY Deno completion.
- [ ] VERIFY .NET CLI completion using supported mechanisms.
- [ ] VERIFY native completions are not replaced unnecessarily.
- [ ] VERIFY missing commands do not cause errors.
- [ ] VERIFY completion registration is safe.
- [ ] Keep completion logic in `profile/08-completions.ps1`.
- [ ] Document static versus dynamic completion.

### 5.11 Prompt and terminal appearance

- [ ] VERIFY current directory in prompt.
- [ ] VERIFY administrator-session indication.
- [ ] VERIFY terminal title customization.
- [ ] VERIFY Starship integration.
- [ ] VERIFY fallback prompt when Starship is unavailable.
- [ ] VERIFY Starship initialization occurs only once.
- [ ] VERIFY prompt initialization does not interfere with diagnostics.
- [ ] Keep prompt integration in `profile/09-prompt.ps1`.
- [ ] VERIFY Native PowerShell prompt remains the default when no prompt mode is selected.
- [ ] VERIFY Starship configuration is copied only when the destination does not already exist.

### 5.12 Optional tool integrations

Keep optional tool integrations isolated in their dedicated modules.

- [ ] VERIFY `profile/10-eza.ps1`.
- [ ] VERIFY `profile/11-docker.ps1`.
- [ ] VERIFY `profile/12-bat.ps1`.
- [ ] VERIFY `profile/13-ripgrep.ps1`.
- [ ] VERIFY `profile/14-delta.ps1`.
- [ ] VERIFY `profile/15-fzf.ps1`.
- [ ] VERIFY `profile/16-zoxide.ps1`.
- [ ] VERIFY each module detects whether its tool is available.
- [ ] VERIFY missing tools do not prevent unrelated modules from loading.
- [ ] VERIFY optional integrations do not duplicate shared functions unnecessarily.
- [ ] VERIFY tool aliases do not unintentionally shadow essential PowerShell commands.

### 5.13 Help and command discovery

- [ ] VERIFY legacy `Show-Help` capability through the current help system.
- [ ] VERIFY profile update commands are documented.
- [ ] VERIFY editor and profile commands are documented.
- [ ] VERIFY Git shortcuts are documented.
- [ ] VERIFY file and text utilities are documented.
- [ ] VERIFY system and process utilities are documented.
- [ ] VERIFY navigation commands are documented.
- [ ] VERIFY clipboard and network commands are documented.
- [ ] VERIFY external tool integrations are documented.
- [ ] VERIFY help descriptions match actual behavior.
- [ ] Remove obsolete or duplicated help entries.
- [ ] Keep help in `profile/17-help.ps1`.

---

## 6. Installation Scripts

### `bootstrap.ps1`

- [ ] VERIFY exact responsibility and documentation.
- [ ] VERIFY environment and prerequisite validation.
- [ ] VERIFY bootstrap invokes the appropriate setup workflow.
- [ ] Avoid duplicated profile deployment logic.

### `setup.ps1`

- [ ] VERIFY setup workflow and relationship to bootstrap.
- [ ] Keep dependency installation separate from startup.
- [ ] VERIFY setup operations are explicit and repeatable.
- [ ] VERIFY status, warning, and error messages.
- [ ] VERIFY optional tools are not all forced to install.
- [ ] VERIFY the Windows developer-tool inventory matches the package declarations.
- [ ] VERIFY tools installed by dedicated scripts are not counted in the main setup inventory.

### `setprofile.ps1`

- [x] Validate source repository and required project files.
- [x] Resolve target from current user's `$PROFILE`.
- [x] Back up existing managed files before replacement.
- [x] Deploy the profile entry point and modules.
- [x] Preserve existing `HETFSCustom.ps1`.
- [x] Preserve unrelated profile files.
- [x] Verify installed files.
- [x] Avoid embedding repository absolute paths in the installed loader.
- [x] Support safe repeated installation.
- [x] Refuse to silently overwrite user-owned or modified files.
- [ ] VERIFY all behavior against the current local script.
- [ ] VERIFY deployment of `profile.d/` and its platform files.
- [ ] VERIFY ownership tracking includes all managed runtime files.

### `uninstall.ps1`

- [ ] VERIFY project-owned file identification.
- [ ] VERIFY ownership before deletion.
- [ ] VERIFY only managed files are removed.
- [ ] VERIFY `HETFSCustom.ps1` is preserved.
- [ ] VERIFY backups are preserved.
- [ ] VERIFY unrelated profile files are preserved.
- [ ] VERIFY user modules and scripts are preserved.
- [ ] VERIFY repository and developer tools remain untouched.
- [ ] Never remove the entire PowerShell profile directory.
- [ ] VERIFY confirmation and removal reporting.
- [ ] VERIFY only project-owned platform modules are removed.
- [ ] VERIFY unrelated files in the installed profile directory are preserved.
- [ ] VERIFY `HETFSCustom.ps1` remains untouched.

---

## 7. Tool Configuration and Installation

### Configuration scripts

Maintain independent configuration scripts under `scripts/config-tools/`.

- [ ] VERIFY `bat-config.ps1`.
- [ ] VERIFY `duckdb-config.ps1`.
- [ ] VERIFY `eza-config.ps1`.
- [ ] VERIFY `fzf-config.ps1`.
- [ ] VERIFY `git-config.ps1`.
- [ ] VERIFY `PowerShell-native.ps1`.
- [ ] VERIFY `starship-config.ps1`.
- [ ] VERIFY `tldr-config.ps1`.
- [ ] VERIFY `win-terminal-cfg.ps1`.
- [ ] VERIFY Yazi terminal integration scripts.
- [ ] VERIFY `yt-dlp-config.ps1`.
- [ ] VERIFY `zoxide-config.ps1`.

### Installation scripts

Maintain dedicated installation and setup scripts under `scripts/install-tools/`.

- [ ] VERIFY `bat-setup.ps1`.
- [ ] VERIFY `eza-setup.ps1`.
- [ ] VERIFY `fzf-setup.ps1`.
- [ ] VERIFY `nerd-fonts-install.ps1`.
- [ ] VERIFY `usvg-win-64-install.ps1`.
- [ ] VERIFY `yazi-alt-install.ps1`.
- [ ] VERIFY `yazi-dependencies-instal.ps1`.
- [ ] VERIFY `yazi-plugins-install.ps1`.

### Tool configuration standards

- [ ] VERIFY required commands and paths.
- [ ] VERIFY repeatable configuration.
- [ ] VERIFY existing user configuration is preserved where required.
- [ ] VERIFY backups before destructive changes.
- [ ] VERIFY unrelated settings are not overwritten.
- [ ] VERIFY consistent logging and error handling.
- [ ] Keep tool configuration separate from startup.
- [ ] VERIFY missing tools are handled gracefully.
- [ ] VERIFY scripts can be run independently.
- [ ] VERIFY installation scripts do not silently overwrite user-owned configuration.
- [ ] VERIFY tool installation and configuration are documented as separate operations.

### Legacy integrations

- [ ] VERIFY bat theme and `cat` behavior.
- [ ] VERIFY eza aliases and listing modes.
- [ ] VERIFY eza tree, Git-aware, modified-time, size, and directory-only views.
- [ ] VERIFY eza configuration diagnostics.
- [ ] VERIFY fzf layout, preview, multi-select, and keybindings.
- [ ] VERIFY fzf Neovim integration where useful.
- [ ] VERIFY Starship configuration selection.
- [ ] VERIFY zoxide initialization and management commands.
- [ ] VERIFY fzf does not prevent unrelated modules from loading.
- [ ] Keep all external integrations optional.

---

## 8. Starship Configuration

- [ ] VERIFY `starship/default-starship.toml`.
- [ ] VERIFY `starship/01-starship.toml`.
- [ ] VERIFY `starship/03-starship.toml`.
- [ ] Document each configuration variant.
- [ ] VERIFY selection and deployment behavior.
- [ ] VERIFY user-owned settings are preserved where appropriate.
- [ ] VERIFY integration with `profile/09-prompt.ps1`.
- [ ] VERIFY fallback prompt when Starship is unavailable.
- [ ] VERIFY configuration is copied only when the destination does not already exist.

---

## 9. Documentation

### README

- [ ] VERIFY project purpose and architecture.
- [ ] VERIFY prerequisites and supported PowerShell version.
- [ ] VERIFY installation workflow.
- [ ] VERIFY stable installed profile and repository independence.
- [ ] VERIFY links to tool and customization documentation.
- [ ] Remove outdated instructions.
- [ ] Include a concise summary of productivity features.

### Architecture

- [ ] VERIFY `docs/architecture.md`.
- [ ] Keep repository structure synchronized with actual files.
- [ ] Document module loading order.
- [ ] Document installation, customization, and uninstallation boundaries.
- [ ] Document managed versus user-owned files.
- [ ] Document startup versus maintenance operations.
- [ ] Document legacy features retained, redesigned, or removed.
- [ ] Document shared `profile/` and platform-specific `profile.d/` responsibilities.
- [ ] Document platform detection and module selection.
- [ ] Document personal customization loading order.

### Roadmap and TODO

- [ ] Keep `docs/roadmap.md` focused on milestones and completion criteria.
- [ ] Keep `docs/TODO.md` focused on actionable tasks.
- [ ] Keep `docs/pwsh-config-plan.md` focused on the broader project plan.
- [ ] Remove completed items from the active TODO list.
- [ ] Separate unresolved decisions from implementation tasks.

### Tool documentation

- [ ] VERIFY `docs/pwsh-config-tools.md`.
- [ ] VERIFY tool names and paths.
- [ ] VERIFY installation and configuration commands.
- [ ] Remove obsolete instructions.
- [ ] Document bat, eza, fzf, Starship, and zoxide integrations.
- [ ] Keep the main `setup.ps1` inventory separate from dedicated installers.

### Customization

- [ ] VERIFY `docs/HETFScustom.md`.
- [ ] Document supported customization patterns.
- [ ] Document loading order and override behavior.
- [ ] Document preservation during updates and uninstallation.
- [ ] Document editor, prompt, aliases, functions, and update customization.
- [ ] Document how to add platform-specific preferences without modifying managed modules.

---

## 10. Testing and Validation

### Installation

- [ ] Test clean profile installation.
- [ ] Test installation with an existing profile.
- [ ] Test installation with existing `HETFSCustom.ps1`.
- [ ] Test repeated installation.
- [ ] Test update deployment with backups.
- [ ] Test after moving the repository.
- [ ] Test from a different repository location.
- [ ] Test with optional tools missing.
- [ ] Test without administrator privileges where supported.
- [ ] Verify the installed `profile/` directory contains the expected shared modules.
- [ ] Verify the installed `profile.d/` directory contains the expected platform modules.
- [ ] Verify the installed loader uses the installed runtime location.
- [ ] Verify installation does not depend on the repository's original location.

### Startup

- [ ] Verify normal startup.
- [ ] Verify startup with repository unavailable.
- [ ] Verify startup offline.
- [ ] Verify startup with optional tools missing.
- [ ] Verify startup when a module fails.
- [ ] Verify startup when `HETFSCustom.ps1` contains an error.
- [ ] Verify no installation or update operations occur.
- [ ] Verify no destructive maintenance occurs.
- [ ] Verify one optional integration failure does not block unrelated modules.
- [ ] Verify diagnostics accurately report failures.
- [ ] Test Windows platform module selection.
- [ ] Test Linux platform module selection.
- [ ] Test macOS platform module selection.
- [ ] Verify only one platform module loads per session.
- [ ] Verify missing platform modules do not prevent shared modules from loading.
- [ ] Verify platform module errors are recorded.
- [ ] Verify shared modules remain usable when optional platform integrations are unavailable.
- [ ] Verify `HETFSCustom.ps1` loads last on each supported platform.

### Uninstallation

- [ ] Test removal of an installed profile.
- [ ] Verify personal customization remains.
- [ ] Verify unrelated profile files remain.
- [ ] Verify user modules and scripts remain.
- [ ] Verify backups remain.
- [ ] Verify repository remains untouched.

### Tool configuration

- [ ] Test each tool configuration independently.
- [ ] Test repeated execution.
- [ ] Test missing-tool handling.
- [ ] Test backup and recovery.
- [ ] Verify only intended files change.
- [ ] Verify integrations do not interfere with module loading.

### Legacy regression tests

- [ ] Test profile update command.
- [ ] Test PowerShell update command if retained.
- [ ] Test editor selection and profile editing.
- [ ] Test profile reload.
- [ ] Test file and text utilities.
- [ ] Test system and process utilities.
- [ ] Test network and clipboard commands.
- [ ] Test Git workflows.
- [ ] Test PSReadLine behavior.
- [ ] Test native completions.
- [ ] Test help and command discovery.
- [ ] Test prompt in administrator and regular sessions.
- [ ] Test bat, eza, fzf, Starship, and zoxide.

---

## 11. Repository Quality

- [ ] VERIFY `.editorconfig`.
- [ ] Ensure scripts target PowerShell 7+.
- [ ] Check syntax and parser errors.
- [ ] Apply consistent naming conventions.
- [ ] Review error handling and strict-mode compatibility.
- [ ] Remove obsolete files and references.
- [ ] Ensure scripts have appropriate help documentation.
- [ ] VERIFY `cliff.toml`.
- [ ] Keep repository structure and documentation synchronized.
- [ ] Avoid hardcoded user-specific paths.
- [ ] Review security-sensitive commands and remote script execution.
- [ ] Ensure destructive operations are explicit and guarded.

---

## 12. Final Acceptance Criteria

- [x] The project has a stable installed profile architecture.
- [x] The installed runtime is separate from the Git working tree.
- [x] The profile uses a managed numbered module structure.
- [x] `HETFSCustom.ps1` is part of the architecture and protected.
- [x] Installation includes ownership-aware safeguards.
- [ ] Verify repository relocation and offline startup.
- [ ] Verify module diagnostics and missing-module reporting.
- [ ] Verify installation and updates modify only managed files.
- [ ] Verify uninstallation removes only project-owned files.
- [ ] Verify user modules, scripts, backups, and personal configuration survive.
- [ ] Verify help and diagnostics match implementation.
- [ ] Verify tool configuration scripts are independently executable.
- [ ] Audit useful legacy features and implement confirmed missing features.
- [ ] Document intentionally redesigned or removed features.
- [ ] Verify startup remains lightweight and side-effect-free.
- [ ] Ensure all PASS statuses have supporting source or test evidence.
- [ ] Verify the existing numbered shared module structure remains intact.
- [ ] Verify platform-specific configuration is separated into `profile.d/`.
- [ ] Verify Windows, Linux, and macOS platform modules are implemented or intentionally deferred.
- [ ] Verify exactly one platform module loads during startup.
- [ ] Verify platform-specific configuration does not break shared functionality.
- [ ] Verify personal customization loads after shared and platform modules.
- [ ] Verify no alternative native profile architecture has been introduced.
- [ ] Verify platform configuration is documented and tested.

---

## Core Design Principle

**The repository is the source; the installed profile is the runtime; `HETFSCustom.ps1` is the personal customization layer.**

The repository should be movable. The installed profile should remain stable. Updates should affect managed files only. Personal customization and unrelated PowerShell data must survive installation, updates, and uninstallation.

The best legacy features should remain available, but they belong in the appropriate module or explicit tool configuration—not in a monolithic startup script.

Profile startup configures the shell. Maintenance commands maintain the system. Tool scripts configure external applications. Personal customization remains independent and protected.

**Preserve what works. Verify before changing. Add only confirmed missing features.**
