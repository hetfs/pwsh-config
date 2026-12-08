pwsh-config — Project Roadmap

1. Vision

"pwsh-config" is a modular PowerShell configuration project designed to provide a consistent, maintainable, and customizable shell environment across Windows, Linux, and macOS.

The project separates shared PowerShell functionality from operating-system-specific behavior, personal customization, and external tool management.

The long-term objective is to maintain a configuration that is:

- Portable: Shared runtime functionality works across supported operating systems.
- Modular: Profile functionality is organized into focused components.
- Customizable: Personal settings remain separate from managed configuration.
- Safe: Installation, updates, and removal protect user-owned data.
- Predictable: Profile startup remains lightweight and works without network access.
- Maintainable: Scripts, architecture, and documentation follow consistent conventions.
- Extensible: Optional tool integrations do not complicate the core runtime.

2. Roadmap principles

Milestones are ordered by dependency and architectural importance, not by calendar date.

A milestone is complete only when its implementation and applicable validation criteria have been satisfied. The presence of a script or configuration file does not establish that its behavior is fully tested.

The roadmap uses the following status definitions:

Status| Meaning
Implemented| The functionality exists in the repository.
Validated| Relevant behavior has been tested against its acceptance criteria.
In progress| Work has started, but acceptance criteria remain outstanding.
Planned| Work has not yet been completed.
Future| A potential improvement that is not currently committed to implementation.

Implementation and validation are separate activities. A component may be implemented without being validated, and a source review does not substitute for runtime testing.

3. Roadmap overview

Phase| Milestone| Priority
1| Stabilize the shared runtime architecture| Critical
2| Complete safe installation and deployment| Critical
3| Protect personal customization| Critical
4| Validate shared profile modules| High
5| Validate Windows, Linux, and macOS extensions| High
6| Standardize external tool management| High
7| Complete documentation and contributor experience| High
8| Establish automated and lifecycle testing| High
9| Establish release and maintenance practices| Medium

The phases describe the intended delivery sequence. Validation should happen continuously rather than being postponed until the final testing phase.

---

4. Milestones

Phase 1 — Shared runtime architecture

Priority: Critical

Objective: Maintain a stable installed PowerShell runtime that operates independently of the source repository.

Scope

- Keep shared functionality under "profile/".
- Maintain an explicit and deterministic module loading sequence.
- Resolve managed runtime files relative to the installed profile location.
- Keep startup independent of the repository checkout location.
- Keep startup offline-capable.
- Prevent installation, downloading, updating, and destructive maintenance during startup.
- Keep optional integrations independent from core functionality.
- Establish a consistent diagnostics contract.
- Handle missing optional modules and external tools without unnecessarily interrupting startup.
- Keep runtime behavior predictable across supported PowerShell environments.

Completion criteria

- The installed profile works without the source repository being present.
- Runtime paths resolve from the installed location.
- Shared modules load in a documented and predictable order.
- Optional dependency failures do not unnecessarily prevent startup.
- Startup performs no network, installation, or update operations.
- Module loading failures are reported accurately.
- Runtime behavior follows the documented architecture.

Current status: In progress. The runtime architecture and module inventory are established. Loader, diagnostics, and runtime behavior still require consolidated validation.

Phase 2 — Safe installation and deployment

Priority: Critical

Objective: Provide reliable installation, deployment, update, and removal workflows that protect existing user data.

Scope

Keep lifecycle responsibilities separate:

- "bootstrap.ps1" — bootstrap the project and prepare its source.
- "setup.ps1" — install applicable dependencies and perform setup operations.
- "setprofile.ps1" — deploy and update managed profile files.
- "uninstall.ps1" — remove the managed profile integration safely.

The lifecycle architecture must:

- Validate installation sources and prerequisites.
- Resolve the target PowerShell profile correctly.
- Maintain an installation manifest and ownership information.
- Deploy only files owned by the project.
- Detect modified managed files and destination conflicts.
- Preserve unrelated profile content.
- Stage changes before deployment.
- Create and verify backups.
- Verify deployment results.
- Support safe recovery or rollback after failed operations.
- Keep dependency installation separate from profile deployment.
- Support appropriate preview and confirmation behavior.

Completion criteria

- Fresh installation works from different source locations.
- Repeated deployment is safe.
- Updates preserve user-owned configuration.
- Modified managed files are not silently overwritten.
- Unrecognized destination files are protected.
- Failed deployments recover safely.
- Backups and deployment results are verifiable.
- Uninstallation removes only the intended managed integration.
- The user's PowerShell profile directory is never deleted wholesale.

Platform boundaries

The shared deployment architecture should support the intended PowerShell environments. Individual bootstrap and dependency-installation scripts must document their actual platform limitations.

The Windows-oriented "setup.ps1" must not be presented as a universal Linux or macOS installer.

