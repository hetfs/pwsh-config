# pwsh-config — Implementation Plan

## Architecture Agreed

We will implement the current `pwsh-config` architecture as a **native PowerShell profile with shared modules and platform-specific extensions**.

The existing `profile/` modules remain the shared native PowerShell configuration. The `profile.d/` directory contains only operating-system-specific configuration.

The current project files and module names will be preserved unless a specific change is reviewed and approved.

No scripts will be rewritten, renamed, generated, or replaced until this implementation plan is confirmed.

---

## 1. Implementation Principles

The implementation must follow these principles:

1. Preserve the existing project structure and established filenames.
2. Keep shared functionality in `profile/`.
3. Keep operating-system-specific functionality in `profile.d/`.
4. Keep `HETFSCustom.ps1` separate and load it last.
5. Keep the profile startup lightweight, quiet, and offline.
6. Do not install, update, download, or persist environment changes during profile startup.
7. Detect optional tools before configuring their integrations.
8. Avoid duplicate PATH entries and repeated initialization.
9. Preserve user-owned files and customizations during installation, update, and uninstall.
10. Do not silently overwrite modified or unrecognized files.
11. Keep setup, deployment, profile startup, and uninstall responsibilities separate.
12. Validate each implementation step before proceeding to the next.

The implementation must not merge or replace the separate modular profile bootstrap design retained as an alternative reference.

---

## 2. Target Project Structure

The existing repository remains the source of truth.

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
│   ├── 10-docker.ps1
│   └── 11-help.ps1
│
├── profile.d/
│   ├── windows.ps1
│   ├── linux.ps1
│   └── macos.ps1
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

- `profile.d/` is a new target directory; it does not currently exist in the reviewed repository tree.
- The existing `profile/00-core.ps1` through `11-help.ps1` files remain in place.
- Existing scripts under `scripts/config-tools/` and `scripts/install-tools/` remain separate from profile startup.
- The two Yazi terminal integration scripts must be reviewed before selecting or consolidating their responsibilities.
- The current profile loader's embedded Yazi integration will be moved out of the entry point as part of the loader cleanup.

---

## 3. Shared Native Profile Modules

| File | Responsibility |
|---|---|
| `00-core.ps1` | Initialize shared profile state, runtime paths, error collection, and common utilities |
| `01-environment.ps1` | Common environment variables and cross-platform PATH entries |
| `02-editor.ps1` | Detect and configure the preferred editor |
| `03-aliases.ps1` | Common PowerShell aliases |
| `04-functions.ps1` | General-purpose PowerShell functions |
| `05-navigation.ps1` | Directory navigation and filesystem helpers |
| `06-git.ps1` | Git helpers and repository-related functions |
| `07-psreadline.ps1` | PSReadLine history, prediction, colors, and key bindings |
| `08-completions.ps1` | PowerShell and supported CLI completions |
| `09-prompt.ps1` | Native prompt and shared prompt configuration |
| `10-docker.ps1` | Docker helpers and optional Docker integration |
| `11-help.ps1` | Help utilities and profile documentation commands |

All shared modules must:

- Support PowerShell 7+.
- Avoid Windows-only assumptions.
- Avoid hardcoded local user paths.
- Detect optional commands and modules before use.
- Be safe to load repeatedly where practical.
- Avoid persistent system or user environment changes.
- Report errors through the shared profile error mechanism.

---

## 4. Platform-Specific Configuration

### `profile.d/windows.ps1`

Windows-specific configuration may include:

- Windows environment variables
- Windows application and executable paths
- Windows Terminal integration
- Windows-specific command helpers
- Windows-only CLI integrations

### `profile.d/linux.ps1`

Linux-specific configuration may include:

- Linux environment variables
- Linux executable and application paths
- Linux terminal integration
- Linux-specific package-manager helpers
- Linux-only CLI integrations

### `profile.d/macos.ps1`

macOS-specific configuration may include:

- Homebrew environment initialization
- macOS application paths
- macOS environment variables
- macOS terminal integration
- macOS-specific command helpers

Each platform file must be safe to load only on its matching operating system.

Platform-specific configuration must not be placed in shared modules when it depends on operating-system-specific paths, commands, or behavior.

---

## 5. Profile Loading Sequence

`Microsoft.PowerShell_profile.ps1` will remain the central entry point.

The intended load sequence is:

