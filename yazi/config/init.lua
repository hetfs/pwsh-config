-- ============================================================
-- Yazi Lua Initialization
-- Windows | Source-built Yazi
-- ============================================================
--
-- Default configuration:
--   %AppData%\yazi\config\init.lua
--
-- Alternate configuration:
--   %USERPROFILE%\.config\yazi-alt\init.lua
--
-- Plugin setup is performed during startup.
-- ============================================================


-- ------------------------------------------------------------
-- Startup
-- ------------------------------------------------------------

ya.dbg("Yazi: init.lua loaded")


-- ------------------------------------------------------------
-- Git
-- ------------------------------------------------------------

require("git"):setup {
	-- Order of Git status signs in the linemode.
	order = 1500,
}


-- ------------------------------------------------------------
-- Rclone
-- ------------------------------------------------------------

require("rclone"):setup()


-- ------------------------------------------------------------
-- Full Border
-- ------------------------------------------------------------

require("full-border"):setup()


-- ------------------------------------------------------------
-- Starship
-- ------------------------------------------------------------

require("starship"):setup()


-- ------------------------------------------------------------
-- Session
-- ------------------------------------------------------------

require("session"):setup {
	-- Synchronize yanked files between Yazi instances.
	sync_yanked = true,
}


-- ------------------------------------------------------------
-- Folder Rules
-- ------------------------------------------------------------

require("folder-rules"):setup()


-- ------------------------------------------------------------
-- Custom Linemode
-- ------------------------------------------------------------
--
-- Configure in yazi.toml:
--
--   [mgr]
--   linemode = "size_and_mtime"
--
-- Displays file size and modification time.
-- Uses the current Yazi Linemode API.
-- ------------------------------------------------------------

function Linemode:size_and_mtime()
	local time = self._file.stat.mtime

	if not time then
		time = ""
	elseif time.year == ya.time().year then
		time = time:format("%b %d %H:%M")
	else
		time = time:format("%b %d  %Y")
	end

	local size = self._file:size()

	return ui.Line(string.format(
		"%s %s",
		size and ya.readable_size(size) or "-",
		time
	))
end


-- ------------------------------------------------------------
-- Initialization Complete
-- ------------------------------------------------------------

ya.dbg("Yazi: plugin initialization complete")

