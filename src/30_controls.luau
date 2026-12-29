-- Controls. Every value control returns an option: .Value, :SetValue(value, silent),
-- :OnChanged(fn), :Destroy(), and is listed in library.Options[id].
do
	local Section = X.Section

	-- a word after a number gets a space ("30 min", "50 studs"); symbols and single letters stay
	-- attached ("50%", "1.5x", "5s")
	function X.unit(suffix)
		suffix = tostring(suffix or "")
		return suffix:match("^%a%a") and " " .. suffix or suffix
	end

	-- one row inside a card (or inside a gear popout)
	local function row(section, height, title, description)
		section.count += 1
		local frame = X.make("Frame", {
			Name = "Row",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, height),
			LayoutOrder = section.count,
		}, section.Container)
		if title and title ~= "" and not section.popout then
			table.insert(section.window.searchable, { title = title, row = frame, section = section })
		end
		if description then
			section.window:Tooltip(frame, description)
		end
		return frame
	end

	local function label(parent, text, properties)
		local base = {
			Text = text,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Size = UDim2.new(1, 0, 0, 18),
			Theme = { TextColor3 = "Text" },
		}
		for key, value in pairs(properties or {}) do
			base[key] = value
		end
		return X.make("TextLabel", base, parent)
	end

	local function field(parent, properties, class)
		local base = { Theme = { BackgroundColor3 = "Element" } }
		for key, value in pairs(properties) do
			base[key] = value
		end
		return X.round(X.make(class or "TextButton", base, parent), 6)
	end

	local function outline(object, transparency)
		local edge = X.stroke(object, "Outline", transparency or 0.25)
		edge.BorderStrokePosition = Enum.BorderStrokePosition.Inner
		return edge
	end

	local function hover(section, button, rest, edge)
		local restAlpha = edge and edge.Transparency or nil
		section.window.scope:Connect(button.MouseEnter, function()
			X.fade(button, "BackgroundColor3", "Hover", 0.15)
			if edge then
				X.tween(edge, 0.15, { Transparency = 0 })
			end
		end)
		section.window.scope:Connect(button.MouseLeave, function()
			X.fade(button, "BackgroundColor3", rest or "Element", 0.25)
			if edge then
				X.tween(edge, 0.25, { Transparency = restAlpha })
			end
		end)
	end

	-- ---- Element glow (Settings → Theme) ----
	-- a soft accent light behind switched-on toggles, slider fills/knobs and the island's loading ring (never
	-- cards, tabs, buttons or fields). Off by default; X.refreshElementGlow applies it.
	-- The light is a few rounded layers just outside the part, each a step wider and fainter,
	-- with the part's own corner radius grown by the same step: it follows the shape exactly
	-- (a pill stays a pill, a knob stays round). properties place it over the part.
	local GLOW_RINGS = { { 1.5, 0.72 }, { 3, 0.84 }, { 5, 0.93 } }
	local function glowHalo(window, parent, properties, active, radius)
		local halo = X.make("Frame", {
			Name = "ElementGlow",
			BackgroundTransparency = 1,
			ZIndex = 0,
		}, parent)
		for key, value in pairs(properties) do
			halo[key] = value
		end
		for _, ring in ipairs(GLOW_RINGS) do
			X.round(
				X.make("Frame", {
					Name = "GlowRing",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.new(1, ring[1] * 2, 1, ring[1] * 2),
					BackgroundTransparency = ring[2],
					ZIndex = 0,
					Theme = { BackgroundColor3 = "Accent" },
				}, halo),
				radius + ring[1]
			)
		end
		window.elementGlows = window.elementGlows or {}
		table.insert(window.elementGlows, { halo = halo, active = active })
		halo.Visible = window.cardGlow == true and (active == nil or active())
		return halo
	end
	-- fades the layers in from nothing, for a part that just lit up
	local function glowFade(halo)
		for index, ring in ipairs(halo:GetChildren()) do
			local goal = GLOW_RINGS[index] and GLOW_RINGS[index][2] or 1
			ring.BackgroundTransparency = 1
			X.tween(ring, 0.3, { BackgroundTransparency = goal })
		end
	end
	function X.refreshElementGlow(window)
		local on = window.cardGlow == true
		for _, entry in ipairs(window.elementGlows or {}) do
			entry.halo.Visible = on and (entry.active == nil or entry.active())
		end
	end

	-- shared option behaviour
	local function option(section, id, kind, config, frame, normalize, display)
		local library = section.window.library
		local self = {
			Id = id,
			Title = config.Title or tostring(id),
			Shortcut = config.Shortcut ~= false and not config.Risky and not section.popout,
			Section = section,
			Type = kind,
			Callback = config.Callback,
			Action = config.Action == true
				or (library.actionSource ~= nil and library.actionSource[id] == true),
			Save = config.Save ~= false and not (library.ConfigIgnore and library.ConfigIgnore[id]),
			Frame = frame,
			Root = frame,
			listeners = {},
		}
		function self:SetValue(value, silent)
			if library.Unloaded then
				return false
			end
			local ok, clean = normalize(value)
			if not ok then
				return false
			end
			if self.Action and clean == true and library.ReadOnly then
				return false
			end
			self.Value = clean
			display(clean)
			library:_optionMoved(self)
			if not silent then
				X.call(tostring(id), self.Callback, clean)
				for _, listener in ipairs(table.clone(self.listeners)) do
					X.call(tostring(id), listener, clean)
				end
				library:_changed(self)
			end
			return true
		end
		function self:OnChanged(callback)
			table.insert(self.listeners, callback)
			X.call(tostring(id), callback, self.Value)
			return {
				Disconnect = function()
					local index = table.find(self.listeners, callback)
					if index then
						table.remove(self.listeners, index)
					end
				end,
			}
		end
		function self:Destroy()
			if id ~= nil and library.Options[id] == self then
				library.Options[id] = nil
				library.Actions[id] = nil
				table.remove(library.order, table.find(library.order, id))
			end
			frame:Destroy()
		end
		if id ~= nil then
			assert(library.Options[id] == nil, "duplicate control id: " .. tostring(id))
			library.Options[id] = self
			table.insert(library.order, id)
			if self.Action then
				library.Actions[id] = true
			end
		end
		return self
	end

	local function popout(section, anchor, width)
		local window = section.window
		local frame = X.popupFrame(window, width, 40)
		local body = X.make("Frame", {
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
		}, frame)
		X.pad(body, 10)
		local layout = X.list(body, 6)
		local sub = setmetatable({
			tab = section.tab,
			window = window,
			title = section.title,
			Card = section.Card or section.Root, -- the card this belongs to
			Container = body,
			count = 0,
			popout = true,
		}, Section)
		window.scope:Connect(anchor.Activated, function()
			if window:IsOpen(frame) then
				window:ClosePopup(frame)
			else
				frame.Size = UDim2.fromOffset(width, layout.AbsoluteContentSize.Y / window.scale + 20)
				window:OpenPopup(anchor, frame, { width = width })
			end
		end)
		return sub
	end

	-- ---- buttons ----
	local function button(section, parent, config)
		local object = field(parent, {
			Name = config.Title,
			Text = config.Title,
			Weight = Enum.FontWeight.Medium,
			Size = UDim2.fromScale(1, 1),
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		X.bind(object, "TextColor3", config.Risky and "Risky" or "Text")
		local edge = outline(object, 0.25)
		hover(section, object, nil, edge)
		X.ripple(section.window.scope, object)
		local pressScale = X.make("UIScale", { Name = "PressMotion", Scale = 1 }, object)
		X.pressable(section.window.scope, object, pressScale, 0.95)
		local busy = false
		local handle = { Button = object }
		function handle:Fire()
			if busy or section.window.library.Unloaded then
				return
			end
			busy = true
			X.call(config.Title, function()
				local ok, problem = pcall(config.Callback or function() end)
				busy = false
				if not ok then
					error(problem, 0)
				end
			end)
		end
		-- the command bar can press it too
		local pressables = section.window.pressables or {}
		section.window.pressables = pressables
		table.insert(pressables, {
			title = tostring(config.Title or "Button"),
			section = section,
			object = object,
			risky = config.Risky == true,
			fire = function()
				handle:Fire()
			end,
		})
		function handle:SetTitle(text)
			object.Text = text
		end
		section.window.scope:Connect(object.Activated, function()
			X.playSound(section.window, "click")
			X.confirm(object, "BackgroundColor3")
			handle:Fire()
		end)
		section.window:Tooltip(object, config.Description)
		return handle
	end

	function Section:AddButton(config)
		local frame = row(self, 28, config.Title)
		self.window:TrackTouch(frame, function(touch)
			frame.Size = UDim2.new(1, 0, 0, touch or 28)
		end)
		local handle = button(self, frame, config)
		handle.Frame = frame
		return handle
	end

	function Section:AddButtonPair(left, right)
		local frame = row(self, 28, left.Title .. " " .. right.Title)
		self.window:TrackTouch(frame, function(touch)
			frame.Size = UDim2.new(1, 0, 0, touch or 28)
		end)
		local function half(at, config)
			local slot = X.make("Frame", {
				BackgroundTransparency = 1,
				Position = UDim2.new(at * 0.5, at * 3, 0, 0),
				Size = UDim2.new(0.5, -3, 1, 0),
			}, frame)
			return button(self, slot, config)
		end
		return half(0, left), half(1, right)
	end

	-- ---- toggle ----
	function Section:AddToggle(id, config)
		local window = self.window
		local frame = row(self, 24, config.Title, config.Description)
		local hit = X.make("TextButton", {
			Name = "Toggle",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
		}, frame)
		local box = X.round(
			X.make("Frame", {
				Name = "SwitchBox",
				Size = UDim2.fromOffset(32, 17),
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, 0, 0.5, 0),
				Theme = { BackgroundColor3 = "Element" },
			}, hit),
			9
		)
		local edge = X.stroke(box, "Outline")
		local lit = false
		local light = glowHalo(window, hit, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 0, 0.5, 0),
			Size = UDim2.fromOffset(32, 17),
		}, function()
			return lit
		end, 9)
		local thumb = X.round(
			X.make("Frame", {
				Name = "SwitchThumb",
				Size = UDim2.fromOffset(11, 11),
				Theme = { BackgroundColor3 = "DimText" },
			}, box),
			6,
			true
		)
		local title = label(hit, config.Title, {
			Size = UDim2.new(1, -42, 1, 0),
			Theme = { TextColor3 = config.Risky and "Risky" or "Text" },
		})
		local initialized, previous
		local self2 = option(self, id, "Toggle", config, frame, function(value)
			return true, value == true
		end, function(value)
			local position = UDim2.fromOffset(value and 18 or 3, 3)
			local knobColour = value and "Background" or "DimText"
			local boxColour = value and "Accent" or "Element"
			local edgeColour = value and "Accent" or "Outline"
			if initialized and previous ~= value and not X.instant then
				local from = thumb.BackgroundColor3
				X.bind(thumb, "BackgroundColor3", knobColour)
				local goal = thumb.BackgroundColor3
				thumb.BackgroundColor3 = from
				thumb.Size = UDim2.fromOffset(18, 11)
				X.tween(
					thumb,
					0.32,
					{ Position = position, Size = UDim2.fromOffset(11, 11), BackgroundColor3 = goal },
					Enum.EasingStyle.Quint
				)
				X.fade(box, "BackgroundColor3", boxColour, 0.25)
				X.fade(edge, "Color", edgeColour, 0.25)
			else
				thumb.Position = position
				thumb.Size = UDim2.fromOffset(11, 11)
				X.bind(thumb, "BackgroundColor3", knobColour)
				X.bind(box, "BackgroundColor3", boxColour)
				X.bind(edge, "Color", edgeColour)
			end
			-- on Liquid Glass the box's frost follows the new state
			if window.effects then
				window.effects.frost(box)
			end
			-- with Element glow on, a switched-on box lights up softly
			lit = value
			light.Visible = window.cardGlow == true and value
			if light.Visible and initialized and previous ~= value and not X.instant then
				glowFade(light)
			end
			initialized, previous = true, value
		end)
		-- the switch dips while pressed and springs back, like a physical key
		X.pressable(window.scope, hit, X.make("UIScale", { Name = "PressMotion", Scale = 1 }, box), 0.93)
		window.scope:Connect(hit.Activated, function()
			X.playSound(window, self2.Value and "off" or "on")
			self2:SetValue(not self2.Value)
		end)
		local gear
		local gearButton
		window:TrackTouch(frame, function(touch)
			local height = touch or 24
			frame.Size = UDim2.new(1, 0, 0, height)
			title.Size = UDim2.new(1, gearButton and -height - 46 or -42, 1, 0)
			if gearButton then
				gearButton.Size = UDim2.fromOffset(height, height)
			end
		end)
		function self2:Settings(build)
			if not gear then
				local icon = X.make("TextButton", {
					Name = "Gear",
					BackgroundTransparency = 1,
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -38, 0, 0),
					Size = UDim2.fromOffset(24, 24),
					ZIndex = 2,
				}, frame)
				gearButton = icon
				local height = window:TouchTarget() or 24
				icon.Size = UDim2.fromOffset(height, height)
				title.Size = UDim2.new(1, -height - 46, 1, 0)
				X.icon(icon, "settings", 15, "DimText", {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
				})
				gear = popout(self.section, icon, 220)
			end
			build(gear)
			return self2
		end
		self2.section = self
		function self2:AddKeybind(keyId, keyConfig)
			local bind
			self2:Settings(function(sub)
				local merged = table.clone(keyConfig or {})
				merged.Title = merged.Title or self2.Title
				merged.Pressed = function()
					self2:SetValue(not self2.Value)
				end
				bind = sub:AddKeybind(keyId, merged)
				-- the keybind list shows the toggle's name and whether it is on
				bind.Toggle = self2
			end)
			return bind
		end
		self2:SetValue(config.Default == true and not (self2.Action and window.library.ReadOnly), true)
		X.call(tostring(id), config.Callback, self2.Value)
		if config.Settings then
			self2:Settings(config.Settings)
		end
		return self2
	end

	-- ---- slider ----
	function Section:AddSlider(id, config)
		local window = self.window
		local minimum, maximum = config.Min or 0, config.Max or 100
		assert(maximum >= minimum, "slider needs Max at least Min: " .. tostring(id))
		local decimals = config.Rounding or 0
		local suffix = X.unit(config.Suffix)
		-- the box is as wide as its longest value: "1000 studs" needs more room than "50%"
		local longest = math.max(#tostring(minimum), #tostring(maximum))
			+ (decimals > 0 and decimals + 1 or 0)
			+ (utf8.len(suffix) or #suffix)
		local boxWidth = math.clamp(longest * 7 + 14, 62, 112)
		local frame = row(self, 40, config.Title, config.Description)
		label(frame, config.Title, { Size = UDim2.new(1, -boxWidth - 10, 0, 20) })
		local valueBox = field(frame, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(boxWidth, 20),
			TextSize = 12,
			Weight = Enum.FontWeight.Medium,
			Theme = { BackgroundColor3 = "Element", TextColor3 = "DimText" },
			BackgroundTransparency = 0,
		}, "TextBox")
		local hit = X.make("TextButton", {
			Name = "Slider",
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(0, 22),
			Size = UDim2.new(1, 0, 0, 18),
		}, frame)
		local track = X.round(
			X.make("Frame", {
				Position = UDim2.fromOffset(0, 7),
				Size = UDim2.new(1, 0, 0, 5),
				Theme = { BackgroundColor3 = "Element" },
			}, hit),
			3
		)
		local fill = X.round(
			X.make("Frame", { Size = UDim2.fromScale(0, 1), Theme = { BackgroundColor3 = "Accent" } }, track),
			3
		)
		if window.accentFill then
			window.accentFill(fill)
		end
		local knob = X.round(
			X.make("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Size = UDim2.fromOffset(12, 12),
				Theme = { BackgroundColor3 = "Text" },
			}, track),
			6,
			true
		)
		-- Element glow: light along the filled part (under the track) and around the knob
		local filled = 0
		local fillLight = glowHalo(window, hit, {
			Position = UDim2.fromOffset(0, 7),
			Size = UDim2.new(0, 0, 0, 5),
		}, function()
			return filled > 0
		end, 3)
		local knobLight = glowHalo(window, track, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(12, 12),
		}, nil, 6)
		outline(valueBox, 0.4)
		local grow = X.make("UIScale", { Name = "KnobGrow", Scale = 1 }, knob)
		-- a thin neutral ring while hovered or dragged, not an accent glow
		local halo = X.stroke(knob, "Text", 1, 2)
		local function text(value)
			return (decimals > 0 and ("%." .. decimals .. "f"):format(value) or tostring(value)) .. suffix
		end
		local dragging, hovering, lastRatio = false, false, nil
		local function feel()
			local size = dragging and 1.55 or (hovering and 1.3 or 1)
			X.tween(grow, 0.24, { Scale = size }, Enum.EasingStyle.Quint)
			X.tween(halo, 0.24, { Transparency = dragging and 0.6 or (hovering and 0.8 or 1) })
		end
		window.scope:Connect(hit.MouseEnter, function()
			hovering = true
			feel()
		end)
		window.scope:Connect(hit.MouseLeave, function()
			hovering = false
			feel()
		end)
		local self2 = option(self, id, "Slider", config, frame, function(value)
			value = tonumber(value)
			if not X.finite(value) then
				return false
			end
			local factor = 10 ^ decimals
			value = math.floor(math.clamp(value, minimum, maximum) * factor + 0.5) / factor
			return true, math.clamp(value, minimum, maximum)
		end, function(value)
			-- a range of one value shows as full
			local ratio = maximum > minimum and (value - minimum) / (maximum - minimum) or 1
			local size, position = UDim2.fromScale(ratio, 1), UDim2.new(ratio, 0, 0.5, 0)
			local lightSize = UDim2.new(ratio, 0, 0, 5)
			filled = ratio
			fillLight.Visible = window.cardGlow == true and ratio > 0
			if lastRatio == nil then
				fill.Size, knob.Position = size, position
				fillLight.Size, knobLight.Position = lightSize, position
			elseif lastRatio ~= ratio then
				if dragging then
					X.playSound(window, "tick")
				end
				local seconds = dragging and 0.09 or 0.28
				X.tween(fill, seconds, { Size = size })
				X.tween(knob, seconds, { Position = position })
				X.tween(fillLight, seconds, { Size = lightSize })
				X.tween(knobLight, seconds, { Position = position })
			end
			lastRatio = ratio
			valueBox.Text = text(value)
		end)
		self2.Min, self2.Max, self2.Unit = minimum, maximum, X.unit(config.Suffix)
		-- a host whose limits follow the game moves them here; the value is kept inside
		function self2:SetRange(low, high)
			if not (X.finite(low) and X.finite(high) and high >= low) then
				return false
			end
			minimum, maximum, lastRatio = low, high, nil
			self2.Min, self2.Max = low, high
			return self2:SetValue(self2.Value)
		end
		window.scope:Connect(valueBox.FocusLost, function()
			local typed = tonumber(valueBox.Text:match("%-?%d*%.?%d+") or "")
			if typed then
				self2:SetValue(typed)
			else
				valueBox.Text = text(self2.Value)
			end
		end)
		local page
		X.drag(window.scope, hit, function()
			dragging = true
			feel()
			X.fade(valueBox, "TextColor3", "Accent", 0.15)
			-- other popups close; the gear popout this slider sits in stays open
			window:ClosePopupsOutside(hit)
			page = not self.popout and self:GetScroller() or nil
			if page then
				page.ScrollingEnabled = false
			end
		end, function(_, point)
			local width = track.AbsoluteSize.X
			if width > 0 then
				local ratio = math.clamp((point.X - track.AbsolutePosition.X) / width, 0, 1)
				local before = self2.Value
				local factor = 10 ^ decimals
				local value = math.floor((minimum + (maximum - minimum) * ratio) * factor + 0.5) / factor
				if value ~= before then
					self2:SetValue(value)
				end
			end
		end, function()
			dragging = false
			feel()
			X.fade(valueBox, "TextColor3", "DimText", 0.35)
			if page then
				self.tab.page.ScrollingEnabled = self.tab.single
				for _, scroll in ipairs(self.tab.columns) do
					scroll.ScrollingEnabled = not self.tab.single
				end
			end
		end)
		self2:SetValue(config.Default or minimum, true)
		X.call(tostring(id), config.Callback, self2.Value)
		return self2
	end

	-- ---- dropdown ----
	function Section:AddDropdown(id, config)
		local window = self.window
		local titled = config.Title and config.Label ~= false
		local frame = row(self, titled and 48 or 28, config.Title, config.Description)
		if titled then
			label(frame, config.Title)
		end
		local box = field(frame, {
			Name = "Field",
			Position = UDim2.new(0, 0, 1, -28),
			Size = UDim2.new(1, 0, 0, 28),
		})
		window:TrackTouch(frame, function(touch)
			local height = touch or 28
			frame.Size = UDim2.new(1, 0, 0, height + (titled and 20 or 0))
			box.Position = UDim2.new(0, 0, 1, -height)
			box.Size = UDim2.new(1, 0, 0, height)
		end)
		local edge = outline(box, 0.3)
		hover(self, box, nil, edge)
		local shown = label(box, "--", { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -34, 1, 0) })
		local chevron = X.icon(box, "chevron-down", 13, "DimText", { Position = UDim2.new(1, -22, 0.5, -6) })
		local self2
		local function normalize(value)
			local values = self2.Values
			if self2.Multi then
				local result = {}
				if type(value) == "table" then
					for key, item in pairs(value) do
						local name = type(key) == "number" and item or (item and key)
						-- a retained dropdown lists a chosen name that is not loaded yet
						if
							self2.Retain
							and type(name) == "string"
							and #name <= 128
							and not table.find(values, name)
						then
							table.insert(values, name)
						end
						if table.find(values, name) then
							result[name] = true
						end
					end
				end
				return true, result
			end
			if value == nil or value == false then
				return true, nil
			end
			return table.find(values, value) ~= nil, value
		end
		local function display()
			if self2.Multi then
				local names = {}
				for _, name in ipairs(self2.Values) do
					if self2.Value and self2.Value[name] then
						table.insert(names, config.Display and config.Display(name) or tostring(name))
					end
				end
				shown.Text = #names > 0 and table.concat(names, ", ") or "--"
			else
				local value = self2.Value
				shown.Text = value ~= nil and (config.Display and config.Display(value) or tostring(value))
					or "--"
			end
		end
		self2 = option(self, id, "Dropdown", config, frame, normalize, display)
		self2.Values = table.clone(config.Values or {})
		self2.Multi = config.Multi == true
		self2.Retain = config.Retain == true -- keep saved names that are not in the list yet

		local popup = X.popupFrame(window, 200, 80)
		local filterBox = field(popup, {
			Position = UDim2.fromOffset(4, 4),
			Size = UDim2.new(1, -8, 0, 28),
			Theme = { BackgroundColor3 = "Panel" },
		}, "Frame")
		X.icon(filterBox, "search", 13, "DimText", { Position = UDim2.fromOffset(9, 8) })
		local filter = X.make("TextBox", {
			Name = "OptionSearch",
			PlaceholderText = config.SearchPlaceholder or "Search options…",
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(29, 0),
			Size = UDim2.new(1, -34, 1, 0),
			Theme = { TextColor3 = "Text", PlaceholderColor3 = "DimText" },
		}, filterBox)
		local list = X.make("ScrollingFrame", {
			CanvasSize = UDim2.fromOffset(0, 0),
			Theme = { ScrollBarImageColor3 = "Outline" },
		}, popup)
		X.list(list, 1)
		local function build(entering)
			local itemHeight = window:TouchTarget() or 26
			local filterHeight = window:TouchTarget() or 28
			filterBox.Size = UDim2.new(1, -8, 0, filterHeight)
			for _, child in ipairs(list:GetChildren()) do
				if not child:IsA("UIListLayout") then
					child:Destroy()
				end
			end
			local query, count = filter.Text:lower(), 0
			for index, name in ipairs(self2.Values) do
				local caption = config.Display and config.Display(name) or tostring(name)
				if query == "" or caption:lower():find(query, 1, true) then
					count += 1
					local selected
					if self2.Multi then
						selected = self2.Value[name] == true
					else
						selected = self2.Value == name
					end
					local item = field(list, {
						Name = tostring(name),
						LayoutOrder = index,
						Size = UDim2.new(1, -5, 0, itemHeight),
						BackgroundTransparency = selected and 0 or 1,
						Theme = { BackgroundColor3 = "Hover" },
					})
					-- Image(value): a small round picture in front of the words
					local picture = config.Image and config.Image(name)
					local indent = picture and 34 or 9
					if picture then
						X.round(
							X.make("ImageLabel", {
								Name = "Picture",
								Image = picture,
								AnchorPoint = Vector2.new(0, 0.5),
								Position = UDim2.new(0, 8, 0.5, 0),
								Size = UDim2.fromOffset(20, 20),
							}, item),
							10
						)
					end
					local words = label(item, caption, {
						Position = UDim2.fromOffset(indent, 0),
						Size = UDim2.new(1, -25 - indent, 1, 0),
						Theme = { TextColor3 = selected and "Accent" or "Text" },
					})
					if entering and count <= 9 and not X.instant then
						words.TextTransparency = 1
						words.Position = UDim2.fromOffset(indent + 11, 0)
						task.delay(count * 0.03, function()
							if words.Parent then
								words.TextTransparency = 0
								X.tween(words, 0.25, { Position = UDim2.fromOffset(indent, 0) })
							end
						end)
					end
					if not selected then
						item.MouseEnter:Connect(function()
							X.tween(item, 0.15, { BackgroundTransparency = 0.35 })
						end)
						item.MouseLeave:Connect(function()
							X.tween(item, 0.25, { BackgroundTransparency = 1 })
						end)
					end
					if selected then
						X.icon(item, "check", 13, "Accent", { Position = UDim2.new(1, -21, 0.5, -6) })
					end
					item.Activated:Connect(function()
						X.playSound(window, "tick")
						if self2.Multi then
							local nextValue = table.clone(self2.Value)
							nextValue[name] = not nextValue[name] and true or nil
							self2:SetValue(nextValue)
							build()
						else
							window:ClosePopup(popup)
							if self2.Value == name and config.AllowNull then
								self2:SetValue(nil)
							else
								self2:SetValue(name)
							end
						end
					end)
				end
			end
			if count == 0 then
				label(list, query == "" and (config.EmptyText or "No options") or "No matches", {
					TextXAlignment = Enum.TextXAlignment.Center,
					Size = UDim2.new(1, 0, 0, itemHeight),
					Theme = { TextColor3 = "DimText" },
				})
			end
			local searchable = config.Searchable == true or #self2.Values > 6
			filterBox.Visible = searchable
			local top = searchable and filterHeight + 8 or 4
			local available = window:Viewport().Y / window.scale - top - 24
			local height = math.min(
				math.max(itemHeight + 1, available),
				8 * (itemHeight + 1),
				math.max(1, count) * (itemHeight + 1)
			)
			list.Position = UDim2.fromOffset(4, top)
			list.Size = UDim2.new(1, -8, 0, height)
			list.CanvasSize = UDim2.fromOffset(0, math.max(1, count) * (itemHeight + 1))
			popup.Size = UDim2.fromOffset(popup.Size.X.Offset, top + height + 4)
		end
		window.scope:Connect(filter:GetPropertyChangedSignal("Text"), function()
			if window:IsOpen(popup) then
				build()
			end
		end)
		window.scope:Connect(box.Activated, function()
			X.playSound(window, "tick")
			if window:IsOpen(popup) then
				window:ClosePopup(popup)
				return
			end
			filter.Text = ""
			build(true)
			chevron.Image = X.iconId("chevron-up")
			X.spin(chevron, -180)
			window:OpenPopup(box, popup, {
				closed = function()
					chevron.Image = X.iconId("chevron-down")
					X.spin(chevron, 180)
				end,
			})
		end)
		function self2:SetValues(values)
			self2.Values = table.clone(values or {})
			local _, clean = normalize(self2.Value)
			if self2.Multi then
				self2.Value = clean
			elseif not table.find(self2.Values, self2.Value) then
				self2.Value = nil
			end
			display()
			if window:IsOpen(popup) then
				build()
			end
		end
		local default = config.Default
		if type(default) == "number" and not table.find(self2.Values, default) then
			default = self2.Values[default]
		end
		local _, start = normalize(default)
		self2.Value = start
		if self2.Multi and not start then
			self2.Value = {}
		end
		display()
		return self2
	end

	-- ---- text input ----
	function Section:AddInput(id, config)
		local window = self.window
		local titled = config.Title and config.Label ~= false
		local frame = row(self, titled and 48 or 28, config.Title, config.Description)
		if titled then
			label(frame, config.Title)
		end
		local holder = field(frame, {
			Name = "InputField",
			Position = UDim2.new(0, 0, 1, -28),
			Size = UDim2.new(1, 0, 0, 28),
			ClipsDescendants = true,
			-- a place to type is sunk into the card, a button stands out of it
			Theme = { BackgroundColor3 = "Background" },
		}, "Frame")
		window:TrackTouch(frame, function(touch)
			local height = touch or 28
			frame.Size = UDim2.new(1, 0, 0, height + (titled and 20 or 0))
			holder.Position = UDim2.new(0, 0, 1, -height)
			holder.Size = UDim2.new(1, 0, 0, height)
		end)
		local edge = outline(holder, 0.35)
		local input = X.make("TextBox", {
			PlaceholderText = config.Placeholder or "",
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(10, 0),
			Size = UDim2.new(1, -20, 1, 0),
			Theme = { TextColor3 = "Text", PlaceholderColor3 = "DimText" },
		}, holder)
		local limit = config.MaxLength or 65536
		local self2
		self2 = option(self, id, "Input", config, frame, function(value)
			value = tostring(value or "")
			if #value > limit then
				value = value:sub(1, limit)
			end
			if config.Numeric and value ~= "" and not tonumber(value) then
				return false
			end
			return true, value
		end, function(value)
			input.Text = value
		end)
		window.scope:Connect(input.Focused, function()
			X.bind(edge, "Color", "Accent")
			edge.Transparency = 0.25
		end)
		window.scope:Connect(input.FocusLost, function()
			X.bind(edge, "Color", window.effects.edgeSlot())
			edge.Transparency = 0.35
			if input.Text ~= self2.Value and not self2:SetValue(input.Text) then
				input.Text = self2.Value
			end
		end)
		self2:SetValue(config.Default or "", true)
		return self2
	end

	-- ---- keybind ----
	local MOUSE = {
		[Enum.UserInputType.MouseButton2] = "MouseRight",
		[Enum.UserInputType.MouseButton3] = "MouseMiddle",
	}
	local function inputName(input)
		if input.UserInputType == Enum.UserInputType.Keyboard then
			return input.KeyCode.Name
		end
		return MOUSE[input.UserInputType]
	end

	function Section:AddKeybind(id, config)
		local window = self.window
		local frame = row(self, 24, config.Title, config.Description)
		local listening = false
		label(
			frame,
			config.Title or "Keybind",
			{ Position = UDim2.fromOffset(0, 3), Size = UDim2.new(1, -104, 0, 18) }
		)
		-- the key is drawn as a keycap: a raised cap as wide as its name, on a darker 2 px lip
		local keycap = X.make("Frame", {
			Name = "Keycap",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 24),
		}, frame)
		X.round(
			X.make("Frame", {
				Name = "KeyLip",
				Position = UDim2.fromOffset(0, 2),
				Size = UDim2.new(1, 0, 1, -2),
				ZIndex = 0,
				Theme = { BackgroundColor3 = "Background" },
			}, keycap),
			6
		)
		local key = field(keycap, {
			Name = "Key",
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 22),
			TextSize = 12,
			Weight = Enum.FontWeight.Medium,
			Theme = { BackgroundColor3 = "Element", TextColor3 = "Text" },
		})
		X.pad(key, 9, 0, 9, 0)
		X.make("UISizeConstraint", { MinSize = Vector2.new(26, 0), MaxSize = Vector2.new(120, 22) }, key)
		outline(key, 0.25)
		-- a press pushes the cap down onto its lip, like a real key
		local function sink(down)
			X.tween(key, 0.08, { Position = UDim2.fromOffset(0, down and 2 or 0) })
		end
		window.scope:Connect(key.InputBegan, function(input)
			if X.isPress(input) then
				sink(true)
			end
		end)
		window.scope:Connect(key.InputEnded, function(input)
			if X.isPress(input) then
				sink(false)
			end
		end)
		window.scope:Connect(key.MouseLeave, function()
			sink(false)
		end)
		-- a small cross beside a bound key clears it; the keycap steps left to make room
		local clear = X.make("TextButton", {
			Name = "Unbind",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(18, 22),
			Visible = false,
		}, frame)
		local cross = X.icon(clear, "x", 12, "DimText", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
		})
		window.scope:Connect(clear.MouseEnter, function()
			X.fade(cross, "ImageColor3", "Text", 0.15)
		end)
		window.scope:Connect(clear.MouseLeave, function()
			X.fade(cross, "ImageColor3", "DimText", 0.2)
		end)
		window:Tooltip(clear, "Unbind")
		local function paintKey(text)
			key.Text = text
			X.bind(key, "TextColor3", (text == "None" or listening) and "DimText" or "Text")
			local bound = text ~= "None" and not listening
			clear.Visible = bound
			keycap.Position = UDim2.new(1, bound and -20 or 0, 0, 0)
		end
		local self2 = option(self, id, "Keybind", config, frame, function(value)
			if typeof(value) == "EnumItem" then
				value = value.Name
			end
			if value == nil or value == "" then
				return true, "None"
			end
			return type(value) == "string" and #value <= 32, value
		end, function(value)
			paintKey(value)
		end)
		local function stop()
			listening = false
			window.capturing = false
			paintKey(self2.Value)
		end
		window.scope:Connect(key.Activated, function()
			X.playSound(window, "click")
			listening, window.capturing = true, true
			paintKey("press a key")
		end)
		window.scope:Connect(clear.Activated, function()
			X.playSound(window, "tick")
			self2:SetValue("None")
		end)
		window.scope:Connect(X.Input.InputBegan, function(input, processed)
			local name = inputName(input)
			if listening then
				if name == "Escape" then
					stop()
				elseif name then
					listening, window.capturing = false, false
					-- release the capture after this input has finished dispatching
					task.defer(function()
						self2:SetValue(name == "Backspace" and "None" or name)
					end)
				end
				return
			end
			if processed or window.capturing or X.Input:GetFocusedTextBox() then
				return
			end
			if name and name == self2.Value and config.Pressed then
				X.call(tostring(id), config.Pressed, name)
			end
		end)
		window.scope:Add(function()
			window.capturing = false
		end)
		self2:SetValue(config.Default or "None", true)
		return self2
	end

	-- ---- colour picker ----
	function Section:AddColorpicker(id, config)
		local window = self.window
		local frame = row(self, 24, config.Title, config.Description)
		local title = label(frame, config.Title, { Size = UDim2.new(1, -30, 1, 0) })
		local swatch = field(frame, {
			Name = "Swatch",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 2),
			Size = UDim2.fromOffset(20, 20),
			Theme = {},
		})
		X.stroke(swatch, "Outline")
		local popup = X.popupFrame(window, 196, 190)
		local square = X.make(
			"TextButton",
			{ Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(154, 140) },
			popup
		)
		local white =
			X.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1) }, square)
		X.make("UIGradient", { Transparency = NumberSequence.new(0, 1) }, white)
		local black =
			X.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0) }, square)
		X.make("UIGradient", { Transparency = NumberSequence.new(1, 0), Rotation = 90 }, black)
		local dot = X.round(
			X.make("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Size = UDim2.fromOffset(9, 9),
				BackgroundColor3 = Color3.new(1, 1, 1),
				ZIndex = 3,
			}, square),
			5
		)
		X.make("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1 }, dot)
		local bar = X.make("TextButton", {
			Position = UDim2.fromOffset(170, 8),
			Size = UDim2.fromOffset(18, 140),
			BackgroundColor3 = Color3.new(1, 1, 1),
		}, popup)
		local stops = {}
		for index = 0, 6 do
			table.insert(stops, ColorSequenceKeypoint.new(index / 6, Color3.fromHSV((index / 6) % 1, 1, 1)))
		end
		X.make("UIGradient", { Color = ColorSequence.new(stops), Rotation = 90 }, bar)
		local line = X.make("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			Size = UDim2.new(1, 0, 0, 3),
			BackgroundColor3 = Color3.new(1, 1, 1),
		}, bar)
		X.make("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1 }, line)
		local hex = field(popup, {
			Position = UDim2.fromOffset(8, 156),
			Size = UDim2.new(1, -16, 0, 26),
			Theme = { BackgroundColor3 = "Panel", TextColor3 = "Text" },
			BackgroundTransparency = 0,
		}, "TextBox")
		window:TrackTouch(frame, function(touch)
			local target = touch or 20
			local popupWidth = touch and math.max(196, touch + 110) or 196
			local pickerHeight = touch
					and math.min(140, math.max(touch, window:Viewport().Y / window.scale - touch - 38))
				or 140
			local hueWidth, hexHeight = touch or 18, touch or 26
			frame.Size = UDim2.new(1, 0, 0, touch or 24)
			title.Size = UDim2.new(1, -target - 10, 1, 0)
			swatch.Position = UDim2.new(1, 0, 0, touch and 0 or 2)
			swatch.Size = UDim2.fromOffset(target, target)
			popup.Size = UDim2.fromOffset(popupWidth, pickerHeight + hexHeight + 24)
			square.Size = UDim2.new(1, -hueWidth - 24, 0, pickerHeight)
			bar.AnchorPoint = Vector2.new(1, 0)
			bar.Position = UDim2.new(1, -8, 0, 8)
			bar.Size = UDim2.fromOffset(hueWidth, pickerHeight)
			hex.Position = UDim2.fromOffset(8, pickerHeight + 16)
			hex.Size = UDim2.new(1, -16, 0, hexHeight)
		end)
		local hue, saturation, brightness = 0, 0, 1
		local function paint()
			local colour = Color3.fromHSV(hue, saturation, brightness)
			swatch.BackgroundColor3 = colour
			square.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
			dot.Position = UDim2.fromScale(saturation, 1 - brightness)
			line.Position = UDim2.fromScale(0, hue)
			hex.Text = "#" .. colour:ToHex():upper()
		end
		local self2 = option(self, id, "Colorpicker", config, frame, function(value)
			if type(value) == "string" then
				local ok, parsed = pcall(Color3.fromHex, value)
				if not ok then
					return false
				end
				value = parsed
			end
			if typeof(value) ~= "Color3" then
				return false
			end
			return true, value
		end, function(value)
			-- keep the hue while the colour is grey or black
			if value:ToHex() ~= Color3.fromHSV(hue, saturation, brightness):ToHex() then
				hue, saturation, brightness = value:ToHSV()
			end
			paint()
		end)
		local function commit()
			paint()
			self2:SetValue(Color3.fromHSV(hue, saturation, brightness))
		end
		X.drag(window.scope, square, nil, function(_, point)
			saturation =
				math.clamp((point.X - square.AbsolutePosition.X) / math.max(1, square.AbsoluteSize.X), 0, 1)
			brightness = 1
				- math.clamp((point.Y - square.AbsolutePosition.Y) / math.max(1, square.AbsoluteSize.Y), 0, 1)
			commit()
		end)
		X.drag(window.scope, bar, nil, function(_, point)
			hue = math.clamp((point.Y - bar.AbsolutePosition.Y) / math.max(1, bar.AbsoluteSize.Y), 0, 1)
			commit()
		end)
		window.scope:Connect(hex.FocusLost, function()
			if not self2:SetValue(hex.Text) then
				paint()
			end
		end)
		window.scope:Connect(swatch.Activated, function()
			if window:IsOpen(popup) then
				window:ClosePopup(popup)
			else
				window:OpenPopup(swatch, popup, { width = popup.Size.X.Offset })
			end
		end)
		self2:SetValue(config.Default or Color3.new(1, 1, 1), true)
		return self2
	end

	-- ---- static content ----
	function Section:AddDivider(text)
		local frame = row(self, 18)
		local titled = text and text ~= ""
		for _, side in ipairs(titled and { 0, 1 } or { 0 }) do
			X.make("Frame", {
				AnchorPoint = Vector2.new(side, 0),
				Position = UDim2.new(side, 0, 0.5, 0),
				Size = titled and UDim2.new(0.5, -(#text * 3.4 + 10), 0, 1) or UDim2.new(1, 0, 0, 1),
				Theme = { BackgroundColor3 = "Outline" },
			}, frame)
		end
		if titled then
			label(frame, text, {
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Center,
				Size = UDim2.fromScale(1, 1),
				Theme = { TextColor3 = "DimText" },
			})
		end
		return frame
	end

	function Section:AddParagraph(config)
		local frame = row(self, 0, config.Title)
		frame.AutomaticSize = Enum.AutomaticSize.Y
		X.list(frame, 2)
		local heading = label(frame, config.Title or "", {
			Weight = Enum.FontWeight.Medium,
			LayoutOrder = 1,
			Visible = (config.Title or "") ~= "",
		})
		local body = label(frame, "", {
			TextWrapped = true,
			TextTruncate = Enum.TextTruncate.None,
			TextYAlignment = Enum.TextYAlignment.Top,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 16),
			LayoutOrder = 2,
			Theme = { TextColor3 = "DimText" },
		})
		local handle = { Type = "Paragraph", Frame = frame, Root = frame }
		function handle:SetValue(text)
			handle.Value = tostring(text or "")
			body.Text = handle.Value
			body.Visible = handle.Value ~= ""
		end
		handle.SetDesc = handle.SetValue
		function handle:SetTitle(text)
			heading.Text = text
			heading.Visible = text ~= ""
		end
		handle:SetValue(config.Content)
		return handle
	end

	-- ---- dashboard-style content ----
	function Section:AddStats(names, columns)
		columns = columns or 3
		local rows = math.ceil(#names / columns)
		local frame = row(self, rows * 52 - 6)
		local handle, values = {}, {}
		for index, name in ipairs(names) do
			local at, line = (index - 1) % columns, (index - 1) // columns
			local tile = field(frame, {
				Position = UDim2.new(at / columns, at * 2, 0, line * 52),
				Size = UDim2.new(1 / columns, -4, 0, 46),
			}, "Frame")
			values[name] = label(tile, "-", {
				TextSize = 15,
				Weight = Enum.FontWeight.SemiBold,
				Position = UDim2.fromOffset(10, 6),
				Size = UDim2.new(1, -14, 0, 18),
			})
			label(tile, name, {
				TextSize = 11,
				Position = UDim2.fromOffset(10, 26),
				Size = UDim2.new(1, -14, 0, 14),
				Theme = { TextColor3 = "DimText" },
			})
		end
		function handle:Set(name, value)
			if values[name] then
				values[name].Text = tostring(value)
			end
		end
		return handle
	end

	function Section:AddWelcome(config)
		config = config or {}
		local frame = row(self, 66)
		local face = X.round(
			X.make("ImageLabel", {
				BackgroundTransparency = 0,
				Size = UDim2.fromOffset(60, 60),
				Position = UDim2.fromOffset(0, 3),
				Image = self.window.face.Image,
				Theme = { BackgroundColor3 = "Element" },
			}, frame),
			30
		)
		local function line(text, y, size, slot, weight)
			return label(frame, text, {
				TextSize = size,
				Weight = weight,
				Position = UDim2.fromOffset(72, y),
				Size = UDim2.new(1, -72, 0, size + 4),
				Theme = { TextColor3 = slot },
			})
		end
		-- with no Title the name itself is the heading (no greeting); a host can set it later,
		-- for example from a key system, with handle:SetName(text)
		local window = self.window
		local title, name
		if config.Title then
			title = line(config.Title, 7, 17, "Text", Enum.FontWeight.SemiBold)
			name = line(config.Name or window.maskedName, 28, 13, "DimText", Enum.FontWeight.Regular)
		else
			name = line(config.Name or window.maskedName, 12, 17, "Text", Enum.FontWeight.SemiBold)
			title = name
		end
		local detail =
			line(config.Detail or "", config.Title and 45 or 34, 13, "DimText", Enum.FontWeight.Regular)
		-- streamer mode hides whatever name is shown, a host's own included
		window:TrackIdentity(name, face)
		local handle = { Frame = frame, Face = face, Title = title, Name = name, Detail = detail }
		function handle:SetName(text)
			text = tostring(text)
			for _, entry in ipairs(window.identity) do
				if entry.label == name then
					entry.text = text
				end
			end
			name.Text = window.library.Streamer and "Hidden" or text
		end
		return handle
	end

	function Section:AddProgress(config)
		local frame = row(self, 34, config.Title)
		label(frame, config.Title or "Progress", { Size = UDim2.new(1, -60, 0, 18) })
		local percent = label(frame, "0%", {
			TextXAlignment = Enum.TextXAlignment.Right,
			Theme = { TextColor3 = "DimText" },
		})
		local track =
			field(frame, { Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 6) }, "Frame")
		local fill = X.round(
			X.make("Frame", { Size = UDim2.fromScale(0, 1), Theme = { BackgroundColor3 = "Accent" } }, track),
			3
		)
		local handle = {}
		function handle:Set(value, text)
			local ratio = math.clamp(tonumber(value) or 0, 0, 1)
			X.tween(fill, 0.2, { Size = UDim2.fromScale(ratio, 1) })
			percent.Text = text or ("%d%%"):format(ratio * 100)
		end
		handle:Set(config.Default or 0)
		return handle
	end

	function Section:AddPanel(height)
		return row(self, height)
	end

	-- an image with a title, at the top of a card or between its controls.
	-- Style "Wide": the image fills the row; the title stands on its left in big slanted capitals.
	-- Style "Compact": a small square image with the words beside it.
	-- Image: an asset id, rbxassetid://, rbxthumb:// or a direct PNG/JPG link.
	-- Tint: a theme slot (e.g. "Accent") multiplied into the image, so one grayscale picture
	-- takes on every theme's colour and follows theme changes.
	function Section:AddBanner(config)
		config = config or {}
		local compact = config.Style == "Compact"
		local frame = row(self, config.Height or (compact and 56 or 104), config.Title)
		local image = X.round(
			X.make("ImageLabel", {
				Name = "BannerImage",
				BackgroundTransparency = 0,
				ScaleType = Enum.ScaleType.Crop,
				Size = compact and UDim2.fromOffset(48, 48) or UDim2.fromScale(1, 1),
				Position = compact and UDim2.fromOffset(0, 4) or UDim2.new(),
				Theme = { BackgroundColor3 = "Element", ImageColor3 = config.Tint },
			}, frame),
			8
		)
		local title, subtitle, shade
		if compact then
			title = label(frame, "", {
				Name = "BannerTitle",
				Weight = Enum.FontWeight.Medium,
				Display = true,
				Position = UDim2.fromOffset(60, 10),
				Size = UDim2.new(1, -60, 0, 18),
			})
			subtitle = label(frame, "", {
				Name = "BannerSubtitle",
				TextSize = 12,
				Position = UDim2.fromOffset(60, 29),
				Size = UDim2.new(1, -60, 0, 16),
				Theme = { TextColor3 = "DimText" },
			})
		else
			-- a dark fade behind the words keeps them readable on any picture
			shade = X.round(
				X.make("Frame", {
					BackgroundColor3 = Color3.new(0, 0, 0),
					Size = UDim2.fromScale(1, 1),
				}, image),
				8
			)
			X.make("UIGradient", {
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.2),
					NumberSequenceKeypoint.new(0.45, 0.55),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}, shade)
			local white = Color3.new(1, 1, 1)
			title = label(image, "", {
				Name = "BannerTitle",
				TextColor3 = white,
				TextSize = 24,
				TextScaled = true,
				-- its own lettering, whatever font the theme or the user picked
				Face = Font.new(
					"rbxasset://fonts/families/Montserrat.json",
					Enum.FontWeight.ExtraBold,
					Enum.FontStyle.Italic
				),
				Theme = {},
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 16, 0.5, 0),
				Size = UDim2.new(1, -32, 0, 28),
			})
			subtitle = label(image, "", {
				Name = "BannerSubtitle",
				TextSize = 12,
				TextColor3 = white,
				TextTransparency = 0.25,
				Theme = {},
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 16, 0.5, 18),
				Size = UDim2.new(1, -32, 0, 16),
			})
		end
		local handle = { Type = "Banner", Frame = frame, Root = frame, Image = image }
		-- without a subtitle the title takes the middle
		local function place()
			local shown = subtitle.Text ~= ""
			subtitle.Visible = shown
			if compact then
				title.Position = UDim2.fromOffset(60, shown and 10 or 19)
			else
				title.Position = UDim2.new(0, 16, 0.5, shown and -8 or 0)
				if shade then
					shade.Visible = title.Text ~= "" or shown
				end
			end
		end
		function handle:SetTitle(text)
			text = tostring(text or "")
			title.Text = compact and text or text:upper()
			place()
		end
		function handle:SetSubtitle(text)
			subtitle.Text = tostring(text or "")
			place()
		end
		handle.SetDesc = handle.SetSubtitle
		-- links are downloaded once, off the caller's thread; a bad source leaves the fill
		function handle:SetImage(source)
			local text = tostring(source or "")
			handle.source = text
			if text == "" or text:match("^rbx%a+://") then
				image.Image = text
				return
			end
			task.spawn(function()
				local resolved = X.resolveImage(text)
				if resolved and handle.source == text then
					image.Image = resolved
				end
			end)
		end
		handle:SetTitle(config.Title)
		handle:SetSubtitle(config.Subtitle or config.Description)
		handle:SetImage(config.Image)
		return handle
	end

	Section.AddColorPicker = Section.AddColorpicker
	-- shared with 31_more_controls.luau
	X.controls = { row = row, label = label, field = field, outline = outline, option = option }
end
