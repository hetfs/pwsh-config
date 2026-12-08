pwsh-config Documentation

Welcome to the pwsh-config documentation.

This documentation covers the project's architecture, installation and maintenance workflows, cross-platform behavior, tool integrations, customization, and contribution practices.

"pwsh-config" is a modular PowerShell configuration project built around three primary layers:

- Shared profile runtime: Provides common PowerShell functionality across supported platforms.
- Platform extensions: Add operating system-specific behavior for Windows, Linux, and macOS.
- Personal customization: Keeps user-owned preferences and customizations separate from managed runtime files.

The documentation is organized by responsibility so you can find the information you need without confusing architecture, operational procedures, practical guides, and development planning.

Start Here

Document| Description
"Architecture Overview" (./architecture/overview.md)| Understand the project's architecture, responsibilities, and design principles.
"Repository Layout" (./architecture/repository-layout.md)| Explore the repository structure and file ownership boundaries.
"Installation" (./operations/install.md)| Install and initialize the profile runtime.
"Cross-Platform Support" (./guides/cross-platform.md)| Understand Windows, Linux, and macOS support and platform-specific behavior.
"Customization" (./guides/customization.md)| Configure personal settings without modifying managed files.

Documentation

Architecture

Architecture documents explain the system's components, responsibilities, design decisions, and ownership boundaries.

- "Overview" (./architecture/overview.md)
- "Repository Layout" (./architecture/repository-layout.md)
- "Profile Runtime" (./architecture/profile-runtime.md)
- "Platform Layer" (./architecture/platform-layer.md)
- "Personalization" (./architecture/personalization.md)
- "Deployment" (./architecture/deployment.md)
- "Tooling" (./architecture/tooling.md)
- "Diagnostics" (./architecture/diagnostics.md)

Operations

Operational documentation covers the lifecycle of the installed profile, including installation, updates, removal, and troubleshooting.

- "Installation" (./operations/install.md)
- "Updating" (./operations/update.md)
- "Uninstallation" (./operations/uninstall.md)
- "Troubleshooting" (./operations/troubleshooting.md)

Guides

Guides provide practical instructions for using, configuring, and extending the profile and its supported tools.

General

- "Cross-Platform Support" (./guides/cross-platform.md)
- "Customization" (./guides/customization.md)
- "Keybindings" (./guides/keybindings.md)

Tool Guides

- "Yazi" (./guides/tools/yazi.md)
- "Yazi CLI and Package Management" (./guides/tools/yazi-cli.md)
- "Yazi Terminal Integration" (./guides/tools/yazi-terminal.md)
- "Yazi Plugins" (./guides/tools/yazi-plugins.md)
- "Starship" (./guides/tools/starship.md)

Contributing

Contributor documentation defines the conventions, templates, and workflows used to maintain and extend the project.

- "Contribution Conventions" (./contributing/conventions.md)
- "Module Template" (./contributing/module-template.md)
- "Changelog Generation" (./contributing/changelog-generation.md)

For repository-level contribution instructions, see "CONTRIBUTING.md" (../CONTRIBUTING.md).

Planning

Planning documents describe the project's direction, implementation sequence, priorities, and outstanding work.

- "Roadmap" (./planning/roadmap.md): Project milestones, objectives, and completion criteria.
- "Implementation Plan" (./planning/plan.md): Implementation sequence, dependencies, and validation strategy.
- "TODO" (./planning/todo.md): Outstanding tasks, defects, and follow-up work.

Platform Support

The project targets PowerShell 7 or newer on the following platforms:

- Windows
- Linux
- macOS

The shared profile runtime is designed for cross-platform use. However, this does not imply that every installer, dependency, platform extension, or external tool configuration supports every operating system.

Platform-specific requirements and limitations are documented in the relevant architecture, operations, and guide documents.

See "Cross-Platform Support" (./guides/cross-platform.md) for the platform support contract and implementation details.

Documentation Principles

Project documentation follows these principles:

- Accuracy: Describe implemented and verified behavior. Distinguish planned functionality from existing functionality.
- Clear ownership: Separate managed runtime files, user-owned customization, and external tool configuration.
- Cross-platform clarity: Identify shared PowerShell behavior, platform-specific implementations, and operating system requirements.
- Practical guidance: Provide commands and examples that reflect the current implementation.
- Maintainability: Keep architecture, operations, guides, contribution practices, and planning responsibilities separate.
- Consistency: Use descriptive headings, stable filenames, and valid relative links.
- Traceability: Ensure documented behavior can be related to source code, implementation decisions, and validation results.

Documentation Maintenance

When adding or updating documentation:

1. Place each document in the appropriate section.
2. Use descriptive, lowercase filenames with hyphens.
3. Update this index whenever a document is added, moved, renamed, or removed.
4. Verify relative links after structural changes.
5. Keep commands, examples, and file paths consistent with the current implementation.
6. Document platform requirements and limitations explicitly.
7. Distinguish implemented, tested, and planned functionality.
8. Avoid duplicating information already maintained in another authoritative document.

Documentation changes should be reviewed alongside relevant source code changes to keep the documentation synchronized with the repository and the behavior of the installed profile.

Guiding Principle

Document the implementation, preserve clear ownership boundaries, and keep the documentation aligned with the actual behavior of "pwsh-config".
