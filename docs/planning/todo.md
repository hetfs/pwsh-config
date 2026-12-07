pwsh-config — TODO

Purpose

This document tracks actionable implementation, validation, review, and documentation work for "pwsh-config".

Use this file for work that can be completed and verified. Use ""roadmap.md"" (./roadmap.md) for project milestones and completion criteria.

The repository is the source of managed configuration. The installed PowerShell profile is the runtime. "HETFSCustom.ps1" is the independent personal customization layer.

The project targets PowerShell 7+ on Windows, Linux, and macOS. Cross-platform support must be evaluated at the feature level. Windows-oriented installation scripts must not be described as universal installation workflows.

Status conventions

Use these labels when tracking work:

- VERIFY — Inspect the implementation and test its behavior.
- FIX — Correct a confirmed defect.
- ADD — Implement an approved missing capability.
- IMPROVE — Enhance existing behavior without replacing working functionality unnecessarily.
- REVIEW — Evaluate an unresolved design or compatibility decision.
- DOCUMENT — Update documentation to match verified behavior.
- REMOVE — Remove an obsolete or unsafe feature after documenting the reason.

Do not mark an item complete because a file, function, or documentation reference exists. Record the evidence from source inspection or testing.

---

1. Priority work

1.1 Installation consistency

- [ ] FIX Align "bootstrap.ps1" project-root validation with the current managed profile module inventory.
- [ ] VERIFY Bootstrap accepts the current repository layout.
- [ ] VERIFY Bootstrap and "setprofile.ps1" agree on required source files.
- [ ] VERIFY "profile.d/" files are included in deployment and ownership tracking.
- [ ] VERIFY Repeated deployment preserves user-owned files.
- [ ] VERIFY Installation and update failures leave the installed profile in a consistent state.
- [ ] VERIFY Repository relocation does not affect the installed runtime.
- [ ] VERIFY Normal startup works when the repository is unavailable or the machine is offline.

1.2 Runtime and platform loading

- [ ] VERIFY The complete shared module sequence loads in the documented order.
- [ ] VERIFY Core initialization failures are reported accurately.
- [ ] VERIFY Optional module failures do not block unrelated modules.
- [ ] VERIFY Exactly one matching platform extension is selected.
- [ ] VERIFY Missing platform extensions are handled safely.
- [ ] VERIFY Platform extension failures appear in diagnostics.
- [ ] VERIFY "HETFSCustom.ps1" is attempted after managed configuration.
- [ ] VERIFY Repeated profile loading does not create duplicate initialization or unwanted state.
- [ ] VERIFY Startup performs no installation, network update, or destructive maintenance.

1.3 Diagnostics

- [ ] VERIFY "Get-ProfileStatus" reports the current runtime state accurately.
- [ ] VERIFY "Get-ProfileHelp" reflects the actual command inventory.
- [ ] VERIFY "Find-ProfileCommand" discovers intended functions and aliases.
- [ ] VERIFY Loaded, skipped, and failed module information is consistent.
- [ ] VERIFY Optional tool warnings are useful and not excessive.
- [ ] IMPROVE Missing-module diagnostics where the current messages are insufficient.

1.4 Uninstallation safety

- [ ] VERIFY The uninstaller removes only the loader it recognizes as managed.
- [ ] VERIFY Modified or user-owned profile content is preserved.
- [ ] VERIFY "HETFSCustom.ps1", runtime files, backups, modules, and scripts remain untouched.
- [ ] DOCUMENT The current uninstaller's exact-match behavior and manual cleanup boundaries.
- [ ] REVIEW Whether a separate, explicit runtime cleanup operation is needed. Do not broaden the existing uninstaller without an approved ownership model.

---

2. Shared profile runtime

Maintain the existing numbered module architecture under "profile/". Do not introduce another module layout or renumber files without an approved migration.

2.1 Module validation

