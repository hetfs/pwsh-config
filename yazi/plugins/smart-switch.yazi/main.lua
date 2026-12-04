--- @sync entry

local function entry(_, job)
    local target = tonumber(job.args[1])

    if not target or target < 1 then
        return
    end

    local current = cx.active.current

    -- Create only the number of tabs needed to reach the target.
    for _ = #cx.tabs + 1, target do
        ya.emit("tab_create", { current.cwd })

        if current.hovered then
            ya.emit("reveal", { current.hovered.url })
        end
    end

    ya.emit("tab_switch", { target })
end

return {
    entry = entry,
}
