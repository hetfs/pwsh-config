Project Roadmap

Vision

"pwsh-config" is a modular PowerShell configuration project designed to provide a consistent, maintainable, and customizable shell environment across Windows, Linux, and macOS.

The project separates shared PowerShell functionality from operating-system-specific behavior, personal customization, and external tool management.

The long-term objective is to maintain a configuration that is:

- Portable: Shared runtime functionality works across supported operating systems.
- Modular: Profile functionality is organized into focused components.
- Customizable: Personal settings remain separate from managed configuration.
- Safe: Installation, updates, and removal protect user-owned data.
- Predictable: Profile startup remains lightweight and does not require network access.
- Maintainable: Scripts, architecture, and documentation follow consistent conventions.
- Extensible: Optional tool integrations do not complicate the core runtime.

Roadmap principles

Milestones are ordered by dependency rather than calendar date.

Completion requires implementation and appropriate validation. A file existing in the repository does not, by itself, mean its behavior has been fully tested.

The roadmap distinguishes:

- Implemented: Functionality exists in the repository.
- Validated: Relevant behavior has been tested.
- In progress: Work has started but acceptance criteria remain.
- Planned: Work has not yet been completed.
- Future: An idea that is not currently committed to implementation.

Roadmap overview

Phase| Milestone| Priority
1| Stabilize the shared runtime architecture| Critical
2| Complete safe installation and deployment| Critical
3| Protect personal customization| Critical
4| Validate all shared profile modules| High
5| Validate Windows, Linux, and macOS extensions| High
6| Standardize external tool management| High
7| Complete documentation and contributor experience| High
8| Establish automated and lifecycle testing| High
9| Establish release and maintenance practices| Medium

Phase 1 — Shared runtime architecture

Objective: Maintain a stable installed PowerShell runtime independent of the source repository.

Scope

- Keep shared functionality under "profile/".
- Maintain an explicit module loading sequence.
- Resolve managed files relative to the installed runtime.
- Keep startup independent of the repository checkout location.
- Avoid downloads, installations, and updates during profile startup.
- Keep optional integrations independent.
- Maintain centralized diagnostics.
- Preserve predictable behavior when optional modules or external tools are unavailable.

Completion criteria

- The installed profile works without the source repository being present.
- Runtime paths resolve from the installed location.
- Shared modules load in a predictable order.
- Missing optional dependencies do not unnecessarily prevent startup.
- Startup does not perform network or installation operations.
- Module failures are reported accurately.

Phase 2 — Safe installation and deployment

Objective: Provide reliable installation, update, and deployment workflows.

Scope

- Keep "bootstrap.ps1", "setup.ps1", "setprofile.ps1", and "uninstall.ps1" responsible for distinct lifecycle operations.
- Deploy only files owned by the project.
- Validate installation sources and prerequisites.
- Maintain an installation manifest.
- Detect modified managed files.
- Preserve unrelated profile content.
- Create and verify backups.
- Stage changes before deployment.
- Verify deployment and support rollback.
- Keep dependency installation separate from profile deployment.

Completion criteria

- Fresh installation works from different source locations.
- Repeated deployment is safe.
- Updates preserve user-owned configuration.
- Modified managed files are not silently overwritten.
- Failed deployments recover safely.
- Uninstallation removes only the intended managed loader.
- The user's PowerShell profile directory is never deleted wholesale.

Platform boundaries

The shared deployment architecture should support the intended PowerShell environments, while individual bootstrap and dependency-installation scripts must document their actual platform limitations.

The Windows-oriented "setup.ps1" must not be presented as a universal Linux or macOS installer.

Phase 3 — Personal customization

Objective: Keep user-owned configuration independent of the managed runtime.

Scope

- Standardize on "HETFSCustom.ps1".
- Load personal customization after shared and platform-specific modules.
- Preserve an existing customization file during deployment and updates.
- Exclude personal customization from managed runtime removal.
- Support personal functions, aliases, environment variables, and optional imports.
- Keep machine-specific settings out of managed modules.

Completion criteria

- Personal customization loads last.
- Existing customization survives updates.
- Users can override managed defaults where appropriate.
- Installation and uninstallation preserve the customization file.
- Personal settings do not depend on the repository checkout path.

Phase 4 — Shared profile module validation

Objective: Ensure that every managed shared module has a clear responsibility and predictable behavior.

Current module inventory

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

Scope

Review and validate:

- "00-core.ps1" — shared infrastructure and diagnostics.
- "01-environment.ps1" — environment configuration.
- "02-editor.ps1" — editor selection and integration.
- "03-aliases.ps1" — aliases and command conflict handling.
- "04-functions.ps1" — general-purpose functions.
- "05-navigation.ps1" — navigation and filesystem helpers.
- "06-git.ps1" — Git integration.
- "07-psreadline.ps1" — interactive line editing and history.
- "08-completions.ps1" — command completion.
- "09-prompt.ps1" — native and optional Starship prompt integration.
- "10-eza.ps1" — optional eza integration.
- "11-docker.ps1" — optional Docker integration.
- "12-bat.ps1" — optional bat integration.
- "13-ripgrep.ps1" — optional ripgrep integration.
- "14-delta.ps1" — optional Git pager integration.
- "15-fzf.ps1" — optional fuzzy-finding integration.
- "16-zoxide.ps1" — optional directory navigation integration.
- "17-help.ps1" — profile help and diagnostics commands.