- [ ] VERIFY "00-core.ps1" — shared infrastructure and foundational helpers.
- [ ] VERIFY "01-environment.ps1" — environment configuration.
- [ ] VERIFY "02-editor.ps1" — editor selection and integration.
- [ ] VERIFY "03-aliases.ps1" — aliases and native-command preservation.
- [ ] VERIFY "04-functions.ps1" — general-purpose functions.
- [ ] VERIFY "05-navigation.ps1" — navigation functionality.
- [ ] VERIFY "06-git.ps1" — Git integration.
- [ ] VERIFY "07-psreadline.ps1" — editing, history, and keybindings.
- [ ] VERIFY "08-completions.ps1" — command completion.
- [ ] VERIFY "09-prompt.ps1" — prompt initialization and fallback behavior.
- [ ] VERIFY "10-eza.ps1" — eza integration.
- [ ] VERIFY "11-docker.ps1" — Docker integration.
- [ ] VERIFY "12-bat.ps1" — bat integration.
- [ ] VERIFY "13-ripgrep.ps1" — ripgrep integration.
- [ ] VERIFY "14-delta.ps1" — Delta integration.
- [ ] VERIFY "15-fzf.ps1" — fzf integration.
- [ ] VERIFY "16-zoxide.ps1" — zoxide integration.
- [ ] VERIFY "17-help.ps1" — profile help and command discovery.

2.2 Shared module standards

- [ ] VERIFY Each module has one clear responsibility.
- [ ] VERIFY Shared helpers are available before dependent modules execute.
- [ ] VERIFY Optional integrations check command availability.
- [ ] VERIFY Missing external tools do not block unrelated modules.
- [ ] VERIFY Modules do not install or update external applications during startup.
- [ ] VERIFY PATH additions are repeatable and avoid duplicates.
- [ ] VERIFY Functions and aliases do not unintentionally shadow essential PowerShell commands.
- [ ] VERIFY Error handling and diagnostic messages are consistent.
- [ ] VERIFY Module loading remains predictable across supported platforms.

---

3. Platform extensions

Keep operating-system-specific configuration under "profile.d/".

3.1 Windows

- [ ] VERIFY "profile.d/windows.ps1" loads only on Windows.
- [ ] VERIFY Windows-specific environment and PATH configuration.
- [ ] VERIFY Windows Terminal integration.
- [ ] VERIFY Windows system utility functions.
- [ ] VERIFY Optional Windows applications are detected before use.
- [ ] VERIFY Windows-specific failures are reported without disrupting shared modules.

3.2 Linux

- [ ] VERIFY "profile.d/linux.ps1" loads only on Linux.
- [ ] VERIFY Linux environment and PATH configuration.
- [ ] VERIFY Trash integration and its available utility dependencies.
- [ ] VERIFY Uptime and system information commands.
- [ ] VERIFY DNS cache operations across supported service managers.
- [ ] VERIFY Elevated shell behavior and "sudo" availability.
- [ ] VERIFY Headless and server environments do not require desktop-only utilities.

3.3 macOS

- [ ] VERIFY "profile.d/macOS.ps1" loads only on macOS.
- [ ] VERIFY macOS environment and PATH configuration.
- [ ] VERIFY Homebrew initialization where applicable.
- [ ] VERIFY Finder-based Trash integration.
- [ ] VERIFY Uptime and system information commands.
- [ ] VERIFY DNS cache operations.
- [ ] VERIFY Elevated shell behavior and "sudo" availability.

3.4 Cross-platform standards

- [ ] VERIFY Platform extensions contain only platform-appropriate behavior.
- [ ] VERIFY Shared functionality is not unnecessarily duplicated.
- [ ] VERIFY Optional platform commands are guarded.
- [ ] VERIFY Platform extensions do not install or update tools.
- [ ] VERIFY Platform extensions do not perform destructive maintenance during startup.
- [ ] VERIFY Only the matching extension is loaded per session.
- [ ] VERIFY The exact filename casing "macOS.ps1" is preserved.
- [ ] DOCUMENT Platform-specific limitations and dependencies.

---

4. Personal customization

"HETFSCustom.ps1" must remain independent of managed runtime files.

- [ ] VERIFY No obsolete "HFCustom.ps1" references remain.
- [ ] VERIFY Existing personal aliases, functions, and environment variables load correctly.
- [ ] VERIFY Personal customization errors are reported accurately.
- [ ] VERIFY Personal functions can intentionally extend or override managed functions.
- [ ] VERIFY Platform-specific preferences can be added without modifying managed modules.
- [ ] DOCUMENT Supported override patterns and naming conventions.
- [ ] VERIFY Installation and updates preserve existing customization.
- [ ] VERIFY Uninstallation leaves personal customization untouched.

