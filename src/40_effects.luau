-- Appearance and screen extras: gradients, wallpaper, pattern, dim, weather, cursor,
-- and the watermark.
do
	-- where downloaded pictures and sounds are kept: the panel's Hub assets folder, or the
	-- shared ExorionHub one
	function X.assetDir()
		return X.assetFolder or "ExorionHub/assets"
	end
	-- makes every folder along a path that is not there yet
	function X.makeFolders(path)
		if type(makefolder) ~= "function" then
			return
		end
		local built = ""
		for part in path:gmatch("[^/]+") do
			built = built == "" and part or (built .. "/" .. part)
			if not (type(isfolder) == "function" and isfolder(built)) then
				makefolder(built)
			end
		end
	end

	-- turns a saved file into a content id. Some executors copy the workspace path under a
	-- deep ExtraContent folder and hit Windows' 260-character limit ("Failed to publish asset
	-- file"); when direct publishing fails, publish through a short temporary copy at the
	-- workspace root and remove that copy once registered.
	function X.registerAsset(file)
		local register = getcustomasset or getsynasset
		if type(register) ~= "function" then
			return nil
		end
		local function publish(path)
			local ok, asset = pcall(register, path)
			if ok and type(asset) == "string" and asset:find("^rbxasset") then
				return asset
			end
			return nil
		end
		local asset = publish(file)
		if asset or type(readfile) ~= "function" or type(writefile) ~= "function" then
			return asset
		end
		local extension = file:match("(%.%w+)$")
		if not extension then
			return nil
		end
		local readOk, bytes = pcall(readfile, file)
		if not readOk or type(bytes) ~= "string" or #bytes == 0 then
			return nil
		end
		local key = file:gsub("\\", "/")
		local hash = 5381
		for index = 1, #key do
			hash = (hash * 33 + key:byte(index)) % 4294967296
		end
		local stage = ("ex-%08x%s"):format(hash, extension)
		local copied = pcall(writefile, stage, bytes)
		if copied then
			asset = publish(stage)
			if type(delfile) == "function" then
				pcall(delfile, stage)
			end
		end
		return asset
	end

	local function resolveImage(source)
		source = tostring(source or ""):match("^%s*(.-)%s*$")
		if source == "" then
			return ""
		end
		local id = source:match("^rbxassetid://(%d+)$") or source:match("^(%d+)$")
		if id then
			return "rbxassetid://" .. id
		end
		if not source:match("^https?://[^/%s]+[^%s]*$") or #source > 2048 then
			return nil, "use rbxassetid://ID or a direct http(s) image link"
		end
		local register = getcustomasset or getsynasset
		if type(register) ~= "function" or type(writefile) ~= "function" then
			return nil, "image links are unavailable here; use rbxassetid://ID"
		end
		-- saved as <assets>/images/<name>-<hash>.<png|jpg>, named after the link's file and
		-- tagged by the whole link (a new ?v= is a new picture); a saved one is reused
		local hash = 5381
		for index = 1, #source do
			hash = (hash * 33 + source:byte(index)) % 4294967296
		end
		local name = (source:gsub("[%?#].*$", ""):match("([^/]+)$") or "image")
			:gsub("%.%w+$", "")
			:gsub("[^%w_%-]", "")
			:sub(1, 40)
		local base = ("%s/images/%s-%06x"):format(
			X.assetDir(),
			name ~= "" and name or "image",
			hash % 16777216
		)
		if type(isfile) == "function" then
			for _, extension in ipairs({ "png", "jpg" }) do
				local file = base .. "." .. extension
				local found, saved = pcall(isfile, file)
				local asset = found and saved and X.registerAsset(file)
				if asset then
					return asset
				end
			end
		end
		local ok, bytes = pcall(function()
			-- selene: allow(incorrect_standard_library_use)
			return game:HttpGet(source)
		end)
		if not ok or type(bytes) ~= "string" or #bytes == 0 or #bytes > 12 * 1024 * 1024 then
			return nil, "could not download that image (12 MB limit)"
		end
		local extension = bytes:sub(1, 4) == "\137PNG" and "png"
			or bytes:sub(1, 3) == "\255\216\255" and "jpg"
		if not extension then
			return nil, "the link must point at a PNG or JPG file"
		end
		local saved, asset = pcall(function()
			X.makeFolders(X.assetDir() .. "/images")
			local file = base .. "." .. extension
			writefile(file, bytes)
			return assert(X.registerAsset(file))
		end)
		if not saved then
			return nil, "could not open the downloaded image"
		end
		return asset
	end
	X.resolveImage = resolveImage

	X.PATTERNS = { "None", "Dots", "Grid", "Diagonal" }
	X.WEATHER = { "Off", "Snow", "Rain", "Petals", "Hearts", "Stars", "Leaves" }
	X.CORNERS = { "Top Left", "Top Right", "Bottom Left", "Bottom Right" }

	-- Liquid Glass, in one place: how see-through every kind of surface is. The fills keep the
	-- theme's own dark (or light) colours, so small text stays readable over a bright game.
	-- Nothing else sets a glass transparency.
	X.GLASS = {
		window = 0.12,
		sidebar = 0.1, -- over its own plate, so it reads as solid
		card = 0.28, -- cards, over the window
		tile = 0.4, -- small cards on the island and dashboard
		tileHover = 0.25,
		control = 0.3, -- buttons, boxes and switched-off switches
		-- what sits right on the game: island, dashboard, quick bar, key list. Nearly solid, since the
		-- blur never reaches the game's own 2D text behind them
		float = 0.04,
		popup = 0.02, -- lists that open over other controls
		dialog = 0.08,
		notice = 0.12,
		sheen = 0.95,
		sidebarSheen = 0.92, -- the sidebar carries the stronger tinted reflection
		sidebarBand = 0.96,
	}

	function X.effects(window)
		local scope = window.scope
		local GLASS = X.GLASS
		local state = {
			accentGradient = false,
			windowGradient = false,
			shimmer = false,
			angle = 45,
			wallpaperDim = 0.7,
			pattern = "None",
			patternStrength = 0.12,
			dim = false,
			weather = "Off",
			weatherArea = "Inside UI",
			weatherMinimized = false,
			weatherAmount = 1,
			weatherSize = 1,
			cursor = false,
			watermark = false,
			watermarkAt = "Top Right",
		}
		window.effects = state

		-- Glass is UI-only: a satin reflection over the fill and a brighter upper rim.
		-- the bright curved highlight along the top, like light caught on a glass edge
		local function specular(parent, radius, depth)
			local band = X.round(
				X.make("Frame", {
					Name = "GlassSpecular",
					Visible = false,
					BackgroundColor3 = Color3.new(1, 1, 1),
					BackgroundTransparency = GLASS.sheen,
					Size = UDim2.new(1, -4, 0, 28),
					Position = UDim2.fromOffset(2, 2),
					ZIndex = depth,
				}, parent),
				radius
			)
			X.make("UIGradient", {
				Rotation = 90,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.15),
					NumberSequenceKeypoint.new(0.5, 0.75),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}, band)
			return band
		end
		local function glassLayer(surface, parent, radius, depth)
			local sheen = X.round(
				X.make("Frame", {
					Name = "GlassSheen",
					Visible = false,
					BackgroundTransparency = GLASS.sheen,
					Size = UDim2.fromScale(1, 1),
					ZIndex = depth,
				}, parent),
				radius
			)
			local reflection = X.make("UIGradient", {
				Rotation = 72,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(0.42, 0.82),
					NumberSequenceKeypoint.new(0.68, 1),
					NumberSequenceKeypoint.new(1, 0.8),
				}),
			}, sheen)
			local rim = X.make("UIStroke", {
				Name = "GlassRim",
				Enabled = false,
				Thickness = 1.5,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				BorderStrokePosition = Enum.BorderStrokePosition.Inner,
			}, surface)
			-- lit top-left, dark in the middle, a faint bounce light bottom-right
			local edge = X.make("UIGradient", {
				Rotation = 45,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.02),
					NumberSequenceKeypoint.new(0.3, 0.7),
					NumberSequenceKeypoint.new(0.7, 0.88),
					NumberSequenceKeypoint.new(1, 0.4),
				}),
			}, rim)
			local band = specular(parent, radius, depth)
			return { sheen = sheen, reflection = reflection, rim = rim, edge = edge, band = band }
		end
		local glass = {
			glassLayer(window.surface, window.decor, 12, 5),
			glassLayer(window.sidebar, window.sidebar, 16, 0),
		}
		local white = Color3.new(1, 1, 1)
		scope:Add(X.paint(function()
			local accent, secondary = X.colors.Accent, X.colors.Accent2
			for _, layer in ipairs(glass) do
				layer.sheen.BackgroundColor3 = white
				layer.reflection.Color = ColorSequence.new(white, secondary:Lerp(white, 0.55))
				layer.rim.Color = white
				layer.edge.Color = ColorSequence.new(accent:Lerp(white, 0.58), secondary)
			end
		end))
		glass[2].sheen.BackgroundTransparency = GLASS.sidebarSheen
		glass[2].band.BackgroundTransparency = GLASS.sidebarBand
		-- an opaque plate under the raised sidebar, so the tabs behind it never show through
		local plate = X.round(
			X.make("Frame", {
				Name = "GlassPlate",
				Visible = false,
				Position = window.sidebar.Position,
				Size = window.sidebar.Size,
				ZIndex = 5,
				BackgroundTransparency = 0.04,
				Theme = { BackgroundColor3 = "Background" },
			}, window.root),
			16
		)
		-- Window:_layout resizes it with the sidebar, or it would stay full width after a
		-- collapse and hide the left of the pages.
		window.sidebarPlate = plate
		-- the island and dashboard join in: a sheen over their fill, no extra rim
		local extras = {}
		state.glassOn = false
		-- see: a name from X.GLASS ("float" when left out) or a transparency of your own
		function state.addGlass(frame, radius, see)
			see = GLASS[see] or tonumber(see) or GLASS.float
			local sheen = X.round(
				X.make("Frame", {
					Name = "GlassSheen",
					Visible = state.glassOn,
					BackgroundTransparency = GLASS.sheen,
					BackgroundColor3 = white,
					Size = UDim2.fromScale(1, 1),
					ZIndex = 0,
				}, frame),
				radius
			)
			local reflection = X.make("UIGradient", {
				Rotation = 72,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(0.42, 0.82),
					NumberSequenceKeypoint.new(0.68, 1),
					NumberSequenceKeypoint.new(1, 0.8),
				}),
			}, sheen)
			table.insert(extras, {
				frame = frame,
				see = see,
				sheen = sheen,
				reflection = reflection,
				band = specular(frame, radius, 0),
			})
			frame.BackgroundTransparency = state.glassOn and see or 0
		end
		for _, frame in ipairs(window.glassQueue or {}) do
			state.addGlass(frame, 8, "popup")
		end
		window.glassQueue = nil
		scope:Add(X.paint(function()
			for _, item in ipairs(extras) do
				item.reflection.Color = ColorSequence.new(white, X.colors.Accent2:Lerp(white, 0.55))
			end
		end))
		-- cards sitting on a glass panel: a see-through fill in the theme's own colour with light
		-- caught on the top edge only (a full outline reads as a wireframe). No child frames, so a
		-- card's own layout is never disturbed.
		local tiles = {}
		local function paintTile(tile)
			local on = state.glassOn
			if tile.card then
				-- Card opacity owns the fill of the menu's cards, with glass on or off
				tile.frame.BackgroundTransparency = window.cardTransparency or tile.solid
			elseif tile.slot then
				X.bind(tile.frame, "BackgroundColor3", on and "Element" or tile.slot)
				tile.frame.BackgroundTransparency = on and GLASS.tile or tile.solid
			end
			if tile.rim then
				if not tile.ownEdge then
					X.bind(tile.rim, "Color", on and "Text" or "Outline")
				end
				tile.rim.Transparency = on and 0.65 or tile.rimSolid
				tile.shine.Enabled = on
			end
		end
		function state.edgeSlot()
			return state.glassOn and "Text" or "Outline"
		end
		-- notifications and dialogs are short-lived and sit on the game, not on the frosted
		-- window: glass makes them see-through but keeps a dark base so the words stay readable
		function state.glassSurface(frame, see)
			if not state.glassOn then
				return
			end
			frame.BackgroundTransparency = GLASS[see] or see
			local rim = frame:FindFirstChildOfClass("UIStroke")
			if rim then
				X.bind(rim, "Color", "Text")
				rim.Transparency = 0.6
			end
		end
		-- controls inside a card (buttons, dropdowns, switches) follow the "Element" colour: on
		-- glass they turn translucent too, and go back to what they were when glass is off
		local frosted = setmetatable({}, { __mode = "k" })
		function state.frost(object)
			-- a switch turns accent when on: it is frosted only while off, so two switches
			-- that are both on always look the same, whatever they were when glass came on
			if object.Name == "SwitchBox" then
				local off = X.slotOf(object, "BackgroundColor3") == "Element"
				object.BackgroundTransparency = (state.glassOn and off) and GLASS.control or 0
				return
			end
			if frosted[object] == nil then
				if
					not state.glassOn
					or not (object:IsA("Frame") or object:IsA("TextButton") or object:IsA("TextBox"))
					or object.BackgroundTransparency > 0.5
					-- a button under the pointer is still an Element control, only hovered
					or (
						X.slotOf(object, "BackgroundColor3") ~= "Element"
						and X.slotOf(object, "BackgroundColor3") ~= "Hover"
					)
				then
					return
				end
				frosted[object] = object.BackgroundTransparency
			end
			object.BackgroundTransparency = state.glassOn and GLASS.control or frosted[object]
		end
		function state.frostAll()
			for _, section in ipairs(window.sections) do
				for _, object in ipairs(section.Root:GetDescendants()) do
					state.frost(object)
				end
			end
			if not state.glassOn then
				for object in pairs(frosted) do
					state.frost(object)
				end
			end
		end
		-- slot: the fill's usual colour, or false when the caller paints the fill itself.
		-- ownEdge: the outline's colour carries state, so the caller colours it.
		-- card: a card of the menu, whose fill follows the Card opacity setting.
		function state.addGlassTile(frame, slot, ownEdge, card)
			local rim = frame:FindFirstChildOfClass("UIStroke")
			local tile = {
				frame = frame,
				slot = if slot == nil then "Panel" else slot,
				ownEdge = ownEdge,
				card = card,
				solid = frame.BackgroundTransparency or 0,
				rim = rim,
				rimSolid = rim and rim.Transparency,
				shine = rim and X.make("UIGradient", {
					Enabled = false,
					Rotation = 90,
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0),
						NumberSequenceKeypoint.new(0.3, 0.85),
						NumberSequenceKeypoint.new(1, 1),
					}),
				}, rim),
			}
			table.insert(tiles, tile)
			paintTile(tile)
		end
		-- the frost: Roblox cannot blur behind one panel, so the 3D view is blurred while open
		local blur
		local BLUR_FADE = 0.3
		state.glassBlur, state.blurStrength = true, 18
		function state.refreshBlur()
			local wanted = state.glassOn and state.glassBlur and window.visible ~= false and not state.saver
			if wanted then
				if not blur then
					pcall(function()
						local made = Instance.new("BlurEffect")
						made.Name = "ExorionGlassBlur"
						made.Size = 0
						made.Parent = game:GetService("Lighting")
						blur = made
					end)
				end
				if blur then
					X.tween(blur, BLUR_FADE, { Size = state.blurStrength })
				end
			elseif blur then
				-- a new blur is made if the menu opens again before this one has faded out
				local old = blur
				blur = nil
				X.tween(old, BLUR_FADE, { Size = 0 })
				if X.instant then
					old:Destroy()
				else
					task.delay(BLUR_FADE, function()
						old:Destroy()
					end)
				end
			end
		end
		scope:Add(function()
			if blur then
				X.stopMotion(blur)
				blur:Destroy()
				blur = nil
			end
		end)
		function state.setGlass(enabled, transparency)
			window.surface.BackgroundTransparency = enabled and (GLASS.window + transparency * 0.5)
				or transparency
			-- the Window opacity slider lands here on every step: only a real switch repaints the rest
			if enabled == state.glassOn then
				return
			end
			state.glassOn = enabled
			state.refreshBlur()
			window.sidebar.BackgroundTransparency = enabled and GLASS.sidebar or 0
			plate.Visible = enabled
			window.surfaceEdge.Enabled = not enabled
			window.sidebarEdge.Enabled = not enabled
			for _, layer in ipairs(glass) do
				layer.sheen.Visible = enabled
				layer.band.Visible = enabled
				layer.rim.Enabled = enabled
			end
			for _, tile in ipairs(tiles) do
				paintTile(tile)
			end
			state.frostAll()
			for _, item in ipairs(extras) do
				item.sheen.Visible = enabled
				item.band.Visible = enabled
				item.frame.BackgroundTransparency = enabled and item.see or 0
			end
		end

		-- ---- wallpaper, window gradient and pattern ----
		local decor = window.decor
		local wallpaper = X.round(
			X.make("ImageLabel", {
				Name = "Wallpaper",
				Visible = false,
				Size = UDim2.fromScale(1, 1),
				ScaleType = Enum.ScaleType.Crop,
				ZIndex = 1,
			}, decor),
			12
		)
		local shade = X.round(
			X.make("Frame", {
				Visible = false,
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Color3.new(0, 0, 0),
				ZIndex = 2,
			}, decor),
			12
		)
		local tint = X.round(
			X.make("Frame", {
				Name = "WindowGradient",
				Visible = false,
				Size = UDim2.fromScale(1, 1),
				ZIndex = 3,
				Theme = { BackgroundColor3 = "Accent" },
			}, decor),
			12
		)
		local tintGradient = X.make("UIGradient", { Transparency = NumberSequence.new(0.82, 1) }, tint)
		local pattern = X.make("Frame", {
			Name = "Pattern",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ClipsDescendants = true,
			ZIndex = 4,
		}, decor)

		function state.setWallpaper(source)
			local image, problem = resolveImage(source)
			if not image then
				return false, problem
			end
			wallpaper.Image = image
			wallpaper.Visible = image ~= ""
			shade.Visible = image ~= ""
			shade.BackgroundTransparency = 1 - state.wallpaperDim
			return true
		end
		function state.setWallpaperDim(value)
			state.wallpaperDim = value
			shade.BackgroundTransparency = 1 - value
		end

		function state.drawPattern()
			pattern:ClearAllChildren()
			if state.pattern == "None" then
				return
			end
			local width, height = 1200, 800
			local function mark(properties)
				properties.BackgroundTransparency = 1 - state.patternStrength
				properties.Theme = { BackgroundColor3 = "Accent" }
				return X.make("Frame", properties, pattern)
			end
			if state.pattern == "Dots" then
				for x = 20, width, 40 do
					for y = 20, height, 40 do
						mark({ Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(2, 2) })
					end
				end
			elseif state.pattern == "Grid" then
				for x = 32, width, 32 do
					mark({ Position = UDim2.fromOffset(x, 0), Size = UDim2.new(0, 1, 1, 0) })
				end
				for y = 32, height, 32 do
					mark({ Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 1) })
				end
			else
				for x = -height, width, 34 do
					mark({
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromOffset(x + height / 2, height / 2),
						Size = UDim2.fromOffset(1, height * 1.5),
						Rotation = 45,
					})
				end
			end
		end

		-- ---- accent gradient ----
		local fills = {}
		local function paintFill(entry)
			if state.accentGradient then
				X.unbind(entry.object, "BackgroundColor3")
				entry.object.BackgroundColor3 = Color3.new(1, 1, 1)
				entry.gradient.Color = ColorSequence.new(X.colors.Accent, X.colors.Accent2)
				entry.gradient.Rotation = state.angle - 45
			else
				X.bind(entry.object, "BackgroundColor3", "Accent")
			end
			entry.gradient.Enabled = state.accentGradient
		end
		function window.accentFill(object)
			local entry = { object = object, gradient = X.make("UIGradient", { Enabled = false }, object) }
			table.insert(fills, entry)
			paintFill(entry)
		end
		function state.refreshGradients()
			for _, entry in ipairs(fills) do
				paintFill(entry)
			end
			tint.Visible = state.windowGradient
			tintGradient.Rotation = state.angle
		end
		scope:Add(X.paint(state.refreshGradients))

		-- ---- dim ----
		local dim = X.make("Frame", {
			Name = "Dim",
			Visible = false,
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.45,
		}, window.backdrop)

		-- ---- weather ----
		local inside = X.make("Frame", {
			Name = "WeatherInside",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ClipsDescendants = true,
			ZIndex = 7,
		}, window.surface)
		local outside = X.make("Frame", {
			Name = "WeatherScreen",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ClipsDescendants = true,
			ZIndex = 2,
		}, window.backdrop)
		local particles = {}
		local random = Random.new()
		local GLYPH = { Hearts = "♥", Stars = "☆", Leaves = "◆" }
		function state.buildWeather()
			for _, particle in ipairs(particles) do
				particle.object:Destroy()
			end
			table.clear(particles)
			local kind = state.weather
			if kind == "Off" then
				return
			end
			local whole = state.weatherArea == "Whole screen"
			local parent = whole and outside or inside
			local count = math.floor((whole and 70 or 34) * state.weatherAmount)
			for _ = 1, count do
				local size = state.weatherSize * random:NextNumber(0.7, 1.4)
				local object
				if GLYPH[kind] then
					object = X.make("TextLabel", {
						Text = GLYPH[kind],
						TextSize = math.floor(12 * size),
						Size = UDim2.fromOffset(16, 16),
						TextTransparency = 0.35,
						Theme = { TextColor3 = kind == "Leaves" and "Accent2" or "Accent" },
					}, parent)
				else
					local w, h = 4 * size, 4 * size
					if kind == "Rain" then
						w, h = 1, 12 * size
					elseif kind == "Petals" then
						w, h = 7 * size, 4 * size
					end
					object = X.round(
						X.make("Frame", {
							Size = UDim2.fromOffset(w, h),
							BackgroundTransparency = 0.3,
							Theme = { BackgroundColor3 = kind == "Snow" and "Text" or "Accent" },
						}, parent),
						4
					)
				end
				table.insert(particles, {
					object = object,
					x = random:NextNumber(),
					y = random:NextNumber(),
					fall = random:NextNumber(0.06, 0.14) * (kind == "Rain" and 5 or 1),
					sway = random:NextNumber(0, 6.28),
					spin = (kind == "Petals" or kind == "Leaves") and random:NextNumber(-120, 120) or 0,
				})
			end
		end

		-- ---- cursor ----
		local pointer = X.icon(window.cursorLayer, "pointer", 18, "Accent", { Visible = false })
		local hidMouse = false
		local function restoreMouse()
			if hidMouse then
				hidMouse = false
				X.Input.MouseIconEnabled = true
			end
			pointer.Visible = false
		end
		scope:Add(restoreMouse)

		-- ---- watermark ----
		-- a small pill: hub name, fps and ping. Pressed, it opens into a card with more
		-- readings; pressed again, it closes. It grows away from the corner it sits in.
		local WARN = Color3.fromRGB(235, 148, 28)
		local mark = X.round(
			X.make("TextButton", {
				Name = "Watermark",
				Visible = false,
				AutomaticSize = Enum.AutomaticSize.XY,
				Size = UDim2.fromOffset(0, 0),
				Theme = { BackgroundColor3 = "Panel" },
			}, window.noticeLayer),
			8
		)
		X.stroke(mark, "Outline", 0.35)
		-- Liquid Glass sits on the pill; the readings live in an inner frame, so the list
		-- layout never picks up the glass layers
		state.addGlass(mark, 8, "float")
		local inner = X.make("Frame", {
			Name = "WatermarkBody",
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.XY,
			Size = UDim2.fromOffset(0, 0),
		}, mark)
		X.pad(inner, 10, 6)
		X.list(inner, 6)
		local row = X.make("Frame", {
			Name = "WatermarkRow",
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 16),
			LayoutOrder = 1,
		}, inner)
		X.list(row, 8, {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		})
		X.make("TextLabel", {
			Text = window.title,
			TextSize = 12,
			Weight = Enum.FontWeight.SemiBold,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 16),
			LayoutOrder = 2,
			Theme = { TextColor3 = "Text" },
		}, row)
		-- fixed-width slots, so the pill does not twitch as the numbers change
		local function readout(order, width)
			return X.make("TextLabel", {
				RichText = true,
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left,
				Size = UDim2.fromOffset(width, 16),
				LayoutOrder = order,
				Theme = { TextColor3 = "Text" },
			}, row)
		end
		local fpsText, pingText = readout(3, 52), readout(4, 56)
		local chevron = X.icon(row, "chevron-down", 12, "DimText", { LayoutOrder = 5 })

		-- the open card: one line per reading, the name dim on the left, the value on the right
		local details = X.make("Frame", {
			Name = "WatermarkDetails",
			Visible = false,
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			LayoutOrder = 2,
		}, inner)
		X.list(details, 2)
		local lines = {}
		for index, caption in ipairs({ "Players", "Session", "Server age", "Memory" }) do
			local line = X.make(
				"Frame",
				{ BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 16), LayoutOrder = index },
				details
			)
			X.make("TextLabel", {
				Text = caption,
				TextSize = 11,
				TextXAlignment = Enum.TextXAlignment.Left,
				Size = UDim2.fromScale(0.5, 1),
				Theme = { TextColor3 = "DimText" },
			}, line)
			lines[caption] = {
				frame = line,
				value = X.make("TextLabel", {
					TextSize = 11,
					TextXAlignment = Enum.TextXAlignment.Right,
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.fromScale(1, 0),
					Size = UDim2.fromScale(0.5, 1),
					Theme = { TextColor3 = "Text" },
				}, line),
			}
		end
		state.watermarkOpen = false
		-- the open card closes by itself after a few seconds, so it never sits on the player list
		local WATERMARK_OPEN_TIME, opening = 6, 0
		function state.setWatermarkOpen(open)
			state.watermarkOpen = open == true
			details.Visible = state.watermarkOpen
			X.tween(chevron, 0.2, { Rotation = state.watermarkOpen and 180 or 0 })
			if not state.watermarkOpen then
				return
			end
			state.drawWatermarkDetails()
			opening += 1
			local this = opening
			task.delay(WATERMARK_OPEN_TIME, function()
				if this == opening and state.watermarkOpen and not window.scope.dead then
					state.setWatermarkOpen(false)
				end
			end)
		end
		scope:Connect(mark.Activated, function()
			state.setWatermarkOpen(not state.watermarkOpen)
		end)

		-- a reading stays in the text colour until it is poor (same limits as the island)
		local function readingTone(label, slot)
			if slot == "Warn" then
				X.unbind(label, "TextColor3")
				label.TextColor3 = WARN
			else
				X.bind(label, "TextColor3", slot)
			end
		end
		local function show(label, value, unit, slot)
			label.Text = ('%s <font color="#%s">%s</font>'):format(value, X.colors.DimText:ToHex(), unit)
			readingTone(label, slot)
		end
		local opened = os.clock()
		local function drawDetails()
			-- as wide as the top row: lines that sized to the card would let it grow without end
			details.Size = UDim2.fromOffset(math.max(row.AbsoluteSize.X, 160), 0)
			local players = #X.Players:GetPlayers()
			lines.Players.value.Text = ("%d/%d"):format(players, X.Players.MaxPlayers)
			lines.Session.value.Text = X.clockText(os.clock() - opened)
			local aged, age = pcall(function()
				return game:GetService("Workspace").DistributedGameTime
			end)
			lines["Server age"].value.Text = aged and tonumber(age) and X.clockText(age) or "--"
			-- not every executor allows reading memory; the line goes away instead of lying
			local measured, memory = pcall(function()
				return game:GetService("Stats"):GetTotalMemoryUsageMb()
			end)
			lines.Memory.frame.Visible = measured and tonumber(memory) ~= nil
			lines.Memory.value.Text = lines.Memory.frame.Visible and (math.floor(memory + 0.5) .. " MB") or ""
		end
		state.drawWatermarkDetails = drawDetails
		local CORNER = {
			["Top Left"] = { Vector2.new(0, 0), UDim2.fromOffset(12, 60) },
			["Top Right"] = { Vector2.new(1, 0), UDim2.new(1, -12, 0, 60) },
			["Bottom Left"] = { Vector2.new(0, 1), UDim2.new(0, 12, 1, -12) },
			["Bottom Right"] = { Vector2.new(1, 1), UDim2.new(1, -12, 1, -12) },
		}
		local frames, since = 0, os.clock()
		state.fps, state.ping = 0, nil
		local function sample()
			local now = os.clock()
			state.fps = math.floor(frames / math.max(now - since, 0.001) + 0.5)
			frames, since = 0, now
			local ok, ping = pcall(function()
				return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()
			end)
			state.ping = ok and math.floor(ping + 0.5) or nil
			mark.Visible = state.watermark
			if not state.watermark then
				return
			end
			local fps, ms = state.fps, state.ping
			show(fpsText, fps, "fps", fps >= 50 and "Text" or (fps >= 30 and "Warn" or "Risky"))
			show(
				pingText,
				ms or "--",
				"ms",
				(not ms or ms <= 120) and "Text" or (ms <= 220 and "Warn" or "Risky")
			)
			if state.watermarkOpen then
				drawDetails()
			end
			local at = CORNER[state.watermarkAt] and state.watermarkAt or "Top Right"
			local corner = CORNER[at]
			mark.AnchorPoint, mark.Position = corner[1], corner[2]
			-- top right sits in Roblox's top bar, at its right end, so it never covers the
			-- player list; without room there it keeps the corner below the bar
			if at == "Top Right" then
				pcall(function()
					local service = game:GetService("GuiService")
					local free = service.TopbarInset
					local height = mark.AbsoluteSize.Y > 0 and mark.AbsoluteSize.Y or 28
					local width = mark.AbsoluteSize.X
					local collapsed = state.watermarkOpen and 28 or height
					assert(free.Height >= collapsed and free.Width >= width + 16, "no room")
					local inset = service:GetGuiInset()
					local layer = window.noticeLayer.AbsolutePosition
					local top = free.Min.Y + math.floor((free.Height - collapsed) / 2)
					mark.Position =
						UDim2.fromOffset(free.Max.X - 8 - inset.X - layer.X, top - inset.Y - layer.Y)
				end)
			end
		end
		state.sample = sample
		local alive = true
		scope:Add(function()
			alive = false
		end)
		task.spawn(function()
			-- the island and Home read these numbers too: a failed reading is reported once and skipped
			local reported = false
			while alive do
				local ok, problem = pcall(state.sample)
				if not ok and not reported then
					reported = true
					X.report("watermark", problem)
				end
				task.wait(0.5)
			end
		end)

		scope:Connect(X.RunService.RenderStepped, function(step)
			frames += 1
			step = math.min(tonumber(step) or 0.016, 0.1)
			dim.Visible = state.dim and window.visible
			local showCursor = state.cursor and window.visible and X.Input.MouseEnabled == true
			if showCursor then
				-- the mouse is measured from the screen corner, the layer from below the top bar
				local at = X.Input:GetMouseLocation()
					- game:GetService("GuiService"):GetGuiInset()
					- window.cursorLayer.AbsolutePosition
				pointer.Position = UDim2.fromOffset(at.X - 3, at.Y - 2)
				pointer.Visible = true
				if X.Input.MouseIconEnabled then
					X.Input.MouseIconEnabled = false
					hidMouse = true
				end
			elseif pointer.Visible then
				restoreMouse()
			end
			inside.Visible = not state.saver
			if state.saver then
				outside.Visible = false
				return
			end
			-- screen-wide weather may stay on after the menu is minimized
			local weathered = window.visible
				or (state.weatherMinimized and state.weatherArea == "Whole screen")
			outside.Visible = weathered
			if state.shimmer and state.accentGradient and window.visible then
				local offset = Vector2.new((os.clock() * 0.6) % 2 - 1, 0)
				for _, entry in ipairs(fills) do
					entry.gradient.Offset = offset
				end
			end
			if #particles > 0 then
				if weathered then
					local clock = os.clock()
					for _, particle in ipairs(particles) do
						particle.y += particle.fall * step
						if particle.y > 1.03 then
							particle.y, particle.x = -0.03, random:NextNumber()
						end
						particle.object.Position =
							UDim2.fromScale(particle.x + math.sin(clock + particle.sway) * 0.012, particle.y)
						if particle.spin ~= 0 then
							particle.object.Rotation = (clock * particle.spin) % 360
						end
					end
				end
			end
		end)
		return state
	end
end
