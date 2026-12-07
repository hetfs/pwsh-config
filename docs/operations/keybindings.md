Keyboard Shortcuts

1. Overview

"pwsh-config" configures interactive PowerShell keyboard shortcuts through "PSReadLine" (https://learn.microsoft.com/powershell/module/psreadline/about/about_psreadline).

The shared configuration provides shortcuts for:

- Command history navigation.
- Word-based cursor movement and deletion.
- Editing and clearing the current command line.
- Undo and redo.
- Tab completion.

These bindings are configured in "profile/07-psreadline.ps1".

The module applies its configuration only in supported interactive sessions. It does not install or update PSReadLine during profile startup.

2. Keyboard shortcuts

2.1 History navigation

Shortcut| Action| PSReadLine function
"UpArrow"| Search backward through command history.| "HistorySearchBackward"
"DownArrow"| Search forward through command history.| "HistorySearchForward"
"Ctrl+Home"| Move to the beginning of command history.| "BeginningOfHistory"
"Ctrl+End"| Move to the end of command history.| "EndOfHistory"

The Up and Down arrow keys use history search rather than simply moving through the command buffer.

2.2 Cursor movement

Shortcut| Action| PSReadLine function
"Ctrl+LeftArrow"| Move backward one word.| "BackwardWord"
"Ctrl+RightArrow"| Move forward one word.| "ForwardWord"

2.3 Text editing

Shortcut| Action| PSReadLine function
"Ctrl+Backspace"| Delete the previous word.| "BackwardDeleteWord"
"Ctrl+W"| Delete the previous word.| "BackwardDeleteWord"
"Alt+D"| Delete the next word.| "DeleteWord"
"Ctrl+Z"| Undo the previous editing operation.| "Undo"
"Ctrl+Y"| Redo the previous editing operation.| "Redo"

"Ctrl+Backspace" and "Ctrl+W" perform the same operation.

2.4 Terminal and completion

Shortcut| Action| PSReadLine function
"Ctrl+L"| Clear the terminal screen.| "ClearScreen"
"Tab"| Display menu-based completion.| "MenuComplete"

Menu completion allows you to cycle through available completion results.

3. PSReadLine configuration

The keybindings are part of a broader PSReadLine configuration.

Setting| Configured value| Purpose
"HistorySaveStyle"| "SaveIncrementally"| Save commands incrementally.
"HistoryNoDuplicates"| "$true"| Avoid duplicate history entries.
"HistorySearchCursorMovesToEnd"| "$true"| Move the cursor to the end of a recalled history entry.
"MaximumHistoryCount"| "10000"| Set the maximum history entry count.
"BellStyle"| "None"| Disable the terminal bell.
"EditMode"| "Windows"| Use Windows-style editing behavior.
"PredictionSource"| "History"| Use command history for predictions.
"PredictionViewStyle"| "ListView"| Display predictions in a list.

The module checks whether each option is supported by the installed PSReadLine version before applying it.

Prediction and syntax-highlighting configuration are also applied when their corresponding options are available.

4. Inspect active keybindings

Use PSReadLine's built-in commands to inspect the active configuration.

List all key handlers

Get-PSReadLineKeyHandler

Inspect a specific key

Get-PSReadLineKeyHandler -Chord Ctrl+L

Inspect current options

Get-PSReadLineOption

These commands show the effective configuration for the current interactive session.

5. Customize keybindings

You can add personal keybindings in "HETFSCustom.ps1" without modifying the managed PSReadLine module.

For example, to bind "Ctrl+Shift+L" to clear the screen:

if (Get-Command Set-PSReadLineKeyHandler -ErrorAction SilentlyContinue) {
    Set-PSReadLineKeyHandler `
        -Chord 'Ctrl+Shift+L' `
        -Function ClearScreen
}

To bind a shortcut to a custom function:

function Invoke-ProjectNavigation {
    Set-Location (Join-Path $HOME 'Projects')
}

if (Get-Command Set-PSReadLineKeyHandler -ErrorAction SilentlyContinue) {
    Set-PSReadLineKeyHandler `
        -Chord 'Ctrl+Shift+P' `
        -ScriptBlock {
            Invoke-ProjectNavigation
            [Microsoft.PowerShell.PSConsoleReadLine]::AcceptLine()
        }
}

Choose shortcuts carefully. A custom binding can replace an existing PSReadLine handler or conflict with terminal-emulator shortcuts.

See "Customization" (customization.md) for guidance on maintaining personal profile behavior.

6. Interactive session requirements

The PSReadLine module checks the host and console input/output state before configuring interactive behavior.

Configuration is skipped when:

- The session is not recognized as an interactive PowerShell host.
- Console input or output is redirected.
- PSReadLine is unavailable.
- A particular option or key-handler command is unsupported.

Individual configuration failures are isolated. A failed keybinding does not prevent the module from attempting to configure the remaining bindings.

7. Troubleshooting

Shortcuts do not work

Check that PSReadLine is available:

Get-Module -Name PSReadLine
Get-Command Set-PSReadLineKeyHandler

Inspect the active key handlers:

Get-PSReadLineKeyHandler

If the expected handler is missing, check whether the profile module loaded:

Get-ProfileStatus

Predictions are unavailable

Inspect the active prediction settings:

Get-PSReadLineOption |
    Select-Object PredictionSource, PredictionViewStyle

Prediction options depend on the installed PSReadLine version and supported host capabilities.

Test without profile configuration

Start a clean session:

pwsh -NoProfile

This helps determine whether a shortcut conflict originates from "pwsh-config", another profile customization, or the terminal host.

8. Related documentation

- "Customization" (customization.md)
- "Profile runtime" (../architecture/profile-runtime.md)
- "Tooling architecture" (../architecture/tooling.md)
- "Cross-platform support" (cross-platform.md)
- "Troubleshooting" (../operations/troubleshooting.md)

References

- "PSReadLine documentation" (https://learn.microsoft.com/powershell/module/psreadline/about/about_psreadline)
- "Set-PSReadLineKeyHandler" (https://learn.microsoft.com/powershell/module/psreadline/set-psreadlinekeyhandler)
- "Get-PSReadLineKeyHandler" (https://learn.microsoft.com/powershell/module/psreadline/get-psreadlinekeyhandler)
- "Get-PSReadLineOption" (https://learn.microsoft.com/powershell/module/psreadline/get-psreadlineoption)