1. Establish the profile runtime root and shared paths.
2. Initialize the profile error collection.
3. Load `profile/00-core.ps1`.
4. Load shared modules `01-environment.ps1` through `11-help.ps1` in numerical order.
5. Detect the current operating system.
6. Load exactly one matching file from `profile.d/`.
7. Load `HETFSCustom.ps1` last, if it exists.
8. Report accumulated profile loading errors without terminating the entire profile.

The platform selection will use PowerShell 7's built-in variables:

```powershell
$IsWindows
$IsLinux
$IsMacOS
```

The loader must not load all three platform files.

### Loader responsibilities

The entry point must:

- Resolve paths relative to the installed profile runtime.
- Load modules in a predictable order.
- Handle missing optional modules safely.
- Keep error collection under a single owner.
- Avoid unrelated configuration logic.

The entry point must not:

- Install or update tools.
- Download files.
- Persist environment variables.
- Modify user or machine PATH.
- Configure Yazi directly.
- Select a hardcoded Yazi configuration variant.
- Perform network checks.

---

## 6. Yazi Integration

Yazi integration will be reviewed and separated from the central profile loader.

The implementation must determine the responsibilities of:

- `scripts/config-tools/yazi-terminal-integration-HETFS.ps1`
- `scripts/config-tools/yazi-terminal-integration.ps1`
- The existing Yazi configuration directories and variants
- The `y` directory-navigation function
- `YAZI_CONFIG_HOME`
- `YAZI_FILE_ONE`

### Required behavior

- Profile startup may configure session-only Yazi behavior.
- Profile startup must not persist `YAZI_CONFIG_HOME`.
- Persistent environment configuration belongs in an explicit setup or configuration script.
- The Yazi configuration variant must not be hardcoded in the profile entry point.
- A valid user-defined `YAZI_FILE_ONE` must be preserved.
- The `y` function must safely handle temporary files, executable detection, arguments, and working-directory changes.

No Yazi integration script will be consolidated or removed until both existing scripts have been reviewed.

---

## 7. Installation and Lifecycle Scripts

The lifecycle scripts must be stabilized before the profile architecture is finalized.

### `bootstrap.ps1`

Responsibilities:

- Provide the supported bootstrap entry point.
- Download or invoke the intended project setup process.
- Avoid relying on repository-local paths that are unavailable during remote bootstrap.
- Report failures clearly.

The bootstrap script must not be treated as the profile runtime.

### `setup.ps1`

Responsibilities:

- Install or verify developer tools and optional dependencies.
- Configure explicitly requested persistent settings.
- Verify installations and report results.

Required review items:

- Make `-WhatIf` work without requiring an internet connection.
- Distinguish WinGet package states: Installed, NotInstalled, and Unknown.
- Do not treat a failed package query as proof that a package is absent.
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

Required review items:

- Move final verification inside the transaction and rollback boundary.
- Validate the manifest version.
- Strengthen reparse-point and junction handling.
- Ensure rollback errors do not conceal the original failure.
- Clean up incomplete backups or clearly mark them as incomplete.
- Preserve the established managed-file ownership rules.

The deployment process must stop rather than overwrite modified managed files or untracked files at managed destinations.

### `uninstall.ps1`

Responsibilities:

- Remove only the managed current-user current-host profile loader.
- Preserve the installed runtime and repository.
- Preserve `HETFSCustom.ps1`, backups, tools, modules, and unrelated profile files.

Required review items:

- Preserve user-added content when the managed loader has been customized.
- Create and verify a backup before removing the loader.
- Keep the expected loader synchronized with `setprofile.ps1`.
- Add reparse-point handling.
- Verify removal and report failures clearly.

Uninstall must not delete the runtime, repository, personal customization file, developer tools, or PowerShell modules.

---

## 8. Implementation Phases

Implementation will proceed in the following order.

### Phase 0 — Review and Freeze

- Confirm the current repository tree.
- Confirm the intended native profile architecture.
- Review the existing profile loader.
- Review `profile/00-core.ps1` through `11-help.ps1`.
- Review both Yazi terminal integration scripts.
- Review `setup.ps1`.
- Review `setprofile.ps1`.
- Review `uninstall.ps1`.
- Identify duplicate responsibilities, unsafe behavior, and unresolved design decisions.

**Completion gate:** The review is complete and the implementation scope is confirmed. No files are rewritten during this phase.

