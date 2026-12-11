# Keyboard Shortcuts

## 1. Overview

`pwsh-config` configures interactive PowerShell keyboard shortcuts through [PSReadLine](https://learn.microsoft.com/powershell/module/psreadline/about/about_psreadline).

The shared configuration provides shortcuts for:

- Command history navigation.
- Word-based cursor movement and deletion.
- Editing and clearing the current command line.
- Undo and redo.
- Menu-based tab completion.

These bindings are configured in `profile/07-psreadline.ps1`.

The module applies its configuration only in supported interactive sessions. It does not install or update PSReadLine during profile startup.

## 2. Keyboard shortcuts

### 2.1 History navigation

| Shortcut | Action | PSReadLine function |
|---|---|---|
| `UpArrow` | Search backward through command history. | `HistorySearchBackward` |
| `DownArrow` | Search forward through command history. | `HistorySearchForward` |
| `Ctrl+Home` | Move to the beginning of command history. | `BeginningOfHistory` |
| `Ctrl+End` | Move to the end of command history. | `EndOfHistory` |

The Up and Down arrow keys search command history rather than simply moving through the current command buffer.

### 2.2 Cursor movement

| Shortcut | Action | PSReadLine function |
|---|---|---|
| `Ctrl+LeftArrow` | Move backward one word. | `BackwardWord` |
| `Ctrl+RightArrow` | Move forward one word. | `ForwardWord` |

### 2.3 Text editing

| Shortcut | Action | PSReadLine function |
|---|---|---|
| `Ctrl+Backspace` | Delete the previous word. | `BackwardDeleteWord` |
| `Ctrl+W` | Delete the previous word. | `BackwardDeleteWord` |
| `Alt+D` | Delete the next word. | `DeleteWord` |
| `Ctrl+Z` | Undo the previous editing operation. | `Undo` |
| `Ctrl+Y` | Redo the previous editing operation. | `Redo` |

`Ctrl+Backspace` and `Ctrl+W` perform the same operation.

### 2.4 Terminal and completion

| Shortcut | Action | PSReadLine function |
|---|---|---|
| `Ctrl+L` | Clear the terminal screen. | `ClearScreen` |
| `Tab` | Display menu-based completion. | `MenuComplete` |

Menu completion allows you to cycle through available completion results.

## 3. PSReadLine configuration

The keybindings are part of a broader PSReadLine configuration.

| Setting | Configured value | Purpose |
|---|---|---|
| `HistorySaveStyle` | `SaveIncrementally` | Save commands incrementally. |
| `HistoryNoDuplicates` | `$true` | Avoid duplicate history entries. |
| `HistorySearchCursorMovesToEnd` | `$true` | Move the cursor to the end of a recalled history entry. |
| `MaximumHistoryCount` | `10000` | Set the maximum history entry count. |
| `BellStyle` | `None` | Disable the terminal bell. |
| `EditMode` | `Windows` | Use Windows-style editing behavior. |
| `PredictionSource` | `History` | Use command history for predictions. |
| `PredictionViewStyle` | `ListView` | Display predictions in a list. |

The module checks whether individual options are supported by the installed PSReadLine version before applying them.

Prediction and syntax-highlighting settings are also applied when their corresponding options are available.

## 4. Inspect active keybindings

Use PSReadLine's built-in commands to inspect the effective configuration for the current interactive session.

### List all key handlers

```powershell
Get-PSReadLineKeyHandler
```

### Inspect a specific key

```powershell
Get-PSReadLineKeyHandler -Chord Ctrl+L
```

### Inspect current options

```powershell
Get-PSReadLineOption
```

These commands help identify active bindings and determine whether the expected options were applied.

## 5. Customize keybindings

Add personal keybindings in `HETFSCustom.ps1` without modifying the managed PSReadLine module.

### Bind a shortcut to an existing function

For example, bind `Ctrl+Shift+L` to clear the screen:

```powershell
if (Get-Command Set-PSReadLineKeyHandler -ErrorAction SilentlyContinue) {
    Set-PSReadLineKeyHandler `
        -Chord 'Ctrl+Shift+L' `
        -Function ClearScreen
}
```

### Bind a shortcut to a custom function

The following example creates a shortcut for navigating to your Projects directory:

```powershell
function Invoke-ProjectNavigation {
    $projectPath = Join-Path $HOME 'Projects'

    if (Test-Path -LiteralPath $projectPath -PathType Container) {
        Set-Location -LiteralPath $projectPath
    }
    else {
        Write-Warning "Project directory not found: $projectPath"
    }
}

if (Get-Command Set-PSReadLineKeyHandler -ErrorAction SilentlyContinue) {
    Set-PSReadLineKeyHandler `
        -Chord 'Ctrl+Shift+P' `
        -ScriptBlock {
            Invoke-ProjectNavigation
            [Microsoft.PowerShell.PSConsoleReadLine]::AcceptLine()
        }
}
```

Choose shortcuts carefully. A custom binding can replace an existing PSReadLine handler or conflict with terminal-emulator shortcuts.

Keep personal bindings in `HETFSCustom.ps1` so runtime updates do not overwrite them.

## 6. Interactive session requirements

The PSReadLine module checks the host and console input/output state before configuring interactive behavior.

Configuration may be skipped when:

- The session is not recognized as an interactive PowerShell host.
- Console input or output is redirected.
- PSReadLine is unavailable.
- A particular option or key-handler command is unsupported.

Individual configuration failures are isolated. A failed keybinding does not prevent the module from attempting to configure the remaining bindings.

## 7. Troubleshooting

### Shortcuts do not work

Check that PSReadLine is available:

```powershell
Get-Module -Name PSReadLine
Get-Command Set-PSReadLineKeyHandler
```

Inspect the active key handlers:

```powershell
Get-PSReadLineKeyHandler
```

If the expected handler is missing, check whether the profile module loaded:

```powershell
Get-ProfileStatus
```

Also check whether another profile customization or terminal-emulator shortcut overrides the binding.

### Predictions are unavailable

Inspect the active prediction settings:

```powershell
Get-PSReadLineOption |
    Select-Object PredictionSource, PredictionViewStyle
```

Prediction options depend on the installed PSReadLine version and supported host capabilities.

### Test without profile configuration

Start a clean PowerShell session:

```powershell
pwsh -NoProfile
```

This bypasses profile initialization and helps determine whether a shortcut conflict originates from `pwsh-config`, another profile customization, or the terminal host.

## 8. References

- [PSReadLine documentation](https://learn.microsoft.com/powershell/module/psreadline/about/about_psreadline)
- [Set-PSReadLineKeyHandler](https://learn.microsoft.com/powershell/module/psreadline/set-psreadlinekeyhandler)
- [Get-PSReadLineKeyHandler](https://learn.microsoft.com/powershell/module/psreadline/get-psreadlinekeyhandler)
- [Get-PSReadLineOption](https://learn.microsoft.com/powershell/module/psreadline/get-psreadlineoption)
