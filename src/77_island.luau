-- Exorion Island: a pill at the top of the screen that shows what is running.
-- Press it to open the running actions; it reads the same feed as the dashboard.
do
	local PILL, MIN_WIDTH, MAX_WIDTH, OPEN_WIDTH, MAX_ROWS = 42, 130, 300, 320, 5
	-- left edge of the title (after the round logo), right edge (the chevron), and the time chip
	local LEFT, RIGHT, CHIP_PAD = 46, 30, 14
	local MAX_RECENT, SAMPLES = 3, 10
	-- how far a row slides in, how long it takes, and the wait between two rows
	local SLIDE, SLIDE_TIME, STAGGER = 28, 0.3, 0.06
	local WARN = Color3.fromRGB(235, 148, 28)
	local MINUTES = { 0, 15, 30, 60, 120 }

	-- the boxes the open island can show; Settings picks which (graph = draws recent history)
	local TILES = {
		{ key = "fps", name = "FPS", icon = "gauge", caption = "FPS", graph = true },
		{ key = "ping", name = "Ping", icon = "activity", caption = "PING ms", graph = true },
		{ key = "players", name = "Players", icon = "users", caption = "PLAYERS", graph = true },
		{ key = "age", name = "Server age", icon = "server", caption = "SERVER AGE" },
		{ key = "features", name = "Features on", icon = "power", caption = "FEATURES ON", graph = true },
		{ key = "memory", name = "Memory", icon = "layers", caption = "MEMORY MB", graph = true },
		{ key = "session", name = "Session time", icon = "play", caption = "SESSION" },
	}
	X.islandTileNames = {}
	for index, spec in ipairs(TILES) do
		X.islandTileNames[index] = spec.name
	end
	X.islandTileDefault = { "FPS", "Ping", "Players" }
	local function say(window, message)
		window:Notify({ Title = window.title, Content = message })
	end

	local function teleport(window, job)
		local ok, problem = pcall(function()
			game:GetService("TeleportService"):TeleportToPlaceInstance(game.PlaceId, job, X.player)
		end)
		if not ok then
			say(window, "Teleport failed: " .. tostring(problem))
		end
	end

	-- used when the panel brings no server hop of its own
	local function hop(window)
		say(window, "Looking for another server…")
		task.spawn(function()
			local ok, found = pcall(function()
				local address =
					"https://games.roblox.com/v1/games/%d/servers/Public?excludeFullGames=true&limit=100"
				-- selene: allow(incorrect_standard_library_use)
				local reply = X.HttpService:JSONDecode(game:HttpGet(address:format(game.PlaceId)))
				local open = {}
				for _, server in ipairs(reply.data) do
					if server.id ~= game.JobId and (server.playing or 0) < (server.maxPlayers or 0) then
						table.insert(open, server.id)
					end
				end
				return #open > 0 and open[math.random(#open)] or nil
			end)
			if window.scope.dead then
				return
			end
			if ok and found then
				teleport(window, found)
			else
				say(window, ok and "No other server with room." or "Could not read the server list.")
			end
		end)
	end

	-- green when healthy, amber when poor, red when bad
	local function pingSlot(ping)
		return (not ping or ping <= 120) and "Accent" or (ping <= 220 and "Warn" or "Risky")
	end
	local function frameSlot(fps)
		return (not fps or fps >= 50) and "Accent" or (fps >= 30 and "Warn" or "Risky")
	end

	function X.island(library, window)
		local scope = window.scope
		local dashboard = window.dashboard
		local D = X.dashboardData
		local self = { enabled = false, open = false }
		window.island = self

		local live, pillNow = false, PILL

		-- colours a property by theme slot (or amber), only when it actually changes
		local tones = setmetatable({}, { __mode = "k" })
		local function tone(object, property, slot)
			local current = tones[object] or {}
			tones[object] = current
			if current[property] == slot then
				return
			end
			current[property] = slot
			if slot == "Warn" then
				X.unbind(object, property)
				object[property] = WARN
			else
				X.bind(object, property, slot)
			end
		end

		local holder = X.round(
			X.make("Frame", {
				Name = "Island",
				Visible = false,
				Active = true,
				ClipsDescendants = true,
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 8),
				Size = UDim2.fromOffset(MIN_WIDTH, PILL),
				Theme = { BackgroundColor3 = "Background" },
			}, window.noticeLayer),
			PILL / 2
		)
		-- the border is a two-colour gradient that circles while something runs
		local edge, sheen = X.overlayEdge(holder, scope)
		window.effects.addGlass(holder, PILL / 2, 0.1)
		local scaler = X.make("UIScale", {}, holder)

		local function text(parent, properties)
			local base = {
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextSize = 12,
				Theme = { TextColor3 = "Text" },
			}
			for key, value in pairs(properties) do
				base[key] = value
			end
			return X.make("TextLabel", base, parent)
		end
		local function dotAt(parent, size, properties)
			local base = { Size = UDim2.fromOffset(size, size), Theme = { BackgroundColor3 = "Accent" } }
			for key, value in pairs(properties) do
				base[key] = value
			end
			return X.round(X.make("Frame", base, parent), size)
		end

		-- measures text outside the scaled pill, so the pill is only as wide as its words
		local function ruler(size, weight)
			local object = text(window.noticeLayer, {
				Name = "IslandRuler",
				TextSize = size,
				Weight = weight,
				TextTransparency = 1,
				TextTruncate = Enum.TextTruncate.None,
				Position = UDim2.fromOffset(0, -200),
				Size = UDim2.fromOffset(1000, 20),
			})
			return function(value)
				object.Text = value
				local bounds = object.TextBounds
				if bounds and bounds.X > 0 then
					return math.ceil(bounds.X)
				end
				return math.ceil((utf8.len(value) or #value) * size * 0.55)
			end
		end
		local titleWidth = ruler(13, Enum.FontWeight.Bold)
		local sideWidth = ruler(12, Enum.FontWeight.Medium)

		-- ---- the pill ----
		local head = X.make("TextButton", {
			Name = "IslandHeader",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, PILL),
		}, holder)
		local badge = X.round(
			X.make("Frame", {
				Name = "IslandBadge",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 7, 0.5, 0),
				Size = UDim2.fromOffset(30, 30),
				-- no disc or ring of its own: the logo already has a ring, and a second one
				-- behind it made the emblem look sunken
				BackgroundTransparency = 1,
			}, head),
			15
		)
		local logo = X.make("ImageLabel", {
			Name = "IslandLogo",
			BackgroundTransparency = 1,
			ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromScale(1, 1),
		}, badge)
		local fallback = text(badge, {
			Text = window.title:sub(1, 1):upper(),
			TextSize = 14,
			Weight = Enum.FontWeight.Bold,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.fromScale(1, 1),
			Theme = { TextColor3 = "Accent" },
		})
		window:BindLogo(logo, fallback)
		local title = text(head, {
			Name = "IslandTitle",
			Weight = Enum.FontWeight.Bold,
			TextSize = 13,
			Position = UDim2.fromOffset(LEFT, 0),
			Size = UDim2.new(1, -140, 1, 0),
		})
		-- an equaliser while something runs, a connection dot while idle
		local indicator = X.make("Frame", {
			Name = "IslandIndicator",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 0.5),
			Size = UDim2.fromOffset(13, 16),
		}, head)
		local bars = {}
		for index = 1, 3 do
			bars[index] = X.round(
				X.make("Frame", {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, (index - 1) * 5, 0.5, 0),
					Size = UDim2.fromOffset(3, 4),
					Theme = { BackgroundColor3 = "Accent" },
				}, indicator),
				2
			)
		end
		local signal = dotAt(indicator, 6, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
		})
		-- the time or ping sits in a small chip
		local side = X.round(
			text(head, {
				Name = "IslandSide",
				Weight = Enum.FontWeight.Medium,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextTruncate = Enum.TextTruncate.None,
				BackgroundTransparency = 0.6,
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -RIGHT, 0.5, 0),
				Size = UDim2.fromOffset(68, 24),
				Theme = { TextColor3 = "Text", BackgroundColor3 = "Element" },
			}),
			12
		)
		local chevron = X.icon(head, "chevron-down", 13, "DimText", {
			Name = "IslandChevron",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -15, 0.5, 0),
		})

		-- ---- the open island ----
		local body = X.make("ScrollingFrame", {
			Name = "IslandBody",
			Visible = false,
			ScrollingEnabled = false,
			Position = UDim2.fromOffset(0, PILL),
			Size = UDim2.new(1, 0, 1, -PILL),
			CanvasSize = UDim2.fromOffset(0, 0),
			ScrollBarThickness = 2,
			Theme = { ScrollBarImageColor3 = "Outline" },
		}, holder)
		X.list(body, 6, { HorizontalAlignment = Enum.HorizontalAlignment.Center })
		X.pad(body, 0, 2, 0, 0)
		local function block(name, order, height)
			return X.make("Frame", {
				Name = name,
				BackgroundTransparency = 1,
				LayoutOrder = order,
				Size = UDim2.new(1, -20, 0, height),
			}, body)
		end
		local function card(object, radius)
			X.round(object, radius or 10)
			object.BackgroundTransparency = 0
			X.bind(object, "BackgroundColor3", "Panel")
			return X.stroke(object, "Outline", 0.45)
		end

		-- what is happening right now
		local hero = block("IslandHero", 1, 56)
		X.round(hero, 12)
		hero.BackgroundTransparency = 0
		hero.BackgroundColor3 = Color3.new(1, 1, 1)
		local heroEdge = X.stroke(hero, "Outline", 0.45)
		local wash = X.make("UIGradient", { Rotation = 12 }, hero)
		local function paintHero()
			if window.effects.glassOn then
				wash.Color = ColorSequence.new(X.colors.Accent, X.colors.Text)
				hero.BackgroundTransparency = live and 0.86 or 0.92
			else
				local base = X.colors.Panel
				wash.Color = ColorSequence.new(base:Lerp(X.colors.Accent, live and 0.22 or 0.1), base)
				hero.BackgroundTransparency = 0
			end
		end
		window.effects.addGlassTile(hero, false, true)
		scope:Add(X.paint(paintHero))
		local halo = dotAt(hero, 36, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(28, 28),
			BackgroundTransparency = 1,
		})
		local emblem = X.round(
			X.make("Frame", {
				Position = UDim2.fromOffset(10, 10),
				Size = UDim2.fromOffset(36, 36),
				BackgroundTransparency = 0.82,
				Theme = { BackgroundColor3 = "Accent" },
			}, hero),
			18
		)
		local emblemIcon = X.icon(emblem, "power", 17, "Accent", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
		})
		local status = text(hero, {
			Name = "IslandStatus",
			Weight = Enum.FontWeight.Bold,
			TextSize = 14,
			Position = UDim2.fromOffset(56, 10),
			Size = UDim2.new(1, -66, 0, 18),
		})
		local clock = text(hero, {
			Name = "IslandClock",
			Weight = Enum.FontWeight.Bold,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -10, 0, 10),
			Size = UDim2.fromOffset(62, 18),
			Theme = { TextColor3 = "Accent" },
		})
		local subject = text(hero, {
			Name = "IslandSubject",
			TextSize = 11,
			Position = UDim2.fromOffset(56, 29),
			Size = UDim2.new(1, -66, 0, 15),
			Theme = { TextColor3 = "DimText" },
		})
		local progress = X.round(
			X.make("Frame", {
				Name = "IslandProgress",
				Visible = false,
				Position = UDim2.fromOffset(10, 53),
				Size = UDim2.new(1, -20, 0, 5),
				Theme = { BackgroundColor3 = "Element" },
			}, hero),
			3
		)
		local fill = X.round(
			X.make(
				"Frame",
				{ Size = UDim2.fromScale(0, 1), Theme = { BackgroundColor3 = "Accent" } },
				progress
			),
			3
		)

		-- the panel's own readings
		local stats = block("IslandStats", 2, 42)
		local slots = {}
		for index = 1, D.limits.hud do
			local tile = X.make("Frame", { Visible = false }, stats)
			card(tile)
			window.effects.addGlassTile(tile)
			slots[index] = {
				tile = tile,
				value = text(tile, {
					Weight = Enum.FontWeight.Bold,
					TextSize = 13,
					TextXAlignment = Enum.TextXAlignment.Center,
					Position = UDim2.fromOffset(4, 5),
					Size = UDim2.new(1, -8, 0, 17),
				}),
				name = text(tile, {
					TextSize = 10,
					TextXAlignment = Enum.TextXAlignment.Center,
					Position = UDim2.fromOffset(4, 23),
					Size = UDim2.new(1, -8, 0, 13),
					Theme = { TextColor3 = "DimText" },
				}),
			}
		end

		local sectionRow = block("IslandSection", 4, 14)
		local section = text(sectionRow, {
			Weight = Enum.FontWeight.Bold,
			TextSize = 10,
			Position = UDim2.fromOffset(4, 0),
			Size = UDim2.new(1, -8, 1, 0),
			Theme = { TextColor3 = "DimText" },
		})

		-- a tinted button: its words, edge and wash all take one colour
		local function tinted(parent, name, caption, slot)
			local button = X.round(
				X.make("TextButton", {
					Name = name,
					Text = caption,
					Weight = Enum.FontWeight.Bold,
					TextSize = 11,
					BackgroundTransparency = 0.86,
				}, parent),
				8
			)
			local outline = X.stroke(button, slot, 0.65)
			tone(button, "BackgroundColor3", slot)
			tone(button, "TextColor3", slot)
			scope:Connect(button.MouseEnter, function()
				X.tween(button, 0.15, { BackgroundTransparency = 0.72 })
			end)
			scope:Connect(button.MouseLeave, function()
				X.tween(button, 0.2, { BackgroundTransparency = 0.86 })
			end)
			X.ripple(scope, button)
			return button, outline
		end
		local function retint(button, outline, slot)
			tone(button, "BackgroundColor3", slot)
			tone(button, "TextColor3", slot)
			tone(outline, "Color", slot)
		end

		-- running features, or the ones switched off a moment ago
		local rows = {}
		for index = 1, MAX_ROWS do
			local row = block("IslandRow" .. index, 4 + index, 36)
			row.Visible = false
			-- the list owns the row's place, so the card inside it is what slides
			local face = X.make("Frame", { Name = "IslandCard", Size = UDim2.fromScale(1, 1) }, row)
			local edging = card(face)
			window.effects.addGlassTile(face)
			local dot =
				dotAt(face, 7, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 11, 0.5, 0) })
			local name = text(face, {
				Weight = Enum.FontWeight.Medium,
				Position = UDim2.new(0, 26, 0.5, -14),
				Size = UDim2.new(1, -96, 0, 15),
			})
			local detail = text(face, {
				TextSize = 10,
				Position = UDim2.new(0, 26, 0.5, 1),
				Size = UDim2.new(1, -96, 0, 13),
				Theme = { TextColor3 = "DimText" },
			})
			local stop, outline = tinted(face, "IslandStop" .. index, "Stop", "Risky")
			stop.AnchorPoint = Vector2.new(1, 0.5)
			stop.Position = UDim2.new(1, -6, 0.5, 0)
			local entry = {
				row = row,
				face = face,
				edging = edging,
				dot = dot,
				name = name,
				detail = detail,
				stop = stop,
				outline = outline,
			}
			rows[index] = entry
			scope:Connect(stop.Activated, function()
				local option = entry.id and library.Options[entry.id]
				if self.open and option and not window.modal then
					option:SetValue(entry.recent == true)
					self.Refresh()
				end
			end)
		end
		local noteRow = block("IslandNoteRow", 20, 14)
		local note = text(noteRow, {
			TextSize = 11,
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			Theme = { TextColor3 = "DimText" },
		})

		-- small boxes of live numbers, three to a row
		local vitals = block("IslandServer", 25, 50)
		local meters = {}
		for index, spec in ipairs(TILES) do
			local tile = X.make("Frame", {
				Name = "IslandVital" .. index,
				Visible = false,
			}, vitals)
			card(tile)
			window.effects.addGlassTile(tile)
			X.icon(tile, spec.icon, 10, "DimText", { Position = UDim2.fromOffset(8, 8) })
			text(tile, {
				Text = spec.caption,
				TextSize = 9,
				Weight = Enum.FontWeight.Bold,
				Position = UDim2.fromOffset(22, 6),
				Size = UDim2.new(1, -26, 0, 14),
				Theme = { TextColor3 = "DimText" },
			})
			local value = text(tile, {
				Weight = Enum.FontWeight.Bold,
				TextSize = 15,
				Position = UDim2.fromOffset(8, 24),
				Size = UDim2.new(1, spec.graph and -44 or -12, 0, 19),
			})
			local graph = {}
			for column = 1, spec.graph and SAMPLES or 0 do
				graph[column] = X.make("Frame", {
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.new(1, -37 + (column - 1) * 3, 1, -8),
					Size = UDim2.fromOffset(2, 2),
					BackgroundTransparency = 0.75 - 0.65 * (column / SAMPLES),
					Theme = { BackgroundColor3 = "Accent" },
				}, tile)
			end
			meters[index] =
				{ spec = spec, tile = tile, value = value, graph = graph, history = {}, heights = {} }
		end
		local chosen = {}
		local function layoutTiles()
			local count = 0
			for _, meter in ipairs(meters) do
				local on = chosen[meter.spec.name] == true
				meter.tile.Visible = on
				if on then
					meter.tile.Position = UDim2.new((count % 3) / 3, (count % 3) * 2, 0, (count // 3) * 54)
					meter.tile.Size = UDim2.new(1 / 3, -4, 0, 50)
					count += 1
				end
			end
			vitals.Visible = count > 0
			vitals.Size = UDim2.new(1, -20, 0, math.max(0, math.ceil(count / 3) * 54 - 4))
		end
		-- accepts a list of names or the { name = true } map a multi dropdown gives
		function self:SetTiles(selection)
			chosen = {}
			for key, value in pairs(selection or {}) do
				local name = type(key) == "number" and value or (value and key)
				if type(name) == "string" then
					chosen[name] = true
				end
			end
			layoutTiles()
		end
		self:SetTiles(X.islandTileDefault)
		-- ---- actions ----
		local footer = block("IslandFooter", 30, 118)
		local pause, pauseEdge = tinted(footer, "IslandPause", "Stop all", "Risky")
		pause.TextSize = 12
		local pauseIcon = X.icon(pause, "power", 13, "Risky", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 12, 0.5, 0),
		})

		local tools = {}
		local function tool(name, icon, caption)
			local button = X.round(
				X.make("TextButton", { Name = name, Theme = { BackgroundColor3 = "Panel" } }, footer),
				10
			)
			local outline = X.stroke(button, "Outline", 0.45)
			local picture = X.icon(button, icon, 16, "Text", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0.5, -7),
			})
			local grow = X.make("UIScale", {}, picture)
			local label = text(button, {
				Text = caption,
				TextSize = 10,
				Weight = Enum.FontWeight.Medium,
				TextXAlignment = Enum.TextXAlignment.Center,
				Position = UDim2.new(0, 1, 0.5, 5),
				Size = UDim2.new(1, -2, 0, 13),
				Theme = { TextColor3 = "DimText" },
			})
			window.effects.addGlassTile(button, "Panel", true)
			-- on glass a hover brightens the frost; solid, it changes colour
			local function hover(over)
				if window.effects.glassOn then
					X.tween(button, 0.15, { BackgroundTransparency = over and 0.86 or 0.94 })
				else
					X.fade(button, "BackgroundColor3", over and "Hover" or "Panel", 0.2)
				end
			end
			scope:Connect(button.MouseEnter, function()
				hover(true)
				X.tween(grow, 0.25, { Scale = 1.18 }, Enum.EasingStyle.Quint)
			end)
			scope:Connect(button.MouseLeave, function()
				hover(false)
				X.tween(grow, 0.2, { Scale = 1 })
			end)
			X.ripple(scope, button)
			local entry = { button = button, outline = outline, icon = picture, label = label, grow = grow }
			table.insert(tools, entry)
			return entry
		end
		local boardTool = tool("IslandDashboard", "chart", "Board")
		local menuTool = tool("IslandMenu", "menu", "Menu")
		local rejoinTool = tool("IslandRejoin", "refresh", "Rejoin")
		local hopTool = tool("IslandHop", "server", "Hop")
		local copyTool = tool("IslandCopy", "copy", "Copy ID")
		local function highlight(entry, on)
			tone(entry.icon, "ImageColor3", on and "Accent" or "Text")
			tone(entry.outline, "Color", on and "Accent" or window.effects.edgeSlot())
		end

		local timer = X.round(
			X.make("TextButton", {
				Name = "IslandTimer",
				Text = "Stop timer: off",
				TextSize = 11,
				Weight = Enum.FontWeight.Medium,
				Theme = { BackgroundColor3 = "Element", TextColor3 = "Text" },
			}, footer),
			8
		)
		window.effects.addGlassTile(timer, "Element")
		X.ripple(scope, timer)
		local countdown = X.round(
			X.make("Frame", {
				Visible = false,
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 8, 1, -2),
				Size = UDim2.fromOffset(0, 2),
				Theme = { BackgroundColor3 = "Accent" },
			}, timer),
			1
		)

		-- what Stop all switched off, so one more press brings exactly that back
		local stopped, resumable = nil, false
		local function stopAll()
			local ids = {}
			for _, option in ipairs(X.activeActions(library)) do
				table.insert(ids, option.Id)
			end
			library:PauseAll()
			if #ids > 0 then
				stopped = ids
			end
		end
		local function resume()
			for _, id in ipairs(stopped or {}) do
				local option = library.Options[id]
				if option and option.Value ~= true then
					option:SetValue(true)
				end
			end
			stopped = nil
		end

		local choice, deadline = 1, nil
		local function pick(index)
			choice = index
			deadline = MINUTES[choice] > 0 and os.clock() + MINUTES[choice] * 60 or nil
		end
		local function checkTimer(now)
			if deadline and now >= deadline then
				pick(1)
				stopAll()
				say(window, "Stop timer finished: features are off.")
				if window.recap then
					window.recap:Note("timer", "Your stop timer reached zero.")
				end
			end
		end
		local chips = {}
		for index = 2, #MINUTES do
			local minutes = MINUTES[index]
			local chip = X.round(
				X.make("TextButton", {
					Name = "IslandMinutes" .. minutes,
					Text = minutes >= 60 and (minutes // 60 .. "h") or (minutes .. "m"),
					TextSize = 11,
					Weight = Enum.FontWeight.Bold,
					Theme = { BackgroundColor3 = "Panel" },
				}, footer),
				8
			)
			local outline = X.stroke(chip, "Outline", 0.45)
			window.effects.addGlassTile(chip, "Panel", true)
			tone(chip, "TextColor3", "DimText")
			X.ripple(scope, chip)
			chips[index] = { button = chip, outline = outline }
		end

		local function arrange(touch)
			local main, tall, low = touch or 32, math.max(46, touch or 0), touch or 28
			-- nothing to stop or bring back: the button makes way
			local lead = pause.Visible and main + 6 or 0
			pause.Size = UDim2.new(1, 0, 0, main)
			for index, entry in ipairs(tools) do
				entry.button.Position = UDim2.new((index - 1) / #tools, index - 1, 0, lead)
				entry.button.Size = UDim2.new(1 / #tools, -4, 0, tall)
			end
			local third = lead + tall + 6
			-- a finger needs wider chips, so they get a line of their own under the timer
			local from, share = 0.44, 0.14
			local fourth = third
			if touch then
				from, share = 0, 1 / (#MINUTES - 1)
				fourth = third + low + 6
			end
			timer.Position = UDim2.fromOffset(0, third)
			timer.Size = UDim2.new(touch and 1 or from, touch and 0 or -2, 0, low)
			for index, chip in pairs(chips) do
				chip.button.Position = UDim2.new(from + (index - 2) * share, 2, 0, fourth)
				chip.button.Size = UDim2.new(share, -2, 0, low)
			end
			footer.Size = UDim2.new(1, -20, 0, fourth + low)
		end

		local known, activeSince, flashText, flashUntil = nil, nil, nil, 0
		local since, recent = {}, {}
		local function forget(id)
			for index = #recent, 1, -1 do
				if recent[index].id == id then
					table.remove(recent, index)
				end
			end
		end

		-- a short message and a flash of the border whenever a feature changes
		local function announce(actions, now)
			local current = {}
			for _, option in ipairs(actions) do
				current[option.Id] = option.Title
				since[option.Id] = since[option.Id] or now
				forget(option.Id)
			end
			if known then
				local message
				for id, name in pairs(current) do
					if not known[id] then
						message = name .. " on"
					end
				end
				for id, name in pairs(known) do
					if not current[id] then
						message = name .. " off"
						since[id] = nil
						forget(id)
						table.insert(recent, 1, { id = id, at = now })
						recent[MAX_RECENT + 1] = nil
					end
				end
				if message then
					flashText, flashUntil = message, now + 1.8
					edge.Transparency = 0
					edge.Thickness = 3
					X.tween(edge, 0.8, { Transparency = live and 0.1 or 0.6, Thickness = 1.4 })
				end
			end
			known = current
		end

		local opened = os.clock()
		local function reading(key)
			local effects = window.effects
			if key == "fps" then
				return effects and effects.fps
			elseif key == "ping" then
				return effects and effects.ping
			elseif key == "players" then
				return #X.Players:GetPlayers()
			elseif key == "session" then
				return os.clock() - opened
			elseif key == "features" then
				local on = 0
				for _, option in pairs(library.Options) do
					local section = option.Section
					if
						option.Type == "Toggle"
						and option.Value == true
						and not (section and section.tab == window.SettingsTab)
					then
						on += 1
					end
				end
				return on
			end
			-- not every executor or game allows these two
			local ok, found = pcall(function()
				if key == "age" then
					return game:GetService("Workspace").DistributedGameTime
				end
				return game:GetService("Stats"):GetTotalMemoryUsageMb()
			end)
			return ok and tonumber(found) or nil
		end

		-- keeps the last few readings so each tile can draw them
		local nextSample = 0
		local function sample(now)
			if now < nextSample then
				return
			end
			nextSample = now + 1
			for _, meter in ipairs(meters) do
				if meter.spec.graph and meter.tile.Visible then
					table.insert(meter.history, reading(meter.spec.key) or 0)
					if #meter.history > SAMPLES then
						table.remove(meter.history, 1)
					end
				end
			end
		end
		local function drawVitals()
			for _, meter in ipairs(meters) do
				if not meter.tile.Visible then
					continue
				end
				local key = meter.spec.key
				local current = reading(key)
				local room = X.Players.MaxPlayers
				if current == nil then
					meter.value.Text = "--"
				elseif key == "players" then
					meter.value.Text = ("%d/%d"):format(current, room)
				elseif key == "age" or key == "session" then
					meter.value.Text = X.duration(current)
				else
					meter.value.Text = tostring(math.floor(current + 0.5))
				end
				local colour = key == "fps" and frameSlot(current)
					or key == "ping" and pingSlot(current)
					or "Accent"
				local top = key == "players" and math.max(1, room) or 1
				for _, past in ipairs(meter.history) do
					top = math.max(top, past)
				end
				for column, bar in ipairs(meter.graph) do
					local past = meter.history[#meter.history - SAMPLES + column]
					local tall = past and math.max(2, math.floor(18 * math.clamp(past / top, 0, 1) + 0.5))
						or 2
					if meter.heights[column] ~= tall then
						meter.heights[column] = tall
						X.tween(bar, 0.24, { Size = UDim2.fromOffset(2, tall) })
					end
					tone(bar, "BackgroundColor3", colour)
				end
			end
		end
		local lastWidth, lastHeight, lastX, lastY = 0, 0, nil, nil
		local lastLive, lastHeading
		local lastGlass = false

		local function settleBody()
			-- Let the shell clip the content during collapse instead of cutting to a blank panel.
			if not self.open and holder.Size.Y.Offset <= pillNow then
				body.Visible = false
			end
		end

		-- Level with Roblox's own top bar buttons, centred on the screen but kept in
		-- the part of the bar Roblox leaves free; just below it when there is no room.
		local function topBar(width, height)
			local ok, x, y = pcall(function()
				local service = game:GetService("GuiService")
				local free = service.TopbarInset
				local inset = service:GetGuiInset()
				assert(free.Height >= height and free.Width >= width + 16, "no room")
				local layer = window.noticeLayer.AbsolutePosition
				local middle = layer.X + inset.X + window:Viewport().X / 2
				local centre = math.clamp(middle, free.Min.X + width / 2 + 8, free.Max.X - width / 2 - 8)
				local top = math.max(free.Min.Y, free.Max.Y - height - 4)
				return centre - middle, top - inset.Y - layer.Y
			end)
			if ok then
				return x, y
			end
			return 0, 8
		end

		-- the status card: what runs, for how long and how far along
		local function drawHero(actions, info, summary, elapsed)
			status.Text = info and info.status ~= "" and info.status or summary
			clock.Text = live and X.duration(elapsed) or ""
			status.Size = UDim2.new(1, live and -132 or -66, 0, 18)
			local about
			local stage = info and info.segments
			if stage and (not info.target or info.genericPreview) then
				about = ("%s %d of %d%s"):format(
					stage.title,
					stage.current,
					stage.total,
					stage.note and "  " .. stage.note or ""
				)
			elseif info and info.target then
				about = info.target.label or info.target.title
			elseif info and info.lists[1] then
				about = info.lists[1].headline or info.lists[1].title
			end
			if not about then
				if #actions > 0 then
					local names = {}
					for _, option in ipairs(actions) do
						table.insert(names, option.Title)
					end
					about = table.concat(names, ", ")
				elseif live then
					about = "Working"
				elseif stopped then
					about = "Press Resume to bring them back"
				else
					about = "Turn a feature on to see it here"
				end
			end
			subject.Text = about
			local ratio
			if info and info.target then
				ratio = D.ratio(info.target.health, info.target.maxHealth)
			end
			if not ratio and info and info.segments then
				ratio = info.segments.current / info.segments.total
			end
			progress.Visible = ratio ~= nil
			hero.Size = UDim2.new(1, -20, 0, ratio and 66 or 56)
			if ratio then
				X.tween(fill, 0.25, { Size = UDim2.fromScale(ratio, 1) })
			end
		end

		local function drawStats(info)
			local readings = {}
			for index = 1, D.limits.hud do
				local stat = info and info.hud[index]
				if stat then
					table.insert(readings, stat)
				end
			end
			stats.Visible = #readings > 0
			for index, slot in ipairs(slots) do
				local stat = readings[index]
				slot.tile.Visible = stat ~= nil
				if stat then
					local share = 1 / #readings
					slot.tile.Position = UDim2.new((index - 1) * share, index > 1 and 3 or 0, 0, 0)
					slot.tile.Size = UDim2.new(share, #readings > 1 and -3 or 0, 1, 0)
					local amount = D.amount(stat.value)
					if slot.statId == stat.id and slot.value.Text ~= amount then
						X.flash(slot.value)
					end
					slot.statId = stat.id
					slot.value.Text = amount
					slot.name.Text = stat.label
				end
			end
		end

		-- puts a row's card where its slide has got to
		local function slide(entry, now)
			if not entry.from then
				return
			end
			local passed = (X.instant or window.saver) and 1
				or math.clamp((now - entry.from) / SLIDE_TIME, 0, 1)
			local eased = 1 - (1 - passed) ^ 3
			entry.face.Visible = now >= entry.from or passed == 1
			entry.face.Position = UDim2.fromOffset(math.floor(SLIDE * (1 - eased) + 0.5), 0)
			local glass = window.effects.glassOn
			entry.face.BackgroundTransparency = 1 - (glass and 0.06 or 1) * eased
			entry.edging.Transparency = 1 - (glass and 0.35 or 0.55) * eased
			if passed == 1 then
				entry.from = nil
			end
		end

		local function drawRows(actions, now, touch)
			local listed, earlier = {}, #actions == 0
			if earlier then
				for _, past in ipairs(recent) do
					local option = library.Options[past.id]
					if option and option.Value ~= true then
						table.insert(
							listed,
							{ option = option, detail = "off for " .. X.duration(now - past.at) }
						)
					end
				end
			else
				for _, option in ipairs(actions) do
					local from = since[option.Id] or now
					table.insert(listed, { option = option, detail = "on for " .. X.duration(now - from) })
				end
			end
			local count = math.min(#listed, MAX_ROWS)
			sectionRow.Visible = count > 0
			section.Text = earlier and "RECENTLY ON" or "RUNNING"
			local rowHeight = math.max(36, touch and touch + 4 or 0)
			for index, entry in ipairs(rows) do
				local item = index <= count and listed[index] or nil
				local id = item and item.option.Id
				local arrived = id ~= nil and (id ~= entry.id or earlier ~= entry.recent)
				entry.id, entry.recent = id, earlier
				entry.row.Visible = item ~= nil
				entry.row.Size = UDim2.new(1, -20, 0, rowHeight)
				entry.stop.Size = UDim2.fromOffset(math.max(52, touch or 0), touch or 24)
				if item then
					if self.cascade or arrived then
						entry.from = now + (self.cascade and 0.08 or 0) + (index - 1) * STAGGER
						slide(entry, now)
					end
					entry.name.Text = item.option.Title
					entry.detail.Text = item.detail
					entry.stop.Text = earlier and "Start" or "Stop"
					retint(entry.stop, entry.outline, earlier and "Accent" or "Risky")
					tone(entry.dot, "BackgroundColor3", earlier and "Outline" or "Accent")
					if arrived and not X.instant then
						local rest = X.colors[window.effects.glassOn and "Text" or "Panel"]
						entry.face.BackgroundColor3 =
							rest:Lerp(X.colors.Accent, window.effects.glassOn and 1 or 0.35)
						X.tween(entry.face, 0.7, { BackgroundColor3 = rest })
					end
				end
			end
			self.cascade = false
			noteRow.Visible = #listed > count
			note.Text = ("+ %d more in the menu"):format(#listed - count)
		end

		local function drawActions(actions, now, touch)
			highlight(menuTool, window.visible)
			menuTool.label.Text = window.visible and "Close" or "Menu"
			highlight(boardTool, dashboard.enabled)
			if #actions > 0 then
				stopped = nil
			end
			resumable = #actions == 0 and stopped ~= nil
			pause.Text = resumable and ("Resume (" .. #stopped .. ")") or "Stop all"
			local colour = resumable and "Accent" or "Risky"
			pause.Visible = #actions > 0 or resumable
			arrange(touch)
			pauseIcon.Position = UDim2.new(0.5, -math.ceil(titleWidth(pause.Text) / 2) - 19, 0.5, 0)
			retint(pause, pauseEdge, colour)
			tone(pauseIcon, "ImageColor3", colour)
			pauseIcon.Image = X.iconId(resumable and "play" or "power")
			timer.Text = deadline and ("Stops all in " .. X.duration(math.ceil(deadline - now)))
				or "Stop timer: off"
			countdown.Visible = deadline ~= nil
			if deadline then
				local left = math.clamp((deadline - now) / (MINUTES[choice] * 60), 0, 1)
				countdown.Size = UDim2.new(left, -16 * left, 0, 2)
			end
			for index, chip in pairs(chips) do
				local on = deadline ~= nil and choice == index
				tone(chip.button, "TextColor3", on and "Accent" or "DimText")
				tone(chip.outline, "Color", on and "Accent" or window.effects.edgeSlot())
			end
		end

		local function contentHeight()
			local content, blocks = 0, 0
			local function add(object)
				if object.Visible then
					content += object.Size.Y.Offset
					blocks += 1
				end
			end
			for _, child in ipairs({ hero, stats, sectionRow, noteRow, vitals, footer }) do
				add(child)
			end
			for _, entry in ipairs(rows) do
				add(entry.row)
			end
			return content + math.max(0, blocks - 1) * 6 + 12
		end

		local function render()
			checkTimer(os.clock())
			local shown = self.enabled and not window.modal and not window:Covered()
			if not shown then
				if self.open and window:Covered() then
					self.open = false
					X.stopMotion(chevron)
					chevron.Rotation = 0
				end
				body.Visible = false
				body.ScrollingEnabled = false
				holder.Visible = false
				window.islandReserve = 0
				return
			end
			local now = os.clock()
			local actions = X.activeActions(library)
			local info = dashboard.snapshot
			live = info ~= nil or #actions > 0
			announce(actions, now)
			sample(now)
			activeSince = live and (activeSince or now) or nil
			local elapsed = live and math.clamp(info and info.elapsed or now - activeSince, 0, 1e10) or 0
			if window.effects.glassOn ~= lastGlass then
				lastGlass = window.effects.glassOn
				paintHero()
				tone(heroEdge, "Color", live and "Accent" or window.effects.edgeSlot())
			end
			if live ~= lastLive then
				lastLive = live
				paintHero()
				tone(heroEdge, "Color", live and "Accent" or window.effects.edgeSlot())
				emblemIcon.Image = X.iconId(live and "activity" or "power")
				X.spin(emblemIcon, -120)
				if now >= flashUntil then
					edge.Transparency = live and 0.1 or 0.6
				end
			end

			local summary = "Nothing running"
			if info and info.mode then
				summary = info.mode
			elseif #actions == 1 then
				summary = actions[1].Title
			elseif #actions > 1 then
				summary = #actions .. " features running"
			elseif info then
				summary = "Running"
			end
			-- the open island says what runs in its status card, so the pill keeps the name
			local heading = (self.open or not live) and window.title or summary
			if now < flashUntil then
				heading = flashText
			end
			title.Text = heading
			if heading ~= lastHeading then
				if lastHeading and not X.instant then
					title.Position = UDim2.fromOffset(40, 3)
					X.tween(title, 0.2, { Position = UDim2.fromOffset(40, 0) })
				end
				lastHeading = heading
			end
			local effects = window.effects
			local ping = effects and effects.ping
			if self.open then
				side.Text = #actions > 0 and (#actions .. " on") or (live and "Live" or "Idle")
			elseif live then
				side.Text = X.duration(elapsed)
			else
				side.Text = ping and (ping .. " ms") or "Idle"
			end
			for _, bar in ipairs(bars) do
				bar.Visible = live
			end
			signal.Visible = not live
			tone(signal, "BackgroundColor3", pingSlot(ping))

			local view = window:Viewport()
			local scale = window.scale or 1
			local touch = window:TouchTarget()
			local pillHeight = math.max(PILL, touch or 0)
			scaler.Scale = scale
			if pillHeight ~= pillNow then
				pillNow = pillHeight
				head.Size = UDim2.new(1, 0, 0, pillHeight)
				body.Position = UDim2.fromOffset(0, pillHeight)
				body.Size = UDim2.new(1, 0, 1, -pillHeight)
			end

			local reading = sideWidth(side.Text) + CHIP_PAD
			local mark = live and 13 or 6
			side.Size = UDim2.fromOffset(reading, 24)
			indicator.Size = UDim2.fromOffset(mark, 16)
			indicator.Position = UDim2.new(1, -(RIGHT + reading + 8), 0.5, 0)
			title.Size = UDim2.new(1, -(LEFT + 8 + mark + 8 + reading + RIGHT), 1, 0)
			-- rounded up in steps so a ticking timer does not make the pill twitch
			local fitted = math.ceil((LEFT + titleWidth(heading) + 12 + mark + 8 + reading + RIGHT) / 8) * 8
			local width = math.clamp(fitted, MIN_WIDTH, MAX_WIDTH)
			local height = pillHeight
			if self.open then
				body.Visible = true
				body.ScrollingEnabled = true
				width = OPEN_WIDTH
				drawHero(actions, info, summary, elapsed)
				drawStats(info)
				drawRows(actions, now, touch)
				drawVitals()
				drawActions(actions, now, touch)
				local content = contentHeight()
				body.CanvasSize = UDim2.fromOffset(0, content)
				height = math.min(pillHeight + content, math.max(pillHeight, view.Y / scale - 16))
			end
			width = math.min(width, math.max(1, view.X / scale - 16))

			local entering = not holder.Visible
			holder.Visible = true
			local x, y = topBar(width * scale, pillHeight * scale)
			window.islandReserve = math.max(0, y + pillHeight * scale + 8)
			if entering then
				holder.Position = UDim2.new(0.5, x, 0, y - pillHeight * scale - 8)
			end
			if entering or width ~= lastWidth or height ~= lastHeight or x ~= lastX or y ~= lastY then
				lastWidth, lastHeight, lastX, lastY = width, height, x, y
				-- one tween for both: a second tween on the same frame would cancel the drop-in
				X.tween(holder, self.open and 0.42 or 0.3, {
					Position = UDim2.new(0.5, x, 0, y),
					Size = UDim2.fromOffset(width, height),
				})
			end
			settleBody()
		end
		self.Refresh = render

		function self:SetOpen(open)
			local was = self.open
			self.open = open == true
			body.ScrollingEnabled = self.open
			if was ~= self.open then
				self.cascade = self.open
				X.tween(chevron, 0.34, { Rotation = self.open and 180 or 0 })
			end
			render()
		end
		function self:SetEnabled(enabled)
			self.enabled = enabled == true
			dashboard:SetFeed(self.enabled)
			if not self.enabled then
				pick(1) -- a hidden timer must not surprise anyone
				self:SetOpen(false)
			else
				render()
			end
		end

		X.ripplePill(scope, head, PILL / 2)
		scope:Connect(head.Activated, function()
			self:SetOpen(not self.open)
		end)
		scope:Connect(menuTool.button.Activated, function()
			if self.open and not window.modal then
				window:Toggle()
				render()
			end
		end)
		local function press(button, action)
			scope:Connect(button.Activated, function()
				if self.open and not window.modal then
					action()
					render()
				end
			end)
		end
		press(pause, function()
			if resumable and stopped then
				resume()
			else
				stopAll()
			end
		end)
		press(boardTool.button, function()
			local option = library.Options.FarmDashboard
			if option then
				option:SetValue(not option.Value)
			else
				dashboard:SetEnabled(not dashboard.enabled)
			end
			dashboard.Refresh()
		end)
		-- leaving the server always asks first
		local function leave(caption, question, run)
			if library.ReadOnly then
				say(window, "Audit mode: teleports are switched off.")
				return
			end
			window:Dialog({
				Title = caption,
				Content = question,
				Buttons = { { Title = "Cancel" }, { Title = caption, Callback = run } },
			})
		end
		press(rejoinTool.button, function()
			leave("Rejoin", "Leave and rejoin this server?", function()
				if library.onRejoin then
					X.call("rejoin", library.onRejoin)
				else
					teleport(window, game.JobId)
				end
			end)
		end)
		press(hopTool.button, function()
			leave("Server hop", "Leave this server and join another one?", function()
				if library.onServerHop then
					X.call("server hop", library.onServerHop)
				else
					hop(window)
				end
			end)
		end)
		press(copyTool.button, function()
			if library.Streamer then
				say(window, "The Job ID is hidden in streamer mode.")
				return
			end
			say(window, X.copy(game.JobId) and "Job ID copied." or "Clipboard unavailable.")
		end)
		press(timer, function()
			pick(choice % #MINUTES + 1)
		end)
		-- one press picks a time; pressing the lit one switches the timer off
		for index, chip in pairs(chips) do
			press(chip.button, function()
				pick((deadline and choice == index) and 1 or index)
			end)
		end
		scope:Connect(X.Input.InputBegan, function(input)
			if self.open and X.isPress(input) and not X.inside(holder, input.Position) then
				self:SetOpen(false)
			end
		end)

		local nextRender = 0
		scope:Connect(X.RunService.Heartbeat, function()
			local now = os.clock()
			if now >= nextRender then
				nextRender = now + (window.saver and 1 or 0.25)
				local ok, problem = pcall(render)
				if not ok then
					nextRender = now + 5
					X.report("island", problem)
				end
			end
			if not holder.Visible then
				return
			end
			settleBody()
			local still = X.instant or window.saver
			if live then
				for index, bar in ipairs(bars) do
					local size = still and 8 or 6 + 9 * math.abs(math.sin(now * (3.1 + index * 0.9) + index))
					bar.Size = UDim2.fromOffset(3, size)
				end
			end
			-- idle moves too, only slower and softer than while something runs
			sheen.Rotation = still and 0 or (now * (live and 110 or 60)) % 360
			local beat = (still or live) and 0 or 0.5 + 0.5 * math.sin(now * 2.6)
			signal.Size = UDim2.fromOffset(6 + 2 * beat, 6 + 2 * beat)
			signal.BackgroundTransparency = 0.35 * beat
			-- a change flash owns the border until it ends
			if not live and now >= flashUntil then
				edge.Transparency = still and 0.6 or 0.3 + 0.15 * math.sin(now * 1.8)
			end
			if self.open then
				-- a ring spreading from the status emblem, slow and faint while idle
				local wave = still and 0 or (now * (live and 0.8 or 0.35)) % 1
				local reach = 36 + 14 * wave
				halo.Size = UDim2.fromOffset(reach, reach)
				halo.BackgroundTransparency = still and 1 or 0.78 + 0.22 * wave
				for index, entry in ipairs(rows) do
					slide(entry, now)
					entry.dot.BackgroundTransparency = (still or entry.recent) and 0
						or 0.35 + 0.35 * math.sin(now * 4 + index)
				end
			end
		end)
		return self
	end
end