Current status: In progress. Lifecycle scripts exist, but ownership protection, deployment recovery, and end-to-end lifecycle acceptance tests remain important completion requirements.

Phase 3 — Personal customization

Priority: Critical

Objective: Keep user-owned configuration independent of the managed runtime.

Scope

Standardize on "HETFSCustom.ps1" as the personal customization entry point.

- Load personal customization after shared modules and the matching platform extension.
- Preserve existing customization during installation and updates.
- Exclude personal customization from managed runtime removal.
- Support personal functions, aliases, environment variables, and optional imports.
- Keep machine-specific settings outside managed modules.
- Allow users to extend or override managed defaults intentionally.
- Keep personal configuration independent of the repository checkout location.

Completion criteria

- "HETFSCustom.ps1" is loaded last.
- Existing customization survives deployment and updates.
- Users can override managed defaults where appropriate.
- Installation and uninstallation preserve the customization file.
- Personal settings do not depend on the source repository.
- Loading failures are handled without compromising unrelated profile functionality.

Current status: Architectural contract defined. Lifecycle preservation and runtime behavior must be verified as part of deployment and loader validation.

Phase 4 — Shared profile module validation

Priority: High

Objective: Ensure every managed shared module has a clear responsibility, consistent implementation, and predictable runtime behavior.

Authoritative module inventory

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

Module responsibilities

Module| Responsibility
"00-core.ps1"| Shared infrastructure, diagnostics, and foundational helpers
"01-environment.ps1"| Shared environment configuration
"02-editor.ps1"| Editor selection and integration
"03-aliases.ps1"| Aliases and command conflict handling
"04-functions.ps1"| General-purpose profile functions
"05-navigation.ps1"| Navigation and filesystem helpers
"06-git.ps1"| Git integration
"07-psreadline.ps1"| Interactive line editing and history
"08-completions.ps1"| Command completion
"09-prompt.ps1"| Native and optional Starship prompt integration
"10-eza.ps1"| Optional eza integration
"11-docker.ps1"| Optional Docker integration
"12-bat.ps1"| Optional bat integration
"13-ripgrep.ps1"| Optional ripgrep integration
"14-delta.ps1"| Optional Git pager integration
"15-fzf.ps1"| Optional fuzzy-finding integration
"16-zoxide.ps1"| Optional directory navigation integration
"17-help.ps1"| Profile help and discovery commands

Scope

- Review each module's responsibility and implementation.
- Validate PowerShell syntax and supported runtime behavior.
- Verify dependencies and loading order.
- Check command conflicts and existing user commands.
- Ensure optional integrations handle missing executables safely.
- Prevent duplicate initialization during profile reloads.
- Verify PATH modifications and reload behavior.
- Ensure diagnostics accurately reflect module loading outcomes.
- Keep the module inventory synchronized with the loader and deployment manifest.

Completion criteria

- All modules pass PowerShell syntax validation.
- Each module has a documented responsibility.
- Shared helpers are available before dependent modules load.
- Optional integrations behave safely when dependencies are absent.
- Loading failures are reported consistently.
- Repeated profile loading does not create duplicate initialization.
- The module inventory agrees with the loader and deployment manifest.
- Runtime behavior has been tested on the applicable platforms.

Current status: In progress. Source review and fixes have been completed for several integration modules, including Git, prompt, eza, Docker, bat, ripgrep, delta, fzf, and zoxide. The remaining modules require review, and reviewed modules still require appropriate runtime verification.

Phase 5 — Cross-platform extensions

Priority: High

Objective: Keep operating-system-specific behavior separate from shared profile functionality.

Target structure

profile.d/
├── windows.ps1
├── linux.ps1
└── macos.ps1

Use "$IsWindows", "$IsLinux", and "$IsMacOS" for platform detection. The loader must select only the matching extension.

The lowercase "macos.ps1" filename is the canonical project convention. The loader, deployment manifest, and documentation must use the same spelling.

Windows

Maintain Windows-specific functionality in "profile.d/windows.ps1".

Review:

- Windows environment configuration.
- Windows-specific system helpers.
- Recycle Bin operations.
- Windows administration helpers.
- Dependencies on Windows-native commands.
- PowerShell behavior on Windows systems without optional desktop utilities.

Linux

Maintain Linux-specific functionality in "profile.d/linux.ps1".

Review:

- Linux environment configuration.
- Trash integration and desktop utility dependencies.
- System information and uptime.
- DNS cache management.
- Administrative command integration.
- Compatibility with desktop and headless environments.
- Differences between Linux distributions where relevant.

macOS

Maintain macOS-specific functionality in "profile.d/macos.ps1".

Review:

- macOS environment configuration.
- Finder and Trash integration.
- System information and uptime.
- DNS cache management.
- Administrative command integration.
- Behavior in environments without graphical services.

Completion criteria