Reference: ""../guides/customization.md"" (../guides/customization.md).

---

5. Legacy feature audit

Review useful functionality from the previous profile before deciding whether to retain, redesign, replace, or remove it.

For each feature:

1. Identify the original behavior.
2. Inspect the current implementation.
3. Decide where the feature belongs.
4. Identify dependencies and platform limitations.
5. Implement or document an approved replacement.
6. Add help and command discovery entries where appropriate.
7. Test the behavior.
8. Document intentionally removed functionality.

5.1 Profile and editor workflows

- [ ] REVIEW Legacy "Update-Profile" behavior.
- [ ] REVIEW Legacy "Update-PowerShell" behavior as an explicit maintenance command.
- [ ] VERIFY Profile editing targets the installed profile.
- [ ] VERIFY Editor selection and fallback behavior.
- [ ] VERIFY Neovim preference when available.
- [ ] VERIFY "$EDITOR" consistency.
- [ ] VERIFY Profile reload behavior.
- [ ] REVIEW Legacy "vim" and "ep" shortcuts.

PowerShell must never install or upgrade itself automatically during profile startup.

5.2 File and text utilities

- [ ] REVIEW "touch", "ff", "unzip", "grep", "sed", "which", "head", and "tail".
- [ ] REVIEW "nf" and "mkcd".
- [ ] REVIEW Trash and Recycle Bin command behavior.
- [ ] REVIEW Legacy "hb" file-sharing behavior.
- [ ] VERIFY Paths containing spaces and relative paths.
- [ ] VERIFY Pipeline input where supported.
- [ ] VERIFY Destructive operations have clear and predictable safeguards.

5.3 System and process utilities

- [ ] REVIEW Uptime and system information aliases.
- [ ] REVIEW Disk usage helpers.
- [ ] REVIEW Process search and termination shortcuts.
- [ ] REVIEW Elevated terminal launchers and legacy "su" behavior.
- [ ] VERIFY Argument quoting and missing-process handling.
- [ ] VERIFY Native commands are not replaced without a clear reason.

5.4 Network and clipboard utilities

- [ ] REVIEW Public IP lookup functionality.
- [ ] VERIFY DNS cache flushing on each supported platform.
- [ ] REVIEW Clipboard copy and retrieval functionality.
- [ ] VERIFY Network and clipboard errors are handled clearly.
- [ ] VERIFY Network operations run only when explicitly invoked.

5.5 Windows maintenance

- [ ] REVIEW Legacy "Clear-Cache" behavior.
- [ ] REVIEW WinUtil release and development launchers.
- [ ] VERIFY Remote script execution is documented safely.
- [ ] VERIFY Cleanup targets are explicit and constrained.
- [ ] VERIFY Destructive maintenance requires appropriate safeguards.
- [ ] VERIFY Maintenance commands remain outside automatic startup.

5.6 Navigation and Git

- [ ] VERIFY Documents and Desktop navigation shortcuts where retained.
- [ ] VERIFY Project-directory navigation where retained.
- [ ] VERIFY zoxide integration and management commands.
- [ ] VERIFY Git status, staging, commit, push, and pull shortcuts.
- [ ] VERIFY Git clone convenience functions.
- [ ] REVIEW Combined add-and-commit and add-commit-push workflows.
- [ ] VERIFY Commit messages containing spaces.
- [ ] VERIFY No shortcut stages, commits, or pushes unexpected content.
- [ ] DOCUMENT The staging scope of each Git shortcut.

Git profile functionality belongs in "profile/06-git.ps1". Navigation functionality belongs in the appropriate shared navigation or tool integration module.

5.7 PSReadLine and completions

