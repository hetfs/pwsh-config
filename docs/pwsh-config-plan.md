# pwsh-config — Implementation Plan

**Status:** Review phase complete; correction and implementation phase active
**Architecture:** Native PowerShell profile with shared modules and OS-specific extensions
**Runtime:** PowerShell 7+
**Source of truth:** Current repository and its established filenames

---

## 1. Current Status

The architecture and review phase are complete. Work is now in the correction and implementation phase.

Implementation proceeds **one file at a time**. Each file must be reviewed against this plan, corrected as a complete script, and validated before advancing. Do not perform broad rewrites, unreviewed renames, or unrelated changes.

The existing modular profile bootstrap design remains a separate alternative reference. It must not be merged into or replace this native profile architecture.

### Current correction order

1. `setprofile.ps1` — deployment transaction, manifest, verified backups, rollback, and customization preservation.
2. `Microsoft.PowerShell_profile.ps1` — loader ownership, module order, diagnostics, and Yazi removal.
3. `profile/00-core.ps1` — shared runtime root and error-reporting infrastructure.
4. `profile/01-environment.ps1` through `profile/17-help.ps1` — shared modules in dependency order.
5. `bootstrap.ps1` and `setup.ps1` — bootstrap safety, preview behavior, dependency verification, and explicit configuration.
6. `uninstall.ps1` — removal of only the managed loader with backup and customization preservation.
7. Yazi integration scripts and documentation — review, reconcile, and document after the loader and lifecycle contracts are stable.

**Next file in the correction sequence:** the current `setprofile.ps1` from the working repository. A generated/revised copy is not considered validated until the user runs the required local parser and behavior tests.

---

## 2. Architecture Agreed

The project is a native PowerShell profile organized as:

- `profile/` — shared, cross-platform PowerShell configuration.
- `profile.d/` — operating-system-specific configuration.
- `Microsoft.PowerShell_profile.ps1` — central loader.
- `HETFSCustom.ps1` — separate personal customization file, loaded last.
- Lifecycle scripts — bootstrap, setup, deployment, and uninstall, kept separate from profile startup.

The current project structure and established filenames must be preserved unless a specific change is reviewed and approved.

### Implementation principles

1. Preserve the existing project structure and established filenames.
2. Keep shared functionality in `profile/`.
3. Keep OS-specific behavior in `profile.d/`.
4. Load `HETFSCustom.ps1` last.
5. Keep startup lightweight, quiet, and offline.
6. Do not install, update, download, or persist environment changes during profile startup.
7. Detect optional tools before configuring their integrations.
8. Avoid duplicate PATH entries and repeated initialization.
9. Preserve user-owned files and customizations during installation, update, and uninstall.
10. Do not silently overwrite modified or unrecognized files.
11. Separate setup, deployment, startup, and uninstall responsibilities.
12. Validate each implementation step before proceeding.

---

## 3. Target Project Structure

The repository remains the source of truth. The following represents the current agreed structure; retain additional existing project files and directories not shown here.

```text
pwsh-config/
│
├── Microsoft.PowerShell_profile.ps1
├── HETFSCustom.ps1
│
├── bootstrap.ps1
├── setup.ps1
├── setprofile.ps1
├── uninstall.ps1
│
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
│   ├── 10-eza.ps1
│   ├── 11-docker.ps1
│   ├── 12-fzf.ps1
│   ├── 13-bat.ps1
│   ├── 14-ripgrep.ps1
│   ├── 15-delta.ps1
│   ├── 16-zoxide.ps1
│   └── 17-help.ps1
│
├── profile.d/
│   ├── windows.ps1
│   ├── linux.ps1
│   └── macOS.ps1
│
├── scripts/
│   ├── config-tools/
│   └── install-tools/
│
├── docs/
├── starship/
├── yazi/
└── duckdb/
```

### Structure notes

- `profile.d/` contains only platform-specific configuration.
- Shared optional CLI integrations remain isolated in their own profile modules.
- `scripts/config-tools/` and `scripts/install-tools/` remain separate from profile startup.
- Existing Yazi terminal integration scripts must be reviewed before either is consolidated or removed.
- Yazi integration currently embedded in the central loader must be removed as part of loader correction.
- On case-sensitive filesystems, preserve the agreed `macOS.ps1` filename exactly.

---

## 4. Shared Profile Modules

