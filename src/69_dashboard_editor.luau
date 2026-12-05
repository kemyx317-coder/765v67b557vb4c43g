do
	function X.dashboardEditor(section, dashboard)
		local cards, readings, cardLabels, statLabels = {}, {}, {}, {}
		local none = "\0"
		local summary = section:AddParagraph({
			Title = "Card order",
			Content = "Start a session to see the cards and stats available for this game.",
		})
		local picked = section:AddDropdown("ExorionDashboardCard", {
			Title = "Select a dashboard card",
			Values = {},
			Searchable = true,
			Save = false,
			Display = function(id)
				return cardLabels[id] or id
			end,
		})
		local function status()
			local layout = dashboard:GetLayout()
			local lines = {}
			for index, card in ipairs(cards) do
				table.insert(
					lines,
					index .. ". " .. card.label .. (table.find(layout.hidden, card.id) and " (hidden)" or "")
				)
			end
			summary:SetValue(
				#lines > 0 and table.concat(lines, "\n")
					or "Start a session to see the cards and stats available for this game."
			)
		end
		local hud, defaults = {}, {}
		local hudMode
		local function sync()
			cards, readings, defaults = dashboard:GetLayoutChoices()
			local ids, stats = {}, { none }
			table.clear(cardLabels)
			table.clear(statLabels)
			statLabels[none] = "Empty"
			for _, entry in ipairs(cards) do
				table.insert(ids, entry.id)
				cardLabels[entry.id] = entry.label
			end
			for _, entry in ipairs(readings) do
				table.insert(stats, entry.id)
				statLabels[entry.id] = entry.label
			end
			picked:SetValues(ids)
			if picked.Value == nil and ids[1] then
				picked:SetValue(ids[1], true)
			end
			local layout = dashboard:GetLayout()
			for _, id in ipairs(layout.hud or {}) do
				if not statLabels[id] then
					statLabels[id] = id .. " (unavailable)"
					table.insert(stats, id)
				end
			end
			local current = layout.hud or defaults
			for index, control in ipairs(hud) do
				control:SetValues(stats)
				control:SetValue(current[index] or none, true)
			end
			hudMode:SetValue(layout.hud and "Custom stat selection" or "Using panel defaults")
			status()
		end
		local function change(layout)
			dashboard:SetLayout(layout)
			sync()
		end
		local function notice(text)
			section.window:Notify({ Content = text })
		end
		local function move(by)
			local order, seen = {}, {}
			local selected
			for index, entry in ipairs(cards) do
				order[index], seen[entry.id] = entry.id, true
				if picked.Value == entry.id then
					selected = index
				end
			end
			if not selected then
				notice("Choose an available dashboard card first.")
				return
			end
			local other = selected + by
			if not order[other] then
				return
			end
			order[selected], order[other] = order[other], order[selected]
			local layout = dashboard:GetLayout()
			for _, key in ipairs(layout.order) do
				if not seen[key] then
					table.insert(order, key)
				end
			end
			layout.order = order
			change(layout)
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
		section:AddButtonPair({
			Title = "Show / hide card",
			Callback = function()
				local id = picked.Value
				if not id then
					notice("Choose an available dashboard card first.")
					return
				end
				local layout = dashboard:GetLayout()
				local found = table.find(layout.hidden, id)
				if found then
					table.remove(layout.hidden, found)
				else
					table.insert(layout.hidden, id)
				end
				change(layout)
			end,
		}, {
			Title = "Reset cards",
			Callback = function()
				local layout = dashboard:GetLayout()
				layout.order, layout.hidden = {}, {}
				change(layout)
			end,
		})
		section:AddDivider("Island stats")
		section:AddParagraph({
			Content = "Choose up to four stats for the island. Empty slots are omitted. Use panel defaults to restore the game’s choices.",
		})
		hudMode = section:AddParagraph({ Content = "Using panel defaults" })
		for index = 1, 4 do
			hud[index] = section:AddDropdown("ExorionDashboardHud" .. index, {
				Title = "Island stat " .. index,
				Values = { none },
				Default = none,
				Save = false,
				Display = function(id)
					return statLabels[id] or "Empty"
				end,
				Callback = function(value)
					local layout = dashboard:GetLayout()
					local current, selected = layout.hud or defaults, {}
					for i = 1, 4 do
						local id = current[i]
						if i == index then
							if value and value ~= none then
								table.insert(selected, value)
							end
						elseif id and id ~= value then
							table.insert(selected, id)
						end
					end
					layout.hud = selected
					change(layout)
				end,
			})
		end
		section:AddButton({
			Title = "Use panel defaults",
			Callback = function()
				local layout = dashboard:GetLayout()
				layout.hud = nil
				change(layout)
			end,
		})
		dashboard.onCatalogChanged = sync
		sync()
	end
end
