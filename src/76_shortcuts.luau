-- Game-independent tools. Shortcut buttons always use the original option setter.
do
	local MAX_PINS, MAX_FAVORITES, MAX_LINES = 6, 12, 12

	function X.shortcuts(library, window)
		local settings = window.SettingsTab
		if not settings then
			return
		end
		local scope = window.scope
		local menu = settings:AddSection({ Title = "Quick access", Icon = "star", Column = 1 })
		local home = window.HomeTab
		for _, tab in ipairs(window.tabs) do
			if not home and tab.title == "Home" then
				home = tab
			end
		end
		local favorites = home and home:AddSection({ Title = "Favorites", Icon = "star" }) or menu
		local pinIds, favoriteIds = {}, {}
		for _, id in ipairs(library.order) do
			local option = library.Options[id]
			if type(id) == "string" and option.Shortcut and not option.Interface then
				table.insert(favoriteIds, id)
				if option.Type == "Toggle" then
					table.insert(pinIds, id)
				end
			end
		end
		local function caption(id)
			local option = library.Options[id]
			return option and option.Title or id
		end
		local function overlay(name, parent)
			local frame = X.round(
				X.make("Frame", {
					Name = name,
					Visible = false,
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					Theme = { BackgroundColor3 = "Panel" },
				}, parent),
				9
			)
			-- drawn inside the card: the scrolling rail would cut off an outer border
			local edge = X.stroke(frame, "Outline")
			edge.BorderStrokePosition = Enum.BorderStrokePosition.Inner
			edge.LineJoinMode = Enum.LineJoinMode.Round
			X.pad(frame, 8)
			X.list(frame, 4)
			return frame, edge
		end
		local function label(parent, title, size)
			return X.make("TextLabel", {
				Text = title,
				Size = UDim2.new(1, 0, 0, size or 18),
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Theme = { TextColor3 = "Text" },
			}, parent)
		end
		local rail = X.make("ScrollingFrame", {
			Name = "QuickAccessOverlays",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -12, 1, -16),
			Size = UDim2.new(0, 192, 0.46, 0),
			CanvasSize = UDim2.fromOffset(0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			Visible = false,
		}, window.noticeLayer)
		X.list(rail, 6, { VerticalAlignment = Enum.VerticalAlignment.Bottom })
		-- a card with an icon heading, a count and rows that slide in
		local function board(name, heading, icon, order, fallback)
			local frame, edge = overlay(name, rail)
			frame.LayoutOrder = order
			X.bind(edge, "Color", "Accent")
			edge.Transparency = 0.55
			local top = X.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22) }, frame)
			local tile = X.round(
				X.make("Frame", {
					Size = UDim2.fromOffset(22, 22),
					BackgroundTransparency = 0.84,
					Theme = { BackgroundColor3 = "Accent" },
				}, top),
				7
			)
			X.icon(tile, icon, 13, "Accent", { Position = UDim2.fromOffset(4.5, 4.5) })
			local caption = label(top, heading, 22)
			caption.Position = UDim2.fromOffset(30, 0)
			caption.Size = UDim2.new(1, -60, 1, 0)
			caption.FontFace = Font.new(X.fontFamily, Enum.FontWeight.Bold)
			local badge = X.round(
				X.make("TextLabel", {
					Name = "Count",
					Text = "0",
					TextSize = 11,
					Weight = Enum.FontWeight.Bold,
					BackgroundTransparency = 0,
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, 0, 0.5, 0),
					Size = UDim2.fromOffset(22, 16),
					Theme = { BackgroundColor3 = "Element", TextColor3 = "Accent" },
				}, top),
				8
			)
			local empty = label(frame, fallback, 22)
			empty.LayoutOrder = 99
			X.bind(empty, "TextColor3", "DimText")
			return { frame = frame, badge = badge, empty = empty, rows = {} }
		end
		local running = board("ActiveFeatures", "Running", "activity", 1, "Nothing running")
		local bound = board("KeybindList", "Keybinds", "gamepad", 2, "No keys assigned")
		local active, keys = running.frame, bound.frame

		local function makeRow(target, index, keyed)
			local row = X.make("Frame", {
				Name = "OverlayRow",
				BackgroundTransparency = 1,
				ClipsDescendants = true,
				LayoutOrder = index,
				Size = UDim2.new(1, 0, 0, 24),
			}, target.frame)
			local inner = X.round(
				X.make(
					"Frame",
					{ Size = UDim2.fromScale(1, 1), Theme = { BackgroundColor3 = "Element" } },
					row
				),
				7
			)
			local entry = { row = row, inner = inner }
			if keyed then
				entry.chip = X.round(
					X.make("TextLabel", {
						TextSize = 10,
						Weight = Enum.FontWeight.Bold,
						TextTruncate = Enum.TextTruncate.AtEnd,
						BackgroundTransparency = 0,
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -4, 0.5, 0),
						Size = UDim2.fromOffset(60, 16),
						Theme = { BackgroundColor3 = "Background", TextColor3 = "Accent" },
					}, inner),
					5
				)
				X.stroke(entry.chip, "Accent", 0.65)
			else
				entry.dot = X.round(
					X.make("Frame", {
						AnchorPoint = Vector2.new(0, 0.5),
						Position = UDim2.new(0, 8, 0.5, 0),
						Size = UDim2.fromOffset(6, 6),
						Theme = { BackgroundColor3 = "Accent" },
					}, inner),
					3
				)
			end
			entry.name = label(inner, "", 24)
			entry.name.TextSize = 11
			entry.name.Position = UDim2.fromOffset(keyed and 8 or 20, 0)
			entry.name.Size = UDim2.new(1, keyed and -76 or -24, 1, 0)
			return entry
		end
		local function drawRows(target, entries, keyed)
			for index, item in ipairs(entries) do
				local entry = target.rows[index]
				if not entry then
					entry = makeRow(target, index, keyed)
					target.rows[index] = entry
				end
				local fresh = entry.key ~= item.name or not entry.row.Visible
				entry.key = item.name
				entry.name.Text = item.name
				if keyed then
					entry.chip.Text = item.bind
				end
				entry.row.Visible = true
				if fresh then
					entry.inner.Position = UDim2.fromOffset(40, 0)
					X.tween(entry.inner, 0.35, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Back)
				end
			end
			for index = #entries + 1, #target.rows do
				target.rows[index].row.Visible = false
			end
			target.empty.Visible = #entries == 0
			target.badge.Text = tostring(#entries)
		end
		local pinRail = X.make("ScrollingFrame", {
			Name = "PinRail",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 12, 1, -12),
			Size = UDim2.fromOffset(192, 0),
			CanvasSize = UDim2.fromOffset(0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Visible = false,
		}, window.noticeLayer)
		local pins = overlay("PinnedButtons", pinRail)
		local function localOption(option)
			option.Local, option.Interface = true, true
			return option
		end
		local showActive =
			localOption(menu:AddToggle("ExorionShowActive", { Title = "Active features list" }))
		local showKeys = localOption(menu:AddToggle("ExorionShowKeys", { Title = "Keybind overlay" }))
		local pinned = localOption(menu:AddDropdown("ExorionPins", {
			Title = "Pin toggles",
			Description = "Tap the label to toggle. Tap × beside it to unpin. Shows the first 6.",
			Values = pinIds,
			Multi = true,
			Display = caption,
			Searchable = true,
			SearchPlaceholder = "Search toggles…",
		}))
		local starred = localOption(menu:AddDropdown("ExorionFavorites", {
			Title = "Favorite controls",
			Description = "Shows the first 12 on Home, if your panel has one.",
			Values = favoriteIds,
			Multi = true,
			Display = caption,
		}))
		local favoriteList = favorites:AddPanel(24)
		X.list(favoriteList, 4)
		local empty = label(favoriteList, "Choose favorites in Settings → Quick access.", 22)
		local function makeButtons(parent, count, floating)
			local buttons = {}
			for index = 1, count do
				local row = parent
				if floating then
					row = X.make("Frame", {
						Name = "PinRow" .. index,
						BackgroundTransparency = 1,
						Size = UDim2.new(1, 0, 0, 44),
						LayoutOrder = index,
						Visible = false,
					}, parent)
				end
				local button = X.round(
					X.make("TextButton", {
						Name = "Shortcut" .. index,
						Size = floating and UDim2.new(1, -48, 1, 0) or UDim2.new(1, 0, 0, 34),
						LayoutOrder = index,
						Visible = false,
						TextSize = 12,
						TextTruncate = Enum.TextTruncate.AtEnd,
						Theme = { BackgroundColor3 = "Element", TextColor3 = "Text" },
					}, row),
					7
				)
				X.ripple(scope, button)
				scope:Connect(button.MouseEnter, function()
					X.fade(button, "BackgroundColor3", "Hover", 0.15)
				end)
				scope:Connect(button.MouseLeave, function()
					X.fade(button, "BackgroundColor3", "Element", 0.25)
				end)
				local entry = { button = button, container = floating and row or button }
				buttons[index] = entry
				scope:Connect(button.Activated, function()
					local option = entry.id and library.Options[entry.id]
					if not option or window.modal or not option.Frame.Parent then
						return
					end
					if floating then
						option:SetValue(not option.Value)
						window.RefreshShortcuts()
					else
						window:Reveal({ section = option.Section, row = option.Frame })
					end
				end)
				if floating then
					local remove = X.round(
						X.make("TextButton", {
							Name = "Unpin" .. index,
							Text = "×",
							TextSize = 19,
							Position = UDim2.new(1, -44, 0, 0),
							Size = UDim2.fromOffset(44, 44),
							Theme = { BackgroundColor3 = "Element", TextColor3 = "DimText" },
						}, row),
						7
					)
					X.ripple(scope, remove)
					window:Tooltip(remove, "Unpin without changing the feature")
					scope:Connect(remove.Activated, function()
						if not entry.id or window.modal then
							return
						end
						local selected = table.clone(pinned.Value)
						selected[entry.id] = nil
						pinned:SetValue(selected)
						window.RefreshShortcuts()
					end)
				end
			end
			return buttons
		end
		local pinButtons = makeButtons(pins, MAX_PINS, true)
		local favoriteButtons = makeButtons(favoriteList, MAX_FAVORITES, false)
		local function fill(buttons, selected, ids, floating)
			local count = 0
			for _, id in ipairs(ids) do
				local option = library.Options[id]
				if selected[id] and option and option.Frame.Parent then
					count += 1
					local entry = buttons[count]
					entry.id = id
					local prefix = floating and (option.Value == true and "●  " or "○  ") or "★  "
					entry.button.Text = prefix .. option.Title
					entry.button.Visible = true
					entry.container.Visible = true
					X.bind(entry.button, "TextColor3", option.Value == true and "Accent" or "Text")
					if count == #buttons then
						break
					end
				end
			end
			for index = count + 1, #buttons do
				buttons[index].id = nil
				buttons[index].button.Visible = false
				buttons[index].container.Visible = false
			end
			return count
		end
		local function refresh()
			local on, hotkeys = {}, {}
			if window.toggleKey then
				table.insert(hotkeys, { name = "Menu", bind = window.toggleKey.Name })
			end
			for _, option in ipairs(X.activeActions(library)) do
				if #on < MAX_LINES then
					table.insert(on, { name = option.Title })
				end
			end
			for _, id in ipairs(library.order) do
				local option = library.Options[id]
				if
					option.Type == "Keybind"
					and id ~= "MenuKey"
					and option.Value ~= "None"
					and #hotkeys < MAX_LINES
				then
					table.insert(hotkeys, { name = option.Title, bind = tostring(option.Value) })
				end
			end
			drawRows(running, on, false)
			drawRows(bound, hotkeys, true)
			active.Visible, keys.Visible = showActive.Value == true, showKeys.Value == true
			rail.Visible = active.Visible or keys.Visible
			local count = fill(favoriteButtons, starred.Value, favoriteIds, false)
			local target = window:TouchTarget()
			local favoriteHeight = target or 34
			for _, entry in ipairs(favoriteButtons) do
				entry.button.Size = UDim2.new(1, 0, 0, favoriteHeight)
			end
			favoriteList.Size = UDim2.new(1, 0, 0, count > 0 and count * (favoriteHeight + 4) - 4 or 24)
			empty.Visible = count == 0
			local pinCount = fill(pinButtons, pinned.Value, pinIds, true)
			pins.Visible = pinCount > 0
			pinRail.Visible = pins.Visible
			local view = window:Viewport()
			local width = math.clamp(math.floor((view.X - 32) / 2), 96, 192)
			local railHeight = math.floor(view.Y * (target and 0.25 or 0.46))
			local pinHeight = math.min(pinCount * 48 + 12, math.floor(view.Y * (target and 0.25 or 0.62)))
			rail.Size = UDim2.fromOffset(width, railHeight)
			pinRail.Size = UDim2.fromOffset(width, pinHeight)
			window.shortcutReserve =
				math.max(rail.Visible and railHeight + 16 or 0, pins.Visible and pinHeight + 12 or 0)
		end
		local nextUpdate = 0
		scope:Connect(X.RunService.Heartbeat, function()
			local now = os.clock()
			if rail.Visible and active.Visible and not X.instant then
				for index, entry in ipairs(running.rows) do
					entry.dot.BackgroundTransparency = 0.35 + 0.35 * math.sin(now * 4 + index)
				end
			end
			if now >= nextUpdate then
				nextUpdate = now + 0.25
				refresh()
			end
		end)
		window.RefreshShortcuts = refresh
		refresh()

		local logTab, logText
		local function formatLog()
			local lines = {}
			for index = #library.Errors, 1, -1 do
				local err = library.Errors[index]
				table.insert(lines, tostring(err.where) .. ": " .. tostring(err.message):sub(1, 500))
			end
			return #lines > 0 and table.concat(lines, "\n\n") or "No UI errors recorded."
		end
		function window:OpenErrorLog()
			if not logTab then
				logTab = window:AddTab({ Title = "Error log", Icon = "alert", Group = "Other" })
				local log = logTab:AddSection("Library errors")
				log:AddButtonPair({
					Title = "Refresh",
					Callback = function()
						logText:SetValue(formatLog())
					end,
				}, {
					Title = "Copy errors",
					Callback = function()
						if not X.copy(formatLog()) then
							window:Notify({ Content = "Clipboard unavailable." })
						end
					end,
				})
				logText = log:AddParagraph({ Title = "This session" })
			end
			logText:SetValue(formatLog())
			window:SelectTab(logTab, true)
		end
		menu:AddButton({
			Title = "Open error log",
			Callback = function()
				window:OpenErrorLog()
			end,
		})

		function window:ShowWhatsNew(onDismiss)
			return self:Dialog({
				Title = "What's new · " .. library.Version,
				Content = "The Island now sits in the Roblox top bar, and animations are on in every panel. Exorion Island replaces the compact HUD. New: Session recap, a Discord webhook tab, streamer mode, performance saver, a resizable dashboard, theme previews and smoother motion.",
				Buttons = { { Title = "Got it", Callback = onDismiss } },
			})
		end
		menu:AddButton({
			Title = "What's new",
			Callback = function()
				window:ShowWhatsNew()
			end,
		})
	end
end
