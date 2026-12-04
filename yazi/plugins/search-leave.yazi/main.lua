--- @since 26.8.15

local target = ya.sync(function()
	local current = cx.active.current
	local hovered = current.hovered

	if not current.cwd.spec.is_search or not hovered then
		return
	end

	return Url(hovered.path)
end)

local function entry()
	local url = target()
	if url then
		ya.emit("reveal", { url, raw = true })
	else
		ya.emit("leave", {})
	end
end

return { entry = entry }
