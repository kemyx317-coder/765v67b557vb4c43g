-- Settings → Quick access: pinned toggles (shown in the island) and the error log.
do
	function X.shortcuts(library, window)
		local settings = window.SettingsTab
		if not settings then
			return
		end
		local menu = settings:AddSection({ Title = "Quick access", Icon = "star", Column = 1 })
		local pinIds = {}
		for _, id in ipairs(library.order) do
			local option = library.Options[id]
			if
				type(id) == "string"
				and option.Shortcut
				and not option.Interface
				and option.Type == "Toggle"
			then
				table.insert(pinIds, id)
			end
		end
		local function caption(id)
			local option = library.Options[id]
			return option and option.Title or id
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
