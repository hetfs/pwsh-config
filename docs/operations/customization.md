Customization Guide

1. Overview

"pwsh-config" separates the shared PowerShell runtime from personal configuration.

Use the dedicated "HETFSCustom.ps1" file for personal functions, aliases, environment variables, PATH entries, and optional module initialization.

This separation keeps personal changes independent of the managed runtime. It also reduces the risk of losing customizations during updates.

The recommended ownership model is:

Component| Responsibility
"pwsh-config/profile/"| Shared profile modules
"pwsh-config/profile.d/"| Platform-specific profile modules
"HETFSCustom.ps1"| Personal customization
"Microsoft.PowerShell_profile.ps1"| Generated profile loader
"pwsh-config/"| Installed runtime files

Do not edit managed runtime files to introduce personal behavior.

2. Personal customization file

The profile loader looks for "HETFSCustom.ps1" in the parent directory of the installed runtime directory.

A typical installation looks like this:

PowerShell/
├── Microsoft.PowerShell_profile.ps1
├── HETFSCustom.ps1
└── pwsh-config/
    ├── .pwsh-config-manifest.json
    ├── profile/
    └── profile.d/

The repository also contains an "HETFSCustom.ps1" reference file. The deployment process does not manage or automatically deploy this file.

Create or maintain your own copy in the expected location.

$customProfile = Join-Path (Split-Path $PROFILE -Parent) 'HETFSCustom.ps1'

if (-not (Test-Path $customProfile)) {
    New-Item -Path $customProfile -ItemType File
}

3. Loading behavior

The customization file is loaded after the shared profile modules and the platform-specific extension.

This provides an appropriate place to override or extend shared behavior.

The file is optional. If it does not exist, the loader continues without it.

If loading the file fails, the loader records the error in its diagnostic state. The failure does not change the ownership of the managed runtime.

Personal customization is also attempted when core profile initialization fails.

4. Recommended customization patterns

4.1 Environment variables

Use the customization file for user-specific environment variables.

$env:EDITOR = 'nvim'
$env:VISUAL = 'nvim'
$env:MY_PROJECTS = Join-Path $HOME 'Projects'

Avoid hardcoding machine-specific paths when an environment variable or a path derived from "$HOME" is more appropriate.

4.2 PATH entries

Add personal executable directories without replacing the existing PATH.

$customPaths = @(
    (Join-Path $HOME 'bin')
    (Join-Path $HOME '.local/bin')
)

foreach ($path in $customPaths) {
    if ((Test-Path $path) -and
        (($env:PATH -split [IO.Path]::PathSeparator) -notcontains $path)) {
        $env:PATH = "$path$([IO.Path]::PathSeparator)$env:PATH"
    }
}

This example checks that each directory exists and avoids adding an exact duplicate entry.

PATH conventions and available directories vary by operating system. Verify the paths on each platform where you use the configuration.

4.3 Personal functions

Define functions that support your individual workflow.

function Set-ProjectLocation {
    [CmdletBinding()]
    param(
        [string]$Path = (Join-Path $HOME 'Projects')
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
        Write-Error "Project directory not found: $Path"
        return
    }

    Set-Location -LiteralPath $Path
}

Keep reusable personal functions in this file rather than adding them to shared runtime modules.

4.4 Personal aliases

Define aliases for commands you use frequently.

Set-Alias -Name croot -Value Set-ProjectLocation
Set-Alias -Name which -Value Get-Command

Avoid redefining aliases or commands supplied by PowerShell or shared profile modules unless you intentionally want to override them.

4.5 Optional module initialization

You can import modules that are part of your personal environment.

if (Get-Module -ListAvailable -Name Terminal-Icons) {
    Import-Module Terminal-Icons
}

Check module availability before importing optional dependencies. This prevents a missing module from unnecessarily interrupting profile initialization.

5. Startup safety

PowerShell executes top-level statements in "HETFSCustom.ps1" when the profile loads.

Keep startup work predictable.

Recommended:

- Define functions and aliases.
- Set user-specific environment variables.
- Add existing directories to PATH.
- Initialize optional tools when available.
- Keep platform-specific logic behind platform checks.

Avoid:

- Installing packages during profile startup.
- Downloading files or running network requests.
- Performing expensive filesystem scans.
- Starting interactive processes automatically.
- Overwriting the complete PATH.
- Repeatedly modifying persistent user or machine settings.

Place expensive or interactive operations inside functions so they run only when explicitly invoked.

6. Platform-specific customization

Use PowerShell's platform variables when personal behavior differs between operating systems.

if ($IsWindows) {
    # Windows-specific customization
}
elseif ($IsLinux) {
    # Linux-specific customization
}
elseif ($IsMacOS) {
    # macOS-specific customization
}

These variables are available in PowerShell 7 and later. Avoid relying on them in Windows PowerShell 5.1.

Prefer shared PowerShell commands where possible. Isolate platform-specific executable paths, commands, and filesystem assumptions.

See "Cross-platform support" (cross-platform.md) for the project's platform contract and known platform dependencies.

7. Updating the runtime safely

The deployment process manages the generated profile loader and the runtime files listed in its installation manifest.

It does not manage your personal "HETFSCustom.ps1" file.

As a result:

- Runtime updates do not intentionally replace your personal customization file.
- Personal functions and aliases should remain outside managed runtime modules.
- Changes to managed files can cause deployment validation to reject an update.
- Keep a separate backup or version-controlled copy of important personal configuration.

Do not place personal customizations inside "pwsh-config/profile/" or "pwsh-config/profile.d/".

8. Troubleshooting

Customizations are not loading

Check the expected file location:

$customProfile = Join-Path (Split-Path $PROFILE -Parent) 'HETFSCustom.ps1'

Test-Path $customProfile

Inspect the file for syntax errors:

$tokens = $null
$errors = $null

[System.Management.Automation.Language.Parser]::ParseFile(
    $customProfile,
    [ref]$tokens,
    [ref]$errors
) | Out-Null

$errors

An empty "$errors" collection indicates that the parser did not report syntax errors.

Inspect profile status

If the shared help module loaded successfully, run:

Get-ProfileStatus

The status output includes profile loading information and recorded errors or warnings.

Test without loading the profile

Start a clean PowerShell session:

pwsh -NoProfile

This helps distinguish problems caused by profile initialization from problems in PowerShell itself.

9. Related documentation

- "Architecture overview" (../architecture/overview.md)
- "Profile runtime" (../architecture/profile-runtime.md)
- "Personalization architecture" (../architecture/personalization.md)
- "Deployment architecture" (../architecture/deployment.md)
- "Cross-platform support" (cross-platform.md)
- "Installation" (../operations/install.md)
- "Updating" (../operations/update.md)