### Phase 1 — Stabilize Lifecycle Scripts

- Correct the profile error collection ownership.
- Resolve the loader and Yazi separation.
- Improve setup preview and package-state handling.
- Strengthen deployment transaction and rollback behavior.
- Improve uninstall backup and customization preservation.
- Validate the lifecycle scripts independently.

**Completion gate:** Installation, update, and uninstall behavior is safe and consistent.

### Phase 2 — Implement the Central Loader

- Establish runtime-relative paths.
- Initialize shared profile state.
- Load shared modules in numerical order.
- Detect the current operating system.
- Load exactly one platform extension.
- Load `HETFSCustom.ps1` last.
- Implement consistent optional-module error handling.
- Remove unrelated Yazi logic from the entry point.

**Completion gate:** The loader works with missing optional modules and does not make persistent changes.

### Phase 3 — Review and Implement Shared Modules

Implement and validate the existing modules in this order:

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
11. `10-docker.ps1`
12. `11-help.ps1`

Each module must be reviewed before changes are made.

**Completion gate:** All shared modules load successfully on PowerShell 7+ without requiring Windows-specific commands.

### Phase 4 — Implement Platform Extensions

- Create `profile.d/`.
- Implement `windows.ps1`.
- Implement `linux.ps1`.
- Implement `macos.ps1`.
- Verify each file is loaded only on its matching operating system.
- Keep platform-specific behavior out of shared modules.

**Completion gate:** Platform selection is correct and platform modules do not interfere with one another.

### Phase 5 — Integrate Optional Tools

- Review and implement Yazi integration.
- Verify Docker integration.
- Verify Git and editor integrations.
- Verify prompt and completion integrations.
- Verify optional tools are detected before use.
- Keep persistent configuration in explicit setup scripts.

**Completion gate:** Optional integrations work when their tools are installed and fail gracefully when they are absent.

### Phase 6 — Deployment and Lifecycle Validation

- Validate the deployment manifest.
- Test fresh installation.
- Test updating an unmodified managed installation.
- Test modified managed files.
- Test untracked files at managed destinations.
- Test appended user customizations.
- Test backup creation and rollback.
- Test uninstall and reinstall.
- Verify personal files and runtime data remain preserved.

**Completion gate:** The lifecycle scripts behave consistently and preserve user-owned data.

### Phase 7 — Documentation and Release

- Update the README to reflect the final architecture.
- Update installation and deployment documentation.
- Document the shared and platform-specific module responsibilities.
- Document `HETFSCustom.ps1`.
- Document Yazi integration and persistent settings.
- Update architecture and implementation-plan documents.
- Verify the documented commands against the final scripts.

**Completion gate:** Documentation matches the implemented project.

---

## 9. Testing Requirements

The implementation must be tested for:

- Normal startup
- Repeated profile reload
- Missing optional modules
- Missing optional executables
- Module loading errors
- Windows platform selection
- Linux platform selection
- macOS platform selection
- Customization loading order
- PATH duplication
- Startup without internet access
- Startup without persistent environment changes
- Setup `-WhatIf`
- Deployment of a fresh profile
- Deployment update
- Deployment conflict detection
- Deployment rollback
- Uninstall with an unchanged loader
- Uninstall with appended user customizations
- Preservation of `HETFSCustom.ps1`
- Preservation of runtime and repository files

Testing must not require all optional tools to be installed.

---

## 10. Implementation Boundary

This plan defines the agreed architecture, review findings, implementation order, and validation requirements.

It does not authorize immediate rewriting.

No files will be changed until this plan is confirmed. After confirmation, implementation will proceed one step at a time, with each step reviewed and validated before moving forward.




## **Phase 0 — Cross-module reconciliation**

We’ve reviewed the existing profile modules `00-core.ps1` through `11-help.ps1`. Before changing code, the next step is to reconcile shared decisions so each module follows the same architecture.

The key distinction is that **the profile loader owns startup and module ordering; shared modules provide reusable functions; platform extensions provide OS-specific behavior; setup scripts install and configure files.** This keeps startup predictable and avoids duplicating responsibilities.

### **1. Cross-module decisions**