| File | Responsibility |
|---|---|
| `00-core.ps1` | Shared profile state, runtime paths, diagnostics, and common helpers |
| `01-environment.ps1` | Common environment variables and portable PATH entries |
| `02-editor.ps1` | Preferred editor detection and configuration |
| `03-aliases.ps1` | Common PowerShell aliases |
| `04-functions.ps1` | General-purpose, portable PowerShell functions |
| `05-navigation.ps1` | Directory navigation and filesystem helpers |
| `06-git.ps1` | Git helpers and repository functions |
| `07-psreadline.ps1` | PSReadLine history, prediction, colors, and key bindings |
| `08-completions.ps1` | PowerShell and supported CLI completions |
| `09-prompt.ps1` | Native prompt and shared prompt configuration |
| `10-eza.ps1` | Optional eza integration |
| `11-docker.ps1` | Optional Docker helpers and integration |
| `12-fzf.ps1` | Optional fzf navigation, search, and history helpers |
| `13-bat.ps1` | Optional bat helpers |
| `14-ripgrep.ps1` | Optional ripgrep helpers |
| `15-delta.ps1` | Optional delta/Git pager integration |
| `16-zoxide.ps1` | Optional zoxide navigation integration |
| `17-help.ps1` | Help utilities and dynamic profile documentation commands |

All shared modules must:

- Support PowerShell 7+.
- Avoid Windows-only assumptions and hardcoded local user paths.
- Detect optional commands and modules before use.
- Be safe to load repeatedly where practical.
- Avoid persistent system or user environment changes.
- Preserve existing command names by default.
- Report module errors through the shared profile diagnostic mechanism.
- Keep optional integrations isolated and safe when their executable is absent.

---

## 5. Platform-Specific Extensions

Platform extensions are loaded only on their matching operating system.

### `profile.d/windows.ps1`

May contain Windows environment variables, Windows application paths, Windows Terminal integration, Windows-specific command helpers, and Windows-only CLI integrations.

### `profile.d/linux.ps1`

May contain Linux environment variables and paths, Linux terminal integration, Linux-specific filesystem/system/network helpers, and Linux-only CLI integrations.

### `profile.d/macOS.ps1`

May contain Homebrew environment initialization, macOS application paths, macOS environment variables, macOS terminal integration, and macOS-specific command helpers.

Platform-specific commands and paths must not be moved into shared modules unless the implementation is genuinely portable.

---

## 6. Central Profile Loader

`Microsoft.PowerShell_profile.ps1` remains the central entry point.

### Required load sequence

1. Establish the installed runtime root and shared paths.
2. Initialize the shared profile error collection.
3. Load `profile/00-core.ps1`.
4. Load shared modules `01-environment.ps1` through `17-help.ps1` in explicit numerical order.
5. Detect the current operating system.
6. Load exactly one matching extension from `profile.d/`.
7. Load `HETFSCustom.ps1` last, if present.
8. Report accumulated errors without terminating the entire interactive profile.

Use PowerShell 7 platform variables:

```powershell
$IsWindows
$IsLinux
$IsMacOS
```

The loader must not load all platform extensions.

### Loader responsibilities

- Resolve paths relative to the installed profile runtime.
- Load modules in a predictable, explicit order.
- Handle missing optional modules safely.
- Keep error collection under one owner.
- Avoid unrelated configuration logic.

### Loader exclusions

The loader must not:

- Install or update tools.
- Download files or perform network checks.
- Persist environment variables or modify user/machine PATH.
- Configure Yazi directly or select a hardcoded Yazi configuration variant.
- Contain platform-specific implementation that belongs in `profile.d/`.

---

## 7. Cross-Module Reconciliation

The shared architecture decisions apply consistently across all modules.

| Concern | Decision |
|---|---|
| PowerShell version | PowerShell 7+; use `#Requires -Version 7.0` where appropriate |
| StrictMode | Loader owns StrictMode; avoid redundant declarations in dot-sourced modules |
| Error collection | Loader initializes and owns `$script:PwshProfileLoadErrors`; modules report through the agreed helper |
| Runtime root | Core defines the installed runtime root once |
| Repository dependency | Installed profile must work without the source repository present |
| Module order | Explicit, stable order from `00-core` through `17-help` |
| Missing modules | Record missing module diagnostics and continue loading remaining modules |
| Command conflicts | Preserve existing commands by default; apply consistently to functions and aliases |
| PATH handling | Shared helper, platform-aware path comparison, no permanent changes |
| OS-specific commands | Place in the matching `profile.d` extension |
| Temporary variables | Avoid leaking dot-sourced implementation variables; use private helpers or cleanup |
| Prompt | Starship is the sole prompt manager; native prompt remains default when prompt mode is unset |
| Yazi | Remove from central loader; review both integration scripts before deciding behavior |
| Startup | No downloads, installs, updates, network calls, or persistent configuration changes |

### Module-specific reconciliation

