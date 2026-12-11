# Uninstalling pwsh-config

This guide explains how to remove the `pwsh-config` PowerShell profile loader safely and what remains on the system after uninstalling it.

The uninstaller targets only the current user's current-host PowerShell profile referenced by `$PROFILE`. It creates and verifies a backup before removing the profile.

It does not uninstall the runtime, repository, developer tools, PowerShell modules, or personal configuration.

## 1. Uninstall scope

The uninstaller removes the current-host profile file only when its contents match the canonical managed loader or when `-Force` is explicitly specified.

The following resources are preserved:

- The installed `pwsh-config` runtime directory.
- The `pwsh-config` Git repository and its files.
- `HETFSCustom.ps1`.
- Existing PowerShell profile backups.
- Other PowerShell profile files.
- Installed developer tools.
- PowerShell modules, including `Terminal-Icons`.
- Scripts and other user data.

The uninstaller does not uninstall PowerShell or remove the tools configured by the project.

**Important:** `-Force` allows removal of the entire current-host profile, including personal commands and configuration. A verified backup is created before removal.

## 2. Run the uninstaller

Run the script from the `pwsh-config` repository:

```powershell
.\uninstall.ps1
```

The script requires PowerShell 7.0 or later and PowerShell Core.

Before removing anything, it:

1. Resolves the repository root.
2. Resolves the current-host profile path from `$PROFILE`.
3. Locates the canonical loader template.
4. Reads the existing profile into a byte snapshot.
5. Classifies the profile by comparing its content with the canonical loader.

The canonical loader template must exist at:

```text
scripts/shared/pwsh-config-loader.ps1
```

Run the uninstaller from a complete repository checkout so that it can access this file.

If no current-host profile filesystem entry is found, the script reports that no profile was found and exits without making changes.

## 3. Preview and confirmation

### Preview removal

Use `-WhatIf` to preview the operation:

```powershell
.\uninstall.ps1 -WhatIf
```

The preview does not remove files or create a backup.

### Request confirmation

Use `-Confirm` to request confirmation before removal:

```powershell
.\uninstall.ps1 -Confirm
```

The uninstaller uses PowerShell's `ShouldProcess` behavior. If the operation is declined, the script returns without creating a backup or removing the profile.

### Preview force removal

You can also preview the removal of a modified profile:

```powershell
.\uninstall.ps1 -Force -WhatIf
```

This previews the force-removal operation without creating a backup or changing files.

## 4. Profile ownership and safety checks

The uninstaller compares the existing profile with the canonical loader template:

```text
scripts/shared/pwsh-config-loader.ps1
```

The comparison:

- Treats CRLF and LF line endings as equivalent.
- Ignores trailing line-feed characters.
- Requires all other content to match exactly.
- Uses ordinal string comparison.

The script classifies the profile into one of three categories:

| Classification | Meaning | Default behavior |
|---|---|---|
| Unmodified managed loader | Matches the canonical loader after normalization. | Eligible for removal. |
| Modified or unrecognized profile | Contains differences from the canonical loader. | Preserved. |
| Empty profile | Contains no meaningful content. | Preserved. |

### Unmodified managed profile

When the profile matches the canonical managed loader, the uninstaller can remove it without `-Force`.

A verified backup is created before removal.

### Modified or unrecognized profile

If the profile contains personal commands, custom configuration, or other differences, the uninstaller refuses to remove it by default.

For example, a profile containing the managed loader followed by personal commands does not pass the exact-content comparison.

The script reports the mismatch and leaves the profile unchanged.

### Empty profile

An empty or whitespace-only profile is also treated as a non-managed profile.

The uninstaller preserves it by default.

### Force removal

Use `-Force` only when you intentionally want to remove the entire current-host profile:

```powershell
.\uninstall.ps1 -Force -Confirm
```

With `-Force`, the script:

1. Captures the complete profile content.
2. Calculates its SHA-256 hash.
3. Creates a backup from the captured byte snapshot.
4. Verifies the backup against the original hash.
5. Checks that the original profile has not changed.
6. Requests confirmation through `ShouldProcess`.
7. Removes the profile.
8. Verifies that the profile filesystem entry no longer exists.

`-Force` does not bypass `-Confirm` or `-WhatIf`.

**Warning:** Force removal does not preserve individual personal commands in the original profile. The complete profile content is retained in the verified backup.

## 5. Backup behavior

The uninstaller creates a backup beside the current-host profile.

The filename follows this pattern:

```text
Microsoft.PowerShell_profile.ps1.uninstalled.YYYYMMDD-HHMMSS.<unique-id>.bak
```

The actual filename uses the current profile filename, timestamp, and a unique GUID.

For example:

```text
Microsoft.PowerShell_profile.ps1.uninstalled.20261211-060000.a1b2c3d4e5f6478890abcdef12345678.bak
```

The backup process:

1. Captures the original profile as a byte array.
2. Calculates the original SHA-256 hash.
3. Writes those exact bytes to a new backup file.
4. Flushes and closes the backup file.
5. Calculates the backup SHA-256 hash.
6. Verifies that the backup hash matches the original snapshot.

