-- The quick bar: a row of buttons over the game for the features a player switches most. Made for
-- phones, where there are no keys, and shown there by default; anyone can turn it on.
--   window:AddQuickBar(section, { Items = {
--       { Name = "Fly", Icon = "move", Id = "Fly" },                 -- flips that switch
--       { Name = "Reload", Icon = "refresh", Run = function() end }, -- a press
--       { Name = "Aim", Icon = "crosshair", Hold = function(down) end, Touch = true }, -- while held
--       { Name = "Up", Icon = "chevron-up", Hold = function(down) end, When = "Fly" }, -- only then
--   }, Default = { "Fly" } })
-- Menu, Search (the command bar) and Stop all are always on offer.
do
	local MARGIN = 10

	function X.quickBar(library, window)
		function window:AddQuickBar(section, config)
			if self.quickBar then
				return self.quickBar
			end
			local bar = { folded = false, tiles = {} }
			self.quickBar = bar
			local items = {
				{
					Name = "Menu",
					Icon = "menu",
					Run = function()
						window:Toggle()
					end,
				},
			}
			for _, item in ipairs(config.Items or {}) do
				table.insert(items, item)
			end
			table.insert(items, {
				Name = "Search",
				Icon = "search",
				Run = function()
					window.commands:Open()
				end,
			})
			table.insert(items, {
				Name = "Stop all",
				Icon = "power",
				Risky = true,
				Run = function()
					library:PauseAll()
				end,
			})
			local names, chosen = {}, { Menu = true, ["Stop all"] = true }
			for _, item in ipairs(items) do
				table.insert(names, item.Name)
			end
			for _, name in ipairs(config.Default or {}) do
				chosen[name] = true
			end
			local start = {}
			for name in pairs(chosen) do
				table.insert(start, name)
			end

			-- below the island, above the menu's popups
			local frame = X.round(
				X.make("Frame", {
					Name = "QuickBar",
					Visible = false,
					Active = true,
					ZIndex = 4,
					Theme = { BackgroundColor3 = "Panel" },
				}, window.backLayer),
				14
			)
			X.stroke(frame, "Outline", 0.45)
			window.effects.addGlass(frame, 14, "float")
			window.borders.Attach(frame, 14)
			local zoom = X.make("UIScale", {}, frame)
			local content = X.make("Frame", {
				Name = "Content",
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				ZIndex = 2,
			}, frame)

			local dock, size, locked, enabled = "Top", 1, false, false
			local built, scope, at = nil, nil, nil -- at: the dragged place, as a share of the screen

			local function put()
				local view, full = window:Viewport(), zoom.Scale
				local wide, tall = frame.Size.X.Offset * full, frame.Size.Y.Offset * full
				local x, y
				if at then
					x, y = at.X * view.X, at.Y * view.Y
				elseif dock == "Bottom" then
					x, y = (view.X - wide) / 2, view.Y - tall - 16
				elseif dock == "Left" then
					x, y = 12, (view.Y - tall) / 2
				elseif dock == "Right" then
					x, y = view.X - wide - 12, (view.Y - tall) / 2
				else
					x, y = (view.X - wide) / 2, 58
				end
				frame.Position = UDim2.fromOffset(
					math.clamp(x, MARGIN, math.max(MARGIN, view.X - wide - MARGIN)),
					math.clamp(y, MARGIN, math.max(MARGIN, view.Y - tall - MARGIN))
				)
			end

			local function running(item)
				local option = item.Id and library.Options[item.Id]
				return option ~= nil and option.Value == true
			end
			local function paint(tile, force)
				local on = tile.held == true or running(tile.item)
				if on == tile.on and not force then
					return
				end
				tile.on = on
				local ink = on and "Background" or tile.item.Risky and "Risky" or "Text"
				X.bind(tile.button, "BackgroundColor3", on and "Accent" or "Element")
				X.bind(tile.icon, "ImageColor3", ink)
				X.bind(tile.label, "TextColor3", ink)
				tile.button.BackgroundTransparency = on and 0 or 0.35
			end

			local function shown()
				local touch, list = window:TouchTarget() ~= nil, {}
				for _, item in ipairs(items) do
					local when = item.When and library.Options[item.When]
					if
						chosen[item.Name]
						and (not item.Touch or touch)
						and (not item.When or (when ~= nil and when.Value == true))
						and (not item.Id or library.Options[item.Id] ~= nil)
					then
						table.insert(list, item)
					end
				end
				return list, touch
			end

			local function build(list, touch)
				if scope then
					scope:Destroy() -- also lets go of a button that is being held
				end
				scope = X.scope()
				content:ClearAllChildren()
				table.clear(bar.tiles)
				zoom.Scale = size * window.scale
				local view = window:Viewport() / zoom.Scale
				local upright = dock == "Left" or dock == "Right"
				local wide, tall = touch and 60 or 52, touch and 54 or 44
				local gap, pad, grip = touch and 6 or 4, 6, touch and 28 or 18
				-- as many in a line as the screen has room for; the rest go on the next line
				local step = (upright and tall or wide) + gap
				local room = (upright and view.Y - 140 or view.X - 24) - pad * 2 - grip
				local line = math.max(1, math.min(#list, math.floor(room / step)))
				local lines = math.ceil(#list / line)
				local long = pad * 2 + grip + (bar.folded and 0 or line * step)
				local across = pad * 2
					+ (
						bar.folded and (upright and wide or tall)
						or lines * ((upright and wide or tall) + gap) - gap
					)
				frame.Size = upright and UDim2.fromOffset(across, long) or UDim2.fromOffset(long, across)

				local handle = X.make("TextButton", {
					Name = "Grip",
					BackgroundTransparency = 1,
					Size = upright and UDim2.new(1, 0, 0, grip + pad) or UDim2.new(0, grip + pad, 1, 0),
				}, content)
				for dot = -1, 1 do
					X.round(
						X.make("Frame", {
							AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.new(
								0.5,
								upright and dot * 7 or 0,
								0.5,
								upright and 0 or dot * 7
							),
							Size = UDim2.fromOffset(4, 4),
							Theme = { BackgroundColor3 = "DimText" },
						}, handle),
						2
					)
				end
				-- drag to move, tap to fold
				local from, moved
				X.drag(scope, handle, function()
					from = Vector2.new(frame.Position.X.Offset, frame.Position.Y.Offset)
					moved = false
				end, function(delta)
					if delta.Magnitude > 6 and not locked then
						moved = true
						local screen = window:Viewport()
						at = Vector2.new((from.X + delta.X) / screen.X, (from.Y + delta.Y) / screen.Y)
						put()
					end
				end, function(cancelled)
					if moved then
						if window.onLayout then
							window.onLayout()
						end
					elseif not cancelled then
						bar.folded = not bar.folded
						built = nil
					end
				end)

				for index, item in ipairs(bar.folded and {} or list) do
					local along, row = (index - 1) % line, (index - 1) // line
					local x = pad + grip + along * step
					local y = pad + row * (tall + gap)
					if upright then
						x, y = pad + row * (wide + gap), pad + grip + along * step
					end
					local button = X.round(
						X.make("TextButton", {
							Name = item.Name,
							Position = UDim2.fromOffset(x, y),
							Size = UDim2.fromOffset(wide, tall),
							Theme = { BackgroundColor3 = "Element" },
						}, content),
						10
					)
					local tile = { item = item, button = button }
					tile.icon = X.icon(button, item.Icon or "star", touch and 20 or 16, "Text", {
						AnchorPoint = Vector2.new(0.5, 0),
						Position = UDim2.new(0.5, 0, 0, touch and 8 or 6),
					})
					tile.label = X.make("TextLabel", {
						Text = item.Label or item.Name,
						TextSize = touch and 12 or 10,
						Weight = Enum.FontWeight.Medium,
						TextTruncate = Enum.TextTruncate.AtEnd,
						AnchorPoint = Vector2.new(0, 1),
						Position = UDim2.new(0, 3, 1, touch and -5 or -4),
						Size = UDim2.new(1, -6, 0, 14),
						Theme = { TextColor3 = "Text" },
					}, button)
					table.insert(bar.tiles, tile)
					if item.Hold then
						X.drag(scope, button, function()
							tile.held = true
							paint(tile)
							X.call(item.Name, item.Hold, true)
						end, function() end, function()
							tile.held = false
							X.call(item.Name, item.Hold, false)
							if button.Parent then
								paint(tile)
							end
						end)
					else
						scope:Connect(button.Activated, function()
							local option = item.Id and library.Options[item.Id]
							if option then
								X.playSound(window, option.Value and "off" or "on")
								option:SetValue(not option.Value)
							else
								X.playSound(window, "click")
								X.call(item.Name, item.Run)
							end
							paint(tile)
						end)
					end
					paint(tile, true)
				end
				put()
			end

			function bar.Refresh()
				local visible = enabled and window.ready == true and not window:Covered()
				frame.Visible = visible
				if not visible then
					if scope then
						scope:Destroy()
						scope, built = nil, nil
					end
					return
				end
				local list, touch = shown()
				local view = window:Viewport()
				local key =
					{ dock, tostring(size), tostring(window.scale), tostring(touch), tostring(bar.folded) }
				table.insert(key, view.X .. "x" .. view.Y)
				for _, item in ipairs(list) do
					table.insert(key, item.Name)
				end
				local now = table.concat(key, "|")
				if now ~= built then
					built = now
					build(list, touch)
				end
				for _, tile in ipairs(bar.tiles) do
					paint(tile)
				end
			end
			function bar.GetPosition()
				return at and { x = at.X, y = at.Y } or nil
			end
			function bar.SetPosition(saved)
				at = type(saved) == "table"
						and X.finite(saved.x)
						and X.finite(saved.y)
						and Vector2.new(saved.x, saved.y)
					or nil
				built = nil
			end

			-- ---- its settings; they belong to this device, not to a shared config
			local function own(option)
				option.Local, option.Interface = true, true
				return option
			end
			own(section:AddToggle("QuickBar", {
				Title = "Show quick bar",
				Description = "Buttons over the game. Drag it by its dots, tap them to fold it.",
				Default = window:TouchTarget() ~= nil,
				Callback = function(value)
					enabled = value
					bar.Refresh()
				end,
			}))
			own(section:AddDropdown("QuickBarButtons", {
				Title = "Buttons",
				Values = names,
				Multi = true,
				Default = start,
				Callback = function(value)
					chosen = value
					bar.Refresh()
				end,
			}))
			own(section:AddDropdown("QuickBarDock", {
				Title = "Place",
				Values = { "Top", "Bottom", "Left", "Right" },
				Default = "Top",
				Callback = function(value)
					dock = value or "Top"
					if window.ready then
						at = nil
					end
					bar.Refresh()
				end,
			}))
			own(section:AddSlider("QuickBarSize", {
				Title = "Size",
				Min = 0.7,
				Max = 1.4,
				Default = 1,
				Rounding = 2,
				Suffix = "x",
				Callback = function(value)
					size = value
					bar.Refresh()
				end,
			}))
			own(section:AddToggle("QuickBarLocked", {
				Title = "Lock its place",
				Default = false,
				Callback = function(value)
					locked = value
				end,
			}))
			library:ShowWhen(
				{ "QuickBarButtons", "QuickBarDock", "QuickBarSize", "QuickBarLocked" },
				"QuickBar"
			)

			local nextLook = 0
			window.scope:Connect(X.RunService.Heartbeat, function()
				local now = os.clock()
				if now >= nextLook then
					nextLook = now + 0.15
					bar.Refresh()
				end
			end)
			window.scope:Add(function()
				if scope then
					scope:Destroy()
				end
			end)
			return bar
		end
	end
end
