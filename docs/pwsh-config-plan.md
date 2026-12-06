# **pwsh-config — Implementation Plan**

Architecture agreed

We will implement the current `pwsh-config` architecture as a **native PowerShell profile with shared modules and platform-specific extensions**.

No scripts will be rewritten, renamed, or generated until this implementation plan is confirmed.

## **1. Project structure**

The existing `profile/` modules remain the shared native PowerShell configuration. The `profile.d/` directory contains only operating-system-specific configuration.

```
pwsh-config/
│
├── Microsoft.PowerShell_profile.ps1
├── HETFSCustom.ps1
│
├── profile/
│   ├── 00-core.ps1
│   ├── 01-environment.ps1
│   ├── 02-editor.ps1
│   ├── 03-aliases.ps1
│   ├── 04-functions.ps1
│   ├── 05-navigation.ps1
│   ├── 06-git.ps1
│   ├── 07-psreadline.ps1
│   ├── 08-completions.ps1
│   ├── 09-prompt.ps1
│   ├── 10-docker.ps1
│   └── 11-help.ps1
│
└── profile.d/
    ├── windows.ps1
    ├── linux.ps1
    └── macos.ps1
```

Existing project files such as `README.md`, `bootstrap.ps1`, `setup.ps1`, `setprofile.ps1`, and `uninstall.ps1` remain unchanged unless their implementation is specifically part of a later step.

## **2. Shared native profile modules**

| File                 | Implementation responsibility                                |
| -------------------- | ------------------------------------------------------------ |
| `00-core.ps1`        | Initialize shared profile state, paths, and common utilities |
| `01-environment.ps1` | Common environment variables and cross-platform PATH entries |
| `02-editor.ps1`      | Detect and configure the preferred editor                    |
| `03-aliases.ps1`     | Common PowerShell aliases                                    |
| `04-functions.ps1`   | General-purpose PowerShell functions                         |
| `05-navigation.ps1`  | Directory navigation and filesystem helpers                  |
| `06-git.ps1`         | Git helpers and repository-related functions                 |
| `07-psreadline.ps1`  | PSReadLine history, prediction, colors, and key bindings     |
| `08-completions.ps1` | PowerShell and supported CLI completions                     |
| `09-prompt.ps1`      | Native prompt and shared prompt configuration                |
| `10-docker.ps1`      | Docker helpers and optional Docker integration               |
| `11-help.ps1`        | Help utilities and profile documentation commands            |

All shared modules must be suitable for PowerShell 7+ and avoid assuming that Windows-only commands or paths exist.

## **3. Platform-specific configuration**

### `profile.d/windows.ps1`

Contains Windows-specific configuration, such as:

- Windows environment variables
- Windows application and executable paths
- Windows Terminal integration
- Windows-specific command helpers
- Windows-only CLI integrations

### `profile.d/linux.ps1`

Contains Linux-specific configuration, such as:

- Linux environment variables
- Linux executable and application paths
- Linux terminal integration
- Linux-specific package-manager helpers
- Linux-only CLI integrations

### `profile.d/macos.ps1`

Contains macOS-specific configuration, such as:

- Homebrew environment initialization
- macOS application paths
- macOS environment variables
- macOS terminal integration
- macOS-specific command helpers

Each platform file must be safe to load only on its matching operating system.

## **4. Profile loading sequence**

`Microsoft.PowerShell_profile.ps1` will act as the central entry point.

The intended load sequence is:

- Initialize the profile and establish shared paths.
- Load the shared `profile/` modules in numerical order.
- Detect the current operating system.
- Load exactly one matching file from `profile.d/`.
- Load `HETFSCustom.ps1` last, if it exists.

The platform selection will use PowerShell 7's built-in platform variables:

```
$IsWindows
$IsLinux
$IsMacOS
```

The loader will not load all three platform files.

## **5. Implementation rules**

The implementation will follow these rules:

1. Preserve the current module filenames and responsibilities.
2. Do not introduce a second native profile architecture.
3. Do not replace the current layout with `00-native.ps1`, `10-environment.ps1`, `20-options.ps1`, and similar files.
4. Keep shared functionality in `profile/`.
5. Keep OS-specific functionality in `profile.d/`.
6. Keep `HETFSCustom.ps1` separate and load it last.
7. Use `$HOME`, `$env:LOCALAPPDATA`, `$env:ProgramFiles`, and other appropriate environment variables instead of hard-coded user paths.
8. Detect optional external tools before configuring their integrations.
9. Avoid duplicate PATH entries and repeated initialization.
10. Keep the profile quiet during normal startup; errors in optional modules should not prevent the entire profile from loading.

## **6. Implementation phases**

- **Phase 1 — Loader:** Implement and validate `Microsoft.PowerShell_profile.ps1`.
- **Phase 2 — Shared modules:** Review and implement the existing `profile/00-core.ps1` through `11-help.ps1` modules.
- **Phase 3 — Platform modules:** Implement `windows.ps1`, `linux.ps1`, and `macos.ps1` independently.
- **Phase 4 — Integration:** Verify load order, platform selection, optional tools, and custom overrides.
- **Phase 5 — Testing:** Test startup, reload, missing optional tools, and platform-specific behavior.

**Implementation boundary:** This plan defines the architecture and responsibilities only. It does not modify either of the two separate profile designs you previously chose to retain as alternatives.