The backup is created using `CreateNew`, preventing an existing filesystem entry from being overwritten.

The script also verifies the original profile against its captured hash before creating the backup and again after backup creation.

If backup creation or verification fails, removal stops. An incomplete backup may remain for manual inspection.

If the original profile changes during the operation, removal is cancelled and the verified backup is retained.

The backup is not automatically deleted after successful removal.

## 6. Symbolic-link handling

The uninstaller supports symbolic links that resolve to existing files.

When the current-host profile is a symbolic link:

- The script reads the target file's content.
- The backup contains the target file's original bytes.
- SHA-256 verification uses the captured content.
- Removal deletes the symbolic link itself.
- The target file is preserved.

The script rejects dangling symbolic links and links that resolve to directories because their contents cannot be backed up and verified as a profile file.

Do not assume that removing a symbolic-link profile deletes its target. The uninstaller is designed to remove the link while preserving the target.

## 7. What happens to the runtime?

The runtime remains installed after the loader is removed.

For example:

```text
PowerShell/
├── Microsoft.PowerShell_profile.ps1.uninstalled.<timestamp>.<unique-id>.bak
├── HETFSCustom.ps1
└── pwsh-config/
    ├── profile/
    ├── profile.d/
    └── .pwsh-config-manifest.json
```

After successful removal:

- The current-host profile file or symbolic link is removed.
- A verified backup remains beside the profile.
- The `pwsh-config/` directory remains in place if it existed.
- The installation manifest remains in place.
- `HETFSCustom.ps1` remains untouched.
- Other profile files and existing backups remain untouched.

The uninstaller checks whether the runtime directory exists and reports its status. It does not create or remove that directory.

This separation is intentional. Disabling automatic profile loading should not automatically delete the installed runtime or personal data.

## 8. Complete manual cleanup

Removing the profile loader and removing the complete project installation are separate operations.

If you also want to remove the installed runtime, repository, or personal configuration, perform a separate cleanup.

Before deleting anything:

1. Confirm that the profile loader has been removed.
2. Identify the actual installed runtime directory.
3. Review `HETFSCustom.ps1` and preserve any personal configuration you need.
4. Check whether the repository contains uncommitted work.
5. Preserve any files, scripts, modules, or configuration that you still use.
6. Keep the verified profile backup until you no longer need it.
7. Remove only the directories and files you have explicitly identified.

The uninstaller does not perform this cleanup.

Avoid broad recursive deletion commands against the PowerShell profile directory. That directory can contain unrelated user configuration.

## 9. Verify the result

Check whether the current-host profile still exists:

```powershell
Test-Path -LiteralPath $PROFILE
```

Check whether the runtime remains:

```powershell
$RuntimePath = Join-Path `
    -Path (Split-Path -Path $PROFILE -Parent) `
    -ChildPath 'pwsh-config'

Test-Path -LiteralPath $RuntimePath
```

List matching profile backups:

```powershell
$ProfileDirectory = Split-Path -Path $PROFILE -Parent
$ProfileName = Split-Path -Path $PROFILE -Leaf

Get-ChildItem `
    -LiteralPath $ProfileDirectory `
    -Filter "$ProfileName.uninstalled.*.bak"
```

After successful removal, the expected result is:

- The current-host profile filesystem entry no longer exists.
- A verified backup remains.
- The runtime directory remains if it existed before uninstalling.
- Personal customization and unrelated files remain untouched.

If the profile still exists, review the uninstaller output and error message. Do not assume that removal succeeded without checking the filesystem.

## 10. Important boundaries

| Resource | Uninstaller behavior |
|---|---|
| Current-host profile matching the managed loader | Backed up and removed |
| Modified or unrecognized profile | Preserved unless `-Force` is specified |
| Empty profile | Preserved unless `-Force` is specified |
| Profile backup | Created and SHA-256 verified before removal |
| Symbolic-link profile | Link removed; target preserved |
| Dangling symbolic link | Rejected; no removal |
| Symbolic link to a directory | Rejected; no removal |
| Runtime directory | Preserved |
| Git repository | Preserved |
| `HETFSCustom.ps1` | Preserved |
| Runtime manifest | Preserved |
| PowerShell modules | Preserved |
| Developer tools | Preserved |
| Other profile files | Preserved |
| Existing backups | Preserved |

The uninstaller is a current-host profile removal tool, not a complete project or dependency uninstaller.

## 11. Restoring the managed loader

To restore automatic profile loading, return to the repository root and run:

```powershell
.\setprofile.ps1
```

Review the deployment output before starting a new PowerShell session.

The current session may still have profile functions and aliases loaded in memory. Restart PowerShell to apply the removal or restoration consistently.

## 12. Related Documentation

- [Updating](./update.md)
- [Profile Runtime](../architecture/profile-runtime.md)
- [Deployment Architecture](../architecture/deployment.md)
- [Personalization Architecture](../architecture/personalization.md)
