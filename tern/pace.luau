local DAY = 86400000

local function finite(value)
    return type(value) == "number" and value == value and math.abs(value) ~= math.huge
end

return function(limit, nowMs, previousResetMs): (number?, boolean)
    local window = type(limit) == "table" and limit.window
    local finish = type(window) == "table" and window.resetsAt
    if not finite(finish) or not finite(nowMs) or nowMs >= finish then return nil, false end

    local start, estimated
    if limit.id == "monthly" then
        start = window.startsAt
        if start == nil then
            local ok, reset = pcall(os.date, "!*t", math.floor(finish / 1000))
            if not ok or not reset then return nil, false end
            -- Subtracting the UTC day lands on the preceding month's last day.
            local last = os.date("!*t", math.floor(finish / 1000) - reset.day * 86400)
            local inferred = finish - math.max(last.day, reset.day) * DAY
            if finite(previousResetMs) and math.abs(previousResetMs - inferred) <= 4 * DAY then
                local prior = os.date("!*t", math.floor(previousResetMs / 1000))
                if prior.month == last.month and prior.year == last.year then start = previousResetMs end
            end
            if start == nil then start, estimated = inferred, true end
        end
    elseif limit.id == "rolling-5h" or limit.id == "weekly" then
        local duration = window.durationMs
        if not finite(duration) or duration <= 0 then
            duration = limit.id == "weekly" and 7 * DAY or 5 * 60 * 60 * 1000
        end
        start = finish - duration
    else
        return nil, false
    end

    if not finite(start) or start >= finish or nowMs < start then return nil, estimated == true end
    return (nowMs - start) / (finish - start), estimated == true
end
