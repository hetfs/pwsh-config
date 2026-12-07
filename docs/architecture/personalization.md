Personalization

1. Purpose

Personalization provides a separate place for user-specific PowerShell settings, functions, aliases, and overrides.

The project uses "HETFSCustom.ps1" to keep personal configuration separate from the managed profile runtime.

This separation allows the shared runtime to be updated without requiring users to place their personal changes inside managed modules.

2. Configuration ownership

The profile has two configuration layers:

Layer| Location| Ownership
Managed configuration| "Microsoft.PowerShell_profile.ps1", "profile/", and "profile.d/"| "pwsh-config"
Personal configuration| "HETFSCustom.ps1"| Individual user

The managed runtime provides shared behavior and platform-specific functions.

Personal customization provides user-specific preferences and extensions.

Avoid placing personal overrides directly inside managed modules. Doing so makes future updates harder to review and maintain.

3. File location

The loader resolves "HETFSCustom.ps1" from the parent directory of the installed runtime root.

For a typical installation, the structure is:

PowerShell profile directory/
├── Microsoft.PowerShell_profile.ps1
├── HETFSCustom.ps1
└── pwsh-config/
    ├── Microsoft.PowerShell_profile.ps1
    ├── profile/
    └── profile.d/

The installed loader resides inside "pwsh-config/". It loads the personal customization file from the parent directory.

The repository also contains an "HETFSCustom.ps1" file as a reference configuration. The deployment script does not include this file in its managed runtime manifest. Treat it as a starting point for personal configuration, not as a file that deployment automatically installs or updates.

4. Loading order

Personal customization is loaded after:

1. Core initialization.
2. Shared profile modules.
3. The selected platform extension.

This ordering allows personal settings to override or extend configuration established by the managed runtime.

For example, a user can change the editor preference after the shared editor module has loaded:

$EDITOR_Override = 'nvim'

if (-not [string]::IsNullOrWhiteSpace($EDITOR_Override)) {
    $env:EDITOR = $EDITOR_Override
    $env:VISUAL = $EDITOR_Override
}

The customization file is optional. If it is missing, startup continues without treating its absence as an error.

If it exists but fails to load, the runtime records the failure in its diagnostic state.

5. Recommended customization areas

Keep personal configuration organized by responsibility.

Environment variables

Use this section for session-specific preferences:

$env:EDITOR = 'nvim'
$env:VISUAL = 'nvim'
$env:PAGER = 'delta'

Only set variables when the corresponding application or preference is relevant.

Personal PATH entries

Use a dedicated function to add personal executable directories.

function Add-PersonalPathEntries {
    [CmdletBinding()]
    param()

    $directories = @(
        (Join-Path $HOME 'bin')
        (Join-Path $HOME '.local/bin')
    )

    foreach ($directory in $directories) {
        if (
            Test-Path -LiteralPath $directory -PathType Container
        ) {
            Add-ProfilePath -Path $directory -Position Prepend
        }
    }
}

Add-PersonalPathEntries

This example uses "Add-ProfilePath" from the shared environment module. It avoids duplicating the managed PATH normalization logic.

Personal functions

Add functions that are useful to your individual workflow:

function home {
    [CmdletBinding()]
    param()

    Set-Location -LiteralPath $HOME
}

Personal aliases

Use aliases for short command names:

Set-Alias -Name cls -Value Clear-Host -Scope Global -Force

Optional modules

Import optional PowerShell modules only when they are available:

if (Get-Module -ListAvailable -Name Terminal-Icons) {
    try {
        Import-Module -Name Terminal-Icons -ErrorAction Stop
    }
    catch {
        Write-Warning "Could not import Terminal-Icons: $($_.Exception.Message)"
    }
}

This prevents an unavailable optional module from becoming an unconditional startup dependency.

6. Startup behavior and side effects

Personal customization runs during profile startup. Its commands therefore execute whenever the profile is loaded.

Keep startup work predictable.

Recommended practices:

- Prefer session-scoped environment changes.
- Check whether optional executables and modules are available.
- Avoid network requests during startup.
- Avoid installing or updating applications during startup.
- Avoid creating directories unless the user explicitly invokes a function that requires them.
- Catch errors around optional module imports.
- Keep destructive operations behind explicit commands and "ShouldProcess" where appropriate.

A function definition alone does not perform its operation. However, calling that function at the top level of "HETFSCustom.ps1" executes it during startup.

Review top-level statements carefully before adding them.

7. Update and deployment considerations

The deployment script manages the runtime files listed in its manifest. "HETFSCustom.ps1" is not part of that managed file list.

This separation is intentional:

- Runtime updates replace or verify managed runtime files.
- Personal customization remains outside the managed runtime.
- Users maintain their own customization file.
- The main loader continues to load the customization file when it exists.

Do not move personal customization into "profile/" or "profile.d/" merely to make it load.

8. Troubleshooting

Personal customization is not loaded

Check that the file is named exactly:

HETFSCustom.ps1

Confirm that it is located in the parent directory of the installed runtime root.

Also check the runtime diagnostic status:

Get-ProfileStatus

Personal customization fails during startup

Review the warning or error reported during profile loading.

Run PowerShell without loading the profile to isolate the issue:

pwsh -NoProfile

Then test the customization file explicitly:

. '<path-to-HETFSCustom.ps1>'

Replace the placeholder with the actual file path.

Personal changes are overwritten

Check whether the changes were made inside a managed runtime file instead of "HETFSCustom.ps1".

Move personal overrides into the customization file and keep shared behavior in the managed modules.

9. Maintenance rules

1. Keep user-specific settings in "HETFSCustom.ps1".
2. Keep shared functionality in managed profile modules.
3. Do not add "HETFSCustom.ps1" to the managed runtime manifest without an explicit ownership decision.
4. Keep optional dependencies optional.
5. Avoid network and installation operations during startup.
6. Use the shared helper functions when they already provide the required behavior.
7. Keep personal functions independent of platform-specific commands unless they are intentionally platform-specific.
8. Document any customization that depends on an external executable or module.
9. Review top-level statements for startup side effects.
10. Preserve the loader's position of personal customization as the final loading stage.

Related documentation

- "Architecture overview" (./overview.md)
- "Repository layout" (./repository-layout.md)
- "Profile runtime" (./profile-runtime.md)
- "Platform layer" (./platform-layer.md)
- "Deployment" (./deployment.md)