- [ ] VERIFY Editing mode and keybindings.
- [ ] VERIFY History deduplication and maximum history count.
- [ ] VERIFY Prediction source and display style.
- [ ] VERIFY Syntax highlighting and menu completion.
- [ ] REVIEW Sensitive-command history filtering.
- [ ] DOCUMENT That keyword filtering cannot guarantee secrets are excluded.
- [ ] VERIFY Git, npm, Deno, and .NET CLI completion where supported.
- [ ] VERIFY Native completion behavior is preserved where possible.
- [ ] VERIFY Missing commands do not cause startup errors.

5.8 Prompt and tool integrations

- [ ] VERIFY Native PowerShell prompt fallback.
- [ ] VERIFY Starship initialization and configuration selection.
- [ ] VERIFY Prompt initialization does not run more than once.
- [ ] VERIFY Administrator-session indication where supported.
- [ ] VERIFY Terminal title behavior.
- [ ] VERIFY eza listing modes and aliases.
- [ ] VERIFY bat theme and command behavior.
- [ ] VERIFY ripgrep search helpers.
- [ ] VERIFY Delta pager behavior and environment restoration.
- [ ] VERIFY fzf preview, selection, and keybindings.
- [ ] VERIFY Docker helpers and command availability.
- [ ] VERIFY zoxide initialization and environment handling.

Optional integrations must remain isolated. Missing tools must not prevent unrelated profile functionality from loading.

---

6. Installation and lifecycle scripts

"bootstrap.ps1"

- [ ] VERIFY Windows-oriented bootstrap responsibilities.
- [ ] VERIFY Project archive download and temporary-file cleanup.
- [ ] VERIFY "-Branch" behavior.
- [ ] VERIFY "-SkipDependencies" and "-SkipProfile".
- [ ] VERIFY "-KeepDownload" behavior.
- [ ] VERIFY "-WhatIf" behavior.
- [ ] FIX Project-root validation to match the current managed file inventory.
- [ ] VERIFY Bootstrap delegates profile deployment to "setprofile.ps1".

"setup.ps1"

- [ ] VERIFY Windows-only dependency installation behavior.
- [ ] VERIFY WinGet package declarations.
- [ ] VERIFY Terminal-Icons installation scope.
- [ ] VERIFY "YAZI_FILE_ONE" configuration.
- [ ] VERIFY Repeated setup behavior.
- [ ] VERIFY Optional dependency handling.
- [ ] VERIFY Dedicated tool installers are not duplicated in the main setup inventory.

"setprofile.ps1"

- [ ] VERIFY Source repository and required file validation.
- [ ] VERIFY Current-host "$PROFILE" resolution.
- [ ] VERIFY Managed runtime deployment.
- [ ] VERIFY "profile.d/" deployment and ownership tracking.
- [ ] VERIFY Manifest ownership and hash checks.
- [ ] VERIFY Existing managed-file modification detection.
- [ ] VERIFY Backup, staging, verification, and rollback behavior.
- [ ] VERIFY "-WhatIf" and "-Confirm" behavior.
- [ ] VERIFY Repeated installation and update behavior.
- [ ] VERIFY User-owned files remain untouched.

"uninstall.ps1"

- [ ] VERIFY Managed loader identification.
- [ ] VERIFY Refusal behavior when the profile has been modified.
- [ ] VERIFY "-WhatIf" and "-Confirm" behavior.
- [ ] VERIFY Unrelated profile content remains intact.
- [ ] VERIFY Runtime files and personal customization remain untouched.
- [ ] DOCUMENT Manual cleanup requirements separately from loader removal.

---

7. Tool configuration and installation

7.1 Configuration scripts

- [ ] VERIFY "bat-config.ps1".
- [ ] VERIFY "duckdb-config.ps1".
- [ ] VERIFY "eza-config.ps1".
- [ ] VERIFY "fzf-config.ps1".
- [ ] VERIFY "git-config.ps1".
- [ ] VERIFY "PowerShell-native.ps1".
- [ ] VERIFY "starship-config.ps1".
- [ ] VERIFY "tldr-config.ps1".
- [ ] VERIFY "win-terminal-cfg.ps1".
- [ ] VERIFY Yazi terminal integration scripts.
- [ ] VERIFY "yt-dlp-config.ps1".
- [ ] VERIFY "zoxide-config.ps1".

7.2 Installation scripts