- Shared modules avoid unnecessary operating-system assumptions.
- Only the matching platform extension loads.
- Platform-specific dependencies are checked before use.
- Missing optional platform utilities do not unnecessarily break startup.
- Each extension is tested on its corresponding operating system.
- The loader, deployment manifest, and documentation use consistent filenames.
- Headless and non-desktop environments are handled appropriately.

Current status: Source review and structural alignment have been recorded for all three extensions. Runtime verification on Windows, Linux, and macOS remains outstanding.

Phase 6 — External tool management

Priority: High

Objective: Keep tool installation, configuration, and runtime integration separate.

Tool configuration

Maintain focused configuration workflows for applicable tools:

- bat
- DuckDB
- eza
- fzf
- Git
- PowerShell-native settings
- Starship
- tldr / tlrc
- Windows Terminal
- Yazi
- yt-dlp
- zoxide

Tool installation

Maintain dedicated installation workflows under "scripts/install-tools/" for applicable tools and dependencies.

The dependency workflow in "setup.ps1" must remain separate from focused tool installation scripts.

Architecture requirements

- Installation must never occur during profile startup.
- Configuration scripts must identify their target files and persistent changes.
- Existing user configuration must be preserved where required.
- Destructive operations must have explicit safeguards.
- Missing executables and unsupported platforms must be handled clearly.
- Tool configuration must remain independent of the shared runtime.
- Tool integrations must remain optional.
- Cross-platform installation claims must reflect actual script support.
- Standalone tools must not become shared profile modules without an architectural reason.

Yazi terminal integration must remain outside the central profile loader. Its configuration and shell integration must have explicit ownership boundaries.

Completion criteria

- Each tool has a clear configuration owner.
- Installation and configuration are separate operations.
- Repeated configuration is safe.
- Runtime integrations remain optional.
- Windows-specific workflows are clearly identified.
- Persistent configuration changes are documented.
- Tool documentation reflects actual script behavior.
- Duplicate configuration sources and unclear deployment ownership are resolved.

Current status: In progress. Focused tool workflows exist, but Yazi configuration ownership, Starship variant selection, and runtime verification of standalone tool workflows remain areas for completion.

Phase 7 — Documentation and contributor experience

Priority: High

Objective: Provide accurate, navigable documentation for users and contributors.

Documentation architecture

docs/
├── README.md
├── architecture/
│   ├── overview.md
│   ├── repository-layout.md
│   ├── profile-runtime.md
│   ├── platform-layer.md
│   ├── personalization.md
│   ├── deployment.md
│   ├── tooling.md
│   └── diagnostics.md
├── operations/
│   ├── install.md
│   ├── update.md
│   ├── uninstall.md
│   └── troubleshooting.md
├── guides/
│   ├── cross-platform.md
│   ├── customization.md
│   ├── keybindings.md
│   └── tools/
│       ├── yazi.md
│       ├── yazi-cli.md
│       ├── yazi-terminal.md
│       ├── yazi-plugins.md
│       └── starship.md
├── contributing/
│   ├── conventions.md
│   ├── module-template.md
│   └── changelog-generation.md
└── planning/
    ├── roadmap.md
    ├── todo.md
    └── plan.md

Scope

- Maintain a concise documentation landing page.
- Separate architecture, operations, guides, contributing, and planning.
- Document Windows, Linux, and macOS support accurately.
- Explain runtime, platform, and personal customization ownership.
- Document installation, update, and removal behavior.
- Provide focused tool guides.
- Establish consistent module and contribution conventions.
- Document changelog generation using "cliff.toml".
- Remove stale paths and outdated instructions after checking references.
- Keep navigation and internal links consistent.
- Ensure examples match the supported implementation.
- Distinguish implemented, validated, and planned behavior.

Completion criteria

- Every document in the approved documentation structure has been reviewed.
- Internal links resolve correctly.
- Code examples match the implementation.
- Platform support statements are accurate.
- Documentation reflects actual ownership and lifecycle behavior.
- Contributor guidance is sufficient to extend the project without relying on undocumented decisions.
- Vale and other configured documentation checks pass.

Current status: In progress. The documentation restructuring and guide extraction are underway. Remaining work includes reconciliation against the implementation, link validation, and documentation quality checks.

Phase 8 — Testing and reliability

Priority: High

Objective: Establish repeatable validation for runtime behavior, platform compatibility, and lifecycle operations.

Runtime testing

Validate:

- PowerShell parsing across managed scripts.
- Normal profile startup.
- Repeated profile reload.
- Missing optional tools.
- Module failure reporting.
- Personal customization loading.
- Offline startup.
- PATH handling.
- Command conflict behavior.
- Correct platform extension selection.
- Headless environment behavior where applicable.

Lifecycle testing

Validate:

