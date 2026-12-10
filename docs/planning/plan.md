pwsh-config — Implementation Plan

1. Purpose

This document defines the implementation strategy, sequencing, dependencies, and validation gates for "pwsh-config".

It translates the project roadmap into an ordered engineering workflow. It does not replace:

- ""todo.md"" (./todo.md), which tracks actionable implementation, review, and verification tasks.
- ""roadmap.md"" (./roadmap.md), which defines project milestones and completion criteria.

The implementation must preserve the established native PowerShell profile architecture:

Component| Responsibility
"Microsoft.PowerShell_profile.ps1"| Central profile entry point and runtime loader
"profile/"| Shared PowerShell functionality
"profile.d/"| Operating-system-specific extensions
"HETFSCustom.ps1"| Independent personal customization
Root lifecycle scripts| Bootstrap, setup, deployment, and removal
"scripts/config-tools/"| External application configuration
"scripts/install-tools/"| External application installation

The target runtime is PowerShell 7+ on Windows, Linux, and macOS. Platform support is evaluated at the feature and script level. A shared runtime target does not make every installation or configuration script cross-platform.

2. Implementation principles

1. Preserve the established repository structure and filenames unless an approved change requires otherwise.
2. Inspect the current implementation before modifying a file.
3. Keep shared functionality in "profile/" and operating-system-specific functionality in "profile.d/".
4. Load personal customization after managed configuration.
5. Keep profile startup lightweight, predictable, and offline-capable.
6. Do not install, download, update, or persist configuration during normal startup.
7. Keep optional tool integrations independent of the core runtime.
8. Preserve user-owned files during installation, updates, and removal.
9. Never silently overwrite modified or unrecognized files.
10. Keep bootstrap, setup, deployment, startup, and uninstallation responsibilities separate.
11. Validate each change before proceeding to dependent work.
12. Document only behavior supported by implementation or test evidence.
13. Distinguish source review, implementation, and runtime verification.
14. Preserve established behavior unless a confirmed defect or approved design change justifies replacing it.

2.1 Engineering status definitions

Use these definitions consistently in implementation records:

Status| Meaning
Reviewed| Source code has been inspected and relevant design decisions evaluated.
Implemented| The required code or documentation exists in the repository.
Verified| The behavior has passed an applicable test.
Deferred| Work has intentionally been postponed with a recorded reason.
Blocked| Work cannot proceed until a dependency or decision is resolved.

A reviewed module is not necessarily verified. An implemented feature is not necessarily supported on all target platforms.

3. Agreed architecture

3.1 Runtime layers

The runtime follows a layered architecture with explicit ownership boundaries.

Layer| Location| Responsibility
Entry point| "Microsoft.PowerShell_profile.ps1"| Initialize and coordinate the runtime
Shared runtime| "profile/"| Portable PowerShell functionality
Platform extensions| "profile.d/"| Operating-system-specific behavior
Personal customization| "HETFSCustom.ps1"| User-owned preferences and extensions
Lifecycle management| Root scripts| Bootstrap, setup, deployment, and removal
Tool configuration| "scripts/config-tools/"| Configure external applications
Tool installation| "scripts/install-tools/"| Install selected applications and dependencies

3.2 Shared module sequence

The intended shared module sequence is:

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

This is the intended architecture and loading sequence. The actual repository and central loader must be reconciled against it before treating it as verified.

There is no "profile/18-tre.ps1". "tre" is a standalone terminal application and does not require a shared shell integration module. Its installation belongs in "scripts/install-tools/tre-setup.ps1".

The same ownership decision applies to "tdf", whose installation belongs in "scripts/install-tools/tdf-setup.ps1".

Do not introduce additional numbered modules or renumber existing modules without an approved architecture change.

3.3 Platform extensions

The platform extension directory contains one implementation per supported operating system:

profile.d/
├── windows.ps1
├── linux.ps1
└── macos.ps1

The loader uses PowerShell 7 platform variables:

- "$IsWindows"
- "$IsLinux"
- "$IsMacOS"

Exactly one matching extension should load during a session.

Filename convention: "macos.ps1" is the current repository naming convention. Retain lowercase casing unless an approved migration establishes a different convention. The filename, loader, documentation, and deployment manifests must agree.

3.4 Personal customization

"HETFSCustom.ps1" is independent of managed runtime ownership.

It must:

- Load after shared and platform configuration.
- Remain independent of the source repository location.
- Survive installation and update operations.
- Remain untouched by managed uninstallation.
- Allow intentional extension or override of managed functions and aliases.