| Concern              | Decision                                                                                                        |
| -------------------- | --------------------------------------------------------------------------------------------------------------- |
| PowerShell version   | PowerShell 7+; maintain `#Requires -Version 7.0` where appropriate                                              |
| StrictMode           | Loader owns StrictMode; remove redundant declarations from modules                                              |
| Error collection     | Loader initializes and owns `$script:PwshProfileLoadErrors`; modules report errors through the agreed mechanism |
| Runtime root         | Core defines the installed runtime root once; all modules use it                                                |
| Source repository    | Profile must work without the repository being present                                                          |
| Module order         | Loader uses an explicit, stable order: `00-core` through `11-help`                                              |
| Missing modules      | Report the missing module, continue loading remaining modules, and retain diagnostics                           |
| Command conflicts    | Preserve existing commands by default; apply the same policy to aliases and functions                           |
| PATH handling        | Shared helper; OS-aware path comparison and no permanent environment changes                                    |
| OS-specific commands | Move to `profile.d/windows.ps1`, `profile.d/linux.ps1`, or `profile.d/macos.ps1`                                |
| Temporary variables  | Avoid leaking dot-sourced implementation variables; use private helpers or cleanup                              |
| Prompt               | Starship remains the sole prompt manager; respect explicit `STARSHIP_CONFIG`                                    |
| Yazi                 | Remove from central loader; review both existing Yazi integration scripts before choosing behavior              |
| Startup behavior     | No downloads, installs, updates, network calls, or persistent configuration changes                             |

### **2. Module reconciliation**

The existing modules should be retained, with these targeted changes identified for later implementation:

Shared modules

- `00-core.ps1`: own runtime-root and diagnostic infrastructure.
- `01-environment.ps1`: make PATH comparison platform-aware; clarify accepted path syntax.
- `02-editor.ps1`: define editor precedence and handle executable-only environment values consistently.
- `03-aliases.ps1`: preserve command conflicts and document `which` as PowerShell command discovery.
- `04-functions.ps1`: keep portable functions shared; move Windows-specific functions to the Windows extension.
- `05-navigation.ps1`: retain existing navigation functions; use a portable temp-path implementation.
- `06-git.ps1`: fix argument forwarding for Git wrappers.
- `07-psreadline.ps1`: configure settings and bindings independently so one unsupported setting does not block the rest.
- `08-completions.ps1`: retain; make its dependency on PSReadLine explicit.
- `09-prompt.ps1`: use the established runtime root and portable path composition.
- `10-docker.ps1`: retain optional Docker helpers; protect helper names and resolve the Docker executable reliably.
- `11-help.ps1`: discover installed modules and available profile commands dynamically rather than maintaining stale inventories.

### **3. Lifecycle review order**

Next, we review the installation and maintenance scripts in this order:

- `bootstrap.ps1` — entrypoint, prerequisites, download/source handling, staging and error behavior.
- `setup.ps1` — installation ownership, backup, file placement, and rollback.
- `setprofile.ps1` — safely registering the profile and preserving existing content.
- `uninstall.ps1` — removing only project-managed files and preserving user data.

After lifecycle review, we’ll review the two Yazi integration scripts, then reconcile documentation and validation requirements.

**No files are being changed yet.** The next review is `bootstrap.ps1`. Paste its current contents, and we’ll audit it against the decisions above before moving to `setup.ps1`.


## `bootstrap.ps1`**&#x20;— Review**

This bootstrap is structured well: it downloads the archive without requiring Git, validates the project layout, supports independent dependency/profile skips, honors `ShouldProcess`, and cleans up temporary files.

However, there are several issues to resolve before we freeze it. The most important are `-WhatIf`**&#x20;behavior, project validation, and execution of the downloaded scripts**.

I’ll treat the submitted script as the current baseline and review it as-is, without rewriting it yet.

### **1. Critical:&#x20;**`-WhatIf`**&#x20;is handled too early**

The script manually checks `$WhatIfPreference` and returns before reaching `ShouldProcess`.

That means:

- It produces a custom preview instead of using PowerShell’s normal `WhatIf` behavior.
- It does not preview the individual download, dependency, and profile actions through their respective `ShouldProcess` calls.
- It does not validate the archive or project structure in `-WhatIf` mode, which is reasonable for avoiding network activity, but the preview is less precise than it could be.

**Recommendation:** Remove the custom early-return block and let `ShouldProcess` govern each action. If you want a concise bootstrap-level preview, retain it as informational output, not as a separate execution path.

