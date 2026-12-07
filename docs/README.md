pwsh-config Documentation

Welcome to the "pwsh-config" documentation.

This documentation explains the project's architecture, installation and maintenance workflows, cross-platform behavior, tool integrations, and contribution practices.

"pwsh-config" is a modular PowerShell configuration project built around a shared profile runtime, platform-specific extensions, and a separate personal customization layer.

Start Here

Document| Description
"Architecture Overview" (./architecture/overview.md)| Understand the project's architecture, responsibilities, and design principles.
"Repository Layout" (./architecture/repository-layout.md)| Explore the repository structure and ownership boundaries.
"Installation" (./operations/install.md)| Install the profile runtime.
"Cross-Platform Support" (./guides/cross-platform.md)| Understand Windows, macOS, and Linux support.
"Customization" (./guides/customization.md)| Configure personal settings without modifying managed files.

Documentation

Architecture

Architecture documents describe the system's components, responsibilities, and boundaries.

- "Overview" (./architecture/overview.md)
- "Repository Layout" (./architecture/repository-layout.md)
- "Profile Runtime" (./architecture/profile-runtime.md)
- "Platform Layer" (./architecture/platform-layer.md)
- "Personalization" (./architecture/personalization.md)
- "Deployment" (./architecture/deployment.md)
- "Tooling" (./architecture/tooling.md)
- "Diagnostics" (./architecture/diagnostics.md)

Operations

Operational documents explain how to install, update, remove, and troubleshoot the project.

- "Installation" (./operations/install.md)
- "Updating" (./operations/update.md)
- "Uninstallation" (./operations/uninstall.md)
- "Troubleshooting" (./operations/troubleshooting.md)

Guides

Guides provide practical instructions for using and customizing the profile.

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

Contributor documentation defines the conventions and workflows for maintaining the project.

- "Contribution Conventions" (./contributing/conventions.md)
- "Module Template" (./contributing/module-template.md)
- "Changelog Generation" (./contributing/changelog-generation.md)

For repository-level contribution instructions, see the root "CONTRIBUTING.md" (../CONTRIBUTING.md).

Planning

Planning documents describe project direction, implementation work, and outstanding tasks.

- "Roadmap" (./planning/roadmap.md)
- "Implementation Plan" (./planning/plan.md)
- "TODO" (./planning/todo.md)

Documentation Principles

The documentation follows these principles:

- Accuracy: Document implemented behavior rather than assumed functionality.
- Clear ownership: Distinguish managed runtime files, personal configuration, and external tool configuration.
- Cross-platform clarity: Identify shared PowerShell behavior and platform-specific requirements.
- Practical guidance: Provide commands and examples that can be verified.
- Maintainability: Keep architecture, operations, guides, contributing, and planning content separate.
- Consistency: Use stable filenames, relative links, and descriptive headings.

Platform Support

The project targets PowerShell 7 or newer on:

- Windows
- Linux
- macOS

Cross-platform runtime support does not mean every installer, dependency, or configuration script supports every operating system. Each document identifies platform-specific limitations where relevant.

Documentation Maintenance

When adding or updating documentation:

1. Place the document in the appropriate section.
2. Use descriptive, lowercase filenames with hyphens.
3. Update this index when adding, moving, or removing a document.
4. Verify relative links after structural changes.
5. Keep examples consistent with the current implementation.
6. Document platform requirements and limitations explicitly.

The documentation should remain synchronized with the source code and the actual behavior of the installed profile.
