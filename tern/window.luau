-- Extend the built-in OpenCode Go chip. Never register a second widget.
local pace = require("./pace")
local chip = "#widgetbar .wg[data-widget='usage:opencode-go']"
local native = chip .. " .wg-usage-stack"
local limits, monthEnd, monthStart, sampledAt, lastCSS
local pending, nextPoll = false, 0

local function countdown(ms)
	local hours = math.floor(ms / 3600000)
	local minutes = math.floor(ms / 60000) % 60
	if hours >= 24 then return string.format("%dd%dh", math.floor(hours / 24), hours % 24) end
	if hours > 0 then return string.format("%dh%dm", hours, minutes) end
	return if minutes > 0 then minutes .. "m" else "<1m"
end

local function update()
	local now = os.time() * 1000
	if sampledAt and sampledAt > now and sampledAt < now + 1000 then now = sampledAt end
	local rules = {}
	for i, id in ipairs({ "rolling-5h", "weekly", "monthly" }) do
		local limit = limits and limits[id]
		local used = limit and limit.amount and tonumber(limit.amount.usedFraction)
		if not used or used < 0 or used > 1 then continue end
		local elapsed, estimated = pace(limit, now, monthStart)
		if not elapsed then continue end
		if i < 3 then
			local win = native .. " .wg-usage-win:nth-child(" .. i .. ")"
			table.insert(rules, string.format([[%s {position:relative}
%s::after {content:'';position:absolute;bottom:-1px;left:calc(%.2f%% - 0.75px);height:5px;width:1.5px;background-color:var(--t1);border-radius:1px;pointer-events:none}]], win, win, elapsed * 100))
		else
			local color = if used >= 1 then "bad" elseif used >= 0.8 then "warn" else "t1"
			local fill = if used >= 1 then "#ff506e" elseif used >= 0.8 then "#efc447" else "#b482ef"
			local tick = if estimated then "#a6a6b2" else "#dddde9"
			table.insert(rules, string.format([[
%s {position:relative}
%s:has(.wg-usage-stack)::after {content:'%s';position:absolute;right:15px;top:2px;color:var(--t3);font-size:11px;line-height:14px;font-variant-numeric:tabular-nums}
%s {position:relative;column-gap:13px}
%s::before {content:'Mo';position:absolute;right:87px;top:0.5px;font-size:10.5px;color:var(--t3);line-height:14px}
%s::after {content:'%.0f%%';box-sizing:border-box;height:18px;line-height:14px;text-align:right;width:104px;padding-right:51px;color:var(--%s);
  background-image:linear-gradient(90deg,%s,%s),linear-gradient(90deg,%s %.2f%%,#86869938 %.2f%%);
  background-size:1.5px 5px,100%% 2px;background-repeat:no-repeat;background-position:%.2f%% 100%%,0%% 100%%}
]], chip, chip, countdown(limit.window.resetsAt - now), native, native, native, used * 100, color,
				tick, tick, fill, used * 100, used * 100, elapsed * 100))
		end
	end
	local css = table.concat(rules, "\n")
	if css ~= lastCSS then tern.css("pace", css); lastCSS = css end
end

local function data(result)
	if not result or result.status ~= 0 then return nil end
	local ok, decoded = pcall(tern.json.decode, result.stdout)
	return if ok and type(decoded) == "table" then decoded else nil
end

-- The live report gives the next anniversary only. Read the prior one once per
-- cycle from local history. Never borrow another account's reset.
local function anchor(finish, now)
	if finish == monthEnd then return end
	monthStart, monthEnd = monthEnd, finish
	if monthStart and monthStart <= now then return end
	monthStart = nil
	pcall(tern.process.run, { "omp", "usage", "--provider", "opencode-go", "--history", "--days", "33", "--json", "--redact" },
		{ timeout_ms = 10000 }, function(result)
			local history = data(result)
			if not history or type(history.entries) ~= "table" or monthEnd ~= finish then return end
			local account, previous, current
			for _, row in ipairs(history.entries) do
				if row.limitId ~= "monthly" or row.provider ~= "opencode-go" then continue end
				if row.accountKey == nil or (account and account ~= row.accountKey) then return end
				account = row.accountKey
				local reset = tonumber(row.resetsAt)
				if reset == finish then current = true end
				if reset and reset <= now and (not previous or reset > previous) then previous = reset end
			end
			if current and previous then monthStart = previous; update() end
		end)
end

local function received(result)
	pending = false
	local now = os.time() * 1000
	nextPoll = now + 300000
	local payload = data(result)
	local reports = payload and payload.reports
	limits = {}
	if type(reports) == "table" and #reports == 1 and reports[1].provider == "opencode-go" and type(reports[1].limits) == "table" then
		sampledAt = tonumber(reports[1].fetchedAt)
		for _, limit in ipairs(reports[1].limits) do
			local reset = limit.window and tonumber(limit.window.resetsAt)
			if reset and reset > now and limit.id then
				limits[limit.id] = limit
				nextPoll = math.min(nextPoll, reset)
				if limit.id == "monthly" then anchor(reset, now) end
			end
		end
	end
	update()
end

local function poll()
	if pending then return end
	pending = true
	if not pcall(tern.process.run, { "omp", "usage", "--provider", "opencode-go", "--json", "--redact" },
		{ timeout_ms = 20000 }, received) then received(nil) end
end

local function tick()
	local now = os.time() * 1000
	if limits then update() end
	if now >= nextPoll then poll() end
	tern.timer(60000 - now % 60000, tick)
end

tern.command({ id = "refresh", title = "Refresh OpenCode Go usage", icon = "repeat", run = poll })
tern.timer(0, tick)
