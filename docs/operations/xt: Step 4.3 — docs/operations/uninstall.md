Uninstalling pwsh-config

This guide explains how to disable the "pwsh-config" profile loader safely and what remains on the system after uninstalling it.

1. Uninstall scope

The uninstaller removes only the managed PowerShell profile loader installed by "setprofile.ps1".

It targets the current user's current-host profile, identified by "$PROFILE".

The following resources are preserved:

- The installed "pwsh-config" runtime directory.
- The "pwsh-config" Git repository and its files.
- "HETFSCustom.ps1".
- Existing PowerShell profile backups.
- Other PowerShell profile files.
- Installed developer tools.
- PowerShell modules, including "Terminal-Icons".
- Scripts and other user data.

Uninstalling the loader does not uninstall PowerShell or remove the tools configured by the project.

2. Run the uninstaller

From the repository directory, run:

.\uninstall.ps1

The script requires PowerShell 7.0 or later.

It checks the current-host profile and removes it only if its contents match the expected managed loader.

If no profile file exists, the script reports that no loader was found and exits without making changes.

3. Preview the operation

Use "-WhatIf" to preview the removal:

.\uninstall.ps1 -WhatIf

The script supports PowerShell's "ShouldProcess" behavior, including "-Confirm":

.\uninstall.ps1 -Confirm

These options apply to removal of the profile loader. They do not remove the runtime directory or other project files.

4. Profile ownership and safety checks

Before removing the profile, the script:

1. Resolves the current-host profile path from "$PROFILE".
2. Reads the existing profile content.
3. Generates the expected managed loader content.
4. Normalizes Windows and Unix line endings.
5. Compares the existing content with the expected content.
6. Removes the profile only when the comparison succeeds.
7. Verifies that the profile file no longer exists.

The comparison ignores line-ending differences and trailing newline characters. Other content must match exactly.

Modified profiles

If the profile contains additional commands, personal configuration, or other differences, the uninstaller refuses to remove it.

For example, a profile containing the managed loader followed by personal commands will not pass the exact-content check.

The script reports the mismatch and leaves the file unchanged.

Do not remove the profile manually without first reviewing and preserving any user-owned content.

5. What happens to the runtime?

The runtime remains installed after the loader is removed.

For example:

PowerShell profile directory/
├── Microsoft.PowerShell_profile.ps1
├── HETFSCustom.ps1
├── pwsh-config/
│   ├── Microsoft.PowerShell_profile.ps1
│   ├── profile/
│   ├── profile.d/
│   └── .pwsh-config-manifest.json
└── other user files/

After a successful uninstall, "Microsoft.PowerShell_profile.ps1" is removed if it contains only the managed loader.

The "pwsh-config/" directory and its contents remain in place. The manifest is also preserved.

This separation is intentional: disabling automatic profile loading should not automatically delete the installed runtime or personal data.

6. Complete manual cleanup

If you also want to remove the installed runtime, repository, or personal configuration, treat that as a separate operation.

Before deleting anything:

1. Confirm that the profile loader has been removed.
2. Identify the actual installed runtime directory.
3. Review "HETFSCustom.ps1" and preserve any personal configuration you need.
4. Check whether the repository contains uncommitted work.
5. Preserve any files, scripts, modules, or configuration that you still use.
6. Remove only the directories and files you have explicitly identified.

The uninstaller does not perform this cleanup and does not create a new backup before removing the loader.

Avoid broad recursive deletion commands against the PowerShell profile directory. That directory can contain unrelated user configuration.

7. Verify the result

Check whether the current-host profile still exists:

Test-Path -LiteralPath $PROFILE

Check whether the runtime remains:

$RuntimePath = Join-Path `
    -Path (Split-Path -Path $PROFILE -Parent) `
    -ChildPath 'pwsh-config'

Test-Path -LiteralPath $RuntimePath

The expected result after a successful loader removal is:

- The profile file no longer exists, if it contained only the managed loader.
- The runtime directory still exists.
- Personal customization and unrelated files remain untouched.

8. Important boundaries

Resource| Uninstaller behavior
Current-host managed loader| Removed when exact content matches
Modified profile| Preserved; removal is refused
Runtime directory| Preserved
Git repository| Preserved
"HETFSCustom.ps1"| Preserved
Manifest| Preserved
PowerShell modules| Preserved
Developer tools| Preserved
Other profile files| Preserved
Existing backups| Preserved

The uninstaller is a profile-loader removal tool, not a complete project or dependency uninstaller.

Related documentation

- "Installation" (install.md)
- "Updating" (update.md)
- "Profile runtime architecture" (../architecture/profile-runtime.md)
- "Deployment architecture" (../architecture/deployment.md)
- "Personalization" (../architecture/personalization.md)
