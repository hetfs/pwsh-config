Changelog Generation

Overview

"pwsh-config" uses "git-cliff" (https://git-cliff.org/) to generate changelog entries from Git commit history.

The configuration is maintained in the repository root:

cliff.toml

The configuration uses Conventional Commits to classify changes, group them into release sections, and render Markdown output.

Changelog generation is separate from runtime installation and profile initialization. It does not affect the installed PowerShell environment.

Prerequisites

Install git-cliff using a supported installation method:

https://git-cliff.org/docs/installation/

Verify that the executable is available:

git cliff --version

Run the command from the repository root so git-cliff can discover "cliff.toml" and the Git repository.

Commit message conventions

The project configures git-cliff to parse commits according to the Conventional Commits specification.

Use this general format:

<type>(<scope>): <description>

The scope is optional.

Examples:

feat(profile): add command discovery helpers
fix(installer): preserve existing profile content
docs(architecture): clarify platform support
refactor(prompt): simplify initialization
test(profile): add module loading checks
chore: update development dependencies

Supported commit types

The current "cliff.toml" maps commit messages into these groups:

Commit type| Changelog group
"feat"| Features
"fix"| Bug Fixes
"refactor"| Refactor
"docs" or "doc"| Documentation
"perf"| Performance
"style"| Styling
"test"| Testing
"chore" and "ci"| Miscellaneous Tasks
"revert"| Revert

The configuration also includes a Security group for commits whose body matches its security rule.

Commits that do not match a more specific group are assigned to Other.

Breaking changes

Mark breaking changes using the Conventional Commits "!" notation:

feat(profile)!: change module initialization behavior

Alternatively, use a "BREAKING CHANGE:" footer:

feat(installer): change deployment manifest format

BREAKING CHANGE: Existing installations require migration.

Breaking changes are marked in generated entries when git-cliff recognizes them.

The current template adds a "breaking" marker to those entries.

Configuration behavior

The repository's "cliff.toml" defines the following behavior.

Commit parsing

[git]
conventional_commits = true
filter_unconventional = true
require_conventional = false

This enables Conventional Commits parsing and filters out commits that do not match the expected format.

"require_conventional = false" means the configuration does not require every commit to be conventional. However, "filter_unconventional = true" still excludes nonconforming commits from normal changelog processing.

Write meaningful commit messages even when a commit is not expected to appear in the changelog.

Commit grouping

The configuration uses commit parsers to assign entries to changelog sections.

It also excludes selected maintenance commits, including release-preparation commits and certain dependency or pull-request maintenance commits.

The final fallback group is Other, so unmatched conventional commits can still appear in the generated output.

Sorting

The configuration uses:

sort_commits = "oldest"
topo_order_commits = true

This requests oldest-first ordering within groups while preserving topological commit ordering.

Output format

The configured template generates Markdown sections.

A tagged release uses a heading containing the version and date:

## [1.2.0] - 2026-12-07

An unreleased section uses:

## [unreleased]

Entries can include:

- The commit scope.
- A breaking-change marker.
- The commit description.
- The assigned changelog group.

The version template removes a leading "v" from release tags.

Generate a changelog

Run commands from the repository root.

Preview unreleased changes

git cliff --unreleased

This generates entries for changes since the latest release tag.

Generate release history

git cliff

This generates the changelog using the repository's available Git history and tags.

Generate output to a file

git cliff --output CHANGELOG.md

Review the generated output before committing it.

Generate a specific release

Use a release tag:

git cliff --tag v1.2.0

The generated version heading uses the tag value without its leading "v".

For additional command options:

git cliff --help

Refer to the official CLI documentation for version-specific options:

https://git-cliff.org/docs/usage/

Release workflow

Use the following workflow when preparing a release.

1. Review commit history

Inspect the commits since the previous release:

git log --oneline

Check that commit messages describe the changes accurately.

2. Preview changelog entries

git cliff --unreleased

Review:

- Feature entries.
- Bug fixes.
- Breaking changes.
- Documentation changes.
- Maintenance entries.
- Missing or incorrectly classified commits.

3. Correct commit classification

If an entry is missing or appears in the wrong section, inspect its commit message and the matching parser in "cliff.toml".

Do not modify the changelog manually to conceal incorrect commit classification.

4. Generate release documentation

After reviewing the preview, generate the intended changelog output:

git cliff --output CHANGELOG.md

Review the generated file before committing it.

5. Review the release changes

git status
git diff -- CHANGELOG.md

Confirm that the generated content reflects the intended release history.

6. Commit and publish

Commit the reviewed changelog and release-related changes according to the project's release process.

Do not create or publish a release tag until the version and release contents have been reviewed.

Configuration maintenance

Update "cliff.toml" when the project's commit conventions or changelog structure change.

Examples include:

- Introducing a new commit type.
- Changing changelog group names.
- Adding or removing ignored commit patterns.
- Changing the release heading format.
- Changing the commit sorting behavior.
- Adding issue or pull-request links.

Keep parser rules specific enough to avoid accidental classification.

After modifying the configuration, generate a preview:

git cliff --unreleased

Review the result before merging the configuration change.

Troubleshooting

No changelog entries appear

Check that:

- The current directory is the repository root.
- Git history is available.
- The repository has commits or release tags to process.
- Commit messages follow the configured conventions.
- The selected command is targeting the intended revision range.

Inspect recent commits:

git log -10 --oneline

A commit is missing

Check whether the commit message is conventional.

The current configuration filters unconventional commits:

filter_unconventional = true

A commit that does not match the expected format may be excluded.

A commit appears in the wrong group

Inspect the "commit_parsers" section in "cliff.toml".

Check the commit type and whether an earlier parser rule matches the message.

The release version is incorrect

Check the Git tag:

git tag --list

Use the intended tag explicitly:

git cliff --tag v1.2.0

git-cliff is unavailable

Verify the executable:

Get-Command git -ErrorAction SilentlyContinue
Get-Command git-cliff -ErrorAction SilentlyContinue

The command may be exposed as "git cliff" through Git's command discovery or directly as "git-cliff", depending on the installation.

Install git-cliff using the official installation instructions if neither command is available.

Important boundaries

- "cliff.toml" owns changelog generation rules.
- Git commit history is the source of changelog entries.
- Release tags provide version boundaries.
- Generated changelog output is a release artifact, not a runtime configuration file.
- Changelog generation does not install dependencies or modify the PowerShell profile.
- A generated changelog must be reviewed before publication.

The repository currently defines the generation template and parsing rules in "cliff.toml". It does not configure a permanent output filename in that file. The output path is selected when running git-cliff.

References

- "git-cliff documentation" (https://git-cliff.org/docs/)
- "git-cliff configuration" (https://git-cliff.org/docs/configuration/)
- "git-cliff usage" (https://git-cliff.org/docs/usage/)
- "Conventional Commits specification" (https://www.conventionalcommits.org/en/v1.0.0/)
- "Git tags documentation" (https://git-scm.com/book/en/v2/Git-Basics-Tagging)
- "pwsh-config repository" (https://github.com/hetfs/pwsh-config)
- "Repository changelog configuration" (https://github.com/hetfs/pwsh-config/blob/main/cliff.toml)
