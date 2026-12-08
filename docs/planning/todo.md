pwsh-config — TODO refresh

Current repository assessment

Assessment date: 8 December 2026

This section records the latest repository inspection and separates implementation evidence from runtime verification. It does not declare platform behavior or installation workflows complete.

1. Immediate priority: repository inventory and runtime consistency

- [ ] FIX Reconcile the actual "profile/" inventory with the documented numbered module architecture.
  - The repository-layout document lists both "10-docker.ps1" and "10-eza.ps1".
  - It also lists "11-docker.ps1", "11-help.ps1", and "17-help.ps1".
  - Determine which files are active, obsolete, duplicated, or incorrectly documented.
  - Inspect the actual loader before changing filenames or numbering.
  - Do not renumber modules until the loading contract and migration impact are understood.
- [ ] VERIFY The loader's source-file inventory matches the files required by the current repository.
- [ ] VERIFY Bootstrap, deployment, and ownership manifests use the same authoritative inventory.
- [ ] VERIFY The root-level "Microsoft.PowerShell_profile.ps1" is a managed source file and not a generated artifact.
- [ ] VERIFY The three platform extensions contain the correct platform-specific implementations.
- [ ] FIX Correct any platform extension whose content was copied from another platform.

2. Diagnostics and help

- [x] IMPLEMENTED — source evidence The repository contains "docs/architecture/diagnostics.md".
- [ ] VERIFY Its diagnostic model matches the loader's actual state variables and recording functions.
- [ ] VERIFY "Get-ProfileStatus" reports loaded, skipped, and failed modules accurately.
- [ ] VERIFY "Get-ProfileHelp" reflects the actual available command inventory.
- [ ] VERIFY "Find-ProfileCommand" discovers the intended functions and aliases.
- [ ] REVIEW Decide whether "Write-PwshConfigDiagnostic" is still needed.
  - The current design already describes loader-level error and warning collection.
  - Do not introduce a second diagnostic system without a defined ownership and integration contract.
  - If module-level diagnostics are required, define how they feed the existing runtime state before implementing another helper.

3. Platform extensions

Linux

- [ ] REVIEW Reconcile the committed "profile.d/linux.ps1" with the latest revised implementation.
- [ ] VERIFY The extension registers no Linux-specific functions on Windows or macOS.
- [ ] VERIFY "Remove-ToTrash" supports paths with spaces, Unicode, and leading hyphens.
- [ ] REVIEW Ensure "-WhatIf" works even when neither "gio" nor "trash-put" is installed. Utility discovery should not prevent a preview-only operation.
- [ ] VERIFY Trash operations move items to the user's trash rather than permanently deleting them.
- [ ] VERIFY Native command failures are reported using the actual process exit code.
- [ ] VERIFY "Get-Uptime" and "Get-SystemInfo" return structured objects.
- [ ] VERIFY DNS cache behavior against supported resolver services.
- [ ] VERIFY Elevated PowerShell sessions work without redirecting password input through "sudo -S".
- [ ] VERIFY Headless Linux systems can load the extension without desktop-only dependencies.

macOS

- [ ] FIX Inspect "profile.d/macOS.ps1" before treating the macOS implementation as reviewed. The retrieved source begins with Linux-specific documentation and appears to contain Linux-specific implementation.
- [ ] VERIFY The macOS extension uses macOS-native system interfaces and commands.
- [ ] VERIFY Finder Trash integration handles spaces, Unicode, and newline characters.
- [ ] VERIFY Uptime and system information use macOS-native sources.
- [ ] VERIFY DNS cache operations use supported macOS commands and report privilege failures.
- [ ] VERIFY Elevated PowerShell sessions work correctly.
- [ ] VERIFY The loader, documentation, and filename consistently use "macOS.ps1".

Windows

- [ ] VERIFY The Windows extension loads only on Windows.
- [ ] VERIFY Recycle Bin operations preserve items rather than permanently deleting them.
- [ ] VERIFY System information and uptime return structured objects.
- [ ] VERIFY DNS cache operations work with the supported Windows commands.
- [ ] VERIFY Elevated PowerShell sessions work correctly.
- [ ] VERIFY Existing user-defined commands are not unintentionally overwritten.

4. Installer updates

"tre-setup.ps1"

- [x] IMPLEMENTED — source evidence The current repository version uses WinGet only.
- [x] IMPLEMENTED — source evidence The script documents that it does not use Scoop, Chocolatey, or another installation provider.
- [ ] VERIFY WinGet installation succeeds on a clean supported Windows installation.
- [ ] VERIFY Missing WinGet produces actionable installation guidance without invoking another package manager.
- [ ] VERIFY "-SkipWrapper" installs tre without changing the wrapper or PATH.
- [ ] VERIFY Existing user-owned wrapper content is preserved unless replacement is explicitly authorized.
- [ ] VERIFY Wrapper execution, editor integration, and generated aliases work.
- [ ] VERIFY Repeated execution is idempotent.
- [ ] DOCUMENT Update the tool guide to describe WinGet-only installation.

