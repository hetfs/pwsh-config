-- ============================================================
-- Yazi Lua Initialization
-- Windows | Source-built Yazi
-- ============================================================
--
-- Configuration:
--   Default:
--     %AppData%\yazi\config\init.lua
--
--   Alternate:
--     %USERPROFILE%\.config\yazi-alt\init.lua
--
--   Active configuration directory:
--     YAZI_CONFIG_HOME
--
-- Responsibilities:
--   1. Startup diagnostics
--   2. Plugin initialization
--   3. Custom linemode
--   4. Custom status extensions
--
-- Plugin configuration is divided between:
--   init.lua     -> setup() plugins and Lua extensions
--   keymap.toml -> interactive plugin keybindings
--   yazi.toml   -> previewers, preloaders, fetchers
--
-- ============================================================


-- ============================================================
-- 00. Startup
-- ============================================================

ya.dbg("Yazi: init.lua loaded")

local config_home = os.getenv("YAZI_CONFIG_HOME")

ya.dbg(
    "Yazi: configuration directory = "
    .. tostring(config_home)
)


-- ============================================================
-- 01. Navigation
-- ============================================================

-- Open files and directories intelligently.
-- Allow opening multiple selected files.
require("smart-enter"):setup {
    open_multi = true,
}


-- ============================================================
-- 02. Git Integration
-- ============================================================

-- Configure Git status linemode.
--
-- Git fetcher rules must also be configured in yazi.toml.
require("git"):setup {
    order = 1500,
}


-- ============================================================
-- 03. VS Code Git Colors
-- ============================================================

-- Display Git status colors and signs.
--
-- Requires the vscode-git-colors plugin.
--
-- Git fetcher rules for this plugin must be configured
-- separately in yazi.toml.
require("vscode-git-colors"):setup {
    modified = "#e2c08d",
    added = "#81b88b",
    untracked = "#73c991",
    deleted = "#c74e39",
    updated = "#e4676b",
    ignored = "#8c8c8c",

    modified_sign = "M",
    added_sign = "A",
    untracked_sign = "U",
    deleted_sign = "D",
    updated_sign = "M",
    ignored_sign = "",

    dir_sign = "●",

    -- Linemode child order.
    order = 1500,
}


-- ============================================================
-- 04. UI Enhancements
-- ============================================================

-- Draw borders around the manager, preview, and other panels.
require("full-border"):setup {
    -- Available values: "plain", "rounded"
    set = "rounded",
}


-- ============================================================
-- 05. Shell Integration
-- ============================================================

-- Integrate Yazi with the Starship prompt.
require("starship"):setup()


-- ============================================================
-- 06. Custom Shell
-- ============================================================

-- Configure command history for custom-shell.
require("custom-shell"):setup {
    history_path = "default",
    save_history = true,
}


-- ============================================================
-- 07. Session Management
-- ============================================================

-- Synchronize yanked files between Yazi instances.
--
-- session is a Yazi preset plugin.
require("session"):setup {
    sync_yanked = true,
}


-- ============================================================
-- 08. File Management
-- ============================================================

-- Apply custom directory sorting rules.
--
-- Requires:
--   plugins/folder-rules.yazi/main.lua
--
-- The plugin must return a setup function.
require("folder-rules"):setup()


-- ============================================================
-- 09. File Search - YAFG
-- ============================================================

-- Yet Another FG:
-- fuzzy file search and content search.
--
-- Requirements:
--   bash
--   ripgrep
--   fzf
--   bat
--   Neovim
require("yafg"):setup {
    -- fzf key syntax.
    toggle_mode_key = "alt-t",

    -- Editor used to open selected files.
    editor = "nvim",

    -- Additional editor arguments.
    args = { "--noplugin" },

    -- Open selected results at the matching row.
    file_arg_format = "+{row} {file}",
}


-- ============================================================
-- 10. DuckDB
-- ============================================================

-- Manually installed duckdb.yazi plugin.
--
-- DuckDB CLI must be installed separately and available
-- through PATH.
--
-- This setup call is required even when DuckDB previewer
-- and preloader rules are configured in yazi.toml.
require("duckdb"):setup {
    -- Available modes: "standard", "summarized"
    mode = "summarized",

    -- Number of rows retained in the cache.
    cache_size = 1000,

    -- Row ID display: true, false, or "dynamic".
    row_id = "dynamic",

    -- Minimum width for min/max columns.
    minmax_column_width = 21,

    -- Column width fitting factor.
    column_fit_factor = 10.0,
}


-- ============================================================
-- 11. Detailed Linemode
-- ============================================================

-- Detailed linemode:
--   File size
--   Directory item count
--   Modification time
--
-- Native Windows displays size/count and date.
-- Unix owner and permission fields are not applicable here.
--
-- Configure in yazi.toml:
--
--   [mgr]
--   linemode = "detailed"
--
-- This plugin requires a compatible Yazi plugin API.
require("detailed"):setup {
    max_items = 500,
    cache_ttl = 120,
    max_concurrent = 4,
    max_cache_entries = 1024,
    read_timeout = 30,

    -- Nerd Font: nf-md-file_multiple
    count_icon = "\u{f0222}",

    size_width = 7,
}


-- ============================================================
-- 12. Custom Linemode
-- ============================================================

-- Alternative custom linemode.
--
-- To use this instead of detailed, configure in yazi.toml:
--
--   [mgr]
--   linemode = "size_and_mtime"
--
-- Note:
--   Yazi uses one active linemode at a time.
--   This function is retained as an alternative.
--
-- Displays:
--   File size
--   Modification time
-- ============================================================

function Linemode:size_and_mtime()
    local file = self._file
    local stat = file and file.stat
    local mtime = stat and stat.mtime

    local time =
        mtime and mtime:format("%b %d %H:%M")
        or "-"

    local size = file and file:size()

    local readable_size =
        size and ya.readable_size(size)
        or "-"

    return ui.Line(string.format(
        "%s %s",
        readable_size,
        time
    ))
end


-- ============================================================
-- 13. Custom Status Extension
-- ============================================================

-- Display the target path for symbolic links.
Status:children_add(function(self)
    local current = self._current
    local hovered = current and current.hovered

    if hovered and hovered.link_to then
        return ui.Line(
            " -> " .. tostring(hovered.link_to)
        )
    end

    return ui.Line("")
end, 3300, Status.LEFT)


-- ============================================================
-- 14. Plugin Initialization Notes
-- ============================================================
--
-- The following plugins are activated through keymap.toml:
--
--   smart-tab
--   smart-switch
--   parent-arrow
--   confirm-quit
--   smart-paste
--   chmod
--   diff
--   compress
--   yazip
--   omni-trash
--   exiftool
--   vcs-files
--   toggle-pane
--   mount
--   rclone
--   zoom
--   search-leave
--
-- These do not need setup() calls here unless their
-- individual README explicitly documents one.
--
--
-- Previewer/fetcher plugins are configured in yazi.toml:
--
--   exifaudio
--   piper
--   types
--   git
--   vscode-git-colors
--   duckdb
--
--
-- Plugins initialized above:
--
--   smart-enter
--   git
--   vscode-git-colors
--   full-border
--   starship
--   custom-shell
--   session
--   folder-rules
--   yafg
--   duckdb
--   detailed
--
--
-- Windows compatibility:
--
--   sduf is intentionally not initialized here.
--   Its plugin requires df and explicitly does not
--   support Windows.
--
-- ============================================================


-- ============================================================
-- Initialization Complete
-- ============================================================

ya.dbg("Yazi: init.lua initialization complete")