- [ ] VERIFY "bat-setup.ps1".
- [ ] VERIFY "eza-setup.ps1".
- [ ] VERIFY "fzf-setup.ps1".
- [ ] VERIFY "nerd-fonts-install.ps1".
- [ ] VERIFY "usvg-win-64-install.ps1".
- [ ] VERIFY "yazi-alt-install.ps1".
- [ ] VERIFY "yazi-dependencies-instal.ps1".
- [ ] VERIFY "yazi-plugins-install.ps1".

7.3 Shared standards

- [ ] VERIFY Required commands and paths.
- [ ] VERIFY Repeatable execution.
- [ ] VERIFY Existing user configuration is preserved where required.
- [ ] VERIFY Backups precede destructive changes.
- [ ] VERIFY Scripts modify only intended files.
- [ ] VERIFY Missing tools and dependencies are handled clearly.
- [ ] VERIFY Installation and configuration remain separate operations.
- [ ] VERIFY Platform-specific requirements are explicit.
- [ ] DOCUMENT Ownership boundaries for scripts that modify PowerShell profile files.

---

8. Starship configuration

- [ ] VERIFY "starship/01-starship.toml".
- [ ] VERIFY "starship/03-starship.toml".
- [ ] VERIFY "starship/default-starship.toml".
- [ ] DOCUMENT The purpose of each configuration variant.
- [ ] VERIFY Actual selection and deployment behavior in "starship-config.ps1".
- [ ] VERIFY Integration with "profile/09-prompt.ps1".
- [ ] VERIFY User-owned configuration is preserved where required.
- [ ] VERIFY Native PowerShell prompt remains available as the default.
- [ ] VERIFY Startup remains safe when Starship is unavailable.

Do not document a configuration variant as automatically selected unless the implementation confirms it.

---

9. Documentation

9.1 Project entry points

- [ ] DOCUMENT Root "README.md" as the concise project landing page.
- [ ] DOCUMENT Installation prerequisites and supported PowerShell versions.
- [ ] DOCUMENT The installed runtime and repository relationship.
- [ ] DOCUMENT Windows, Linux, and macOS support boundaries.
- [ ] DOCUMENT Links to architecture, operations, guides, and contribution documentation.
- [ ] DOCUMENT Root "CONTRIBUTING.md" as the contributor entry point.

9.2 Architecture and operations

- [ ] DOCUMENT Shared profile module responsibilities.
- [ ] DOCUMENT Platform extension selection and loading order.
- [ ] DOCUMENT Personal customization ownership.
- [ ] DOCUMENT Managed versus user-owned files.
- [ ] DOCUMENT Installation, update, and uninstallation boundaries.
- [ ] DOCUMENT Startup versus maintenance operations.
- [ ] DOCUMENT External tool installation and configuration boundaries.
- [ ] VERIFY Architecture documentation matches the current repository.

9.3 Planning documents

- [ ] Keep "docs/planning/roadmap.md" focused on milestones and completion criteria.
- [ ] Keep "docs/planning/todo.md" focused on actionable work.
- [ ] Keep the project plan focused on broader decisions and sequencing.
- [ ] Separate unresolved decisions from implementation tasks.
- [ ] Remove completed items from the active TODO after verifying their evidence.
- [ ] Preserve the existing planning documents during migration until replacements and references are validated.

9.4 Tool and customization guides

- [ ] VERIFY Tool names, paths, and commands in tool documentation.
- [ ] DOCUMENT Installation and configuration as separate operations.
- [ ] DOCUMENT Yazi configuration ownership and terminal integration.
- [ ] DOCUMENT Starship configuration variants and selection behavior.
- [ ] DOCUMENT Supported personal customization patterns.
- [ ] REMOVE Outdated instructions only after checking for references.

9.5 Documentation quality

- [ ] Use consistent Markdown headings and relative links.
- [ ] Validate internal links after file moves.
- [ ] Keep code examples aligned with actual scripts and functions.
- [ ] Avoid claiming unverified platform support or test results.
- [ ] Run Vale and spelling checks where configured.
- [ ] Validate Docusaurus compatibility and navigation structure.

---

10. Testing and validation

10.1 Installation lifecycle

