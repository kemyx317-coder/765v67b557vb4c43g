-- The command bar: Ctrl+K anywhere, also while the menu is hidden. Type a few letters of a
-- setting and press Enter: a switch flips, "speed 80" sets a slider, "mode glide" picks a choice,
-- a button is pressed and a tab opens. Anything else is shown in the menu.
do
	local ROWS = 7
	local ROW = 40
	local FIELD = 46

	-- how well `words` fit, or nil when one of them is missing. Words at the start of the title
	-- count most, words that only fit the card or tab name least.
	local function score(words, title, place)
		title, place = " " .. title:lower(), " " .. place:lower()
		local total = 0
		for index, word in ipairs(words) do
			local at = title:find(" " .. word, 1, true)
			if at then
				total += at == 1 and index == 1 and 12 or 8
			elseif #word > 1 and title:find(word, 1, true) then
				total += 4
			elseif place:find(" " .. word, 1, true) then
				total += 2
			else
				return nil
			end
		end
		return total - #title * 0.02
	end

	local function split(text)
		local words = {}
		for word in text:lower():gmatch("%S+") do
			table.insert(words, word)
		end
		return words
	end

	function X.commandBar(library, window)
		local scope = window.scope
		local bar = { enabled = true, recent = {}, rows = {}, picked = 1, results = {} }
		window.commands = bar

		local function show(target)
			local section = target.section
			if not section.out then
				window:SetVisible(true)
			end
			if section.popout or not target.row then
				window:SelectTab(section.tab, true)
			else
				window:Reveal({ section = section, row = target.row })
			end
		end
		local function say(text)
			window:Notify({ Title = window.title, Content = text, Duration = 2 })
		end
		local function place(section)
			return section.tab.title .. " > " .. tostring(section.title)
		end
		local function shown(option, value)
			if option.Type == "Slider" then
				return tostring(value) .. (option.Unit or "")
			end
			return tostring(value)
		end

		-- everything that can be run right now
		local function all()
			local list = {
				{
					key = "stop",
					title = "Stop all",
					place = "Switch every feature off",
					run = function()
						library:PauseAll()
						say("Everything is off")
					end,
				},
				{
					key = "menu",
					title = window.visible and "Hide menu" or "Open menu",
					place = "Menu",
					run = function()
						window:Toggle()
					end,
				},
			}
			for _, tab in ipairs(window.tabs) do
				if not tab.hidden then
					table.insert(list, {
						key = "tab " .. tab.title,
						title = tab.title,
						place = "Open tab",
						hint = "Open",
						run = function()
							window:SetVisible(true)
							window:SelectTab(tab)
						end,
					})
				end
			end
			for _, id in ipairs(library.order) do
				local option = library.Options[id]
				local section = option and option.Section
				if section and section.tab and not section.tab.hidden then
					local entry = {
						key = "option " .. tostring(id),
						title = option.Title,
						place = place(section),
						option = option,
						target = { section = section, row = option.Frame },
					}
					if option.Type == "Toggle" then
						entry.hint = option.Value and "On" or "Off"
						entry.on = option.Value == true
						entry.run = function(wanted)
							if wanted == nil then
								wanted = not option.Value
							end
							if option:SetValue(wanted) then
								X.playSound(window, wanted and "on" or "off")
								say(option.Title .. (wanted and " is on" or " is off"))
							else
								say("Could not switch " .. option.Title)
							end
						end
					elseif option.Type == "Slider" or (option.Type == "Dropdown" and not option.Multi) then
						entry.hint = option.Value ~= nil and shown(option, option.Value) or "Show"
					end
					table.insert(list, entry)
				end
			end
			for _, item in ipairs(window.pressables or {}) do
				local section = item.section
				if item.object.Parent and section.tab and not section.tab.hidden then
					table.insert(list, {
						key = "button " .. place(section) .. item.title,
						title = item.title,
						place = place(section),
						hint = item.risky and "Show" or "Press",
						target = { section = section, row = item.object.Parent },
						run = not item.risky and item.fire or nil,
					})
				end
			end
			for _, entry in ipairs(list) do
				entry.run = entry.run or function()
					show(entry.target)
				end
			end
			return list
		end

		-- the words after a setting's name: a number, on/off or one of its choices
		local function withValue(entry, words, results)
			local option = entry.option
			if not option or #words < 2 then
				return
			end
			local last = words[#words]
			local head = table.move(words, 1, #words - 1, 1, {})
			local fit = score(head, entry.title, entry.place)
			if option.Type == "Toggle" and fit and (last == "on" or last == "off") then
				table.insert(results, {
					key = entry.key,
					title = entry.title,
					place = entry.place,
					hint = "Turn " .. last,
					fit = fit + 20,
					run = function()
						entry.run(last == "on")
					end,
				})
			elseif option.Type == "Slider" and fit and tonumber(last) then
				table.insert(results, {
					key = entry.key,
					title = entry.title,
					place = entry.place,
					hint = "Set to " .. last,
					fit = fit + 20,
					run = function()
						if option:SetValue(tonumber(last)) then
							X.playSound(window, "click")
							say(option.Title .. ": " .. shown(option, option.Value))
						end
					end,
				})
			elseif option.Type == "Dropdown" and not option.Multi then
				for _, value in ipairs(option.Values or {}) do
					local name = tostring(value)
					local best = score(words, entry.title .. " " .. name, "")
					-- the last word must belong to the choice, or every choice of the list would show
					if best and (" " .. name:lower()):find(" " .. last, 1, true) then
						table.insert(results, {
							key = entry.key,
							title = entry.title .. ": " .. name,
							place = entry.place,
							hint = "Choose",
							fit = best + 6,
							run = function()
								if option:SetValue(value) then
									X.playSound(window, "click")
									say(option.Title .. ": " .. name)
								end
							end,
						})
					end
				end
			end
		end

		function bar:Find(text)
			local words = split(text)
			local entries, results = all(), {}
			if #words == 0 then
				-- nothing typed: what was used last, then what is running
				local seen = {}
				local function add(entry)
					if not seen[entry.key] and #results < ROWS then
						seen[entry.key] = true
						table.insert(results, entry)
					end
				end
				for _, key in ipairs(self.recent) do
					for _, entry in ipairs(entries) do
						if entry.key == key then
							add(entry)
						end
					end
				end
				for _, entry in ipairs(entries) do
					if entry.on and entry.option.Action then
						add(entry)
					end
				end
				for _, entry in ipairs(entries) do
					add(entry)
				end
				return results
			end
			for index, entry in ipairs(entries) do
				local fit = score(words, entry.title, entry.place)
				-- the panel's own features come before the library's settings
				local section = entry.target and entry.target.section
				if fit and section and section.tab == window.SettingsTab then
					fit -= 3
				end
				if fit then
					entry.fit = fit + (table.find(self.recent, entry.key) and 1 or 0)
					table.insert(results, entry)
				end
				withValue(entry, words, results)
				entry.at = index
			end
			table.sort(results, function(a, b)
				if a.fit == b.fit then
					return a.title < b.title
				end
				return a.fit > b.fit
			end)
			for index = #results, ROWS + 1, -1 do
				results[index] = nil
			end
			return results
		end

		-- ---- the bar ----
		local shade, box, field, list
		local function paint()
			for index, row in ipairs(bar.rows) do
				local picked = index == bar.picked
				row.button.BackgroundTransparency = picked and 0 or 1
				row.mark.Visible = picked
			end
		end
		local function run(entry)
			if not entry then
				return
			end
			local at = table.find(bar.recent, entry.key)
			if at then
				table.remove(bar.recent, at)
			end
			table.insert(bar.recent, 1, entry.key)
			bar.recent[ROWS - 2] = nil
			bar:Close()
			X.call("command bar", entry.run)
		end
		local function refresh()
			bar.results, bar.picked = bar:Find(field.Text), 1
			for _, row in ipairs(bar.rows) do
				row.button:Destroy()
			end
			table.clear(bar.rows)
			for index, entry in ipairs(bar.results) do
				local button = X.round(
					X.make("TextButton", {
						Name = "Command",
						LayoutOrder = index,
						Size = UDim2.new(1, 0, 0, ROW - 2),
						Theme = { BackgroundColor3 = "Element" },
					}, list),
					7
				)
				local mark = X.round(
					X.make("Frame", {
						AnchorPoint = Vector2.new(0, 0.5),
						Position = UDim2.new(0, 0, 0.5, 0),
						Size = UDim2.fromOffset(3, 18),
						Theme = { BackgroundColor3 = "Accent" },
					}, button),
					2
				)
				X.make("TextLabel", {
					Text = entry.title,
					Weight = Enum.FontWeight.Medium,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Position = UDim2.fromOffset(12, 3),
					Size = UDim2.new(1, -132, 0, 17),
					Theme = { TextColor3 = "Text" },
				}, button)
				X.make("TextLabel", {
					Text = entry.place,
					TextSize = 11,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Position = UDim2.fromOffset(12, 20),
					Size = UDim2.new(1, -132, 0, 14),
					Theme = { TextColor3 = "DimText" },
				}, button)
				X.make("TextLabel", {
					Text = entry.hint or "",
					TextSize = 12,
					TextXAlignment = Enum.TextXAlignment.Right,
					TextTruncate = Enum.TextTruncate.AtEnd,
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -12, 0, 0),
					Size = UDim2.new(0, 104, 1, 0),
					Theme = { TextColor3 = entry.on and "Accent" or "DimText" },
				}, button)
				button.MouseEnter:Connect(function()
					bar.picked = index
					paint()
				end)
				button.Activated:Connect(function()
					run(entry)
				end)
				bar.rows[index] = { button = button, mark = mark }
			end
			bar.empty.Visible = #bar.results == 0
			box.Size = UDim2.fromOffset(bar.width, FIELD + math.max(1, #bar.results) * ROW + 10)
			paint()
		end

		function bar:Move(step)
			if #self.results > 0 then
				self.picked = (self.picked - 1 + step) % #self.results + 1
				paint()
			end
		end
		function bar:Run()
			run(self.results[self.picked])
		end
		function bar:IsOpen()
			return shade ~= nil
		end
		function bar:Close()
			if shade then
				local old = shade
				shade = nil
				window.commandOpen = false
				table.clear(self.rows)
				field:ReleaseFocus()
				old:Destroy()
			end
		end
		function bar:Open(text)
			if shade or not self.enabled or window.modal or window.capturing or scope.dead then
				return
			end
			window:ClosePopups()
			window.commandOpen = true
			local view = window:Viewport()
			local scale = math.max(0.6, window.scale or 1)
			self.width = math.min(460, (view.X - 24) / scale)
			-- a press beside the bar closes it
			shade = X.make("TextButton", {
				Name = "CommandBar",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
			}, window.modalLayer)
			shade.Activated:Connect(function()
				bar:Close()
			end)
			box = X.round(
				X.make("TextButton", {
					Name = "Box",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 0, math.floor(view.Y * 0.16)),
					Size = UDim2.fromOffset(self.width, FIELD),
					Theme = { BackgroundColor3 = "Panel" },
				}, shade),
				12
			)
			X.stroke(box, "Outline")
			window.effects.glassSurface(box, "dialog")
			local zoom = X.make("UIScale", { Scale = scale }, box)
			X.pop(zoom, 0.95, scale, 0.2)
			X.icon(box, "search", 16, "DimText", { Position = UDim2.fromOffset(16, 15) })
			field = X.make("TextBox", {
				Name = "CommandField",
				PlaceholderText = "Type a setting, like fly or speed 80",
				Text = "",
				TextSize = 15,
				ClearTextOnFocus = false,
				TextXAlignment = Enum.TextXAlignment.Left,
				Position = UDim2.fromOffset(42, 0),
				Size = UDim2.new(1, -56, 0, FIELD),
				Theme = { TextColor3 = "Text", PlaceholderColor3 = "DimText" },
			}, box)
			X.make("Frame", {
				Position = UDim2.fromOffset(12, FIELD - 1),
				Size = UDim2.new(1, -24, 0, 1),
				BackgroundTransparency = 0.36,
				Theme = { BackgroundColor3 = "Outline" },
			}, box)
			list = X.make("Frame", {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(6, FIELD + 5),
				Size = UDim2.new(1, -12, 1, -FIELD - 8),
			}, box)
			X.list(list, 2)
			self.empty = X.make("TextLabel", {
				Text = "Nothing found",
				Visible = false,
				Position = UDim2.fromOffset(0, FIELD + 5),
				Size = UDim2.new(1, 0, 0, ROW - 2),
				Theme = { TextColor3 = "DimText" },
			}, box)
			self.field = field
			field.Text = text or ""
			field:GetPropertyChangedSignal("Text"):Connect(refresh)
			field.FocusLost:Connect(function(enter, input)
				if enter then
					bar:Run()
				elseif input and input.KeyCode == Enum.KeyCode.Escape then
					bar:Close()
				end
			end)
			refresh()
			-- a moment later, so the shortcut's own letter is not typed into the field
			local mine = shade
			task.defer(function()
				if shade == mine then
					field:CaptureFocus()
				end
			end)
		end

		scope:Connect(X.Input.InputBegan, function(input)
			if not shade or input.UserInputType ~= Enum.UserInputType.Keyboard then
				return
			end
			if input.KeyCode == Enum.KeyCode.Down then
				bar:Move(1)
			elseif input.KeyCode == Enum.KeyCode.Up then
				bar:Move(-1)
			elseif input.KeyCode == Enum.KeyCode.Escape then
				bar:Close()
			end
		end)
		scope:Add(function()
			bar:Close()
		end)
		return bar
	end
end