The managed runtime must not treat personal customization as a managed source file.

3.5 Ownership boundaries

Each component must operate within its defined responsibility:

Component| Owns| Must not own
Bootstrap| Obtaining and preparing the project source| Runtime configuration and normal startup
Setup| Dependency installation| Profile deployment
Deployment| Installing and updating managed runtime files| Personal customization
Profile loader| Runtime initialization| Tool installation and persistent configuration
Shared modules| Portable shell behavior| Platform-specific system management
Platform extensions| OS-specific shell behavior| Shared runtime orchestration
Tool configuration| Explicit application configuration| Automatic startup installation
Uninstaller| Recognized managed loader removal| Personal files and unrelated runtime data

4. Implementation sequence

Implementation proceeds through ordered phases. Each phase has a defined objective, dependencies, and validation gate.

Detailed file-level tasks and test cases belong in "todo.md". This document defines the engineering sequence and the conditions for progressing.

Phase 0 — Repository and documentation reconciliation

Objective: Establish an accurate baseline between the repository, central loader, README, and architecture documentation.

Scope:

- Reconcile the actual repository tree with the documented architecture.
- Confirm the shared module inventory and loader sequence.
- Verify the existence and behavior of the documented help and diagnostic commands.
- Reconcile README installation instructions with implemented behavior.
- Validate internal documentation links.
- Confirm whether the root profile file is managed source or generated output.
- Identify stale, duplicated, or contradictory documentation.

Dependencies: None.

Validation gate:

- The documented architecture matches the actual repository or is explicitly labeled as simplified.
- The module inventory matches the central loader.
- Every command referenced by the README exists and behaves as documented.
- Every README documentation link resolves.
- Generated artifacts are not incorrectly presented as managed source files.

Task tracking: "todo.md", documentation-implementation reconciliation.

Phase 1 — Deployment and ownership

Objective: Establish safe, repeatable deployment of the managed runtime.

Primary file: "setprofile.ps1".

Scope:

- Validate repository source files and required-file inventories.
- Resolve the current host's PowerShell profile destination.
- Validate deployment manifests and version information.
- Establish managed-file ownership and integrity checks.
- Detect destination conflicts.
- Review staging, backup, commit, and rollback behavior.
- Include final verification within the deployment transaction.
- Protect against unsafe reparse-point and junction handling.
- Preserve personal customization and unrelated profile content.
- Validate "-WhatIf" and "-Confirm" behavior.

Dependencies: Phase 0.

Validation gate:

- Fresh deployment succeeds.
- Existing managed installations update safely.
- Modified managed files are not silently overwritten.
- Unrecognized destination conflicts are detected.
- Failed deployments leave the installed runtime in a consistent state.
- Backup and rollback behavior is verified.
- User-owned files remain intact.

Phase 2 — Central profile loader

Objective: Establish predictable runtime initialization independent of the source repository.

Primary file: "Microsoft.PowerShell_profile.ps1".

Scope:

1. Resolve the installed runtime location.
2. Initialize shared runtime state and diagnostics.
3. Load "00-core.ps1" before dependent modules.
4. Load remaining shared modules in explicit order.
5. Select and load exactly one matching platform extension.
6. Attempt "HETFSCustom.ps1" last.
7. Handle missing and failed optional modules without blocking unrelated functionality.
8. Keep Yazi terminal integration outside the central loader.
9. Exclude installation, downloads, updates, and unintended persistent changes from startup.

Dependencies: Phase 1.

Validation gate:

- Startup works without access to the source repository.
- Startup works without network access.
- Shared modules load in the documented order.
- Only the matching platform extension loads.
- Optional module failures do not block unrelated modules.
- Personal customization is attempted last.
- Startup performs no installation or destructive maintenance.

Phase 3 — Shared runtime review

Objective: Establish source-level correctness and consistent implementation across all shared modules.

Review modules in dependency order:

1. "00-core.ps1"
2. "01-environment.ps1"
3. "02-editor.ps1"
4. "03-aliases.ps1"
5. "04-functions.ps1"
6. "05-navigation.ps1"
7. "06-git.ps1"
8. "07-psreadline.ps1"
9. "08-completions.ps1"
10. "09-prompt.ps1"
11. "10-eza.ps1"
12. "11-docker.ps1"
13. "12-bat.ps1"
14. "13-ripgrep.ps1"
15. "14-delta.ps1"
16. "15-fzf.ps1"
17. "16-zoxide.ps1"
18. "17-help.ps1"

Previously reported review status:

- Reviewed: "06-git.ps1", "09-prompt.ps1", "10-eza.ps1", "11-docker.ps1", "12-bat.ps1", "13-ripgrep.ps1", "14-delta.ps1", "15-fzf.ps1", "16-zoxide.ps1".
- Review outstanding: "00-core.ps1", "01-environment.ps1", "02-editor.ps1", "03-aliases.ps1", "04-functions.ps1", "05-navigation.ps1", "07-psreadline.ps1", "08-completions.ps1", "17-help.ps1".

These are review records, not runtime verification claims. Reconcile them against the current repository before updating their status.

Scope:

- Confirm module responsibilities and dependencies.
- Review syntax, error handling, and diagnostics.
- Validate optional tool detection and command conflicts.
- Review PATH changes and repeated initialization.
- Confirm module functions and aliases preserve user-owned commands.
- Review startup performance and help documentation.
- Verify reviewed fixes and document unresolved behavior.

Dependencies: Phase 2.

Validation gate:

- Every module passes PowerShell parser checks.
- Module responsibilities and loading order are documented.
- Optional integrations do not block unrelated functionality.
- Command discovery and help match the actual public command surface.
- Source review findings have an explicit resolution or deferral.
- Runtime verification is completed in the subsequent validation stage.

Phase 3.5 — Diagnostics contract

Objective: Establish one consistent diagnostic mechanism for module initialization and runtime status.

This phase must be completed before final verification of module-level diagnostic behavior.

Scope:

- Define the "Write-PwshConfigDiagnostic" contract, if retained as the shared module reporting interface.
- Define severity levels: "Loaded", "Skipped", "Warning", "Error", and "Info".
- Define parameters, output behavior, and state ownership.
- Integrate module-level diagnostics with "Get-ProfileStatus".
- Ensure local testing shims defer to the real helper when available.
- Document the contract and module integration pattern.

The diagnostic implementation must extend the existing loader state rather than introduce an independent reporting system.

Dependencies: Phase 2 and source review of "00-core.ps1".

Validation gate:

- Module diagnostic calls use the real shared helper when available.
- Diagnostic entries are represented accurately in "Get-ProfileStatus".
- Severity and output behavior are consistent.
- The module template documents the approved integration pattern.
- Diagnostics documentation matches the implementation.

Task tracking: "todo.md", diagnostics contract.

Phase 4 — Shared runtime verification

Objective: Verify shared module behavior after source review and diagnostics integration.

Scope:

- Run parser checks across all shared modules.
- Load the complete shared sequence in a clean PowerShell session.
- Test public functions and aliases.
- Test integrations when their external tools are available.
- Test expected failure behavior when optional tools are missing.
- Verify diagnostics and help output.
- Test repeated profile loading and module re-registration.
- Inspect global state and confirm it matches documented exceptions.

Dependencies: Phases 2, 3, and 3.5.

Validation gate:

- Shared modules load without unexpected errors.
- Public functions behave as documented.
- Missing optional tools produce actionable feedback.
- Repeated initialization does not introduce duplicate or stale state.
- Diagnostics and help accurately reflect runtime state.
- At least one supported platform has passed the shared runtime test suite.
- Remaining platform-specific verification is explicitly scheduled.

Phase 5 — Platform extensions

Objective: Verify operating-system-specific behavior independently of the shared runtime.

Scope:

- Review and verify "profile.d/windows.ps1".
- Review and verify "profile.d/linux.ps1".
- Review and verify "profile.d/macos.ps1".
- Confirm platform detection and loader selection.
- Validate native commands, path handling, and environment configuration.
- Verify optional dependencies and permission handling.
- Confirm desktop-specific dependencies are not required in headless environments unless the feature explicitly requires them.
- Ensure platform failures are reported without disrupting shared functionality.

Dependencies: Phases 2 and 3.5.

Validation gate:

- Windows behavior is tested on Windows.
- Linux behavior is tested on Linux.
- macOS behavior is tested on macOS.
- The wrong platform extension is never loaded.
- Missing optional dependencies are handled safely.
- Platform-specific failures do not prevent shared functionality.
- The platform documentation accurately describes verified behavior.

A successful test on one operating system does not establish support on the other two.

Phase 6 — Bootstrap and setup

Objective: Keep source acquisition and dependency installation separate from runtime deployment.

Primary files: "bootstrap.ps1", "setup.ps1".

Scope:

- Review bootstrap download, extraction, source, and branch validation.
- Align project-root validation with the current repository layout.
- Verify temporary-file cleanup and child-script exit-code handling.
- Validate supported skip and preview parameters.
- Review setup package declarations and installation results.
- Distinguish installed, unavailable, and unknown package states.
- Keep Windows-specific package installation explicitly Windows-oriented.
- Preserve valid user-defined environment settings.
- Reconcile the package inventory with dedicated tool installers.

Dependencies: Phase 0.

Validation gate:

- Bootstrap accepts the current repository layout.
- Setup and deployment remain separate operations.
- Preview mode performs no unintended changes.
- Failed package queries are not treated as proof that a package is absent.
- Installation results and failures are reported accurately.
- Dedicated installers are not duplicated unnecessarily in the main setup inventory.

Phase 7 — Uninstallation

Objective: Remove the managed profile entry point without damaging user-owned data.

Primary file: "uninstall.ps1".

Scope:

- Identify the exact managed loader content.
- Protect modified and unrecognized profile content.
- Verify backup creation and integrity.
- Review reparse-point handling.
- Confirm removal results and error reporting.
- Keep runtime cleanup separate from loader removal.

Dependencies: Phase 1.

Validation gate:

- An unchanged managed loader can be removed.
- Modified or unrecognized content is preserved.
- Personal customization and unrelated files remain intact.
- Backup and removal results are verifiable.
- The repository and installed runtime are not deleted.

Phase 8 — Tool configuration and installation

Objective: Validate external tool workflows while preserving the separation between profile startup, installation, and configuration.

Scope:

Review the scripts and configuration assets under:

- "scripts/config-tools/"
- "scripts/install-tools/"
- "starship/"
- "yazi/"
- "duckdb/"

Also validate the dedicated "tre" and "tdf" installation workflows.

Key areas include:

- Configuration ownership and deployment destinations.
- External command detection and dependency handling.
- Repeatable execution and preservation of existing user settings.
- Starship configuration selection and deployment.
- Yazi terminal integration and plugin installation.
- "YAZI_CONFIG_HOME" and "YAZI_FILE_ONE" handling.
- Platform requirements for individual scripts.
- The source-versus-deployment relationship of configuration directories.

"tre" remains a standalone tool without a shared profile module. "tdf" remains a separately installed application with optional Yazi integration.

Dependencies: Phases 0 and 6. Platform-specific tool workflows also depend on Phase 5 where applicable.

Validation gate:

- Configuration scripts modify only intended files.
- Installation and configuration are separate operations.
- Missing dependencies produce actionable guidance.
- Repeated execution is safe where supported.
- Persistent settings change only through explicit configuration operations.
- Yazi configuration ownership and duplication are resolved.
- Starship variant selection is documented.
- Tool documentation matches tested behavior.

Phase 9 — Documentation and release readiness

Objective: Make the documentation a reliable representation of the implemented and verified project.

Scope:

- Complete architecture and repository-layout documentation.
- Complete installation, deployment, update, and uninstallation guidance.
- Document platform support and limitations.
- Document personal customization and override patterns.
- Complete tool-specific guides.
- Document module conventions and diagnostics.
- Document the platform layer and its ownership boundaries.
- Establish contribution and commit message conventions.
- Validate internal links and Docusaurus navigation.
- Review changelog generation and release guidance.
- Generate "CHANGELOG.md" from "cliff.toml" when the changelog configuration is ready.

Documentation should cover the following architectural subjects:

Document| Subject
"docs/architecture/overview.md"| Overall project architecture
"docs/architecture/repository-layout.md"| Repository organization
"docs/architecture/personalization.md"| Personal customization ownership
"docs/architecture/tooling.md"| Tool installation and configuration inventory
"docs/architecture/diagnostics.md"| Runtime diagnostic contract
"docs/architecture/platform-layer.md"| Platform extension architecture
"docs/operations/cross-platform.md"| Platform support and script limitations
"docs/contributing/module-template.md"| Module implementation conventions
"docs/contributing/conventions.md"| Contribution and commit conventions

Tool-specific guides remain under "docs/guides/tools/".

Dependencies: Phases 0–8.

Validation gate:

- Documentation matches implemented behavior.
- Platform claims are supported by platform-specific evidence.
- Internal links and navigation resolve.
- No unsupported implementation or testing claims remain.
- Contributors can understand the architecture and validation workflow without relying on conversation history.

5. Cross-module implementation contracts

These contracts apply across implementation and verification phases.