- [ ] Test installation into a clean profile directory.
- [ ] Test installation over an existing profile.
- [ ] Test installation with an existing "HETFSCustom.ps1".
- [ ] Test repeated installation.
- [ ] Test update deployment and backup creation.
- [ ] Test repository relocation.
- [ ] Test installation from a different working directory.
- [ ] Test installation with optional tools missing.
- [ ] Test without administrator privileges where supported.
- [ ] Test interrupted deployment and rollback behavior.
- [ ] Test uninstallation with an unchanged managed loader.
- [ ] Test uninstallation with modified profile content.

10.2 Startup and diagnostics

- [ ] Test normal startup.
- [ ] Test offline startup.
- [ ] Test startup with the repository unavailable.
- [ ] Test startup with optional tools missing.
- [ ] Test startup when a shared module fails.
- [ ] Test startup when a platform extension fails.
- [ ] Test startup when "HETFSCustom.ps1" contains an error.
- [ ] Verify diagnostics report each failure accurately.
- [ ] Verify optional failures do not block unrelated modules.
- [ ] Verify no installation or update operation runs during startup.
- [ ] Verify no destructive maintenance runs during startup.

10.3 Platform matrix

- [ ] Validate shared runtime behavior on Windows.
- [ ] Validate shared runtime behavior on Linux.
- [ ] Validate shared runtime behavior on macOS.
- [ ] Verify Windows selects only "profile.d/windows.ps1".
- [ ] Verify Linux selects only "profile.d/linux.ps1".
- [ ] Verify macOS selects only "profile.d/macOS.ps1".
- [ ] Verify missing platform files are handled safely.
- [ ] Verify optional platform dependencies are handled safely.
- [ ] Verify personal customization loads after managed configuration on each platform.

10.4 Tool integrations

- [ ] Test each configuration script independently.
- [ ] Test repeated execution.
- [ ] Test missing-tool handling.
- [ ] Test backup and recovery behavior.
- [ ] Verify only intended files change.
- [ ] Verify tool integrations do not interfere with profile startup.
- [ ] Test Starship, eza, bat, ripgrep, Delta, fzf, Docker, and zoxide integrations.

10.5 Validation evidence

For each validation task, record:

- File or component tested.
- PowerShell version and operating system.
- Parser or static validation result.
- Runtime behavior tested.
- Dependencies available during testing.
- Tests not performed.
- Known limitations or failures.

Do not report a test as passed unless it was actually run.

---

11. Repository quality and maintenance

- [ ] VERIFY ".editorconfig" conventions.
- [ ] VERIFY PowerShell scripts target the documented minimum version.
- [ ] VERIFY Parser errors and warnings.
- [ ] VERIFY Approved PowerShell verbs and naming conventions.
- [ ] VERIFY Error handling and strict-mode compatibility where applicable.
- [ ] VERIFY No unintended hardcoded user-specific paths remain.
- [ ] VERIFY Destructive operations are explicit and guarded.
- [ ] VERIFY Security-sensitive commands and remote execution workflows.
- [ ] VERIFY "cliff.toml" and changelog generation instructions.
- [ ] VERIFY Documentation and repository structure remain synchronized.
- [ ] REVIEW Obsolete scripts, files, and references before removal.
- [ ] DOCUMENT Platform compatibility changes in release notes.

---

12. Completion criteria

The active TODO can be considered complete when:

- [ ] Installation, update, and uninstallation behavior has been validated.
- [ ] The installed runtime works independently of the repository.
- [ ] Shared modules have passed the required syntax and runtime checks.
- [ ] Windows, Linux, and macOS platform behavior has been validated or explicitly deferred.
- [ ] Diagnostics and help match the implementation.
- [ ] Personal customization is preserved across lifecycle operations.
- [ ] Tool configuration scripts have been reviewed and tested independently.
- [ ] Useful legacy features have been audited and assigned a clear disposition.
- [ ] Documentation matches the actual implementation.
- [ ] All completion claims have supporting validation evidence.

---

Working principle

Preserve what works. Verify before changing. Add only confirmed missing features.

Keep the shared runtime, platform extensions, personal customization, deployment scripts, and external tool configuration within their defined ownership boundaries. Complete and validate one focused change at a time.