One important detail: because the function has `SupportsShouldProcess`, `-WhatIf` is already supported by PowerShell. We should avoid duplicating that behavior manually.

### **2. Critical: project validation is tied to the current module list**

`Find-PwshConfigProjectRoot` requires every profile module from `00-core.ps1` through `11-help.ps1`.

That is useful for detecting an incomplete archive, but it creates a maintenance burden: every module rename, addition, removal, or architecture change requires updating the bootstrap validation list.

It also validates only the files it lists. It does not validate:

- `profile.d/` platform extensions, if they become part of the installation.
- `starship/00-starship.toml`, required by the prompt module.
- `HETFSCustom.ps1` handling, if it is an optional user customization.
- Any project scripts that `setup.ps1` or `setprofile.ps1` depend on.

**Recommendation:** Validate the project’s essential installation contract rather than duplicating the entire module inventory. The contract should be aligned with the final `setup.ps1` and `setprofile.ps1` responsibilities. If a full profile is required, validate its loader and required profile directory; let the loader report missing individual modules.

The recursive search for `setup.ps1` is a reasonable way to locate the archive root, but the root validation should not become a second copy of the profile architecture.

### **3. Critical: downloaded scripts are executed without integrity verification**

The archive comes from:

```
https://codeload.github.com/hetfs/pwsh-config/zip/refs/heads/<branch>
```

The script checks that the ZIP exists and is nonempty, then extracts and executes `setup.ps1` and `setprofile.ps1`.

That confirms the download is present, but it does **not** verify that the archive is the expected release or commit.

This may be acceptable for a simple “install latest branch” bootstrap, but it is important to define the trust model:

- A branch archive is mutable.
- A branch name is not a fixed revision.
- HTTPS protects transport, but does not independently verify that the downloaded content matches a previously approved revision.

**Recommendation:** For the current bootstrap design, document that it executes the contents of the selected GitHub branch. For stronger reproducibility later, support a commit SHA or release version and verify the downloaded content against a trusted checksum.

Do not introduce checksum verification with a checksum fetched from the same mutable branch in the same request; that would not provide meaningful independent verification.

### **4.&#x20;**`ShouldProcess`**&#x20;currently protects the main operations, but not nested script behavior**

The download/extraction action is guarded by:

```
$PSCmdlet.ShouldProcess(
    $ArchiveUri,
    'Download and extract the pwsh-config project archive'
)
```

Dependency installation and profile deployment are also guarded.

That is good, but there is a boundary to be aware of: **the bootstrap’s&#x20;**`-WhatIf`**&#x20;and&#x20;**`-Confirm`**&#x20;preferences are not automatically forwarded to the child scripts**.

For example, if `setup.ps1` has its own `SupportsShouldProcess`, invoking it as:

```
& $ScriptPath
```

does not pass the bootstrap’s `-WhatIf` or `-Confirm` switches to it.

The bootstrap currently avoids that by guarding the entire child-script invocation. This is acceptable if the intended behavior is “approve or skip the complete setup/profile script.” We should keep that model consistent.

### **5. Branch validation needs tightening**

The current pattern is:

```
'^[A-Za-z0-9._/-]+$'
```

It permits characters that Git branch names may not validly contain in all positions, including sequences such as `..` and a leading or trailing slash. It also does not encode the branch as a URL path segment.

**Recommendation:** Validate the branch as a Git ref name without requiring Git to be installed, and safely encode it for the archive URL. Keep `main` as the default.

Since this bootstrap explicitly promises no Git prerequisite, validation must not depend on running `git check-ref-format`.

### **6. Temporary directory cleanup is mostly sound**

The temporary directory is created under `[System.IO.Path]::GetTempPath()` with a GUID-based name. The archive and extracted project are contained within it.

The `finally` block restores `$ProgressPreference` and removes the temporary directory unless `-KeepDownload` was specified.

Good choices:

- The temp path is not hardcoded.
- The directory name is unique.
- Cleanup runs on errors as well as success.
- `-KeepDownload` preserves the archive and extracted files for inspection.

One improvement: cleanup errors are silently suppressed. That is often appropriate for bootstrap cleanup, but if cleanup fails, a verbose warning would help users locate the leftover temporary directory.

Also, the `finally` block prints the retained path even if failure happened before any archive was downloaded. That is not incorrect, but the message could say “temporary files retained” rather than implying a complete download.

### **7. Child script exit-code handling**