Concern| Contract
PowerShell version| PowerShell 7+
Runtime root| Resolve from the installed profile location
Module order| Explicit sequence from "00-core.ps1" through "17-help.ps1"
Platform selection| Load only the matching platform extension
Personal customization| Attempt "HETFSCustom.ps1" after managed configuration
Diagnostics| Use one shared diagnostic mechanism
Optional tools| Missing tools must not block unrelated modules
PATH| Avoid duplicate entries and unintended persistent changes
Command conflicts| Preserve user-owned commands unless replacement is intentional
Scope| Register functions and state in the intended scope
Repository dependency| Installed runtime must not depend on the source checkout
Startup behavior| No installation, downloads, updates, or destructive maintenance
Tool configuration| Perform explicit configuration outside normal startup
File ownership| Never silently overwrite modified or unrecognized files
Error handling| Report failures accurately and preserve unrelated functionality
Documentation| Describe verified behavior and declare platform limitations

5.1 Module conventions

Shared modules should follow a consistent implementation pattern:

- Use script scope for module-owned helpers and state where appropriate.
- Avoid unnecessary global variables and global command registration.
- Preserve existing user-owned commands and aliases.
- Resolve external tools using application command types.
- Provide consistent dependency assertions for external tool wrappers.
- Use comment-based help for public functions.
- Guard optional diagnostic integration when modules are tested independently.
- Assert terminal availability before invoking interactive tools that require it.
- Normalize output shapes when multiple discovery tools provide the same feature.
- Use "--" before user-supplied paths when supported by the external application.
- Keep initialization idempotent and avoid unexpected persistent changes.

The complete conventions and examples belong in "docs/contributing/module-template.md".

6. Validation strategy

Validation is performed at multiple levels. Passing one level does not imply that the others have passed.

Level| Validation| Expected evidence
Static| PowerShell parser checks| No syntax errors
Source review| Ownership, scope, dependencies, and error handling| Review findings and resolutions
Module| Individual module loading and behavior| Test results
Runtime| Complete profile initialization| Runtime status and command output
Lifecycle| Bootstrap, deployment, update, and removal| Before-and-after state and backup evidence
Platform| Windows, Linux, and macOS behavior| Results from each target OS
Documentation| Links, command examples, and feature claims| Successful link and content checks
Release| Changelog and release readiness| Generated artifacts and review record

For each verification pass, record:

- Operating system and version.
- PowerShell version.
- Repository revision or commit.
- Commands and test scenarios executed.
- Expected and observed results.
- Failures, limitations, and deferred work.

Do not mark a phase complete solely because its scripts parse or its documentation exists.

7. Phase dependencies

The following dependency sequence prevents downstream verification from relying on unresolved upstream behavior.

Phase 0: Repository and documentation reconciliation
    |
    +--> Phase 1: Deployment and ownership
    |       |
    |       +--> Phase 2: Central profile loader
    |               |
    |               +--> Phase 3: Shared runtime review
    |               |       |
    |               |       +--> Phase 3.5: Diagnostics contract
    |               |               |
    |               |               +--> Phase 4: Shared runtime verification
    |               |                       |
    |               |                       +--> Phase 5: Platform extensions
    |               |
    |               +--> Phase 6: Bootstrap and setup
    |
    +--> Phase 7: Uninstallation
    |
    +--> Phase 8: Tool configuration and installation

Phases 0–8
    |
    +--> Phase 9: Documentation and release readiness

This diagram describes logical dependencies, not a requirement that every independent task wait for all preceding phases. Work may proceed in parallel when its inputs are stable and its validation does not depend on unfinished phases.

8. Completion criteria

The implementation plan is complete when:

1. The repository structure and runtime loader agree.
2. Deployment, update, and uninstallation preserve user-owned data.
3. The installed runtime works independently of the source repository.
4. Shared modules pass the required source and runtime checks.
5. Diagnostics and command discovery accurately represent runtime state.
6. Windows, Linux, and macOS behavior has been tested or explicitly deferred with documented limitations.
7. Optional tool integrations remain isolated from core startup.
8. Installation and configuration workflows respect their ownership boundaries.
9. Personal customization survives lifecycle operations.
10. Documentation matches verified implementation.
11. Validation evidence is recorded for all completion claims.
12. Release documentation and changelog generation are ready for the intended release.

9. Working principle

Preserve what works. Verify before changing. Add only confirmed missing capabilities.

Complete one focused change at a time. Keep the shared runtime, platform extensions, personal customization, lifecycle scripts, and external tool configuration within their defined ownership boundaries.

Use "todo.md" to track the individual tasks and evidence. Use "roadmap.md" to track milestone progress. Keep this implementation plan focused on sequencing, dependencies, and engineering validation.