Completion criteria

- All modules pass PowerShell syntax validation.
- Each module has a documented responsibility.
- Shared helpers are available before dependent modules load.
- Optional integrations behave safely when dependencies are absent.
- Loading failures are recorded consistently.
- Repeated profile loading does not create duplicate initialization.
- The module inventory agrees with the loader and deployment manifest.

Phase 5 — Cross-platform extensions

Objective: Keep operating-system-specific behavior separate from shared profile functionality.

Target structure

profile.d/
├── windows.ps1
├── linux.ps1
└── macOS.ps1

Windows

Maintain Windows-specific functionality in "profile.d/windows.ps1".

Review:

- Windows environment configuration.
- Windows-specific system helpers.
- Recycle Bin integration.
- Windows administration helpers.
- Dependencies on Windows-native commands.

Linux

Maintain Linux-specific functionality in "profile.d/linux.ps1".

Review:

- Linux environment configuration.
- Trash integration and desktop utility dependencies.
- System information and uptime.
- DNS cache management.
- Administrative command integration.
- Compatibility with desktop and headless environments.

macOS

Maintain macOS-specific functionality in "profile.d/macOS.ps1".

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
- Platform-specific dependencies are checked.
- Missing optional platform utilities do not unnecessarily break startup.
- Platform behavior is tested on its corresponding operating system.
- The loader, deployment manifest, and documentation use consistent filenames.

Phase 6 — External tool management

Objective: Keep tool installation, configuration, and runtime integration separate.

Tool configuration

Maintain focused configuration workflows for:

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

Maintain dedicated installation workflows for applicable tools and dependencies.

The Windows dependency workflow in "setup.ps1" remains distinct from the focused installation scripts under "scripts/install-tools/".

Architecture requirements

- Installation must not be performed during profile startup.
- Configuration scripts must identify their target files and persistent changes.
- Existing user configuration must be preserved where required.
- Destructive operations must have clear safeguards.
- Missing executables must be handled explicitly.
- Tool configuration must remain independent of the shared runtime.
- Cross-platform installation claims must reflect actual script support.

Completion criteria

- Each tool has a clear configuration owner.
- Installation and configuration are separate operations.
- Repeated configuration is safe.
- Runtime integrations remain optional.
- Windows-specific workflows are clearly identified.
- Tool documentation reflects actual script behavior.

Phase 7 — Documentation and contributor experience

Objective: Provide accurate documentation for users and contributors.

Documentation structure

The documentation refactor uses the following organization:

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
- Explain runtime and personal customization ownership.
- Document installation and lifecycle behavior.
- Provide tool-specific guides.
- Establish consistent contribution conventions.
- Document changelog generation using "cliff.toml".
- Remove stale paths and outdated instructions.
- Keep documentation aligned with actual implementation.

Completion criteria

- Every planned document has been reviewed.
- Internal links resolve correctly.
- Code examples match the supported implementation.
- Platform support statements are accurate.
- Documentation distinguishes implemented behavior from planned work.
- Vale and other configured documentation checks pass.

Phase 8 — Testing and reliability

Objective: Establish repeatable validation for runtime behavior and lifecycle operations.

Runtime testing

- Validate all shared module syntax.
- Test normal startup.
- Test repeated profile reload.
- Test missing optional tools.
- Test module failure reporting.
- Test personal customization loading.
- Test offline startup.
- Test PATH handling.
- Test Windows, Linux, and macOS extension selection.

Lifecycle testing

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

Evaluate automated validation for:

- PowerShell parsing.
- PSScriptAnalyzer.
- Runtime smoke tests.
- Installation and deployment tests.
- Documentation linting.
- Cross-platform GitHub Actions workflows.

Automation should be introduced incrementally. It must not replace meaningful runtime testing.

Completion criteria

- Validation covers the main profile lifecycle.
- Tests are repeatable.
- Platform-specific tests run on the corresponding operating systems.
- Failures are reported clearly.
- Validation claims are supported by actual test results.

Phase 9 — Release and maintenance

Objective: Establish a consistent and maintainable release process.

Scope

- Define versioning conventions.
- Maintain "cliff.toml".
- Generate and review changelog entries.
- Document breaking changes.
- Provide upgrade guidance.
- Review managed file inventory changes.
- Maintain installation compatibility.
- Keep documentation synchronized with implementation.
- Track platform compatibility changes.

Completion criteria

- Releases have clear version information.
- Changelog entries accurately represent changes.
- Upgrade instructions are available.
- Breaking changes are documented.
- Release artifacts reflect the tested implementation.

Future considerations

The following are potential improvements, not current commitments:

- More comprehensive automated cross-platform testing.
- Automated installation and rollback tests.
- Improved diagnostic reporting.
- Optional profile component selection.
- Structured configuration backup and recovery.
- Additional optional tool integrations.
- Expanded release automation.
- Improved dependency verification.

Promote a future item to the active TODO list only after defining its scope and acceptance criteria.

Definition of completion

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

Guiding principle

The repository is the source. The installed profile is the runtime. Personal customization belongs to the user.

Shared modules provide common functionality. Platform extensions provide operating-system-specific behavior. Optional integrations extend the environment without making every tool a core dependency. Personal customization remains the final user-controlled layer.

Every roadmap milestone should preserve these boundaries.
