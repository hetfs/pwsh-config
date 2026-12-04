--- @sync entry

local function entry(_, job)
    local parent = cx.active.parent

    if not parent then
        return
    end

    local offset = tonumber(job.args[1]) or 0
    local target = parent.files[parent.cursor + 1 + offset]

    if target and target.cha.is_dir then
        ya.emit("cd", { target.url })
    end
end

return {
    entry = entry,
}
