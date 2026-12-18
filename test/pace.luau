local pace = require('../tern/pace')
local DAY = 86400000

local function limit(id, reset, duration, start)
    return { id = id, window = { resetsAt = reset, durationMs = duration, startsAt = start } }
end

local function check(result, expected, estimated)
    assert(result[1] == expected, tostring(result[1]) .. " ~= " .. tostring(expected))
    assert(result[2] == estimated)
end

-- February 1 in ordinary and leap years, April 1, and March 1 UTC.
local months = {
    {1677628800000, 1675209600000, 28}, -- 2023-03-01 / 2023-02-01
    {1709251200000, 1706745600000, 29}, -- 2024-03-01 / 2024-02-01
    {1714521600000, 1711929600000, 30}, -- 2024-05-01 / 2024-04-01
    {1711929600000, 1709251200000, 31}, -- 2024-04-01 / 2024-03-01
}
for _, case in months do
    local reset, start, days = case[1], case[2], case[3]
    assert(reset - start == days * DAY)
    check({pace(limit("monthly", reset), start)}, 0, true)
    check({pace(limit("monthly", reset), start + (days * DAY) / 2)}, 0.5, true)
end

-- Month-end clamping, leap day, and the December-to-January year boundary.
check({pace(limit("monthly", 1680220800000), 1677542400000)}, 0, true) -- Mar 31 -> Feb 28, 2023
check({pace(limit("monthly", 1711843200000), 1709164800000)}, 0, true) -- Mar 31 -> Feb 29, 2024
check({pace(limit("monthly", 1717113600000), 1714435200000)}, 0, true) -- May 31 -> Apr 30
check({pace(limit("monthly", 1738281600000), 1735603200000)}, 0, true) -- Jan 31 -> Dec 31

local febReset = 1709078400000 -- 2024-02-28 UTC
local janObserved = 1706659200000 -- 2024-01-31 UTC; differs from clamped January 28
check({pace(limit("monthly", febReset), 1707868800000, janObserved)}, 0.5, false)
check({pace(limit("monthly", febReset, nil, 1706572800000), 1706572800000, janObserved)}, 0, false)
check({pace(limit("monthly", febReset), 1706400000000, 1704067200000)}, 0, true) -- stale Jan 1
check({pace(limit("monthly", 1709251200000), 1706745600000, 1706659200000)}, 0, true) -- Jan 31 is not February

local fixed = 1710115200000 -- 2024-03-11 00:00 UTC, across US daylight saving change
check({pace(limit("weekly", fixed), fixed - 7 * DAY)}, 0, false)
check({pace(limit("weekly", fixed), fixed - 3.5 * DAY)}, 0.5, false)
check({pace(limit("weekly", fixed, 2 * DAY), fixed - DAY)}, 0.5, false)
check({pace(limit("rolling-5h", fixed), fixed - 2.5 * 3600000)}, 0.5, false)
check({pace(limit("rolling-5h", fixed, 2 * 3600000), fixed - 3600000)}, 0.5, false)
check({pace(limit("rolling-5h", fixed, 0), fixed - 2.5 * 3600000)}, 0.5, false)

check({pace(limit("monthly", febReset), 1706400000000 - 1)}, nil, true)
check({pace(limit("weekly", fixed), fixed)}, nil, false)
check({pace(limit("weekly", fixed), fixed - 7 * DAY - 1)}, nil, false)
check({pace(limit("monthly", febReset, nil, febReset), febReset - 1)}, nil, false)
check({pace(limit("monthly", febReset, nil, 0 / 0), febReset - 1)}, nil, false)
check({pace(limit("monthly", nil), 0)}, nil, false)
check({pace(limit("unknown", fixed), fixed - DAY)}, nil, false)
check({pace(limit("rolling-5h", 21600000), 0)}, nil, false)
check({pace(limit("rolling-5h", 18000000), 0)}, 0, false)
