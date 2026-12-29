-- The built-in Settings tab: Configs, Theme and Menu. Names say what a setting does, in plain words.
do
	function X.settings(library, window, options)
		local configs = window.configs
		local effects = window.effects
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
				("Loaded now: %s\nOn start: %s%s"):format(
					configs.loaded or "none",
					choice.Config
						or (
							choice.LoadLast and ("the last one used (" .. (choice.Last or "none") .. ")")
							or "none"
						),
					choice.Config and choice.Start and ", and starts its features" or ""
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
		files:AddDivider("on start")
		local starts
		pair(
			files,
			"Load on start",
			function()
				configs.setAutoload(typed, starts.Value)
				refresh()
				notify(typed .. " will load on start.")
			end,
			"Do not load",
			function()
				configs.setAutoload(nil)
				refresh()
			end
		)
		status = files:AddParagraph({ Content = "Loaded now: none" })

		local choice = configs.startup()
		files:AddDropdown("AutoloadMode", {
			Title = "Load on start for",
			Values = { "Global", "Per account" },
			Display = function(value)
				return value == "Per account" and "Only this account" or "Every account"
			end,
			Default = choice.Mode,
			Save = false,
			Callback = function(value)
				guard("Load on start", function()
					configs.writeStartup({ Mode = value })
					refresh()
				end)()
			end,
		})
		starts = files:AddToggle("DefaultStarts", {
			Title = "Also start its features",
			Description = "Off: only the settings load",
			Default = choice.Start,
			Save = false,
			Callback = function(value)
				if window.ready then
					guard("Load on start", function()
						configs.writeStartup({ Start = value })
						refresh()
					end)()
				end
			end,
		})
		files:AddToggle("LoadLast", {
			Title = "Load the last one used",
			Description = "When no config is picked to load on start",
			Default = choice.LoadLast,
			Save = false,
			Callback = function(value)
				if window.ready then
					guard("Load on start", function()
						configs.writeStartup({ LoadLast = value })
						refresh()
					end)()
				end
			end,
		})
		local autosave = files:AddToggle("AutosaveConfig", {
			Title = "Save changes by itself",
			Description = "Into the config that is loaded now",
			Default = false,
			Callback = function(value)
				configs.autosave = value
			end,
		})
		autosave.Local = true
		-- files added by hand show up when the tab is opened
		window.scope:Connect(tab.button.Activated, function()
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

		-- ============ Theme ============
		local theme = tab:AddSection({ Title = "Theme", Icon = "palette", Column = 2 })
		local themePages = X.cardTabs(theme, { "Look", "Glass", "Effects", "Colors" })
		local looks, glassPage = themePages.Pages[1], themePages.Pages[2]
		local backdrop, custom = themePages.Pages[3], themePages.Pages[4]

		-- ============ Menu ============
		local menuCard = tab:AddSection({ Title = "Menu", Icon = "sliders", Column = 2 })
		local menuPages = X.cardTabs(menuCard, { "General", "Window", "On screen", "Sound" })
		local menu, frame = menuPages.Pages[1], menuPages.Pages[2]
		local overlays, fun = menuPages.Pages[3], menuPages.Pages[4]
		local function localOnly(control)
			control.Local = true
			return control
		end
		localOnly(menu:AddKeybind("MenuKey", {
			Title = "Menu key",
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
			Title = "Stop everything",
			Description = "Switches every running feature off at once",
			Default = "None",
			Pressed = function()
				library:PauseAll()
				notify("Everything is stopped.")
			end,
		}))
		localOnly(
			toggle(
				"AutoHide",
				"Start hidden",
				false,
				function() end,
				"The menu stays closed until you press its key"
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
		toggle("MobileButton", "Round menu button", true, function(value)
			window:SetMobileButton(value)
		end, "Opens the menu again while it is hidden", overlays)
		toggle("CustomCursor", "Custom cursor", false, function(value)
			effects.cursor = value
		end, nil, frame)
		toggle("DimBackground", "Dim background", false, function(value)
			effects.dim = value
		end, "Darkens the game behind the menu", backdrop)
		local function weather(key, value)
			effects[key] = value
			effects.buildWeather()
		end
		backdrop:AddDropdown("Weather", {
			Title = "Weather",
			Values = X.WEATHER,
			Default = "Off",
			Callback = function(value)
				weather("weather", value)
			end,
		})
		backdrop:AddDropdown("WeatherArea", {
			Title = "Where it falls",
			Values = { "Inside UI", "Whole screen" },
			Display = function(value)
				return value == "Inside UI" and "Inside the menu" or value
			end,
			Default = "Inside UI",
			Callback = function(value)
				weather("weatherArea", value)
			end,
		})
		toggle("WeatherMinimized", "Weather while closed", false, function(value)
			effects.weatherMinimized = value
		end, "Keeps falling over the screen while the menu is closed", backdrop)
		for _, spec in ipairs({
			{ "WeatherAmount", "Weather amount", "weatherAmount" },
			{ "WeatherSize", "Weather size", "weatherSize" },
		}) do
			local last
			backdrop:AddSlider(spec[1], {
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
		end, "Drag a card by its title to move it", frame)
		toggle("CollapseSidebar", "Small sidebar", false, function(value)
			window:SetSidebarCollapsed(value)
		end, "Shows only the icons", frame)
		local reduced, saver = false, false
		local function motion()
			X.setInstant(reduced or saver)
		end
		toggle("ExorionReduceMotion", "Less motion", false, function(value)
			reduced = value
			motion()
		end)
		toggle("ExorionPerformance", "Performance saver", false, function(value)
			saver = value
			window.saver, effects.saver, window.dashboard.saver = value, value, value
			effects.refreshBlur()
			motion()
		end, "No motion, weather, blur or model previews, and slower refreshing")
		toggle("ExorionStreamer", "Streamer mode", false, function(value)
			window:SetStreamer(value)
		end, "Hides your name, avatar, Job ID and webhook address")
		toggle("ExorionHideUnused", "Hide unused settings", true, function(value)
			window.hideUnused = value
			window:RefreshShown()
		end, "A setting shows only while the switch or mode it belongs to is on")
		toggle("ExorionMarkChanged", "Mark changed settings", true, function(value)
			window.markChanged = value
			window:RefreshMarks()
		end, "A dot beside every setting you changed. Right-click it (or hold it on a phone) to reset")
		button(frame, "Reset card layout", function()
			for _, other in ipairs(window.tabs) do
				other:ResetLayout()
				other:_arrange()
			end
			configs.dirty()
		end)
		localOnly(toggle("AutoScale", "Size to fit the screen", true, function(value)
			window.autoScale = value
			window:Fit()
		end, nil, frame))
		local pending
		localOnly(frame:AddSlider("UIScale", {
			Title = "Menu size",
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
		frame:AddDropdown("Font", {
			Title = "Font",
			Values = X.FONT_NAMES,
			Default = "Roboto",
			Callback = X.setFont,
		})
		-- what they show is up to the panel; the player only switches them on or off
		toggle("FarmDashboard", "Show dashboard", true, function(value)
			window.dashboard:SetEnabled(value)
		end, "The window with live numbers, while a feature runs", overlays)
		toggle("ExorionIsland", "Show island", true, function(value)
			window.island:SetEnabled(value)
		end, "The pill at the top that shows what is running", overlays)
		toggle("ExorionHideOverlays", "Hide them while the menu is open", true, function(value)
			window.hideOverlays = value
			if window.ready then
				window:RefreshOverlays()
			end
		end, "The dashboard and the island come back when you close it", overlays)
		localOnly(overlays:AddToggle("KeybindList", {
			Title = "Keybind list",
			Description = "A small list over the game of every bound key. Drag it by its title.",
			Default = false,
			Callback = function(value)
				window.keyList:SetEnabled(value)
			end,
		}))
		localOnly(overlays:AddToggle("CommandBar", {
			Title = "Quick search",
			Description = "Ctrl+K opens it anywhere. Type a setting and press Enter.",
			Default = true,
			Callback = function(value)
				window.commands.enabled = value
			end,
		}))
		-- there used to be several pets to pick by name: any of them is the robot now
		local function petOn(value)
			if type(value) == "string" then
				return value ~= "None"
			end
			return value
		end
		overlays:AddToggle("ExorionPet", {
			Title = "Robot pet",
			Description = "Sits on the menu, or beside the island. Sleeps while nothing runs, cheers at good news.",
			Default = petOn(options.Pet) == true,
			Callback = window.pet.Set,
		}).Upgrade =
			petOn
		localOnly(fun:AddToggle("UISounds", {
			Title = "Menu sounds",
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
			Title = "Robot sounds",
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
		frame:AddDropdown("TitleFont", {
			Title = "Title font",
			Description = "Window name, card titles and banner titles.",
			Values = X.DISPLAY_FONT_NAMES,
			Default = "Same as text",
			Searchable = true,
			Callback = X.setDisplayFont,
		})
		button(menu, "Close the panel", function()
			library:Destroy()
		end, true)

		-- Priority only changes the order; the host decides what's ready to run.
		local priority = options.TaskPriority
		if priority and type(priority.Tasks) == "table" and #priority.Tasks > 0 then
			local section = tab:AddSection({ Title = "Priority", Icon = "layers", Column = 1 })
			window.PrioritySection = section
			X.priorityEditor(window, section, priority)
		end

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
		local initialTheme = options.Theme and X.PRESETS[options.Theme] and options.Theme or X.DEFAULT_THEME
		-- 2.27 moved the layers of every preset further apart. A saved colour that is still the old
		-- preset's own becomes the new one, for the same reason.
		local hadRetired, flat = false, X.FLAT_PRESETS[initialTheme]
		local function upgradeTheme(name)
			local own = configs.themes[name] ~= nil
			hadRetired = name == "Exorion" and not own
			flat = not own and X.FLAT_PRESETS[resolveThemeName(name)] or nil
			return hadRetired and X.DEFAULT_THEME or name
		end
		local function upgradeColour(slot, value)
			local hex = tostring(value):lower():gsub("#", "")
			if hadRetired and hex == RETIRED[slot] then
				return "#" .. X.PRESETS[X.DEFAULT_THEME][slot]:ToHex()
			elseif flat and hex == flat[slot]:ToHex():lower() then
				for name, colours in pairs(X.FLAT_PRESETS) do
					if colours == flat then
						return "#" .. X.PRESETS[name][slot]:ToHex()
					end
				end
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
		local initial = initialTheme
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
				WindowOpacity = 100,
				CardOpacity = 100,
			},
			Glass = {
				LiquidGlass = true,
				WindowGlow = true,
				CardGlow = false,
				AccentGradient = false,
				ExorionBorder = "Frost",
				ExorionCorners = "Round",
				WindowOpacity = 85,
				CardOpacity = 100,
			},
			Neon = {
				LiquidGlass = false,
				WindowGlow = true,
				CardGlow = true,
				AccentGradient = true,
				ExorionBorder = "Alive",
				ExorionCorners = "Soft",
				WindowOpacity = 100,
				CardOpacity = 100,
			},
			Sharp = {
				LiquidGlass = false,
				WindowGlow = false,
				CardGlow = false,
				AccentGradient = false,
				ExorionBorder = "None",
				ExorionCorners = "Sharp",
				WindowOpacity = 100,
				CardOpacity = 100,
			},
		}
		preset = looks:AddDropdown("ThemeColor", {
			Title = "Theme",
			Values = themeNames(),
			Default = initial,
			Searchable = true,
			Callback = pickTheme,
		})
		preset.Upgrade = upgradeTheme
		X.pickTiles(looks, preset, {
			Columns = 4,
			Height = 48,
			Draw = function(tile, name)
				X.drawTheme(tile, name, presetColours(name) or X.PRESETS[X.DEFAULT_THEME])
			end,
		})
		local style = looks:AddDropdown("ExorionStyle", {
			Title = "Style",
			Description = "Sets glass, glow, border and corners in one go. Change any of them after.",
			Values = { "Clean", "Glass", "Neon", "Sharp" },
			AllowNull = true,
			Save = false,
			Callback = function(name)
				local wanted = STYLES[name]
				if not wanted or not window.ready or configs.applying then
					return
				end
				local before = {}
				for id, value in pairs(wanted) do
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
		local styleTiles =
			X.pickTiles(looks, style, { Title = "Style", Columns = 4, Height = 54, Draw = X.drawStyle })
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
			Description = "See-through panels in the colors of your theme",
			Default = false,
			Callback = function(value)
				look.glass = value
				surface()
				cards()
			end,
		}))
		glassPage:AddSlider("WindowOpacity", {
			Title = "Window opacity",
			Description = "Lower shows more of the game",
			Min = 70,
			Max = 100,
			Default = 100,
			Suffix = "%",
			Callback = function(value)
				look.window = value
				surface()
			end,
		})
		glassPage:AddSlider("CardOpacity", {
			Title = "Card opacity",
			Description = "Lower shows more of what is behind the cards",
			Min = 65,
			Max = 100,
			Default = 100,
			Suffix = "%",
			Callback = function(value)
				look.card = value
				cards()
			end,
		})
		localOnly(glassPage:AddToggle("LiquidGlassBlur", {
			Title = "Blur the game",
			Description = "While the menu is open",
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
		local function named(tile, name)
			X.pickName(tile, name, true)
		end
		local corners = looks:AddDropdown("ExorionCorners", {
			Title = "Corners",
			Values = X.CORNER_STYLES,
			Default = "Soft",
			Callback = function(value)
				X.setCorners(window.gui, value)
			end,
		})
		X.pickTiles(looks, corners, { Title = "Corners", Columns = 3, Height = 30, Draw = named })
		local border = looks:AddDropdown("ExorionBorder", {
			Title = "Border",
			Description = "The edge of the menu, the island, the dashboard and pulled-out cards. Alive glows while a feature runs.",
			Values = X.BORDERS,
			Default = table.find(X.BORDERS, options.Border) and options.Border or "None",
			Callback = window.borders.Set,
		})
		X.pickTiles(looks, border, { Title = "Border", Columns = 4, Height = 30, Draw = named })
		backdrop:AddDivider("glow")
		backdrop:AddToggle("WindowGlow", {
			Title = "Window glow",
			Default = false,
			Callback = function(value)
				window.windowGlow = value
				window.glow.ImageColor3 = value and X.colors.Accent or Color3.new(0, 0, 0)
			end,
		})
		backdrop:AddToggle("CardGlow", {
			Title = "Glow on switches",
			Description = "Soft accent glow on switched-on toggles, sliders and the island's loading ring.",
			Callback = function(value)
				look.cards = value
				cards()
			end,
		})
		local function gradient(key, value)
			effects[key] = value
			effects.refreshGradients()
		end
		backdrop:AddToggle("AccentGradient", {
			Title = "Two-color fade",
			Callback = function(value)
				gradient("accentGradient", value)
			end,
		})
		backdrop:AddSlider("GradientAngle", {
			Title = "Fade angle",
			Min = 0,
			Max = 360,
			Default = 45,
			Suffix = "°",
			Callback = function(value)
				gradient("angle", value)
			end,
		})
		local titles = {
			Background = "Page",
			Panel = "Cards",
			Element = "Buttons",
			Hover = "Buttons under the mouse",
			Outline = "Lines",
			Accent = "Main color",
			Accent2 = "Second color",
			Text = "Text",
			DimText = "Small text",
			Risky = "Warnings",
		}
		-- the ones people change most come first
		for _, slot in ipairs({
			"Accent",
			"Accent2",
			"Background",
			"Panel",
			"Element",
			"Hover",
			"Outline",
			"Text",
			"DimText",
			"Risky",
		}) do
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
			Title = "Darken wallpaper",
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
		button(custom, "Reset colors", function()
			applyPreset(preset.Value)
			configs.dirty()
		end)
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
				assert(configs.themes[name], "pick one of your own themes under Look > Theme")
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
		custom:AddDivider("logo")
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
		-- the style whose settings are all in place is the marked one, or none
		local function readStyle()
			local found
			for name, wanted in pairs(STYLES) do
				local same = true
				for id, value in pairs(wanted) do
					same = same and library.Options[id].Value == value
				end
				found = same and name or found
			end
			style:SetValue(found, true)
			styleTiles.Mark()
		end
		for id in pairs(STYLES.Clean) do
			library.Options[id]:OnChanged(readStyle)
		end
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
			return Options.UISounds.Value and Options.ExorionPet.Value
		end)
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
