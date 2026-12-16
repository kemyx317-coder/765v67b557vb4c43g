-- Data normalization and run tracking for the dashboard. Never mutate host snapshots.
do
	local D = {
		limits = { lists = 6, lines = 6, materials = 4, materialBars = 6, progress = 8, stats = 12, hud = 4 },
		rateAfter = 5,
	}
	X.dashboardData = D

	function D.number(value)
		return X.finite(value) and value or nil
	end

	local function object(value)
		return type(value) == "table" and value or nil
	end

	local function read(value, key)
		return object(value) and rawget(value, key) or nil
	end

	function D.text(value, fallback)
		if type(value) == "string" and value ~= "" then
			-- Limit work and prevent chopping a UTF-8 character in half.
			if #value > 180 then
				local stop = 181
				while stop > 177 and (value:byte(stop) or 0) >= 128 and value:byte(stop) < 192 do
					stop -= 1
				end
				value = value:sub(1, stop - 1) .. "…"
			end
			if utf8.len(value) then
				return value
			end
		elseif X.finite(value) then
			return tostring(value)
		end
		return fallback
	end

	function D.amount(value)
		if not X.finite(value) then
			return D.text(value, "—")
		end
		if math.abs(value) >= 1e12 then
			return ("%.4g"):format(value)
		end
		if value % 1 == 0 then
			return X.commas(value)
		end
		local whole, fraction = ("%.2f"):format(math.abs(value)):match("^(%d+)%.(%d+)$")
		if not whole then
			return tostring(value)
		end
		fraction = fraction:gsub("0+$", "")
		local sign = value < 0 and (whole ~= "0" or fraction ~= "") and "-" or ""
		return sign .. X.commas(tonumber(whole)) .. (fraction ~= "" and "." .. fraction or "")
	end

	function D.signed(value)
		return D.number(value) and ((value > 0 and "+" or "") .. D.amount(value)) or "—"
	end

	-- Rounded for reading at a glance: 5,617,609.74 becomes 5.6M.
	function D.short(value)
		if not X.finite(value) then
			return "—"
		end
		local size = math.abs(value)
		if size >= 1e15 then
			return D.amount(value)
		end
		for _, unit in ipairs({ { 1e12, 1e12, "T" }, { 1e9, 1e9, "B" }, { 1e6, 1e6, "M" }, { 1e4, 1e3, "K" } }) do
			if size >= unit[1] * 0.99995 then
				return (("%.1f"):format(value / unit[2]):gsub("%.0$", "")) .. unit[3]
			end
		end
		if size < 10 and value % 1 ~= 0 then
			return D.amount(math.round(value * 10) / 10)
		end
		return D.amount(math.round(value))
	end

	function D.change(value)
		return D.number(value) and ((value > 0 and "+" or "") .. D.short(value)) or "—"
	end

	function D.ratio(value, maximum)
		if X.finite(value) and X.finite(maximum) and maximum > 0 then
			return math.clamp(value / maximum, 0, 1)
		end
		return nil
	end

	function D.icon(value)
		if type(value) == "string" and #value <= 120 and utf8.len(value) then
			return X.iconId(value)
		end
		if X.finite(value) and value > 0 and value <= 2 ^ 53 and value % 1 == 0 then
			return X.iconId(value)
		end
		return nil
	end

	local function indexed(source, limit, convert)
		local result = {}
		for index = 1, limit do
			local item = read(source, index)
			if item ~= nil then
				local converted = convert(item)
				if converted ~= nil then
					table.insert(result, converted)
				end
			end
		end
		return result
	end

	local function bar(entry, label)
		if not object(entry) then
			return nil
		end
		return {
			id = D.text(read(entry, "id")),
			label = D.text(read(entry, "label"), label or "Progress"),
			value = D.number(read(entry, "value")),
			max = D.number(read(entry, "max")),
			text = D.text(read(entry, "text")),
			risky = read(entry, "risky") == true,
		}
	end

	local function listLine(entry)
		local label = D.text(object(entry) and read(entry, "label") or entry)
		local value = D.text(read(entry, "value"))
		if label or value then
			return { label = label or "", value = value, icon = D.icon(read(entry, "icon")) }
		end
		return nil
	end

	local function listCard(entry)
		if not object(entry) then
			return nil
		end
		return {
			id = D.text(read(entry, "id")),
			title = D.text(read(entry, "title"), "List"),
			icon = D.icon(read(entry, "icon")),
			headline = D.text(read(entry, "headline")),
			lines = indexed(read(entry, "lines"), D.limits.lines, listLine),
			footer = D.text(read(entry, "footer")),
		}
	end

	local function materialCard(entry)
		if not object(entry) then
			return nil
		end
		return {
			id = D.text(read(entry, "id")),
			title = D.text(read(entry, "title"), "Materials"),
			icon = D.icon(read(entry, "icon")),
			bars = indexed(read(entry, "bars"), D.limits.materialBars, bar),
		}
	end

	local function statId(value)
		return type(value) == "string" and #value <= 80 and D.text(value) or nil
	end

	local function stat(entry)
		if not object(entry) then
			return nil
		end
		local id = statId(read(entry, "id"))
		local label = D.text(read(entry, "label"), id or "Stat")
		local value = read(entry, "value")
		return {
			id = id or statId(label),
			label = label,
			icon = D.icon(read(entry, "icon")),
			value = D.number(value) or D.text(value),
			delta = D.number(read(entry, "delta")),
			track = read(entry, "track") == true,
		}
	end

	local function preview(entry, generic)
		if not object(entry) then
			return nil
		end
		local model = read(entry, "model")
		return {
			title = D.text(read(entry, "title"), generic and "Preview" or "Target"),
			label = D.text(read(entry, "label")) or D.text(read(entry, "name")),
			-- only a host's own note; with no model and no note the stage is not drawn
			placeholder = D.text(read(entry, "placeholder")),
			model = typeof(model) == "Instance" and model or nil,
			health = D.number(read(entry, "health")),
			maxHealth = D.number(read(entry, "maxHealth")),
			distance = D.number(read(entry, "distance")),
			live = not generic or read(entry, "live") == true,
		}
	end

	function D.normalize(raw)
		if not object(raw) then
			return nil
		end
		-- A host can send `idle = true` to keep showing current readings between runs.
		local running = read(raw, "running") == true
		if not running and read(raw, "idle") ~= true then
			return { running = false }
		end

		local generic = preview(read(raw, "preview"), true)
		local rawTarget = read(raw, "target")
		local isModel = typeof(rawTarget) == "Instance"
		local target = not isModel and preview(rawTarget, false) or nil
		local name, targetHealth = D.text(read(raw, "targetName")), D.number(read(raw, "targetHealth"))
		if not target and (isModel or name ~= nil or targetHealth ~= nil) then
			target = preview({
				model = rawTarget,
				name = name,
				health = targetHealth,
				maxHealth = read(raw, "targetMaxHealth"),
				distance = read(raw, "distance"),
			}, false)
		end
		local health = bar(read(raw, "health"), "Health")
		local playerHealth = D.number(read(raw, "playerHealth"))
		if not health and playerHealth then
			health = bar({ value = playerHealth, max = read(raw, "playerMaxHealth") }, "Health")
		end

		local segments
		local rawSegments = read(raw, "segments")
		if object(rawSegments) then
			local total = math.clamp(math.floor(D.number(read(rawSegments, "total")) or 1), 1, 20)
			local current = math.clamp(math.floor(D.number(read(rawSegments, "current")) or 0), 0, total)
			segments = {
				title = D.text(read(rawSegments, "title"), "Progress"),
				current = current,
				total = total,
				note = D.text(read(rawSegments, "note")),
			}
		end
		local lists = indexed(read(raw, "lists"), D.limits.lists, listCard)
		if #lists == 0 then
			lists[1] = listCard(read(raw, "list"))
		end
		local stats = indexed(read(raw, "stats"), D.limits.stats, stat)
		local byId, hud, selected = {}, {}, {}
		for _, entry in ipairs(stats) do
			entry.track = entry.track and running -- no trends outside a run
			if entry.id and not byId[entry.id] then
				byId[entry.id] = entry
			else
				entry.track = false -- the first occurrence owns the series
			end
		end
		local hudStats = read(raw, "hudStats")
		for index = 1, D.limits.hud do
			local id = statId(read(hudStats, index))
			if id and byId[id] and not selected[id] then
				hud[index] = byId[id]
				selected[id] = true
			end
		end
		return {
			running = running,
			idle = not running,
			mode = D.text(read(raw, "mode")),
			status = D.text(read(raw, "status"), ""),
			elapsed = D.number(read(raw, "elapsed")),
			target = generic or target,
			genericPreview = generic ~= nil,
			health = health,
			segments = segments,
			lists = lists,
			progress = indexed(read(raw, "progress"), D.limits.progress, bar),
			materials = indexed(read(raw, "materials"), D.limits.materials, materialCard),
			stats = stats,
			hud = hud,
		}
	end

	-- A series belongs to a stable id for one continuous run. The clock comes from
	-- the renderer, not snapshot elapsed.
	function D.track(tracks, stats, now)
		local active = {}
		for _, entry in ipairs(stats) do
			if entry.track then
				local id, value = entry.id, D.number(entry.value)
				local series = tracks[id]
				entry.delta = nil
				if value ~= nil then
					if not series then
						series = { base = value, since = now }
						tracks[id] = series
					end
					local delta = D.number(value - series.base)
					local elapsed = now - series.since
					entry.delta = delta
					-- an hourly rate from the first few seconds would be a wild guess
					entry.rate = delta and elapsed >= D.rateAfter and D.number(delta / elapsed * 3600) or nil
				end
				if series then
					active[id] = true
				end
			end
		end
		for id in pairs(tracks) do
			if not active[id] then
				tracks[id] = nil
			end
		end
	end
end
