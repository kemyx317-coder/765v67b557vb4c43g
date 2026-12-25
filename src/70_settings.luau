-- The built-in Settings tab: Configs, Menu, Dashboard and Theme.
do
	function X.settings(library, window, options)
		local configs = window.configs
		local effects = window.effects
		local dashboard = window.dashboard
		local before = #library.order
		local tab =
			window:AddTab({ Title = "Settings", Icon = "settings", Group = options.SettingsGroup or "Other" })

		local function notify(message)
			window:Notify({ Title = window.title, Content = message })
		end
		local function guard(title, action)
			return function()
				local ok, problem = pcall(action)
				if not ok then
					notify(title .. " failed: " .. tostring(problem):gsub("^.-:%d+: ", ""))
				end
			end
		end
		local function pair(section, left, onLeft, right, onRight)
			section:AddButtonPair(
				{ Title = left, Callback = guard(left, onLeft) },
				{ Title = right, Callback = guard(right, onRight) }
			)
		end
		local function button(section, title, action, risky)
			return section:AddButton({ Title = title, Callback = guard(title, action), Risky = risky })
		end
		local function confirm(title, content, action)
			window:Dialog({
				Title = title,
				Content = content,
				Buttons = { { Title = "Cancel" }, { Title = "Confirm", Callback = guard(title, action) } },
			})
		end
		local function share(text)
			if X.copy(text) then
				notify("Code copied.")
			else
				notify("Clipboard unavailable; the code was printed to the console.")
				print(text)
			end
		end

		-- ============ Configs ============
		-- everything in one card, on purpose: people want to see all of it at once
		local files = tab:AddSection({ Title = "Configs", Icon = "folder", Column = 1 })
		local typed, pasted = "", ""
		local nameBox = files:AddInput("ConfigName", {
			Title = "Config name",
			Label = false,
			Placeholder = "config name",
			Save = false,
			Callback = function(value)
				typed = value
			end,
		})
		local list = files:AddDropdown("ConfigList", {
			Title = "Saved configs",
			Label = false,
			Values = {},
			Save = false,
			Callback = function(value)
				if value then
					nameBox:SetValue(value)
				end
			end,
		})
		local status
		local function refresh(selection)
			local ok, names = pcall(configs.names)
			list:SetValues(ok and names or {})
			if selection then
				list:SetValue(selection, true)
				nameBox:SetValue(selection)
			end
			local choice = configs.startup()
			status:SetValue(
				("loaded: %s  |  files: %s%s"):format(
					configs.loaded or "none",
					choice.Config
						or (choice.LoadLast and ("last used (" .. (choice.Last or "none") .. ")") or "none"),
					choice.Config and choice.Start and " (with actions)" or ""
				)
			)
		end
		window.refreshConfigs = refresh
		pair(
			files,
			"Create",
			function()
				assert(not configs.exists(typed), typed .. " already exists; use Save")
				refresh(configs.save(typed))
				notify("Created " .. configs.loaded .. ".")
			end,
			"Save",
			function()
				assert(configs.exists(typed), "that config does not exist yet; use Create")
				local name = typed
				confirm("Overwrite config", "Replace " .. name .. " with the current settings?", function()
					refresh(configs.save(name))
					configs.partial = false
					notify("Saved " .. name .. ".")
				end)
			end
		)
		pair(
			files,
			"Load",
			function()
				local undo = configs.snapshot()
				local skipped, name = configs.load(typed, false)
				refresh(name)
				window:OfferUndo(
					"Loaded " .. name .. (skipped > 0 and (" (" .. skipped .. " skipped).") or "."),
					function()
						undo()
						refresh()
					end
				)
			end,
			"Delete",
			function()
				assert(configs.exists(typed), "that config does not exist")
				local name = typed
				confirm("Delete config", "Delete " .. name .. "?", function()
					configs.delete(name)
					nameBox:SetValue("")
					list:SetValue(nil, true)
					refresh()
					notify("Deleted " .. name .. ".")
				end)
			end
		)
		local starts
		pair(
			files,
			"Set autoload",
			function()
				configs.setAutoload(typed, starts.Value)
				refresh()
				notify(typed .. " will load on start.")
			end,
			"Clear autoload",
			function()
				configs.setAutoload(nil)
				refresh()
			end
		)
		status = files:AddParagraph({ Content = "loaded: none" })

		local choice = configs.startup()
		files:AddDropdown("AutoloadMode", {
			Title = "Autoload mode",
			Values = { "Global", "Per account" },
			Default = choice.Mode,
			Save = false,
			Callback = function(value)
				guard("Autoload mode", function()
					configs.writeStartup({ Mode = value })
					refresh()
				end)()
			end,
		})
		starts = files:AddToggle("DefaultStarts", {
			Title = "Autoload starts features",
			Description = "Off: only preferences load",
			Default = choice.Start,
			Save = false,
			Callback = function(value)
				if window.ready then
					guard("Autoload", function()
						configs.writeStartup({ Start = value })
						refresh()
					end)()
				end
			end,
		})
		files:AddToggle("LoadLast", {
			Title = "Autoload last used",
			Description = "Used when no autoload config is set",
			Default = choice.LoadLast,
			Save = false,
			Callback = function(value)
				if window.ready then
					guard("Autoload", function()
						configs.writeStartup({ LoadLast = value })
						refresh()
					end)()
				end
			end,
		})
		local autosave = files:AddToggle("AutosaveConfig", {
			Title = "Autosave loaded config",
			Default = false,
			Callback = function(value)
				configs.autosave = value
			end,
		})
		autosave.Local = true
		button(files, "Refresh list", function()
			refresh()
		end)
		files:AddDivider("share")
		button(files, "Copy code", function()
			local code, count = configs.code()
			assert(count > 0, "every setting is still at its default, there is nothing to share")
			share(code)
		end)
		files:AddInput("ConfigImport", {
			Title = "Shared config",
			Label = false,
			Placeholder = "paste a config code...",
			Save = false,
			Callback = function(value)
				pasted = value
			end,
		})
		button(files, "Import code", function()
			local code = pasted
			local shared = configs.readCode(code)
			confirm(
				"Import config",
				(
					shared.count
						and "This changes your settings to the " .. shared.count .. " in the code"
					or "This changes your settings"
				) .. ". Features that are off stay off. You can undo it.",
				function()
					local undo = configs.snapshot()
					local skipped = configs.import(code)
					refresh()
					window:OfferUndo(
						"Imported" .. (skipped > 0 and (" (" .. skipped .. " skipped).") or "."),
						function()
							undo()
							refresh()
						end
					)
				end
			)
		end)
		button(files, "Reset all settings", function()
			local count = #window:ChangedSettings()
			assert(count > 0, "every setting is already at its default")
			confirm(
				"Reset all settings",
				("Put %d changed settings back to their defaults? You can undo it."):format(count),
				function()
					window:ResetSettings()
				end
			)
		end)
		if not configs.persistent then
			files:AddParagraph({ Content = "No file access: configs last for this session only." })
		end

		-- ============ Menu ============
		local menuCard = tab:AddSection({ Title = "Menu", Icon = "sliders", Column = 1 })
		local menuPages = X.cardTabs(menuCard, { "Window", "Overlays", "Sound & pet", "Privacy" })
		local menu, overlays = menuPages.Pages[1], menuPages.Pages[2]
		local fun, privacy = menuPages.Pages[3], menuPages.Pages[4]
		local function localOnly(control)
			control.Local = true
			return control
		end
		localOnly(menu:AddKeybind("MenuKey", {
			Title = "Toggle menu",
			Default = window.toggleKey and window.toggleKey.Name or "RightAlt",
			Callback = function(value)
				local ok, key = pcall(function()
					return Enum.KeyCode[value]
				end)
				window.toggleKey = ok and key or nil
			end,
		}))
		-- section: which card the switch goes in (Menu unless given)
		local function toggle(id, title, default, apply, description, section)
			return (section or menu):AddToggle(
				id,
				{ Title = title, Default = default, Callback = apply, Description = description }
			)
		end
		localOnly(menu:AddKeybind("StopAllKey", {
			Title = "Stop all key",
			Description = "Switches every running feature off at once",
			Default = "None",
			Pressed = function()
				library:PauseAll()
				notify("Everything is stopped.")
			end,
		}))
		local effectsCard = tab:AddSection({ Title = "Effects", Icon = "image", Column = 2 })
		localOnly(
			toggle(
				"AutoHide",
				"Auto hide UI after execute",
				false,
				function() end,
				"Starts hidden; use the toggle key"
			)
		)
		toggle("Watermark", "Watermark", false, function(value)
			effects.watermark = value
			effects.sample()
		end, nil, overlays)
		overlays:AddDropdown("WatermarkPosition", {
			Title = "Watermark position",
			Values = X.CORNERS,
			Default = "Top Right",
			Callback = function(value)
				effects.watermarkAt = value
				effects.sample()
			end,
		})
		toggle("MobileButton", "Mobile toggle button", true, function(value)
			window:SetMobileButton(value)
		end, "A round button that brings the hub back while it is hidden", overlays)
		toggle("CustomCursor", "Custom cursor", false, function(value)
			effects.cursor = value
		end, nil, effectsCard)
		toggle("DimBackground", "Dim background", false, function(value)
			effects.dim = value
		end, "Darkens the game behind the menu", effectsCard)
		local function weather(key, value)
			effects[key] = value
			effects.buildWeather()
		end
		effectsCard:AddDropdown("Weather", {
			Title = "Weather",
			Values = X.WEATHER,
			Default = "Off",
			Callback = function(value)
				weather("weather", value)
			end,
		})
		effectsCard:AddDropdown("WeatherArea", {
			Title = "Weather area",
			Values = { "Inside UI", "Whole screen" },
			Default = "Inside UI",
			Callback = function(value)
				weather("weatherArea", value)
			end,
		})
		toggle("WeatherMinimized", "Weather when minimized", false, function(value)
			effects.weatherMinimized = value
		end, "Keeps whole-screen weather falling while the menu is hidden", effectsCard)
		for _, spec in ipairs({
			{ "WeatherAmount", "Weather amount", "weatherAmount" },
			{ "WeatherSize", "Weather size", "weatherSize" },
		}) do
			local last
			effectsCard:AddSlider(spec[1], {
				Title = spec[2],
				Min = 25,
				Max = 250,
				Default = 100,
				Suffix = "%",
				Callback = function(value)
					if value ~= last then
						last = value
						weather(spec[3], value / 100)
					end
				end,
			})
		end
		toggle("DraggableCards", "Draggable cards", true, function(value)
			window.draggableCards = value
		end, "Drag a card by its header to move it")
		toggle("CollapseSidebar", "Collapse sidebar", false, function(value)
			window:SetSidebarCollapsed(value)
		end)
		local reduced, saver = false, false
		local function motion()
			X.setInstant(reduced or saver)
		end
		toggle("ExorionReduceMotion", "Reduce UI motion", false, function(value)
			reduced = value
			motion()
		end, nil, privacy)
		toggle("ExorionPerformance", "Performance saver", false, function(value)
			saver = value
			window.saver, effects.saver, window.dashboard.saver = value, value, value
			effects.refreshBlur()
			motion()
		end, "No motion, weather, blur or model previews, and slower refreshing", privacy)
		toggle("ExorionStreamer", "Streamer mode", false, function(value)
			window:SetStreamer(value)
		end, "Hides your name, avatar, Job ID and webhook address", privacy)
		toggle("ExorionHideOverlays", "Hide dashboard and Island in menu", true, function(value)
			window.hideOverlays = value
			if window.ready then
				window:RefreshOverlays()
			end
		end, "They come back when you close the menu", privacy)
		toggle("ExorionHideUnused", "Hide unused settings", true, function(value)
			window.hideUnused = value
			window:RefreshShown()
		end, "A setting shows only while the switch or mode it belongs to is on")
		toggle("ExorionMarkChanged", "Mark changed settings", true, function(value)
			window.markChanged = value
			window:RefreshMarks()
		end, "A dot beside every setting you changed. Right-click it (or hold it on a phone) to reset")
		button(menu, "Reset card layout", function()
			for _, other in ipairs(window.tabs) do
				other:ResetLayout()
				other:_arrange()
			end
			configs.dirty()
		end)
		localOnly(toggle("AutoScale", "Auto scale to screen", true, function(value)
			window.autoScale = value
			window:Fit()
		end))
		local pending
		localOnly(menu:AddSlider("UIScale", {
			Title = "UI scale",
			Min = 0.6,
			Max = 1.6,
			Default = 1,
			Rounding = 2,
			Suffix = "x",
			Callback = function(value)
				-- applied when the drag ends, so the slider does not move under the pointer
				pending = value
				task.spawn(function()
					while
						pending == value and X.Input:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
					do
						task.wait(0.05)
					end
					if pending == value and not library.Unloaded and window.userScale ~= value then
						window:SetScale(value)
					end
				end)
			end,
		}))
		menu:AddDropdown("Font", {
			Title = "Font",
			Values = X.FONT_NAMES,
			Default = "Roboto",
			Callback = X.setFont,
		})
		localOnly(overlays:AddToggle("KeybindList", {
			Title = "Keybind list",
			Description = "A small list over the game of every bound key. Drag it by its title.",
			Default = false,
			Callback = function(value)
				window.keyList:SetEnabled(value)
			end,
		}))
		-- there used to be several pets to pick by name: any of them is the robot now
		local function petOn(value)
			if type(value) == "string" then
				return value ~= "None"
			end
			return value
		end
		fun:AddToggle("ExorionPet", {
			Title = "Robot pet",
			Description = "Sits on the menu, or beside the island. Sleeps while nothing runs, cheers at good news.",
			Default = petOn(options.Pet) == true,
			Callback = window.pet.Set,
		}).Upgrade =
			petOn
		localOnly(overlays:AddToggle("CommandBar", {
			Title = "Command bar",
			Description = "Ctrl+K opens it anywhere. Type a setting and press Enter.",
			Default = true,
			Callback = function(value)
				window.commands.enabled = value
			end,
		}))
		localOnly(fun:AddToggle("UISounds", {
			Title = "UI sounds",
			Description = "Clicks on buttons and switches, ticks on tabs and sliders.",
			Default = true,
			Callback = function(value)
				window.sounds.enabled = value
			end,
		}))
		localOnly(fun:AddSlider("UISoundVolume", {
			Title = "Sound volume",
			Min = 0,
			Max = 100,
			Default = 50,
			Suffix = "%",
			Callback = function(value)
				window.sounds.volume = value / 100
			end,
		}))
		localOnly(fun:AddToggle("ExorionPetSounds", {
			Title = "Pet sounds",
			Description = "It says hello, cheers when a feature starts, and dozes off",
			Default = true,
			Callback = function(value)
				window.sounds.pets = value
			end,
		}))
		localOnly(fun:AddDropdown("ExorionSoundStyle", {
			Title = "Sound style",
			Values = X.SOUND_SETS,
			Default = "Soft",
			Callback = function(value)
				window.sounds.use(value)
				-- let the new set be heard once it has arrived
				if window.ready then
					task.delay(0.4, X.playSound, window, "on")
				end
			end,
		}))
		menu:AddDropdown("TitleFont", {
			Title = "Title font",
			Description = "Window name, card titles and banner titles.",
			Values = X.DISPLAY_FONT_NAMES,
			Default = "Same as text",
			Searchable = true,
			Callback = X.setDisplayFont,
		})
		button(menu, "Unload", function()
			library:Destroy()
		end, true)

		-- Priority only changes the order; the host decides what's ready to run.
		local priority = options.TaskPriority
		if priority and type(priority.Tasks) == "table" and #priority.Tasks > 0 then
			local section = tab:AddSection({ Title = "Priority", Icon = "layers", Column = 1 })
			window.PrioritySection = section
			X.priorityEditor(window, section, priority)
		end

		-- ============ Dashboard ============
		local board = tab:AddSection({ Title = "Dashboard", Icon = "gauge", Column = 1 })
		local statusText = {
			live = "Live",
			waiting = "Waiting. Start a feature that sends dashboard data.",
			unavailable = "Unavailable. See the error log in Quick access.",
		}
		local feed = board:AddParagraph({ Title = "Data feed", Content = statusText[dashboard.State] })
		dashboard.onStateChanged = function(state)
			feed:SetValue(statusText[state])
		end
		board:AddToggle("FarmDashboard", {
			Title = "Show dashboard",
			Default = true,
			Callback = function(value)
				dashboard:SetEnabled(value)
			end,
		})
		board:AddToggle("ExorionDashboardIdle", {
			Title = "Keep dashboard visible while idle",
			Description = "Show a waiting message instead of hiding the dashboard",
			Callback = function(value)
				dashboard:SetShowIdle(value)
			end,
		})
		board:AddToggle("ExorionIsland", {
			Title = "Exorion Island",
			Description = "A pill at the top that shows what is running",
			Default = true,
			Callback = function(value)
				window.island:SetEnabled(value)
			end,
		})
		board:AddDropdown("ExorionIslandShows", {
			Title = "Island shows",
			Description = "The boxes of live numbers in the open island",
			Values = X.islandTileNames,
			Multi = true,
			Default = X.islandTileDefault,
			Callback = function(value)
				window.island:SetTiles(value)
			end,
		})
		button(board, "Reset positions", function()
			dashboard:ResetPosition()
		end)
		button(board, "Reset dashboard size", function()
			dashboard:ResetSize()
		end)
		X.dashboardEditor(board, dashboard)

		-- ============ Theme ============
		local theme = tab:AddSection({ Title = "Theme", Icon = "palette", Column = 2 })
		local themePages = X.cardTabs(theme, { "Theme", "Glass", "Background", "Custom" })
		local looks, glassPage = themePages.Pages[1], themePages.Pages[2]
		local backdrop, custom = themePages.Pages[3], themePages.Pages[4]
		local preset
		local pickers = {}
		local function resolveThemeName(name)
			return name == "Light" and "White" or name
		end
		-- The Exorion theme is gone. Whoever saved it gets the default theme, and so does each of its
		-- colours: they were saved one by one. A colour picked by hand stays.
		local RETIRED = {
			Background = "080b10",
			Panel = "0d1219",
			Element = "151c26",
			Hover = "1e2734",
			Outline = "293544",
			Accent = "4c9bf0",
			Accent2 = "1f5f99",
			Text = "eaf0f8",
			DimText = "8592a6",
			Risky = "ff6450",
		}
		local hadRetired = false
		local function upgradeTheme(name)
			hadRetired = name == "Exorion" and configs.themes[name] == nil
			return hadRetired and X.DEFAULT_THEME or name
		end
		local function upgradeColour(slot, value)
			if hadRetired and tostring(value):lower():gsub("#", "") == RETIRED[slot] then
				return "#" .. X.PRESETS[X.DEFAULT_THEME][slot]:ToHex()
			end
			return value
		end
		local function presetColours(name)
			name = resolveThemeName(name)
			if X.PRESETS[name] then
				return X.PRESETS[name]
			end
			local own = configs.themes[name]
			if type(own) ~= "table" then
				return nil
			end
			local result = table.clone(X.PRESETS[X.DEFAULT_THEME])
			for _, slot in ipairs(X.SLOTS) do
				local ok, colour = pcall(Color3.fromHex, own[slot])
				if ok then
					result[slot] = colour
				end
			end
			return result
		end
		local function applyPreset(name)
			name = resolveThemeName(name)
			local colours = presetColours(name)
			if not colours then
				return
			end
			X.colors = table.clone(colours)
			X.logoTheme = name
			for slot, picker in pairs(pickers) do
				picker:SetValue(colours[slot], true)
			end
			X.repaint()
		end
		local function themeNames()
			local names = table.clone(X.PRESET_NAMES)
			local own = {}
			for name in pairs(configs.themes) do
				table.insert(own, name)
			end
			table.sort(own)
			table.move(own, 1, #own, #names + 1, names)
			return names
		end
		local initial = options.Theme and X.PRESETS[options.Theme] and options.Theme or X.DEFAULT_THEME
		-- a new theme replaces colours the user edited by hand, so that comes with a way back
		local active = initial
		local function sameColours(one, other)
			for _, slot in ipairs(X.SLOTS) do
				if one[slot]:ToHex() ~= other[slot]:ToHex() then
					return false
				end
			end
			return true
		end
		local function pickTheme(name)
			local from, old, base = active, X.colors, presetColours(active)
			applyPreset(name)
			active = name
			if
				window.ready
				and not configs.applying
				and base
				and not sameColours(old, base)
				and not sameColours(old, X.colors)
			then
				window:OfferUndo("Your own colours were replaced by " .. name .. ".", function()
					preset:SetValue(from)
					for slot, picker in pairs(pickers) do
						picker:SetValue(old[slot])
					end
				end)
			end
		end
		-- one pick sets glass, glow, border and corners together
		local STYLES = {
			Clean = {
				LiquidGlass = false,
				WindowGlow = false,
				CardGlow = false,
				AccentGradient = false,
				ExorionBorder = "None",
				ExorionCorners = "Soft",
			},
			Glass = {
				LiquidGlass = true,
				WindowGlow = true,
				CardGlow = false,
				AccentGradient = false,
				ExorionBorder = "Frost",
				ExorionCorners = "Round",
			},
			Neon = {
				LiquidGlass = false,
				WindowGlow = true,
				CardGlow = true,
				AccentGradient = true,
				ExorionBorder = "Alive",
				ExorionCorners = "Soft",
			},
			Sharp = {
				LiquidGlass = false,
				WindowGlow = false,
				CardGlow = false,
				AccentGradient = false,
				ExorionBorder = "None",
				ExorionCorners = "Sharp",
			},
		}
		looks:AddDropdown("ExorionStyle", {
			Title = "Style",
			Description = "Sets glass, glow, border and corners in one go. Change any of them after.",
			Values = { "Clean", "Glass", "Neon", "Sharp" },
			AllowNull = true,
			Save = false,
			Callback = function(name)
				local style = STYLES[name]
				if not style or not window.ready or configs.applying then
					return
				end
				local before = {}
				for id, value in pairs(style) do
					local option = library.Options[id]
					if option then
						before[id] = option.Value
						option:SetValue(value)
					end
				end
				window:OfferUndo("Style changed to " .. name .. ".", function()
					for id, value in pairs(before) do
						library.Options[id]:SetValue(value)
					end
				end)
			end,
		})
		preset = looks:AddDropdown("ThemeColor", {
			Title = "Active theme",
			Values = themeNames(),
			Default = initial,
			Searchable = true,
			Callback = pickTheme,
		})
		preset.Upgrade = upgradeTheme
		local swatches = looks:AddPanel(24)
		X.list(swatches, 4, { FillDirection = Enum.FillDirection.Horizontal })
		for _, slot in ipairs({ "Background", "Panel", "Element", "Accent", "Accent2", "Text" }) do
			local swatch = X.round(
				X.make("Frame", {
					Size = UDim2.new(1 / 6, -4, 1, 0),
					Theme = { BackgroundColor3 = slot },
				}, swatches),
				5
			)
			X.stroke(swatch, "Outline")
		end
		configs.onThemes = function()
			preset:SetValues(themeNames())
		end
		local look = { glass = false, cards = false, card = 100, window = 100 }
		local function cards()
			local transparency = (100 - look.card) / 100
			X.setCardAppearance(
				window,
				look.glass and X.GLASS.card + transparency or transparency,
				look.cards
			)
		end
		local function surface()
			effects.setGlass(look.glass, (100 - look.window) / 100)
		end
		localOnly(glassPage:AddToggle("LiquidGlass", {
			Title = "Liquid Glass",
			Description = "See-through panels in the theme's own colour, with a soft lit edge.",
			Default = false,
			Callback = function(value)
				look.glass = value
				surface()
				cards()
			end,
		}))
		localOnly(glassPage:AddToggle("LiquidGlassBlur", {
			Title = "Glass blur",
			Description = "Blurs the game view while the window is open and Liquid Glass is on.",
			Default = true,
			Callback = function(value)
				effects.glassBlur = value
				effects.refreshBlur()
			end,
		}))
		localOnly(glassPage:AddSlider("LiquidGlassBlurStrength", {
			Title = "Blur strength",
			Min = 4,
			Max = 40,
			Default = 18,
			Callback = function(value)
				effects.blurStrength = value
				effects.refreshBlur()
			end,
		}))
		X.showWhen("LiquidGlassBlur", "LiquidGlass")
		X.showWhen("LiquidGlassBlurStrength", { LiquidGlass = true, LiquidGlassBlur = true })
		looks:AddDropdown("ExorionBorder", {
			Title = "Border",
			Description = "The edge of the menu, the island, the dashboard and pulled-out cards. Alive glows while a feature runs.",
			Values = X.BORDERS,
			Default = table.find(X.BORDERS, options.Border) and options.Border or "None",
			Callback = window.borders.Set,
		})
		looks:AddDropdown("ExorionCorners", {
			Title = "Corners",
			Values = X.CORNER_STYLES,
			Default = "Soft",
			Callback = function(value)
				X.setCorners(window.gui, value)
			end,
		})
		looks:AddToggle("WindowGlow", {
			Title = "Window glow",
			Default = false,
			Callback = function(value)
				window.windowGlow = value
				window.glow.ImageColor3 = value and X.colors.Accent or Color3.new(0, 0, 0)
			end,
		})
		looks:AddToggle("CardGlow", {
			Title = "Element glow",
			Description = "Soft accent glow on switched-on toggles, sliders and the island's loading ring.",
			Callback = function(value)
				look.cards = value
				cards()
			end,
		})
		glassPage:AddSlider("CardOpacity", {
			Title = "Card opacity",
			Min = 65,
			Max = 100,
			Default = 100,
			Suffix = "%",
			Callback = function(value)
				look.card = value
				cards()
			end,
		})
		glassPage:AddSlider("WindowOpacity", {
			Title = "Window opacity",
			Min = 70,
			Max = 100,
			Default = 100,
			Suffix = "%",
			Callback = function(value)
				look.window = value
				surface()
			end,
		})
		looks:AddDivider("gradient")
		local function gradient(key, value)
			effects[key] = value
			effects.refreshGradients()
		end
		looks:AddToggle("AccentGradient", {
			Title = "Accent gradient",
			Callback = function(value)
				gradient("accentGradient", value)
			end,
		})
		looks:AddSlider("GradientAngle", {
			Title = "Gradient angle",
			Min = 0,
			Max = 360,
			Default = 45,
			Suffix = "°",
			Callback = function(value)
				gradient("angle", value)
			end,
		})
		local titles = { DimText = "Dim text", Accent2 = "Accent 2" }
		for _, slot in ipairs(X.SLOTS) do
			pickers[slot] = custom:AddColorpicker("Color_" .. slot, {
				Title = titles[slot] or slot,
				Default = X.colors[slot],
				Callback = function(value)
					if X.colors[slot] ~= value then
						X.colors[slot] = value
						X.repaint()
					end
				end,
			})
			pickers[slot].Upgrade = function(value)
				return upgradeColour(slot, value)
			end
		end
		applyPreset(initial)

		backdrop:AddDivider("wallpaper")
		local wallpaper = localOnly(backdrop:AddInput("Wallpaper", {
			Title = "Wallpaper",
			Label = false,
			Placeholder = "image url or rbxassetid://...",
			Callback = function(value)
				task.spawn(function()
					local ok, problem = effects.setWallpaper(value)
					if not ok then
						notify(problem)
					end
				end)
			end,
		}))
		backdrop:AddSlider("WallpaperDim", {
			Title = "Wallpaper dim",
			Min = 0,
			Max = 1,
			Rounding = 2,
			Default = 0.7,
			Callback = effects.setWallpaperDim,
		})
		pair(
			backdrop,
			"Apply wallpaper",
			function()
				wallpaper.Callback(wallpaper.Value)
			end,
			"Clear",
			function()
				wallpaper:SetValue("")
			end
		)
		custom:AddDivider("icon")
		local function useIcon(value)
			task.spawn(function()
				local image, problem = X.resolveImage(value)
				if not image then
					notify(problem)
				else
					window:SetIcon(image ~= "" and image or nil)
				end
			end)
		end
		local icon = localOnly(custom:AddInput("WindowIcon", {
			Title = "Icon",
			Label = false,
			Placeholder = "image url or rbxassetid://...",
			Callback = useIcon,
		}))
		pair(
			custom,
			"Apply icon",
			function()
				useIcon(icon.Value)
			end,
			"Reset icon",
			function()
				icon:SetValue("")
			end
		)
		custom:AddDivider("your themes")
		local themeName, themeCode = "", ""
		local function snapshot()
			local result = {}
			for _, slot in ipairs(X.SLOTS) do
				result[slot] = "#" .. X.colors[slot]:ToHex()
			end
			return result
		end
		local function store(name, colours)
			name = tostring(name):match("^%s*(.-)%s*$")
			assert(#name >= 1 and #name <= 32 and name:match("^[%w _-]+$"), "name the theme first")
			assert(not X.PRESETS[name], "that name belongs to a built-in preset")
			configs.themes[name] = colours
			configs.onThemes()
			preset:SetValue(name)
			configs.dirty()
		end
		custom:AddInput("ThemeName", {
			Title = "Theme name",
			Label = false,
			Placeholder = "theme name",
			Save = false,
			Callback = function(value)
				themeName = value
			end,
		})
		pair(
			custom,
			"Create theme",
			function()
				store(themeName, snapshot())
				notify("Theme saved.")
			end,
			"Delete theme",
			function()
				local name = preset.Value
				assert(configs.themes[name], "pick one of your own themes under Active theme")
				confirm("Delete theme", "Delete " .. name .. "?", function()
					configs.themes[name] = nil
					configs.onThemes()
					preset:SetValue(X.DEFAULT_THEME)
					configs.dirty()
				end)
			end
		)
		custom:AddParagraph({ Content = "Create saves the colours you see now." })
		button(custom, "Copy theme code", function()
			share(X.HttpService:JSONEncode({ Exorion = "theme", Colors = snapshot() }))
		end)
		custom:AddInput("ThemeCode", {
			Title = "Theme code",
			Label = false,
			Placeholder = "paste a theme code...",
			Save = false,
			Callback = function(value)
				themeCode = value
			end,
		})
		button(custom, "Import theme code", function()
			assert(#themeCode <= 4096, "that code is too long")
			local ok, document = pcall(function()
				return X.HttpService:JSONDecode(themeCode)
			end)
			assert(
				ok
					and type(document) == "table"
					and document.Exorion == "theme"
					and type(document.Colors) == "table",
				"that is not a theme code"
			)
			local colours = {}
			for _, slot in ipairs(X.SLOTS) do
				local value = document.Colors[slot]
				assert(
					type(value) == "string" and value:match("^#%x%x%x%x%x%x$"),
					"the code has a bad colour"
				)
				colours[slot] = value
			end
			store(themeName ~= "" and themeName or "Imported", colours)
			notify("Theme imported.")
		end)
		button(custom, "Reset theme", function()
			applyPreset(preset.Value)
			configs.dirty()
		end)
		-- a setting shows only while the thing it belongs to is on
		local Options = library.Options
		local function weathered()
			return Options.Weather.Value ~= "Off"
		end
		X.showWhen({ "WeatherArea", "WeatherAmount", "WeatherSize" }, weathered)
		X.showWhen("WeatherMinimized", function()
			return weathered() and Options.WeatherArea.Value == "Whole screen"
		end)
		X.showWhen("WatermarkPosition", "Watermark")
		X.showWhen({ "UISoundVolume", "ExorionSoundStyle" }, "UISounds")
		X.showWhen("ExorionPetSounds", function()
			return Options.UISounds.Value and Options.ExorionPet.Value ~= "None"
		end)
		X.showWhen("ExorionIslandShows", "ExorionIsland")
		X.showWhen("GradientAngle", "AccentGradient")
		X.showWhen("WallpaperDim", function()
			return Options.Wallpaper.Value ~= ""
		end)
		-- marks the interface's own controls (see HostSavesSettings)
		for index = before + 1, #library.order do
			library.Options[library.order[index]].Interface = true
		end
		return tab
	end
end
