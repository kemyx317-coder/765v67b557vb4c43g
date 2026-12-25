-- Exorion Island: a pill at the top of the screen that shows what is running.
-- Press it to open the running actions; it reads the same feed as the dashboard.
do
	local PILL, MIN_WIDTH, MAX_WIDTH, OPEN_WIDTH, MAX_ROWS = 42, 148, 296, 320, 5
	-- left edge of the title (after the round logo), right edge (the chevron), and room after the time
	local LEFT, RIGHT, CHIP_PAD = 44, 28, 6
	local MAX_RECENT = 3
	-- how far a row slides in, how long it takes, and the wait between two rows
	local SLIDE, SLIDE_TIME, STAGGER = 12, 0.3, 0.06
	local WARN = Color3.fromRGB(235, 148, 28)
	-- one height for a row of readings, and the step between two rows of them
	local VITAL, VITAL_STEP = 42, 48

	-- the readings the open island can show; Settings picks which
	local TILES = {
		{ key = "fps", name = "FPS", caption = "FPS" },
		{ key = "ping", name = "Ping", caption = "Ping (ms)" },
		{ key = "players", name = "Players", caption = "Players" },
		{ key = "age", name = "Server age", caption = "Server age" },
		{ key = "features", name = "Features on", caption = "Features on" },
		{ key = "memory", name = "Memory", caption = "Memory (MB)" },
		{ key = "session", name = "Session time", caption = "Session" },
	}
	-- every time on the island reads the same way: 2:08, or 1:04:09 past the hour
	local clockText = X.clockText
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

	-- used when the panel brings no server hop of its own (or when picking the smallest server)
	local function hop(window, lowest)
		say(window, lowest and "Looking for a low-player server…" or "Looking for another server…")
		task.spawn(function()
			local ok, found = pcall(function()
				local address = "https://games.roblox.com/v1/games/%d/servers/Public?excludeFullGames=true&limit=100"
					.. (lowest and "&sortOrder=Asc" or "")
				-- selene: allow(incorrect_standard_library_use)
				local reply = X.HttpService:JSONDecode(game:HttpGet(address:format(game.PlaceId)))
				local open = {}
				for _, server in ipairs(reply.data or {}) do
					local playing = tonumber(server.playing) or 0
					local maxPlayers = tonumber(server.maxPlayers) or 0
					if server.id ~= game.JobId and playing < maxPlayers then
						table.insert(open, { id = server.id, playing = playing })
					end
				end
				if #open == 0 then
					return nil
				end
				if lowest then
					table.sort(open, function(a, b)
						return a.playing < b.playing
					end)
					local pool = math.min(#open, 3)
					return open[math.random(pool)].id
				end
				return open[math.random(#open)].id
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
	-- a reading stays plain text until it is bad enough to need a look
	local function readingSlot(key, value)
		local slot = key == "fps" and frameSlot(value) or key == "ping" and pingSlot(value) or "Accent"
		return slot == "Accent" and "Text" or slot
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
		-- a hairline edge; it takes the accent only for a moment when a feature changes
		local edge = X.stroke(holder, "Outline", 0.35)
		window.effects.addGlass(holder, PILL / 2, "float")
		window.borders.Attach(holder, PILL / 2)
		self.holder = holder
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
		local titleWidth = ruler(14, Enum.FontWeight.SemiBold)
		local sideWidth = ruler(13, Enum.FontWeight.Medium)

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
			TextSize = 15,
			Weight = Enum.FontWeight.SemiBold,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.fromScale(1, 1),
			Theme = { TextColor3 = "Accent" },
		})
		window:BindLogo(logo, fallback)
		local title = text(head, {
			Name = "IslandTitle",
			Weight = Enum.FontWeight.SemiBold,
			TextSize = 14,
			Position = UDim2.fromOffset(LEFT, 0),
			Size = UDim2.new(1, -140, 1, 0),
		})
		-- the run light: grey while nothing runs, the theme's accent while something does.
		-- While something runs the dot becomes a loading ring that spins.
		local indicator = X.make("Frame", {
			Name = "IslandIndicator",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 0.5),
			Size = UDim2.fromOffset(6, 16),
		}, head)
		local loader = X.make("Frame", {
			Name = "IslandLoader",
			Visible = false,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(9, 9),
		}, indicator)
		X.make("UICorner", { CornerRadius = UDim.new(1, 0) }, loader)
		local arc = X.make("UIStroke", { Thickness = 2, Theme = { Color = "Accent" } }, loader)
		-- the arc fades out along the ring; turning the fade turns the ring
		local function fadeAlong(stroke, tail)
			return X.make("UIGradient", {
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(0.4, 0.1),
					NumberSequenceKeypoint.new(0.75, tail),
					NumberSequenceKeypoint.new(1, tail),
				}),
			}, stroke)
		end
		local spins = { fadeAlong(arc, 0.85) }
		-- Element glow: wider, fainter arcs around the same line, so the light travels with the ring
		local loaderGlow = X.make("Frame", {
			Name = "IslandLoaderGlow",
			Visible = window.cardGlow == true,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 0,
		}, loader)
		for _, layer in ipairs({ { 4, 0.7 }, { 7, 0.82 }, { 10, 0.9 } }) do
			local soft = X.make("Frame", {
				BackgroundTransparency = 1,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(11 - layer[1], 11 - layer[1]),
			}, loaderGlow)
			X.make("UICorner", { CornerRadius = UDim.new(1, 0) }, soft)
			local light = X.make(
				"UIStroke",
				{ Thickness = layer[1], Transparency = layer[2], Theme = { Color = "Accent" } },
				soft
			)
			table.insert(spins, fadeAlong(light, 1))
		end
		window.elementGlows = window.elementGlows or {}
		table.insert(window.elementGlows, { halo = loaderGlow })
		local signal = dotAt(indicator, 6, {
			Name = "IslandRunLight",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Theme = { BackgroundColor3 = "DimText" },
		})
		local signalPop = X.make("UIScale", {}, signal)
		local signalSlot = "DimText"
		local function runLight(running)
			local slot = running and "Accent" or "DimText"
			if slot == signalSlot then
				return
			end
			signalSlot = slot
			loader.Visible = running
			signal.BackgroundTransparency = running and 1 or 0
			X.fade(signal, "BackgroundColor3", slot, 0.35)
			X.pop(signalPop, 1.8, 1, 0.45)
		end
		-- the time or ping, as plain quiet text
		local side = text(head, {
			Name = "IslandSide",
			Weight = Enum.FontWeight.Medium,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextTruncate = Enum.TextTruncate.None,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -RIGHT, 0.5, 0),
			Size = UDim2.fromOffset(74, 24),
			Theme = { TextColor3 = "DimText" },
		})
		local chevron = X.icon(head, "chevron-down", 14, "DimText", {
			Name = "IslandChevron",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -14, 0.5, 0),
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
		local function block(name, order, height)
			return X.make("Frame", {
				Name = name,
				BackgroundTransparency = 1,
				LayoutOrder = order,
				Size = UDim2.new(1, -16, 0, height),
			}, body)
		end
		-- a quiet card: the panel colour and a thin neutral outline, never the accent.
		-- On Liquid Glass it becomes a frosted tile like the rest of the island.
		local function card(object)
			X.round(object, 8)
			object.BackgroundTransparency = 0
			X.bind(object, "BackgroundColor3", "Panel")
			local outline = X.stroke(object, "Outline", 0.55)
			window.effects.addGlassTile(object)
			return outline
		end

		-- what is happening right now: the words and the session time
		-- (the time is the one big figure and the one accent on the island)
		local hero = block("IslandHero", 1, 40)
		-- dots and words start in the same two columns as the words inside the cards below
		local DOT_X, WORDS_X, CLOCK_WIDTH = 10, 22, 74
		-- the inset of a figure inside a small card, and of the button inside a row card
		local INSET, ROW_INSET = 10, 6
		local liveDot = dotAt(hero, 7, {
			Name = "IslandLiveDot",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(DOT_X, 12),
		})
		local status = text(hero, {
			Name = "IslandStatus",
			Weight = Enum.FontWeight.SemiBold,
			TextSize = 14,
			Position = UDim2.fromOffset(WORDS_X, 2),
			Size = UDim2.new(1, -WORDS_X, 0, 20),
		})
		local clock = text(hero, {
			Name = "IslandClock",
			Weight = Enum.FontWeight.Medium,
			TextSize = 20,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -6, 0, 2),
			Size = UDim2.fromOffset(CLOCK_WIDTH, 32),
			Theme = { TextColor3 = "Accent" },
		})
		local subject = text(hero, {
			Name = "IslandSubject",
			TextSize = 12,
			Position = UDim2.fromOffset(WORDS_X, 22),
			Size = UDim2.new(1, -WORDS_X, 0, 16),
			Theme = { TextColor3 = "DimText" },
		})
		local progress = X.round(
			X.make("Frame", {
				Name = "IslandProgress",
				Visible = false,
				Position = UDim2.fromOffset(DOT_X, 42),
				Size = UDim2.new(1, -DOT_X * 2, 0, 4),
				Theme = { BackgroundColor3 = "Element" },
			}, hero),
			2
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
			slots[index] = {
				tile = tile,
				value = text(tile, {
					Weight = Enum.FontWeight.SemiBold,
					TextSize = 14,
					Position = UDim2.fromOffset(INSET, 4),
					Size = UDim2.new(1, -INSET * 2, 0, 18),
				}),
				name = text(tile, {
					TextSize = 11,
					Position = UDim2.fromOffset(INSET, 23),
					Size = UDim2.new(1, -INSET * 2, 0, 14),
					Theme = { TextColor3 = "DimText" },
				}),
			}
		end

		-- pinned toggles (Settings -> Quick access -> Pin toggles): a tap switches the feature
		local MAX_PINS = 4
		local pinBlock = block("IslandPins", 3, 0)
		pinBlock.Visible = false
		local pinCards = {}
		for index = 1, MAX_PINS do
			local button = X.make("TextButton", { Name = "IslandPin" .. index, Visible = false }, pinBlock)
			card(button)
			local pinDot = dotAt(button, 6, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0, DOT_X, 0.5, 0),
			})
			local caption = text(button, {
				Weight = Enum.FontWeight.Medium,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, WORDS_X, 0.5, 0),
				Size = UDim2.new(1, -WORDS_X - 8, 0, 16),
			})
			local entry = { button = button, dot = pinDot, caption = caption }
			pinCards[index] = entry
			scope:Connect(button.Activated, function()
				local option = entry.id and library.Options[entry.id]
				if self.open and option and not window.modal then
					option:SetValue(not option.Value)
					self.Refresh()
				end
			end)
		end
		local function drawPins(touch)
			local picked = library.Options.ExorionPins
			local chosen = picked and type(picked.Value) == "table" and picked.Value or {}
			local count = 0
			for _, id in ipairs(library.order) do
				local option = library.Options[id]
				if
					count < MAX_PINS
					and chosen[id]
					and option
					and option.Type == "Toggle"
					and option.Frame.Parent
				then
					count += 1
					local entry = pinCards[count]
					entry.id = id
					entry.caption.Text = option.Title
					local on = option.Value == true
					tone(entry.dot, "BackgroundColor3", on and "Accent" or "Outline")
					tone(entry.caption, "TextColor3", on and "Text" or "DimText")
				end
			end
			-- two to a row, a 5 px gap between them
			local height = math.max(28, touch or 0)
			for index, entry in ipairs(pinCards) do
				local shown = index <= count
				entry.button.Visible = shown
				if not shown then
					entry.id = nil
				else
					local column, line = (index - 1) % 2, (index - 1) // 2
					entry.button.Position = UDim2.new(column / 2, column * 3, 0, line * (height + 5))
					entry.button.Size = UDim2.new(0.5, -3, 0, height)
				end
			end
			pinBlock.Visible = count > 0
			pinBlock.Size = UDim2.new(1, -16, 0, count > 0 and math.ceil(count / 2) * (height + 5) - 5 or 0)
		end

		local sectionRow = block("IslandSection", 4, 16)
		local section = text(sectionRow, {
			Weight = Enum.FontWeight.Medium,
			TextSize = 11,
			Size = UDim2.fromScale(1, 1),
			Theme = { TextColor3 = "DimText" },
		})

		-- a quiet button: neutral until the pointer is on it, then it takes its colour.
		-- lit keeps the colour on when the colour itself is the message (Resume).
		local function quiet(parent, name, caption, rest)
			local button = X.round(
				X.make("TextButton", {
					Name = name,
					Text = caption,
					Weight = Enum.FontWeight.Medium,
					TextSize = 11,
					BackgroundTransparency = 1,
				}, parent),
				8
			)
			local state = {
				button = button,
				outline = X.stroke(button, "Outline", 0.5),
				slot = "Risky",
				rest = rest or "Text",
				over = false,
				lit = false,
			}
			function state.paint()
				local hot = state.over or state.lit
				tone(button, "TextColor3", hot and state.slot or state.rest)
				tone(state.outline, "Color", hot and state.slot or "Outline")
				tone(button, "BackgroundColor3", state.slot)
				button.BackgroundTransparency = state.over and 0.88 or 1
				if state.icon then
					tone(state.icon, "ImageColor3", hot and state.slot or state.rest)
				end
			end
			function state.set(slot, lit)
				state.slot, state.lit = slot, lit == true
				state.paint()
			end
			scope:Connect(button.MouseEnter, function()
				state.over = true
				state.paint()
			end)
			scope:Connect(button.MouseLeave, function()
				state.over = false
				state.paint()
			end)
			X.ripple(scope, button)
			state.paint()
			return state
		end

		-- running features, or the ones switched off a moment ago: one quiet card each
		local rows = {}
		for index = 1, MAX_ROWS do
			local row = block("IslandRow" .. index, 4 + index, 30)
			row.Visible = false
			-- the list owns the row's place, so the card inside it is what slides
			local face = X.make("Frame", { Name = "IslandCard", Size = UDim2.fromScale(1, 1) }, row)
			card(face)
			local dot = dotAt(face, 6, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0, DOT_X, 0.5, 0),
			})
			local name = text(face, {
				Weight = Enum.FontWeight.Medium,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, WORDS_X, 0.5, 0),
				Size = UDim2.new(1, -WORDS_X - 102, 0, 16),
			})
			-- the time, right-aligned in one column next to the button
			local detail = text(face, {
				Name = "IslandRowTime",
				TextXAlignment = Enum.TextXAlignment.Right,
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -54, 0.5, 0),
				Size = UDim2.fromOffset(44, 16),
				Theme = { TextColor3 = "DimText" },
			})
			local stop = quiet(face, "IslandStop" .. index, "Stop", "DimText")
			stop.button.AnchorPoint = Vector2.new(1, 0.5)
			stop.button.Position = UDim2.new(1, -ROW_INSET, 0.5, 0)
			local entry = {
				row = row,
				face = face,
				dot = dot,
				name = name,
				detail = detail,
				stop = stop.button,
				quiet = stop,
			}
			rows[index] = entry
			scope:Connect(stop.button.Activated, function()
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

		-- live readings, three to a row: a figure and its caption in a quiet card each
		local vitals = block("IslandServer", 25, VITAL)
		local meters = {}
		for index, spec in ipairs(TILES) do
			local tile = X.make("Frame", { Name = "IslandVital" .. index, Visible = false }, vitals)
			card(tile)
			local value = text(tile, {
				Weight = Enum.FontWeight.SemiBold,
				TextSize = 15,
				Position = UDim2.fromOffset(INSET, 4),
				Size = UDim2.new(1, -INSET * 2, 0, 18),
			})
			text(tile, {
				Text = spec.caption,
				TextSize = 11,
				Position = UDim2.fromOffset(INSET, 23),
				Size = UDim2.new(1, -INSET * 2, 0, 14),
				Theme = { TextColor3 = "DimText" },
			})
			meters[index] = { spec = spec, tile = tile, value = value }
		end
		local chosen = {}
		local function layoutTiles()
			local count = 0
			for _, meter in ipairs(meters) do
				local on = chosen[meter.spec.name] == true
				meter.tile.Visible = on
				if on then
					-- three columns with a 5 px gap between them
					meter.tile.Position =
						UDim2.new((count % 3) / 3, (count % 3) * 2, 0, (count // 3) * VITAL_STEP)
					meter.tile.Size = UDim2.new(1 / 3, -4, 0, VITAL)
					count += 1
				end
			end
			vitals.Visible = count > 0
			vitals.Size =
				UDim2.new(1, -16, 0, math.max(0, math.ceil(count / 3) * VITAL_STEP - (VITAL_STEP - VITAL)))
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
		local footer = block("IslandFooter", 30, 80)
		-- neutral until hovered; it only keeps a colour while it offers Resume
		local pauseState = quiet(footer, "IslandPause", "Stop all")
		local pause = pauseState.button
		pause.TextSize = 13
		local pauseIcon = X.icon(pause, "power", 14, "Text", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 12, 0.5, 0),
		})
		pauseState.icon = pauseIcon
		pauseState.paint()

		-- icon over a word in a quiet card; the pointer lifts the card a step
		local tools = {}
		local function tool(name, icon, caption)
			local button = X.make("TextButton", { Name = name }, footer)
			card(button)
			local picture = X.icon(button, icon, 16, "DimText", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0.5, -7),
			})
			local label = text(button, {
				Text = caption,
				TextSize = 11,
				Weight = Enum.FontWeight.Medium,
				TextXAlignment = Enum.TextXAlignment.Center,
				Position = UDim2.new(0, 2, 0.5, 5),
				Size = UDim2.new(1, -4, 0, 14),
				Theme = { TextColor3 = "DimText" },
			})
			-- on glass a hover makes the tile more solid; solid, the card steps up to the hover colour
			local function hover(over)
				if window.effects.glassOn then
					X.tween(button, 0.15, {
						BackgroundTransparency = over and X.GLASS.tileHover or X.GLASS.tile,
					})
				else
					X.fade(button, "BackgroundColor3", over and "Hover" or "Panel", 0.15)
				end
			end
			scope:Connect(button.MouseEnter, function()
				hover(true)
			end)
			scope:Connect(button.MouseLeave, function()
				hover(false)
			end)
			X.ripple(scope, button)
			local entry = { button = button, icon = picture, label = label }
			table.insert(tools, entry)
			return entry
		end
		local boardTool = tool("IslandDashboard", "chart", "Board")
		local menuTool = tool("IslandMenu", "menu", "Menu")
		local rejoinTool = tool("IslandRejoin", "refresh", "Rejoin")
		local hopTool = tool("IslandHop", "server", "Hop")
		local copyTool = tool("IslandCopy", "copy", "Copy ID")
		-- a tool that is switched on reads brighter, without taking the accent
		local function highlight(entry, on)
			tone(entry.icon, "ImageColor3", on and "Text" or "DimText")
			tone(entry.label, "TextColor3", on and "Text" or "DimText")
		end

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

		local function arrange(touch)
			local main, tall = touch or 34, math.max(44, touch or 0)
			-- nothing to stop or bring back: the button makes way
			local lead = pause.Visible and main + 6 or 0
			pause.Size = UDim2.new(1, 0, 0, main)
			for index, entry in ipairs(tools) do
				entry.button.Position = UDim2.new((index - 1) / #tools, index - 1, 0, lead)
				entry.button.Size = UDim2.new(1 / #tools, -4, 0, tall)
			end
			footer.Size = UDim2.new(1, -16, 0, lead + tall)
		end

		local known, activeSince, flashText, flashUntil, flashGrow = nil, nil, nil, 0, false
		local since, recent = {}, {}
		local function forget(id)
			for index = #recent, 1, -1 do
				if recent[index].id == id then
					table.remove(recent, index)
				end
			end
		end

		-- a short message whenever a feature changes; the edge takes the accent meanwhile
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
					-- a feature that starts gets a moment: its name lights up briefly
					flashText, flashUntil = message, now + 1.8
					flashGrow = message:sub(-3) == " on"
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
					meter.value.Text = clockText(current)
				else
					meter.value.Text = tostring(math.floor(current + 0.5))
				end
				tone(meter.value, "TextColor3", readingSlot(key, current))
			end
		end
		local lastWidth, lastHeight, lastX, lastY = 0, 0, nil, nil
		local lastLive, lastHeading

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
			clock.Text = live and clockText(elapsed) or ""
			-- the words stop short of the time, so a long name never runs under it
			local room = UDim2.new(1, live and -(WORDS_X + CLOCK_WIDTH + 8) or -WORDS_X, 0, 18)
			status.Size = room
			subject.Size = UDim2.new(room.X.Scale, room.X.Offset, 0, 15)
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
					about = "Paused"
				else
					about = ""
				end
			end
			subject.Text = about
			subject.Visible = about ~= ""
			local ratio
			if info and info.target then
				ratio = D.ratio(info.target.health, info.target.maxHealth)
			end
			if not ratio and info and info.segments then
				ratio = info.segments.current / info.segments.total
			end
			progress.Visible = ratio ~= nil
			hero.Size = UDim2.new(1, -16, 0, ratio and 50 or (about ~= "" and 40 or 26))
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

		-- puts a row's line where its short slide has got to
		local function slide(entry, now)
			if not entry.from then
				return
			end
			local passed = (X.instant or window.saver) and 1
				or math.clamp((now - entry.from) / SLIDE_TIME, 0, 1)
			local eased = 1 - (1 - passed) ^ 3
			entry.face.Visible = now >= entry.from or passed == 1
			entry.face.Position = UDim2.fromOffset(math.floor(SLIDE * (1 - eased) + 0.5), 0)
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
						table.insert(listed, { option = option, detail = clockText(now - past.at) .. " ago" })
					end
				end
			else
				for _, option in ipairs(actions) do
					local from = since[option.Id] or now
					table.insert(listed, { option = option, detail = clockText(now - from) })
				end
			end
			local count = math.min(#listed, MAX_ROWS)
			sectionRow.Visible = count > 0
			section.Text = earlier and "Recently on" or "Running"
			local rowHeight = math.max(34, touch and touch + 6 or 0)
			local stopWidth = math.max(52, touch or 0)
			for index, entry in ipairs(rows) do
				local item = index <= count and listed[index] or nil
				local id = item and item.option.Id
				local arrived = id ~= nil and (id ~= entry.id or earlier ~= entry.recent)
				entry.id, entry.recent = id, earlier
				entry.row.Visible = item ~= nil
				entry.row.Size = UDim2.new(1, -16, 0, rowHeight)
				entry.stop.Size = UDim2.fromOffset(stopWidth, touch or 22)
				-- the time column sits just left of the button, the name takes the rest
				local beside = ROW_INSET + stopWidth + 6
				entry.detail.Position = UDim2.new(1, -beside, 0.5, 0)
				entry.name.Size = UDim2.new(1, -(WORDS_X + beside + 44 + 6), 0, 16)
				if item then
					if self.cascade or arrived then
						entry.from = now + (self.cascade and 0.08 or 0) + (index - 1) * STAGGER
						slide(entry, now)
					end
					entry.name.Text = item.option.Title
					entry.detail.Text = item.detail
					entry.stop.Text = earlier and "Start" or "Stop"
					entry.quiet.set(earlier and "Accent" or "Risky", false)
					tone(entry.dot, "BackgroundColor3", earlier and "Outline" or "Accent")
				end
			end
			self.cascade = false
			noteRow.Visible = #listed > count
			note.Text = ("+ %d more in the menu"):format(#listed - count)
		end

		local function drawActions(actions, touch)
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
			-- Resume keeps the accent: the colour says there is something to bring back
			pauseState.set(colour, resumable)
			pauseIcon.Image = X.iconId(resumable and "play" or "power")
		end

		local function contentHeight()
			local content, blocks = 0, 0
			local function add(object)
				if object.Visible then
					content += object.Size.Y.Offset
					blocks += 1
				end
			end
			for _, child in ipairs({ hero, stats, pinBlock, sectionRow, noteRow, vitals, footer }) do
				add(child)
			end
			for _, entry in ipairs(rows) do
				add(entry.row)
			end
			return content + math.max(0, blocks - 1) * 6 + 10
		end

		local function render()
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
			activeSince = live and (activeSince or now) or nil
			local elapsed = live and math.clamp(info and info.elapsed or now - activeSince, 0, 1e10) or 0
			if live ~= lastLive then
				lastLive = live
				tone(liveDot, "BackgroundColor3", live and "Accent" or "Outline")
			end
			tone(edge, "Color", now < flashUntil and "Accent" or "Outline")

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
			local moment = now < flashUntil and flashGrow and not self.open
			tone(title, "TextColor3", moment and "Accent" or "Text")
			if heading ~= lastHeading then
				if lastHeading and not X.instant then
					title.Position = UDim2.fromOffset(LEFT, 3)
					X.tween(title, 0.2, { Position = UDim2.fromOffset(LEFT, 0) })
				end
				lastHeading = heading
			end
			local effects = window.effects
			local ping = effects and effects.ping
			if self.open then
				side.Text = #actions > 0 and (#actions .. " on") or (live and "Live" or "Idle")
			elseif live then
				side.Text = clockText(elapsed)
			else
				side.Text = ping and (ping .. " ms") or "Idle"
			end
			runLight(live)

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
			local mark = 12 -- the loading ring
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
				width = touch and math.max(OPEN_WIDTH, math.ceil(#tools * (touch + 4) + 20)) or OPEN_WIDTH
				drawHero(actions, info, summary, elapsed)
				drawStats(info)
				drawPins(touch)
				drawRows(actions, now, touch)
				drawVitals()
				drawActions(actions, touch)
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
				X.tween(holder, self.open and 0.42 or 0.32, {
					Position = UDim2.new(0.5, x, 0, y),
					Size = UDim2.fromOffset(width, height),
				}, Enum.EasingStyle.Quint)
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
				self:SetOpen(false)
			else
				render()
			end
		end

		scope:Connect(head.Activated, function()
			X.playSound(window, "tick")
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
			if library.ReadOnly then
				say(window, "Audit mode: teleports are switched off.")
				return
			end
			window:Dialog({
				Title = "Server hop",
				Content = "Leave this server and join another one?",
				Buttons = {
					{ Title = "Cancel" },
					{
						Title = "Low player",
						Callback = function()
							hop(window, true)
						end,
					},
					{
						Title = "Server hop",
						Callback = function()
							if library.onServerHop then
								X.call("server hop", library.onServerHop)
							else
								hop(window, false)
							end
						end,
					},
				},
			})
		end)
		press(copyTool.button, function()
			if library.Streamer then
				say(window, "The Job ID is hidden in streamer mode.")
				return
			end
			say(window, X.copy(game.JobId) and "Job ID copied." or "Clipboard unavailable.")
		end)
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
			-- the ring makes one turn in 0.9 s while something runs; it is the only loop on the island,
			-- and it holds still under Reduce UI motion and Performance saver
			if live and not (X.instant or window.saver) then
				for _, spin in ipairs(spins) do
					spin.Rotation = now / 0.9 % 1 * 360
				end
			end
			if self.open then
				for _, entry in ipairs(rows) do
					slide(entry, now)
				end
			end
		end)
		return self
	end
end