- Fresh installation.
- Installation over an existing profile.
- Repeated installation.
- Update of an unmodified installation.
- Modified managed-file detection.
- Untracked destination collision detection.
- Backup creation and verification.
- Deployment rollback.
- Uninstallation.
- Reinstallation after removal.
- Preservation of personal customization and unrelated files.

Automation

Introduce automated validation incrementally for:

- PowerShell parsing.
- PSScriptAnalyzer.
- Runtime smoke tests.
- Installation and deployment tests.
- Documentation linting.
- Cross-platform GitHub Actions workflows.

Automation must complement meaningful runtime testing. A passing static analysis job does not establish that platform-specific behavior or lifecycle operations work correctly.

Completion criteria

- Validation covers the main profile lifecycle.
- Tests are repeatable and have clear expected outcomes.
- Platform-specific tests run on their corresponding operating systems.
- Failures are reported clearly.
- Critical deployment and ownership protections have regression coverage.
- Validation claims are supported by recorded test results.

Current status: Planned as a consolidated testing milestone. Individual smoke tests and manual validation should be added throughout earlier phases rather than deferred until this milestone.

Phase 9 — Release and maintenance

Priority: Medium

Objective: Establish a consistent and maintainable release process.

Scope

- Define versioning conventions.
- Maintain "cliff.toml".
- Generate and review changelog entries.
- Document breaking changes.
- Provide upgrade guidance.
- Review changes to the managed file inventory.
- Maintain installation compatibility.
- Keep documentation synchronized with implementation.
- Track supported PowerShell and operating-system versions.
- Define release validation requirements.
- Preserve a clear history of architectural and compatibility changes.

Completion criteria

- Releases have clear version information.
- Changelog entries accurately represent changes.
- Upgrade instructions are available.
- Breaking changes are documented.
- Release artifacts reflect the tested implementation.
- Compatibility claims are supported by validation evidence.

Current status: Planned. Release practices should be established after the foundational runtime and lifecycle contracts are stable.

---

5. Cross-platform validation strategy

Cross-platform support is a project-level architectural requirement, but it does not mean every script or external tool must support every operating system.

Validation must distinguish shared runtime support from individual feature support.

Area| Windows| Linux| macOS
Shared PowerShell runtime| Required| Required| Required
Shared profile modules| Required| Required| Required
Platform extension| "windows.ps1"| "linux.ps1"| "macos.ps1"
Platform-specific commands| Validate| Validate| Validate
Desktop integrations| Where supported| Where supported| Where supported
Headless operation| Where applicable| Required where applicable| Where applicable
Dependency installation| Script-specific| Script-specific| Script-specific
Lifecycle deployment| Validate| Validate| Validate

The project must document the support status of individual scripts rather than infer it from the shared runtime.

A platform is considered validated only when the relevant runtime and platform-specific acceptance tests have passed on that operating system.

---

6. Future considerations

The following are potential improvements, not current implementation commitments:

- More comprehensive automated cross-platform testing.
- Automated installation, update, and rollback tests.
- Improved structured diagnostic reporting.
- Optional profile component selection.
- Structured configuration backup and recovery.
- Additional optional tool integrations.
- Expanded release automation.
- Improved dependency verification.

A future item should enter the active TODO list only after its scope, dependencies, and acceptance criteria have been defined.

---

7. Roadmap completion criteria

The foundational roadmap is complete when "pwsh-config" provides:

- A stable installed PowerShell runtime.
- Shared functionality across Windows, Linux, and macOS.
- Clearly separated platform extensions.
- Safe installation, update, and removal.
- Protected personal customization.
- A validated modular profile sequence.
- Independent external tool management.
- Accurate and complete documentation.
- Repeatable lifecycle and regression testing.
- A maintainable release process.

Completion requires evidence. Implemented files, source reviews, and documented intentions must not be presented as validated runtime behavior.

8. Planning document responsibilities

The project planning documents have separate responsibilities:

Document| Responsibility
"roadmap.md"| Defines milestones, priorities, objectives, and completion criteria.
"todo.md"| Tracks actionable tasks, outstanding defects, and immediate work.
"plan.md"| Defines implementation order, dependencies, execution strategy, and validation gates.

These documents should reference one another rather than duplicate their contents.

- Promote work into "todo.md" when it becomes an actionable task.
- Use "plan.md" to determine implementation order and dependencies.
- Update milestone status in "roadmap.md" only when the corresponding evidence supports the change.
- Keep detailed command-level checks, file-specific changes, and implementation notes in the appropriate TODO or implementation-plan sections.

9. Guiding principle

The repository is the source. The installed profile is the runtime. Personal customization belongs to the user.

Shared modules provide common functionality. Platform extensions provide operating-system-specific behavior. Optional integrations extend the environment without making every tool a core dependency. Personal customization remains the final user-controlled layer.

Every implementation decision and roadmap milestone must preserve these boundaries.