- `00-core.ps1`: own runtime-root and diagnostic infrastructure.
- `01-environment.ps1`: use platform-aware PATH comparison and define accepted path syntax.
- `02-editor.ps1`: define editor precedence and handle executable-only environment values consistently.
- `03-aliases.ps1`: preserve command conflicts; document `which` as PowerShell command discovery.
- `04-functions.ps1`: keep portable functions shared; move Windows-specific functions to the Windows extension.
- `05-navigation.ps1`: retain established navigation functions and use portable temporary paths.
- `06-git.ps1`: correct argument forwarding for Git wrappers.
- `07-psreadline.ps1`: configure settings and bindings independently so one unsupported setting does not block all configuration.
- `08-completions.ps1`: retain and make PSReadLine dependency explicit.
- `09-prompt.ps1`: use the established runtime root and portable path composition.
- `10-eza.ps1`: keep optional, preserve existing command conflicts, and detect eza before integration.
- `11-docker.ps1`: keep optional Docker helpers, protect helper names, and resolve Docker reliably.
- `12-fzf.ps1`: keep fuzzy navigation/search/history helpers optional and check dependencies at invocation.
- `13-bat.ps1`: keep bat helpers optional and avoid overwriting existing commands.
- `14-ripgrep.ps1`: keep rg helpers optional and validate incompatible parameter combinations.
- `15-delta.ps1`: manage pager environment changes only for the current process and restore prior state safely.
- `16-zoxide.ps1`: use zoxide's supported PowerShell integration; preserve existing `z`/`zi` commands.
- `17-help.ps1`: discover installed modules and available profile commands dynamically rather than maintaining stale inventories.

---

## 8. Yazi Integration

Yazi integration must be reviewed and separated from the central profile loader.

Review the responsibilities of:

- `scripts/config-tools/yazi-terminal-integration-HETFS.ps1`
- `scripts/config-tools/yazi-terminal-integration.ps1`
- Existing Yazi configuration directories and variants
- The `y` navigation function
- `YAZI_CONFIG_HOME`
- `YAZI_FILE_ONE`

### Required behavior

- Profile startup may configure session-only Yazi behavior.
- Profile startup must not persist `YAZI_CONFIG_HOME`.
- Persistent environment configuration belongs in an explicit setup/configuration script.
- The profile entry point must not hardcode a Yazi variant.
- A valid user-defined `YAZI_FILE_ONE` must be preserved.
- The `y` function must safely handle temporary files, executable detection, arguments, and working-directory changes.

Do not consolidate or remove either integration script until both have been reviewed.

---

## 9. Lifecycle Scripts

Setup, deployment, bootstrap, profile startup, and uninstall must remain separate responsibilities.

### `bootstrap.ps1`

Responsibilities:

- Provide the supported bootstrap entry point.
- Download or invoke the intended setup process.
- Avoid repository-local paths unavailable during remote bootstrap.
- Report failures clearly.

Review findings to implement:

- Reconcile `-WhatIf` with native `ShouldProcess` behavior; avoid a premature custom return.
- Validate a stable installation contract rather than duplicating the entire module inventory.
- Tighten branch/ref validation and URL construction.
- Define the child-script failure contract: terminating PowerShell errors and explicit native exit-code checks.
- Improve cleanup diagnostics.
- Clarify archive-only inspection behavior when dependency/profile actions are skipped.
- Document that branch archives execute mutable remote code; commit-pinned downloads are a future reproducibility improvement.

### `setup.ps1`

Responsibilities:

- Install or verify developer tools and optional dependencies.
- Configure explicitly requested persistent settings.
- Verify installations and report results.

Required corrections:

- Make `-WhatIf` work without requiring internet access.
- Distinguish package states: `Installed`, `NotInstalled`, and `Unknown`.
- Do not treat failed package queries as proof that a package is absent.
- Record installation exit codes and verification results.
- Preserve valid user-defined environment settings.
- Keep dependency installation separate from profile startup.

### `setprofile.ps1`

Responsibilities:

- Deploy the managed profile runtime.
- Validate source scripts before deployment.
- Maintain the deployment manifest.
- Preserve unrelated files and personal customizations.
- Create verified backups.
- Commit changes safely and support rollback.

Required corrections:

- Move final verification inside the transaction and rollback boundary.
- Validate the manifest version.
- Strengthen reparse-point and junction handling.
- Ensure rollback errors do not conceal the original failure.
- Clean up incomplete backups or mark them clearly.
- Preserve established managed-file ownership rules.
- Recognize the stable managed-loader prefix and retain appended user customization.
- Protect modified managed files with manifest/hash checks.
- Stage deployment before committing.
- Stop rather than overwrite modified managed files or untracked files at managed destinations.

### `uninstall.ps1`

Responsibilities:

- Remove only the managed current-user/current-host profile loader.
- Preserve the installed runtime and repository.
- Preserve `HETFSCustom.ps1`, backups, tools, modules, and unrelated profile files.

Required corrections:

