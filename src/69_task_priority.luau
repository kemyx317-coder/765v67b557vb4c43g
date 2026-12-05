do
	function X.priorityEditor(window, section, spec)
		local defaults, tasks = {}, {}
		for _, entry in ipairs(spec.Tasks) do
			local id = entry.Id
			if type(id) == "string" and id ~= "" and not tasks[id] then
				tasks[id] = entry
				table.insert(defaults, id)
			end
		end
		local order, enabled = table.clone(defaults), {}
		local picked = section:AddDropdown("ExorionTaskPriority", {
			Title = "Select an enabled task",
			Values = {},
			Save = false,
			Shortcut = false,
			Display = function(id)
				return tasks[id].Label or id
			end,
		})
		local summary, lastText
		local function refresh()
			local nextEnabled, lines = {}, {}
			for _, id in ipairs(order) do
				local entry = tasks[id]
				local ok, active = true, true
				if entry.Enabled then
					ok, active = pcall(entry.Enabled)
				end
				if ok and active == true then
					table.insert(nextEnabled, id)
					table.insert(lines, #nextEnabled .. ". " .. (entry.Label or id))
				end
			end
			local changed = #enabled ~= #nextEnabled
			if not changed then
				for index, id in ipairs(nextEnabled) do
					if enabled[index] ~= id then
						changed = true
						break
					end
				end
			end
			enabled = nextEnabled
			if changed then
				picked:SetValues(enabled)
				if not picked.Value and enabled[1] then
					picked:SetValue(enabled[1], true)
				end
			end
			local text = #lines > 0 and table.concat(lines, "\n")
				or "Turn on a supported task to rank it here."
			if text ~= lastText then
				lastText = text
				summary:SetValue(text)
			end
		end
		local function apply(save)
			refresh()
			X.call("task priority", spec.OnChanged, table.clone(order))
			if save then
				window.configs.dirty()
			end
		end
		local function move(by)
			local id = picked.Value
			refresh()
			local index = id and table.find(enabled, id)
			local other = index and enabled[index + by]
			if other then
				local a, b = table.find(order, id), table.find(order, other)
				order[a], order[b] = order[b], order[a]
				apply(true)
			end
		end
		section:AddButtonPair({
			Title = "Move up",
			Callback = function()
				move(-1)
			end,
		}, {
			Title = "Move down",
			Callback = function()
				move(1)
			end,
		})
		section:AddButton({
			Title = "Reset order",
			Callback = function()
				order = table.clone(defaults)
				apply(true)
			end,
		})
		summary = section:AddParagraph({ Title = "Task order", Content = "" })
		function window:GetTaskPriority()
			return table.clone(order)
		end
		function window:RestoreTaskPriority(saved)
			local clean, seen = {}, {}
			-- 2.5.4 saved only the task to do first.
			if type(saved) == "string" then
				saved = { saved }
			end
			for index = 1, type(saved) == "table" and #defaults or 0 do
				local id = saved[index]
				if type(id) == "string" and tasks[id] and not seen[id] then
					table.insert(clean, id)
					seen[id] = true
				end
			end
			for _, id in ipairs(defaults) do
				if not seen[id] then
					table.insert(clean, id)
				end
			end
			order = clean
			apply(false)
		end
		window.RefreshTaskPriority = refresh
		apply(false)
		local nextRefresh = 0
		window.scope:Connect(X.RunService.Heartbeat, function()
			local now = os.clock()
			if window.visible and window.selected == section.tab and now >= nextRefresh then
				nextRefresh = now + 0.4
				refresh()
			end
		end)
	end
end
