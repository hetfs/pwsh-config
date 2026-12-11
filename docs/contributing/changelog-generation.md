# Changelog Generation

## Overview

`pwsh-config` uses [git-cliff](https://git-cliff.org/) to generate changelog entries from Git commit history.

The configuration is maintained in the repository root:

```text
cliff.toml
```

It uses Conventional Commits to classify changes, group entries into release sections, and generate Markdown output.

Changelog generation is independent of runtime installation and profile initialization. It does not modify the installed PowerShell environment.

## Prerequisites

Install git-cliff using one of its [supported installation methods](https://git-cliff.org/docs/installation/).

Verify that the executable is available:

```powershell
git cliff --version
```

Run git-cliff from the repository root so it can discover `cliff.toml` and the Git repository.

Depending on the installation method, the executable may also be available directly as `git-cliff`.

## Commit Message Conventions

The project configures git-cliff to parse commits according to the [Conventional Commits specification](https://www.conventionalcommits.org/en/v1.0.0/).

Use this general format:

```text
<type>(<scope>): <description>
```

The scope is optional.

Examples:

```text
feat(profile): add command discovery helpers
fix(installer): preserve existing profile content
docs(architecture): clarify platform support
refactor(prompt): simplify initialization
test(profile): add module loading checks
chore: update development dependencies
```

### Supported commit types

The current `cliff.toml` configuration maps commit messages into these groups:

| Commit type | Changelog group |
| --- | --- |
| `feat` | Features |
| `fix` | Bug Fixes |
| `refactor` | Refactor |
| `docs`, `doc` | Documentation |
| `perf` | Performance |
| `style` | Styling |
| `test` | Testing |
| `chore`, `ci` | Miscellaneous Tasks |
| `revert` | Revert |

The configuration also defines a Security group for commits whose body matches its security rule.

Conventional commits that do not match a more specific group use the `Other` fallback group, provided they are not excluded by another parser rule.

### Breaking changes

Mark breaking changes using the Conventional Commits `!` notation:

```text
feat(profile)!: change module initialization behavior
```

Alternatively, use a `BREAKING CHANGE:` footer:

```text
feat(installer): change deployment manifest format

BREAKING CHANGE: Existing installations require migration.
```

When git-cliff recognizes a breaking change, the generated entry includes the configured breaking-change marker.

## Configuration Behavior

The repository's `cliff.toml` defines the parsing, grouping, sorting, and output behavior.

### Commit parsing

The configuration includes:

```toml
[git]
conventional_commits = true
filter_unconventional = true
require_conventional = false
```

These settings have different responsibilities:

- `conventional_commits = true` enables Conventional Commits parsing.
- `filter_unconventional = true` excludes commits that do not match the expected conventional format.
- `require_conventional = false` means the configuration does not require every commit to be conventional.

Consequently, unconventional commits can be excluded from changelog processing even though the configuration does not require every repository commit to follow the convention.

Write meaningful commit messages even when a commit is not expected to appear in the changelog.

### Commit grouping

The configuration uses commit parsers to assign entries to changelog sections.

It also excludes selected maintenance commits, including release-preparation commits and certain dependency or pull-request maintenance commits.

The final fallback group is `Other`. Conventional commits that do not match a more specific group can still appear there unless another parser rule excludes them.

Parser order matters because earlier matching rules can determine how a commit is classified.

### Sorting

The configuration uses:

```toml
sort_commits = "oldest"
topo_order_commits = true
```

This requests oldest-first ordering while preserving topological commit ordering.

The resulting order follows the configured sorting behavior rather than simply sorting entries alphabetically.

### Output format

The configured template generates Markdown sections.

A tagged release uses a heading containing the version and date:

```markdown
## [1.2.0] - 2026-12-07
```

An unreleased section uses:

```markdown
## [unreleased]
```

Generated entries can include:

- The commit scope.
- A breaking-change marker.
- The commit description.
- The assigned changelog group.

The version template removes a leading `v` from release tags.

The configuration defines the output template but does not establish a permanent output filename. The destination is selected when running git-cliff.

## Generate a Changelog

Run all commands from the repository root.

### Preview unreleased changes

```powershell
git cliff --unreleased
```

This generates entries for changes since the latest release tag.

### Generate release history

```powershell
git cliff
```

This generates changelog output using the available Git history and tags.

### Generate output to a file

```powershell
git cliff --output CHANGELOG.md
```

Review the generated file before committing it.

### Generate a specific release

Specify a release tag:

```powershell
git cliff --tag v1.2.0
```

The generated version heading uses the tag value without its leading `v`, according to the configured version template.

### Inspect available options

```powershell
git cliff --help
```

For additional options, refer to the [official CLI documentation](https://git-cliff.org/docs/usage/).

## Release Workflow

Use the following workflow when preparing a release.

### 1. Review commit history

Inspect commits since the previous release:

```powershell
git log --oneline
```

Check that commit messages accurately describe their changes and follow the project's conventions.

### 2. Preview changelog entries

Generate a preview:

```powershell
git cliff --unreleased
```

Review the following:

- Feature entries.
- Bug fixes.
- Breaking changes.
- Documentation changes.
- Maintenance entries.
- Missing or incorrectly classified commits.

### 3. Correct commit classification

If an entry is missing or appears in the wrong section, inspect its commit message and the matching parser in `cliff.toml`.

Correct the underlying commit convention or parser rule where appropriate. Do not manually edit generated output to conceal incorrect classification.

### 4. Generate release documentation

After reviewing the preview, generate the intended changelog:

```powershell
git cliff --output CHANGELOG.md
```

Review the generated file before committing it.

### 5. Review release changes

Inspect the working tree and generated output:

```powershell
git status
git diff -- CHANGELOG.md
```

Confirm that the generated content reflects the intended release history.

### 6. Commit and publish

Commit the reviewed changelog and related release changes according to the project's release process.

Do not create or publish a release tag until the version and release contents have been reviewed.

## Configuration Maintenance

Update `cliff.toml` when the project's commit conventions or changelog structure change.

Examples include:

- Introducing a new commit type.
- Changing changelog group names.
- Adding or removing ignored commit patterns.
- Changing the release heading format.
- Changing commit sorting behavior.
- Adding issue or pull-request links.

Keep parser rules specific enough to avoid accidental classification.

After modifying the configuration, generate a preview:

```powershell
git cliff --unreleased
```

Review the result before merging the configuration change.

## Troubleshooting

### No changelog entries appear

Check that:

- The current directory is the repository root.
- Git history is available.
- The repository contains commits or release tags to process.
- Commit messages follow the configured conventions.
- The selected command targets the intended revision range.

Inspect recent commits:

```powershell
git log -10 --oneline
```

### A commit is missing

Check whether the commit message follows Conventional Commits.

The current configuration filters unconventional commits:

```toml
filter_unconventional = true
```

A commit that does not match the expected format may be excluded from changelog processing.

Also inspect the parser rules for ignored commits and other exclusion conditions.

### A commit appears in the wrong group

Inspect the `commit_parsers` section in `cliff.toml`.

Check the commit type and whether an earlier parser rule matches the message. Review parser ordering and fallback behavior.

### The release version is incorrect

Inspect the available Git tags:

```powershell
git tag --list
```

Generate output for the intended tag explicitly:

```powershell
git cliff --tag v1.2.0
```

Also verify the version formatting rules in `cliff.toml`.

### git-cliff is unavailable

Check whether Git and git-cliff are discoverable:

```powershell
Get-Command git -ErrorAction SilentlyContinue
Get-Command git-cliff -ErrorAction SilentlyContinue
```

Depending on the installation method, git-cliff may be exposed as `git-cliff` or through Git's subcommand discovery as `git cliff`.

If neither command is available, install git-cliff using the [official installation instructions](https://git-cliff.org/docs/installation/).

## Important Boundaries

- `cliff.toml` owns changelog generation rules.
- Git commit history is the source of changelog entries.
- Release tags provide version boundaries.
- Generated changelog output is a release artifact, not a runtime configuration file.
- Changelog generation does not install dependencies or modify the PowerShell profile.
- The output filename is selected through the CLI rather than configured as a permanent destination in `cliff.toml`.
- Generated changelog content must be reviewed before publication.

## References

- [git-cliff documentation](https://git-cliff.org/docs/)
- [git-cliff configuration](https://git-cliff.org/docs/configuration/)
- [git-cliff usage](https://git-cliff.org/docs/usage/)
- [git-cliff installation](https://git-cliff.org/docs/installation/)
- [Conventional Commits specification](https://www.conventionalcommits.org/en/v1.0.0/)
- [Git tags documentation](https://git-scm.com/book/en/v2/Git-Basics-Tagging)
- [pwsh-config repository](https://github.com/hetfs/pwsh-config)
- [Repository changelog configuration](https://github.com/hetfs/pwsh-config/blob/main/cliff.toml)