- Preserve user-added content when the managed loader has been customized.
- Create and verify a backup before removal.
- Keep the expected loader synchronized with `setprofile.ps1`.
- Add reparse-point handling.
- Verify removal and report failures clearly.

Uninstall must not delete the runtime, repository, personal customization file, developer tools, or PowerShell modules.

---

## 10. Implementation Phases

### Phase 0 — Review and Freeze

**Status: Complete.**

- Confirmed the native shared-module/platform-extension architecture.
- Reviewed the loader and lifecycle scripts.
- Reviewed the existing shared-module responsibilities and cross-module decisions.
- Identified Yazi separation and lifecycle safety corrections.
- Confirmed that implementation must preserve established structure and proceed file-by-file.

The review phase is closed. Do not return to broad architectural review unless a concrete implementation issue requires reopening a decision.

### Phase 1 — Correct `setprofile.ps1`

- Correct deployment transaction and rollback behavior.
- Validate manifest and managed-file hashes.
- Strengthen staging, backup verification, and reparse-point handling.
- Preserve loader customizations and unrelated files.
- Validate before moving to the loader.

**Gate:** Fresh deployment, update, conflict, and rollback tests pass.

### Phase 2 — Correct the central loader

- Establish runtime-relative paths.
- Initialize shared profile state and diagnostics.
- Load modules explicitly in numerical order.
- Load exactly one platform extension.
- Load `HETFSCustom.ps1` last.
- Remove embedded Yazi logic.
- Test missing modules and repeated reload.

**Gate:** Startup is predictable, offline, and makes no persistent changes.

### Phase 3 — Correct shared modules

Correct `00-core.ps1`, then `01-environment.ps1` through `17-help.ps1` in dependency order. Review each current file before changing it.

**Gate:** All shared modules load on PowerShell 7+ without Windows-only dependencies.

### Phase 4 — Correct bootstrap and setup

- Correct bootstrap preview, validation, child-script error handling, and cleanup.
- Correct setup package-state handling, `-WhatIf`, exit-code recording, and explicit persistent configuration.
- Verify dependencies and environment handling.

**Gate:** Bootstrap/setup behavior is safe and independently validated.

### Phase 5 — Correct uninstall

- Synchronize with the managed loader contract.
- Preserve customizations and runtime data.
- Verify backup, removal, and reparse-point protections.

**Gate:** Uninstall removes only the intended managed loader.

### Phase 6 — Integrate optional tools and Yazi

- Review and reconcile both Yazi integration scripts.
- Verify eza, Docker, fzf, bat, ripgrep, delta, and zoxide modules.
- Ensure optional tools are detected before use and missing tools fail gracefully.
- Keep persistent settings in explicit setup/configuration scripts.

**Gate:** Optional integrations work when installed and remain harmless when absent.

### Phase 7 — Lifecycle validation

Test:

- Fresh installation.
- Update of an unmodified managed installation.
- Modified managed files.
- Untracked files at managed destinations.
- Appended user customizations.
- Backup creation and rollback.
- Uninstall and reinstall.
- Preservation of `HETFSCustom.ps1`, runtime, repository, and user files.

**Gate:** Lifecycle scripts preserve user-owned data and recover safely from failures.

### Phase 8 — Documentation and release

- Update README and installation/deployment documentation.
- Document shared/platform module responsibilities.
- Document `HETFSCustom.ps1`.
- Document Yazi integration and persistent settings.
- Update architecture and implementation-plan documents.
- Verify documented commands against final scripts.

**Gate:** Documentation matches the implemented repository.

---

## 11. Testing Requirements

Validate:

- Normal startup and repeated profile reload.
- Missing optional modules and executables.
- Module loading errors and diagnostic collection.
- Windows, Linux, and macOS platform selection.
- Customization loading order.
- PATH duplication.
- Startup without internet access.
- Startup without persistent environment changes.
- Setup `-WhatIf`.
- Fresh deployment and update.
- Conflict detection and rollback.
- Uninstall with unchanged and customized loaders.
- Preservation of `HETFSCustom.ps1`.
- Preservation of runtime and repository files.
- Optional tools absent and present.

Testing must not require every optional tool to be installed.

### Validation reporting

For each file, record:

- Parser validation result.
- Relevant static checks.
- Runtime or behavior tests actually performed.
- Any tests not performed.

Do not claim parser or runtime validation unless it was actually run.

---

## 12. Implementation Boundary

This document records the agreed architecture, review findings, current implementation status, correction order, and validation requirements.

The review phase is complete; correction work is authorized and active. This does **not** authorize broad rewrites or unreviewed renames.

Proceed one file at a time. Complete, validate, and review each correction before advancing to the next file.

**Immediate next action:** obtain and correct the current `setprofile.ps1` from the working repository, then validate it before proceeding to `Microsoft.PowerShell_profile.ps1`.