"tdf-setup.ps1"

- [x] IMPLEMENTED — source evidence The current script uses "cargo install --git".
- [x] IMPLEMENTED — source evidence The script documents Windows-only operation and its MSVC, LLVM, and fontconfig requirements.
- [ ] VERIFY Clean-machine installation succeeds with all required dependencies.
- [ ] VERIFY Each missing dependency produces actionable guidance.
- [ ] VERIFY Optional feature flags behave as documented.
- [ ] VERIFY Repeated installation and "-Force" behave as intended.
- [ ] DOCUMENT Keep tdf separate from the WinGet package inventory.

5. Documentation reconciliation

- [x] IMPLEMENTED — source evidence "docs/architecture/overview.md" exists.
- [x] IMPLEMENTED — source evidence "docs/architecture/repository-layout.md" exists.
- [x] IMPLEMENTED — source evidence "docs/architecture/diagnostics.md" exists.
- [x] IMPLEMENTED — source evidence "docs/operations/cross-platform.md" exists.
- [ ] DOCUMENT Create "docs/architecture/platform-layer.md".
- [ ] VERIFY "docs/architecture/diagnostics.md" matches the implementation.
- [ ] VERIFY "docs/architecture/repository-layout.md" matches the actual repository tree.
- [ ] VERIFY "docs/operations/cross-platform.md" accurately distinguishes shared runtime support from platform-specific scripts and dependencies.
- [ ] VERIFY All README documentation links resolve.
- [ ] FIX Reconcile the README architecture tree with the actual repository. Label it as a simplified layout if it intentionally omits files.
- [ ] FIX Reconcile the README Tool Integrations table with the tooling inventory, or explicitly label it as a representative subset.
- [ ] VERIFY README installation instructions describe the current implementation of "Get-ProfileStatus" and "Get-ProfileHelp".
- [ ] DOCUMENT Clarify active-development status and distinguish implemented features from planned capabilities.

6. Yazi and tool inventory

- [ ] VERIFY Inspect the current "yazi/" directory before documenting source-versus-deployment duplication.
- [ ] FIX Remove obsolete documentation describing directories that do not exist in the current repository.
- [ ] DOCUMENT Establish the authoritative Yazi configuration source and deployment destination.
- [ ] VERIFY The tooling inventory includes every file under "scripts/config-tools/" and "scripts/install-tools/".
- [ ] VERIFY Each tool is correctly classified as having or not having a shared profile module.
- [ ] DOCUMENT Add or reconcile guides for tre, tdf, and DuckDB.
- [ ] VERIFY Starship configuration files are actually selected by the configuration script before documenting them as active configuration variants.

7. Module review accuracy

- [ ] FIX Correct the module review table so "[x] REVIEW" means a detailed source review was completed.
- [ ] REVIEW Reassess modules currently marked reviewed but explicitly described as not reviewed in detail.
- [ ] VERIFY Review and runtime verification remain separate statuses.
- [ ] VERIFY Each module's documented public commands match its actual exported functions and aliases.
- [ ] VERIFY Module re-sourcing preserves user-owned commands and updates only module-owned commands.
- [ ] VERIFY Optional external tools are resolved as applications rather than being shadowed by aliases or functions.

8. Final validation

- [ ] VERIFY Run parser checks across every PowerShell source file.
- [ ] VERIFY Test the shared runtime in a clean PowerShell 7 session.
- [ ] VERIFY Test each platform extension on its actual operating system.
- [ ] VERIFY Test installation, update, and uninstallation workflows.
- [ ] VERIFY Test profile startup with optional tools missing.
- [ ] VERIFY Test profile startup with the repository unavailable.
- [ ] VERIFY Confirm that user-owned customization and profile content survive deployment and uninstallation.
- [ ] DOCUMENT Record the operating system, PowerShell version, commands executed, and observed results for each validation pass.

---

Status policy

Use these distinctions throughout the TODO:

Status| Meaning
Reviewed| Source code was inspected and design decisions were evaluated.
Implemented| The required code or documentation exists in the repository.
Verified| The behavior passed an applicable test.
Deferred| Work is intentionally postponed with a recorded reason.
Blocked| Work cannot proceed until a dependency or decision is resolved.

A source review does not imply runtime verification. An implementation does not imply cross-platform support. Documentation does not prove that the described behavior exists.

Working order

1. Reconcile the repository inventory and loader.
2. Resolve platform-extension source discrepancies.
3. Validate the shared runtime and diagnostics.
4. Validate deployment and lifecycle scripts.
5. Validate platform behavior independently.
6. Reconcile documentation with verified implementation.
7. Complete tool-specific testing and remaining legacy audits.

Keep the existing roadmap as the milestone plan. This TODO remains the actionable implementation and verification checklist.