`Invoke-BootstrapProjectScript` resets `$global:LASTEXITCODE`, invokes the child script, checks `$?` and then checks `$LASTEXITCODE`, finally restoring the previous value.

This is a thoughtful attempt to avoid false failures from a stale native exit code. The approach is broadly useful, but we should simplify and test it carefully:

- `$?` reflects the success of the immediately preceding command; its value can be affected by how the child script finishes.
- `$LASTEXITCODE` is relevant when the child script invokes native executables, but not every PowerShell failure sets it.
- A child script should ideally set its own terminating error behavior and explicitly check native command exit codes.

**Recommendation:** Keep a single child-script invocation helper, but define the expected contract for `setup.ps1` and `setprofile.ps1`: terminating PowerShell errors on failure, and explicit native exit-code checks where native tools are used. Then test the helper against both success and failure cases.

### **8. Archive and root validation**

The current root discovery approach is reasonable:

1. Find candidate `setup.ps1` files.
2. Treat each containing directory as a candidate project root.
3. Check required files.
4. Require exactly one valid root.

That avoids assuming GitHub’s ZIP has a fixed top-level directory name.

The main improvement is to reduce the hardcoded required-file list, as described above. Also consider validating that the archive extraction produced a reasonable project structure before running any scripts.

### **9. Windows-only behavior**

The script explicitly rejects non-Windows systems and documents that requirement. That matches the current project’s Windows bootstrap purpose.

There is a minor redundancy in checking both `$IsWindows` and the PowerShell major version after `#Requires -Version 7.0`; it is harmless, but the version check is not necessary for normal invocation.

### **10. Final assessment**

Needs targeted revision before freeze

The overall bootstrap design is sound. I would not replace it or redesign its flow. The changes to carry into implementation are:

1. Reconcile `-WhatIf` with native `ShouldProcess` behavior.
2. Reduce project validation to a stable installation contract.
3. Tighten branch validation and URL construction.
4. Establish the child-script error/exit-code contract.
5. Improve cleanup diagnostics.
6. Decide whether both skip switches should still allow archive-only inspection with `-KeepDownload`.
7. Document that branch downloads execute mutable remote code, with commit-pinned downloads as a future reproducibility improvement.

**Status:** `bootstrap.ps1` reviewed. No edits made.

Next, paste the current `setup.ps1`. We’ll review its responsibilities, dependency handling, WhatIf/confirmation behavior, and how it interacts with the bootstrap before moving on to `setprofile.ps1`.




Yes. We’ve completed the review phase. **We’re now moving into the correction and implementation phase** for the reviewed `pwsh-config` files.

We’ll correct the actual scripts—not just produce another review—and keep the agreed architecture intact.

## **Correction order**

We’ll work file-by-file, completing and validating each correction before moving on.

- **1.&#x20;**`setprofile.ps1` — deployment safety, managed-runtime updates, verified backups, staging, rollback, and preserving user customizations.
- **2.&#x20;**`Microsoft.PowerShell_profile.ps1` — correct loader ownership, explicit module order, diagnostics, and removal of Yazi integration.
- **3.&#x20;**`profile/00-core.ps1` — establish shared runtime-root and error-handling infrastructure.
- **4.&#x20;**`profile/01-environment.ps1`**&#x20;through&#x20;**`profile/11-help.ps1` — apply the reviewed fixes in dependency order.
- **5.&#x20;**`bootstrap.ps1`**&#x20;and&#x20;**`setup.ps1` — correct preview behavior, validation, package verification, PATH refresh, and setup configuration.
- **6.&#x20;**`uninstall.ps1` — synchronize it with the corrected managed-loader and runtime installation contract.
- **7. Yazi integration scripts and documentation** — reconcile the two Yazi scripts, then update documentation to match the final implementation.

For `setprofile.ps1`, we must preserve the latest reviewed requirements: recognize the stable managed-loader prefix, retain appended user customizations such as BAT, eza, fzf, Starship, and zoxide configuration, protect modified managed files with manifest/hash checks, and use verified backups with rollback.&#x20;

## **Starting with&#x20;**`setprofile.ps1`

I have the review findings, but not the complete latest file contents available to edit reliably in this turn. Please paste the **current&#x20;**`setprofile.ps1`**&#x20;from your working repository**.

I’ll return the complete corrected script, not a patch fragment, and include the validation commands before we move to the loader.
