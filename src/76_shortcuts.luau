-- Game-independent tools. Shortcut buttons always use the original option setter.
do
	local MAX_FAVORITES = 12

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
		local function localOption(option)
			option.Local, option.Interface = true, true
			return option
		end
		-- pinned toggles appear in the open island (the first 4); there is no floating rail
		localOption(menu:AddDropdown("ExorionPins", {
			Title = "Pin toggles",
			Description = "The first 4 show in the open island, where a tap switches them.",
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
		-- favorites on Home: a tap opens the control where it lives
		local function makeButtons(parent, count)
			local buttons = {}
			for index = 1, count do
				local button = X.round(
					X.make("TextButton", {
						Name = "Shortcut" .. index,
						Size = UDim2.new(1, 0, 0, 34),
						LayoutOrder = index,
						Visible = false,
						TextSize = 12,
						TextTruncate = Enum.TextTruncate.AtEnd,
						Theme = { BackgroundColor3 = "Element", TextColor3 = "Text" },
					}, parent),
					7
				)
				X.ripple(scope, button)
				scope:Connect(button.MouseEnter, function()
					X.fade(button, "BackgroundColor3", "Hover", 0.15)
				end)
				scope:Connect(button.MouseLeave, function()
					X.fade(button, "BackgroundColor3", "Element", 0.25)
				end)
				local entry = { button = button }
				buttons[index] = entry
				scope:Connect(button.Activated, function()
					local option = entry.id and library.Options[entry.id]
					if not option or window.modal or not option.Frame.Parent then
						return
					end
					window:Reveal({ section = option.Section, row = option.Frame })
				end)
			end
			return buttons
		end
		local favoriteButtons = makeButtons(favoriteList, MAX_FAVORITES)
		local function fill(buttons, selected, ids)
			local count = 0
			for _, id in ipairs(ids) do
				local option = library.Options[id]
				if selected[id] and option and option.Frame.Parent then
					count += 1
					local entry = buttons[count]
					entry.id = id
					entry.button.Text = "★  " .. option.Title
					entry.button.Visible = true
					X.bind(entry.button, "TextColor3", option.Value == true and "Accent" or "Text")
					if count == #buttons then
						break
					end
				end
			end
			for index = count + 1, #buttons do
				buttons[index].id = nil
				buttons[index].button.Visible = false
			end
			return count
		end
		local function refresh()
			local count = fill(favoriteButtons, starred.Value, favoriteIds)
			local target = window:TouchTarget()
			local favoriteHeight = target or 34
			for _, entry in ipairs(favoriteButtons) do
				entry.button.Size = UDim2.new(1, 0, 0, favoriteHeight)
			end
			favoriteList.Size = UDim2.new(1, 0, 0, count > 0 and count * (favoriteHeight + 4) - 4 or 24)
			empty.Visible = count == 0
		end
		local nextUpdate = 0
		scope:Connect(X.RunService.Heartbeat, function()
			local now = os.clock()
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
	end
end
