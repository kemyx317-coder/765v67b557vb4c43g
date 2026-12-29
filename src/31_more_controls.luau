-- More controls: a two-ended slider, a player picker, small tabs inside a card and a live list.
do
	local Section = X.Section
	local kit = X.controls
	local row, label, field, outline, option = kit.row, kit.label, kit.field, kit.outline, kit.option

	-- ---- range slider: two knobs, the value is { Min = number, Max = number } ----
	function Section:AddRangeSlider(id, config)
		local window = self.window
		local minimum, maximum = config.Min or 0, config.Max or 100
		assert(maximum > minimum, "range slider needs Max above Min: " .. tostring(id))
		local decimals = config.Rounding or 0
		local suffix = X.unit(config.Suffix)
		local factor = 10 ^ decimals
		local frame = row(self, 40, config.Title, config.Description)
		label(frame, config.Title, { Size = UDim2.new(1, -124, 0, 20) })
		local reading = label(frame, "", {
			Name = "Reading",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(120, 20),
			TextSize = 12,
			Weight = Enum.FontWeight.Medium,
			TextXAlignment = Enum.TextXAlignment.Right,
			Theme = { TextColor3 = "DimText" },
		})
		local hit = X.make("TextButton", {
			Name = "RangeSlider",
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(0, 22),
			Size = UDim2.new(1, 0, 0, 18),
		}, frame)
		local track = X.round(
			X.make("Frame", {
				Name = "Track",
				Position = UDim2.fromOffset(0, 7),
				Size = UDim2.new(1, 0, 0, 5),
				Theme = { BackgroundColor3 = "Element" },
			}, hit),
			3
		)
		local fill = X.round(X.make("Frame", { Theme = { BackgroundColor3 = "Accent" } }, track), 3)
		if window.accentFill then
			window.accentFill(fill)
		end
		local knobs = {}
		for _, name in ipairs({ "Min", "Max" }) do
			knobs[name] = X.round(
				X.make("Frame", {
					Name = "Knob" .. name,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Size = UDim2.fromOffset(12, 12),
					ZIndex = 2,
					Theme = { BackgroundColor3 = "Text" },
				}, track),
				6,
				true
			)
		end
		local function text(value)
			return decimals > 0 and ("%." .. decimals .. "f"):format(value) or tostring(value)
		end
		local function tidy(value)
			return math.clamp(
				math.floor(math.clamp(value, minimum, maximum) * factor + 0.5) / factor,
				minimum,
				maximum
			)
		end
		local drawn, held = false, nil
		local self2 = option(self, id, "Range", config, frame, function(value)
			if type(value) ~= "table" then
				return false
			end
			local low, high = tonumber(value.Min or value[1]), tonumber(value.Max or value[2])
			if not (X.finite(low) and X.finite(high)) then
				return false
			end
			low, high = tidy(low), tidy(high)
			return true, { Min = math.min(low, high), Max = math.max(low, high) }
		end, function(value)
			local span = maximum - minimum
			local from, to = (value.Min - minimum) / span, (value.Max - minimum) / span
			local goals = {
				{ fill, { Position = UDim2.fromScale(from, 0), Size = UDim2.fromScale(to - from, 1) } },
				{ knobs.Min, { Position = UDim2.new(from, 0, 0.5, 0) } },
				{ knobs.Max, { Position = UDim2.new(to, 0, 0.5, 0) } },
			}
			for _, goal in ipairs(goals) do
				if drawn then
					X.tween(goal[1], held and 0.09 or 0.28, goal[2])
				else
					for key, current in pairs(goal[2]) do
						goal[1][key] = current
					end
				end
			end
			drawn = true
			reading.Text = text(value.Min) .. " – " .. text(value.Max) .. suffix
		end)
		self2.Min, self2.Max = minimum, maximum
		local page
		local function ratioAt(point)
			local width = track.AbsoluteSize.X
			return width > 0 and math.clamp((point.X - track.AbsolutePosition.X) / width, 0, 1) or 0
		end
		X.drag(window.scope, hit, function(input)
			-- the nearer knob follows; when both sit on one spot, the side of the press decides
			local at = minimum + (maximum - minimum) * ratioAt(input.Position)
			local toLow, toHigh = math.abs(at - self2.Value.Min), math.abs(at - self2.Value.Max)
			held = (toLow < toHigh or (toLow == toHigh and at < self2.Value.Min)) and "Min" or "Max"
			window:ClosePopupsOutside(hit)
			X.fade(reading, "TextColor3", "Accent", 0.15)
			page = not self.popout and self:GetScroller() or nil
			if page then
				page.ScrollingEnabled = false
			end
		end, function(_, point)
			local value = tidy(minimum + (maximum - minimum) * ratioAt(point))
			local current = self2.Value
			-- the knobs push against each other instead of crossing
			if held == "Min" then
				value = math.min(value, current.Max)
			else
				value = math.max(value, current.Min)
			end
			if value ~= current[held] then
				X.playSound(window, "tick")
				self2:SetValue({
					Min = held == "Min" and value or current.Min,
					Max = held == "Max" and value or current.Max,
				})
			end
		end, function()
			held = nil
			X.fade(reading, "TextColor3", "DimText", 0.35)
			if page then
				self.tab.page.ScrollingEnabled = self.tab.single
				for _, scroll in ipairs(self.tab.columns) do
					scroll.ScrollingEnabled = not self.tab.single
				end
			end
		end)
		local default = type(config.Default) == "table" and config.Default or {}
		self2:SetValue(
			{ Min = default.Min or default[1] or minimum, Max = default.Max or default[2] or maximum },
			true
		)
		X.call(tostring(id), config.Callback, self2.Value)
		return self2
	end

	-- ---- player picker: a dropdown of the players in the server, with their pictures ----
	-- The value is a user name (or a set of names with Multi). The list follows joins and leaves.
	function X.headshot(userId)
		return ("rbxthumb://type=AvatarHeadShot&id=%d&w=48&h=48"):format(tonumber(userId) or 1)
	end
	function Section:AddPlayerPicker(id, config)
		config = table.clone(config or {})
		local window = self.window
		local known = {}
		local function names(leaving)
			table.clear(known)
			local list = {}
			for _, player in ipairs(X.Players:GetPlayers()) do
				if player ~= leaving and (config.IncludeSelf or player ~= X.player) then
					known[player.Name] = player
					table.insert(list, player.Name)
				end
			end
			table.sort(list, function(a, b)
				return a:lower() < b:lower()
			end)
			return list
		end
		config.Values = names()
		-- players change from server to server, so a pick is only saved when the panel asks for it
		config.Save = config.Save == true
		config.Retain = config.Multi == true
		config.AllowNull = config.AllowNull ~= false
		config.SearchPlaceholder = config.SearchPlaceholder or "Search players…"
		config.EmptyText = config.EmptyText or "No other players"
		config.Display = config.Display
			or function(name)
				local player = known[name]
				local shown = player and player.DisplayName
				return shown and shown ~= name and ("%s (@%s)"):format(shown, name) or name
			end
		config.Image = function(name)
			return known[name] and X.headshot(known[name].UserId) or X.iconId("user")
		end
		local picker = self:AddDropdown(id, config)
		picker.Personal = true -- names of other people never go into a shared config code
		local function refresh(leaving)
			if window.library.Unloaded then
				return
			end
			local before = picker.Value
			picker:SetValues(names(leaving))
			-- the picked player left: tell the panel
			if not picker.Multi and before ~= nil and picker.Value == nil then
				picker:SetValue(nil)
			end
		end
		window.scope:Connect(X.Players.PlayerAdded, function()
			refresh()
		end)
		window.scope:Connect(X.Players.PlayerRemoving, refresh)
		-- the picked Player, or nil when nobody is picked or they are not here
		function picker:GetPlayer()
			return not picker.Multi and picker.Value ~= nil and known[picker.Value] or nil
		end
		-- every picked Player who is in the server
		function picker:GetPlayers()
			local result = {}
			if not picker.Multi then
				return { picker:GetPlayer() }
			end
			for name in pairs(picker.Value) do
				if known[name] then
					table.insert(result, known[name])
				end
			end
			return result
		end
		return picker
	end

	-- ---- small tabs inside a card ----
	-- local aim = section:AddTabs({ "Aim", "Checks" })
	-- aim.Aim:AddToggle(...)  aim.Checks:AddSlider(...)  aim:Select("Checks")
	-- Every page takes the same elements as a section.
	function Section:AddTabs(names)
		assert(type(names) == "table" and #names >= 2, "AddTabs needs at least two names")
		local window = self.window
		-- the bar and its pages share one frame, so ShowWhen can hide them together
		self.count += 1
		local group = X.make("Frame", {
			Name = "CardTabGroup",
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			LayoutOrder = self.count,
		}, self.Container)
		X.list(group, 6)
		local handle = { Pages = {}, Frame = group }
		local bar = row(self, 28)
		bar.Parent = group
		local track = field(bar, { Name = "CardTabs", Size = UDim2.fromScale(1, 1) }, "Frame")
		outline(track, 0.4)
		window:TrackTouch(bar, function(touch)
			bar.Size = UDim2.new(1, 0, 0, touch or 28)
		end)
		local share = 1 / #names
		local pill = X.round(
			X.make("Frame", {
				Name = "Pill",
				Position = UDim2.fromOffset(2, 2),
				Size = UDim2.new(share, -4, 1, -4),
				Theme = { BackgroundColor3 = "Hover" },
			}, track),
			5
		)
		outline(pill, 0.2) -- the chosen page is a raised piece, on glass a lit one
		function handle:Select(which)
			local index = type(which) == "number" and which or table.find(names, which)
			local page = index and handle.Pages[index]
			if not page or handle.Selected == names[index] then
				return page ~= nil
			end
			local first = handle.Selected == nil
			handle.Selected = names[index]
			window:ClosePopups()
			for position, other in ipairs(handle.Pages) do
				local on = position == index
				other.Container.Visible = on
				if first then
					X.bind(other.button, "TextColor3", on and "Text" or "DimText")
				else
					X.fade(other.button, "TextColor3", on and "Text" or "DimText", 0.2)
				end
			end
			X.tween(pill, first and 0 or 0.22, { Position = UDim2.new(share * (index - 1), 2, 0, 2) })
			return true
		end
		local host = self
		for index, name in ipairs(names) do
			self.count += 1
			local body = X.make("Frame", {
				Name = "CardPage_" .. name,
				BackgroundTransparency = 1,
				AutomaticSize = Enum.AutomaticSize.Y,
				Size = UDim2.new(1, 0, 0, 0),
				LayoutOrder = self.count,
				Visible = false,
			}, group)
			X.list(body, 6)
			local page = setmetatable({
				tab = self.tab,
				window = window,
				title = self.title .. " › " .. name,
				Root = self.Root,
				Container = body,
				count = 0,
				popout = self.popout,
			}, Section)
			-- search and folding go through the card, and open the right page
			function page.GetScroller()
				return host:GetScroller()
			end
			function page.SetCollapsed(_, collapsed)
				host:SetCollapsed(collapsed)
				if not collapsed then
					group.Visible = true -- found by search while a switch hides the tabs
					handle:Select(index)
				end
			end
			page.button = X.make("TextButton", {
				Name = "CardTab_" .. name,
				Text = name,
				TextSize = 12,
				Weight = Enum.FontWeight.Medium,
				TextTruncate = Enum.TextTruncate.AtEnd,
				BackgroundTransparency = 1,
				Position = UDim2.fromScale(share * (index - 1), 0),
				Size = UDim2.fromScale(share, 1),
				ZIndex = 2,
			}, track)
			window.scope:Connect(page.button.Activated, function()
				X.playSound(window, "tick")
				handle:Select(index)
			end)
			handle.Pages[index] = page
			-- a page named like a method keeps its number: tabs.Pages[2]
			if handle[name] == nil then
				handle[name] = page
			end
		end
		handle:Select(1)
		return handle
	end
	-- the Settings tab builds with this one, whatever a panel does to the public method
	X.cardTabs = Section.AddTabs

	-- ---- live list: drops, kills, players nearby ----
	-- items: { Title, Detail, Image or Icon or Player, Color = theme slot }; a plain string works too.
	-- Set and Add may be called as often as you like: the rows are reused and redrawn at most five
	-- times a second.
	function Section:AddList(config)
		config = config or {}
		local window = self.window
		local shownRows, limit = config.Rows or 5, config.Max or 100
		local HEIGHT, PAUSE = 26, 0.2
		local top = config.Title and 22 or 0
		local frame = row(self, top + shownRows * HEIGHT + 4, config.Title, config.Description)
		local heading, counter
		if config.Title then
			heading = label(frame, config.Title, { Size = UDim2.new(1, -60, 0, 18) })
			counter = label(frame, "", {
				Name = "Count",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.fromScale(1, 0),
				Size = UDim2.fromOffset(56, 18),
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Right,
				Theme = { TextColor3 = "DimText" },
			})
		end
		local box = field(frame, {
			Name = "List",
			Position = UDim2.fromOffset(0, top),
			Size = UDim2.new(1, 0, 1, -top),
		}, "Frame")
		outline(box, 0.4)
		local scroll = X.make("ScrollingFrame", {
			Position = UDim2.fromOffset(2, 2),
			Size = UDim2.new(1, -4, 1, -4),
			CanvasSize = UDim2.fromOffset(0, 0),
			Theme = { ScrollBarImageColor3 = "Outline" },
		}, box)
		local empty = label(box, config.Empty or "Nothing yet", {
			Name = "Empty",
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.fromScale(1, 1),
			Theme = { TextColor3 = "DimText" },
		})
		local handle = { Type = "List", Frame = frame, Root = frame, Items = {} }
		local pool = {}
		local function line(index)
			local entry = pool[index]
			if entry then
				return entry
			end
			local hit = X.make("TextButton", {
				Name = "Item",
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(0, (index - 1) * HEIGHT),
				Size = UDim2.new(1, -4, 0, HEIGHT),
			}, scroll)
			entry = { frame = hit }
			entry.image = X.round(
				X.make("ImageLabel", {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 7, 0.5, 0),
					Size = UDim2.fromOffset(18, 18),
				}, hit),
				9
			)
			entry.title = label(hit, "", { Size = UDim2.new(0.62, -8, 1, 0) })
			entry.detail = label(hit, "", {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -8, 0, 0),
				Size = UDim2.new(0.38, -8, 1, 0),
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Right,
				Theme = { TextColor3 = "DimText" },
			})
			window.scope:Connect(hit.Activated, function()
				if config.Callback and entry.item ~= nil then
					X.playSound(window, "tick")
					X.call(config.Title or "list", config.Callback, entry.item)
				end
			end)
			pool[index] = entry
			return entry
		end
		-- only what changed is written, so a list that is set every frame costs almost nothing
		local function write(object, property, value)
			if object[property] ~= value then
				object[property] = value
			end
		end
		local function draw()
			local items = handle.Items
			for index = 1, math.max(#items, #pool) do
				local item = items[index]
				if item == nil then
					pool[index].item = nil
					write(pool[index].frame, "Visible", false)
				else
					local entry = line(index)
					local spec = type(item) == "table" and item or { Title = tostring(item) }
					local picture = spec.Image
						or (spec.Player and X.headshot(spec.Player.UserId))
						or X.iconId(spec.Icon)
					entry.item = item
					write(entry.frame, "Visible", true)
					write(entry.image, "Visible", picture ~= nil)
					write(entry.image, "Image", picture or "")
					write(entry.title, "Position", UDim2.fromOffset(picture and 31 or 8, 0))
					write(entry.title, "Text", tostring(spec.Title or spec.Player and spec.Player.Name or ""))
					write(entry.detail, "Text", tostring(spec.Detail or ""))
					local slot = X.colors[spec.Color] and spec.Color or "Text"
					if entry.slot ~= slot then
						entry.slot = slot
						X.bind(entry.title, "TextColor3", slot)
					end
				end
			end
			write(scroll, "CanvasSize", UDim2.fromOffset(0, #items * HEIGHT))
			write(empty, "Visible", #items == 0)
			if counter then
				write(counter, "Text", #items > 0 and tostring(#items) or "")
			end
		end
		local last, waiting = -1, false
		local function redraw()
			if waiting or handle.dead then
				return
			end
			local rest = last + PAUSE - os.clock()
			if rest <= 0 then
				last = os.clock()
				draw()
				return
			end
			waiting = true
			task.delay(rest, function()
				waiting = false
				if not handle.dead and not window.library.Unloaded then
					last = os.clock()
					draw()
				end
			end)
		end
		function handle:Set(items)
			handle.Items = {}
			for index = 1, math.min(#(items or {}), limit) do
				handle.Items[index] = items[index]
			end
			redraw()
		end
		-- the newest item goes on top; the oldest falls off past Max
		function handle:Add(item)
			table.insert(handle.Items, 1, item)
			handle.Items[limit + 1] = nil
			redraw()
		end
		function handle:Clear()
			handle:Set({})
		end
		function handle:SetTitle(text)
			if heading then
				heading.Text = tostring(text or "")
			end
		end
		function handle:Destroy()
			handle.dead = true
			frame:Destroy()
		end
		handle:Set(config.Items or {})
		return handle
	end
end
