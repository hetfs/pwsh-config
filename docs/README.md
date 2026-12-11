# pwsh-config Documentation

Welcome to the `pwsh-config` documentation.

This documentation covers the project's architecture, installation and deployment design, operational workflows, cross-platform behavior, tool integrations, planning, and contribution practices.

`pwsh-config` is a modular PowerShell configuration project built around three primary layers:

- **Shared profile runtime:** Provides common PowerShell functionality across supported platforms.
- **Platform extensions:** Add operating system-specific behavior for Windows, Linux, and macOS.
- **Personal customization:** Keeps user-owned preferences and customizations separate from managed runtime files.

The documentation is organized by responsibility so you can distinguish architectural decisions, operational procedures, practical guides, project planning, and development practices.

## Start Here

| Document | Description |
|---|---|
| [Architecture Overview](./architecture/overview.md) | Understand the project's architecture, responsibilities, and design principles. |
| [Repository Layout](./architecture/repository-layout.md) | Explore the repository structure and file ownership boundaries. |
| [Installation Design](./architecture/installation-design.md) | Review installation design and safety considerations. |
| [Cross-Platform Operations](./operations/cross-platform.md) | Understand platform-specific operational considerations. |
| [Customization](./operations/customization.md) | Configure user-owned preferences and personal extensions. |
| [Updates](./operations/update.md) | Update the project source and deploy the latest profile runtime. |
| [Troubleshooting](./operations/troubleshooting.md) | Diagnose and resolve common configuration issues. |

## Documentation

### Architecture

Architecture documents explain the system's components, responsibilities, design decisions, and ownership boundaries.

- [Architecture Overview](./architecture/overview.md)
- [Repository Layout](./architecture/repository-layout.md)
- [Profile Runtime](./architecture/profile-runtime.md)
- [Platform Layer](./architecture/platform-layer.md)
- [Personalization](./architecture/personalization.md)
- [Deployment](./architecture/deployment.md)
- [Installation Design](./architecture/installation-design.md)
- [Tooling](./architecture/tooling.md)
- [Diagnostics](./architecture/diagnostics.md)
- [Cross-Platform Testing](./architecture/cross-platform-test.md)

### Operations

Operational documentation covers procedures for configuring, maintaining, troubleshooting, and removing the profile.

- [Cross-Platform Operations](./operations/cross-platform.md)
- [Customization](./operations/customization.md)
- [Keybindings](./operations/keybindings.md)
- [Troubleshooting](./operations/troubleshooting.md)
- [Uninstallation](./operations/uninstall.md)
- [Updates](./operations/update.md)

### Guides

Guides provide practical instructions for using, configuring, and extending the profile and its supported tools.

#### Cross-Platform Guidance

- [Cross-Platform Tool Guidance](./guides/tools/cross-platform.md)

#### Tool Guides

- [Yazi](./guides/tools/yazi.md)
- [Yazi CLI and Package Management](./guides/tools/yazi-cli.md)
- [Yazi Terminal Integration](./guides/tools/yazi-terminal.md)
- [Yazi Plugins](./guides/tools/yazi-plugins.md)
- [Starship](./guides/tools/starship.md)

### Contributing

Contributor documentation defines the conventions, templates, and workflows used to maintain and extend the project.

- [Contribution Conventions](./contributing/conventions.md)
- [Module Template](./contributing/module-template.md)
- [Changelog Generation](./contributing/changelog-generation.md)

For repository-level contribution instructions, see [CONTRIBUTING.md](../CONTRIBUTING.md).

### Planning

Planning documents describe the project's direction, planned work, and outstanding tasks.

- [Project Plan](./planning/plan.md)
- [Roadmap](./planning/roadmap.md)
- [TODO](./planning/todo.md)

## Platform Support

The project targets PowerShell 7.0 or later on the following platforms:

- Windows
- Linux
- macOS

The shared profile runtime provides common functionality across supported platforms. However, not every installer, dependency, platform extension, or external tool configuration supports every operating system.

Refer to the [Cross-Platform Operations](./operations/cross-platform.md) and [Cross-Platform Tool Guidance](./guides/tools/cross-platform.md) documents for platform-specific requirements and limitations.
