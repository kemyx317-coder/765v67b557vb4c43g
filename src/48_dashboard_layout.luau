-- View preferences are local to the panel and universe, not part of game data.
do
	local L = {}
	X.dashboardLayout = L

	local function id(value)
		return type(value) == "string" and #value > 0 and #value <= 640 and value ~= "\0" and value or nil
	end

	local function keys(input, limit)
		local output, seen = {}, {}
		for i = 1, limit do
			local key = type(input) == "table" and id(rawget(input, i))
			if key and not seen[key] then
				seen[key] = true
				table.insert(output, key)
			end
		end
		return output
	end

	function L.clean(raw)
		raw = type(raw) == "table" and raw or {}
		local hidden = {}
		for _, key in ipairs(keys(rawget(raw, "hidden"), 64)) do
			hidden[key] = true
		end
		local size = rawget(raw, "size")
		local width = type(size) == "table" and rawget(size, "width")
		local height = type(size) == "table" and rawget(size, "height")
		return {
			order = keys(rawget(raw, "order"), 64),
			hidden = hidden,
			hud = type(rawget(raw, "hud")) == "table" and keys(rawget(raw, "hud"), 4) or nil,
			size = X.finite(width) and X.finite(height) and width > 0 and height > 0 and {
				width = math.clamp(width, 240, 8192),
				height = math.clamp(height, 102, 8192),
			} or nil,
		}
	end

	function L.snapshot(layout)
		local hidden = {}
		for key in pairs(layout.hidden) do
			table.insert(hidden, key)
		end
		table.sort(hidden)
		return {
			order = table.clone(layout.order),
			hidden = hidden,
			hud = layout.hud and table.clone(layout.hud),
			size = layout.size and table.clone(layout.size),
		}
	end

	function L.sort(layout, entries)
		local rank = {}
		for index, key in ipairs(layout.order) do
			rank[key] = index
		end
		for index, entry in ipairs(entries) do
			entry.rank = rank[entry.id] or (64 + index)
		end
		table.sort(entries, function(a, b)
			return a.rank < b.rank
		end)
		return entries
	end

	-- Stable IDs work even when a host translates a title. Duplicate display
	-- labels in an older host receive an occurrence suffix within their group.
	function L.add(entries, kind, key, label, frame)
		-- Escape ':' so a real key ending in ':2' cannot collide with a duplicate.
		local base = kind .. ":" .. (id(key) or label):gsub("%%", "%%25"):gsub(":", "%%3A")
		local unique, occurrence = base, 1
		local used = {}
		for _, entry in ipairs(entries) do
			used[entry.id] = true
		end
		while used[unique] do
			occurrence += 1
			unique = base .. ":" .. occurrence
		end
		table.insert(entries, { id = unique, label = label, frame = frame })
	end
end
