-- Core: services, cleanup scopes, named theme slots, fonts, instance helpers, drag and popups.
do
	X.Players = game:GetService("Players")
	X.RunService = game:GetService("RunService")
	X.TweenService = game:GetService("TweenService")
	X.HttpService = game:GetService("HttpService")
	X.Input = game:GetService("UserInputService")
	-- an auto executed script can start before the player exists
	while not X.Players.LocalPlayer do
		task.wait()
	end
	X.player = X.Players.LocalPlayer

	-- ---- cleanup scopes ----
	local Scope = {}
	Scope.__index = Scope
	function X.scope()
		return setmetatable({ items = {}, dead = false }, Scope)
	end
	local function release(item)
		local kind = typeof(item)
		if kind == "function" then
			item()
		elseif kind == "Instance" then
			item:Destroy()
		elseif kind == "thread" then
			task.cancel(item)
		else
			item:Disconnect()
		end
	end
	function Scope:Add(item)
		if self.dead then
			pcall(release, item)
		else
			table.insert(self.items, item)
		end
		return item
	end
	function Scope:Connect(event, callback)
		return self:Add(event:Connect(callback))
	end
	function Scope:Destroy()
		if self.dead then
			return
		end
		self.dead = true
		for index = #self.items, 1, -1 do
			pcall(release, self.items[index])
		end
		table.clear(self.items)
	end

	-- ---- errors and callbacks ----
	X.errors = {}
	function X.report(where, problem)
		table.insert(X.errors, { where = where, message = tostring(problem) })
		if #X.errors > 30 then
			table.remove(X.errors, 1)
		end
		warn(("[Exorion] %s: %s"):format(where, tostring(problem)))
		if X.onError then
			pcall(X.onError, where, tostring(problem))
		end
	end
	-- runs immediately, may yield, and never takes the interface down with it
	function X.call(where, callback, ...)
		if not callback then
			return
		end
		local packed = table.pack(...)
		task.spawn(function()
			local ok, problem = xpcall(function()
				callback(table.unpack(packed, 1, packed.n))
			end, function(err)
				return debug.traceback(tostring(err), 2)
			end)
			if not ok then
				X.report(where, problem)
			end
		end)
	end

	-- ---- theme: every painted property is bound to a named slot ----
	X.SLOTS = {
		"Background",
		"Panel",
		"Element",
		"Hover",
		"Outline",
		"Accent",
		"Accent2",
		"Text",
		"DimText",
		"Risky",
	}
	local function theme(list)
		local result = {}
		for index, slot in ipairs(X.SLOTS) do
			result[slot] = Color3.fromHex(list[index])
		end
		return result
	end
	--                  Background Panel     Element   Hover     Outline   Accent    Accent2   Text      DimText   Risky
	X.PRESETS = {
		Sakura = theme({
			"09090B",
			"121214",
			"1A1A1E",
			"242429",
			"2C2C32",
			"F4B6C8",
			"E58FA8",
			"F1F1F3",
			"8E8E94",
			"FF6450",
		}),
		Mint = theme({
			"090D0C",
			"0F1413",
			"161D1B",
			"1E2725",
			"252F2C",
			"30C99A",
			"1F9E86",
			"E9EFED",
			"7F8C88",
			"FF6450",
		}),
		Mono = theme({
			"0B0B0C",
			"121214",
			"1A1A1D",
			"232327",
			"2B2B30",
			"EDEDED",
			"A8A8A8",
			"EFEFEF",
			"8B8B8F",
			"FF6450",
		}),
		Blue = theme({
			"0B0B0E",
			"121216",
			"1A1A1F",
			"23232A",
			"2B2B33",
			"3B82F6",
			"6366F1",
			"ECECF1",
			"85858F",
			"FF6450",
		}),
		Blush = theme({
			"100B0D",
			"171114",
			"20181C",
			"2A2025",
			"34282E",
			"F28CB1",
			"C96BD8",
			"F6ECF0",
			"96858C",
			"FF6450",
		}),
		Crimson = theme({
			"0F0A0B",
			"170F11",
			"211619",
			"2B1D21",
			"37262B",
			"F4495D",
			"C0264B",
			"F7EAEC",
			"998286",
			"FFA23A",
		}),
		Ember = theme({
			"0F0C09",
			"17130F",
			"211B16",
			"2B241D",
			"372E25",
			"F59331",
			"E8552D",
			"F5EEE7",
			"968A7E",
			"FF5050",
		}),
		Forest = theme({
			"0A0D09",
			"11150F",
			"181E15",
			"21281D",
			"2A3325",
			"7CC355",
			"3F9A5B",
			"ECF2E8",
			"85907F",
			"FF6450",
		}),
		Lavender = theme({
			"0D0B12",
			"14111B",
			"1C1826",
			"262132",
			"30293F",
			"A98BFA",
			"7C6CF2",
			"EFECF8",
			"8C859C",
			"FF6450",
		}),
		Ocean = theme({
			"0A0F18",
			"101724",
			"182131",
			"202B3F",
			"2B394F",
			"4FD1E8",
			"3B82F6",
			"EAF2FC",
			"8394AC",
			"FF6450",
		}),
		Amethyst = theme({
			"100C19",
			"171125",
			"21193A",
			"2C2249",
			"39305B",
			"B684FF",
			"7F5AF0",
			"F2EDFF",
			"9A8CB8",
			"FF6450",
		}),
		Emerald = theme({
			"08110D",
			"0D1A14",
			"15271E",
			"1D3428",
			"274534",
			"48E09A",
			"1FAF7A",
			"EBFCF4",
			"7FA794",
			"FF6450",
		}),
		Black = theme({
			"0B0B0B",
			"101010",
			"1A1A1A",
			"242424",
			"303030",
			"E8E8E8",
			"BDBDBD",
			"F5F5F5",
			"969696",
			"FF6450",
		}),
		White = theme({
			"F4F5F8",
			"FFFFFF",
			"EBEDF2",
			"DFE2EA",
			"D2D6E0",
			"286EEB",
			"6A4CF0",
			"16181E",
			"5F6573",
			"D93025",
		}),
	}
	-- Every layer stands a clear step above the one under it: page, card, control, control under the
	-- pointer. The steps are mixed toward the text colour, so each theme keeps its own tint.
	-- X.FLAT_PRESETS keeps the lists as written: saved colours are compared with them (70_settings).
	local STEPS = { Panel = 0.03, Element = 0.065, Hover = 0.1, Outline = 0.1, DimText = 0.14 }
	local LIGHT_STEPS = { Background = 0.04, Element = 0.02, Hover = 0.05, Outline = 0.08, DimText = 0.14 }
	X.FLAT_PRESETS = {}
	for name, colours in pairs(X.PRESETS) do
		X.FLAT_PRESETS[name] = table.clone(colours)
		for slot, amount in pairs(name == "White" and LIGHT_STEPS or STEPS) do
			colours[slot] = colours[slot]:Lerp(colours.Text, amount)
		end
	end
	X.PRESET_NAMES = {
		"Mono",
		"Sakura",
		"Mint",
		"Blue",
		"Blush",
		"Crimson",
		"Ember",
		"Forest",
		"Lavender",
		"Ocean",
		"Amethyst",
		"Emerald",
		"Black",
		"White",
	}

	-- the look a panel starts with until the user picks another theme
	X.DEFAULT_THEME = "Mono"
	X.colors = table.clone(X.PRESETS[X.DEFAULT_THEME])
	X.logoTheme = X.DEFAULT_THEME
	local bound = {} -- instance -> { property -> slot }
	local texts = {} -- instance -> weight
	local displays = {} -- title instance -> its text size in the body font
	local painters = {}
	local watched = {}
	-- running tweens, by instance; declared here so a repaint can see them
	local motions = setmetatable({}, { __mode = "k" })

	local function watch(object)
		if watched[object] then
			return
		end
		watched[object] = object.Destroying:Connect(function()
			bound[object], texts[object], displays[object], watched[object] = nil, nil, nil, nil
			X.stopMotion(object)
		end)
	end

	function X.bind(object, property, slot)
		watch(object)
		bound[object] = bound[object] or {}
		bound[object][property] = slot
		object[property] = X.colors[slot]
		return object
	end

	-- the theme slot a property follows, or nil
	function X.slotOf(object, property)
		local slots = bound[object]
		return slots and slots[property]
	end

	function X.unbind(object, property)
		if bound[object] then
			bound[object][property] = nil
		end
	end

	-- a painter runs now and after every theme change; returns a function that removes it
	function X.paint(callback)
		table.insert(painters, callback)
		callback()
		return function()
			local index = table.find(painters, callback)
			if index then
				table.remove(painters, index)
			end
		end
	end

	function X.repaint()
		for object, slots in pairs(bound) do
			-- a colour still fading toward the old theme would land on it after this repaint,
			-- so the fade is finished now and the new colour wins
			local motion = motions[object]
			if motion then
				for property in pairs(slots) do
					if motion.goal[property] ~= nil then
						X.stopMotion(object)
						for key, value in pairs(motion.goal) do
							object[key] = value
						end
						break
					end
				end
			end
			for property, slot in pairs(slots) do
				object[property] = X.colors[slot]
			end
		end
		for _, callback in ipairs(table.clone(painters)) do
			local ok, problem = pcall(callback)
			if not ok then
				X.report("theme", problem)
			end
		end
	end

	-- ---- fonts ----
	X.FONTS = {
		Roboto = "rbxasset://fonts/families/Roboto.json",
		Gotham = "rbxasset://fonts/families/GothamSSm.json",
		["Builder Sans"] = "rbxasset://fonts/families/BuilderSans.json",
		["Source Sans"] = "rbxasset://fonts/families/SourceSansPro.json",
		Ubuntu = "rbxasset://fonts/families/Ubuntu.json",
		Mono = "rbxasset://fonts/families/RobotoMono.json",
	}
	X.FONT_NAMES = { "Roboto", "Gotham", "Builder Sans", "Source Sans", "Ubuntu", "Mono", "Game" }
	X.fontFamily = X.FONTS.Roboto
	-- titles (window name, card titles, banner titles) can use a display face of their own.
	-- Each has a size factor so a wide face takes about the same room as the body font.
	local function display(file, scale)
		return { family = "rbxasset://fonts/families/" .. file .. ".json", scale = scale }
	end
	X.DISPLAY_FONTS = {
		Michroma = display("Michroma", 0.88),
		Montserrat = display("Montserrat", 0.95),
		Oswald = display("Oswald", 1.05),
		["Titillium Web"] = display("TitilliumWeb", 1),
		Sarpanch = display("Sarpanch", 0.95),
		Jura = display("Jura", 1),
		Zekton = display("Zekton", 1),
		["Builder Extended"] = display("BuilderExtended", 0.9),
		["Denk One"] = display("DenkOne", 0.95),
		["Fredoka One"] = display("FredokaOne", 0.95),
		["Press Start 2P"] = display("PressStart2P", 0.7),
	}
	X.DISPLAY_FONT_NAMES = {
		"Same as text",
		"Michroma",
		"Montserrat",
		"Oswald",
		"Titillium Web",
		"Sarpanch",
		"Jura",
		"Zekton",
		"Builder Extended",
		"Denk One",
		"Fredoka One",
		"Press Start 2P",
	}
	-- nil: titles use the body font (the default)
	X.displayFamily, X.displayScale = nil, 1

	-- The family most of the game's own on-screen text uses, or nil if it can't be read.
	function X.gameFont()
		local player = game:GetService("Players").LocalPlayer
		local gui = player and player:FindFirstChildOfClass("PlayerGui")
		if not gui then
			return nil
		end
		local counts, best, bestCount = {}, nil, 0
		for _, object in ipairs(gui:GetDescendants()) do
			if object:IsA("TextLabel") or object:IsA("TextButton") then
				local ok, family = pcall(function()
					return object.FontFace.Family
				end)
				if
					ok
					and family ~= ""
					and family ~= X.FONTS.Mono
					and not family:find("LegacyArial", 1, true)
				then
					-- text you can see counts three times as much as hidden templates
					local weight = (object.Visible and object.AbsoluteSize.X > 0) and 3 or 1
					counts[family] = (counts[family] or 0) + weight
					if counts[family] > bestCount then
						best, bestCount = family, counts[family]
					end
				end
			end
		end
		return best
	end

	-- name: one of X.FONT_NAMES, "Game" for the game's own font, or a font family path
	function X.setFont(name)
		local family = X.FONTS[name]
		if name == "Game" then
			family = X.gameFont()
		elseif not family and type(name) == "string" and name:find("^rbxasset") then
			family = name
		end
		if family and not pcall(Font.new, family) then
			family = nil
		end
		X.fontFamily = family or X.FONTS.Roboto
		for object, weight in pairs(texts) do
			object.FontFace = Font.new(displays[object] and X.displayFamily or X.fontFamily, weight)
		end
	end

	-- name: one of X.DISPLAY_FONT_NAMES; "Same as text" puts titles back in the body font
	function X.setDisplayFont(name)
		local face = X.DISPLAY_FONTS[name]
		X.displayFamily, X.displayScale = face and face.family, face and face.scale or 1
		for object, size in pairs(displays) do
			object.FontFace = Font.new(X.displayFamily or X.fontFamily, texts[object])
			object.TextSize = math.floor(size * X.displayScale + 0.5)
		end
	end

	X.TEXT_SCALE = 1.12

	-- ---- instances ----
	local DEFAULTS = {
		Frame = { BorderSizePixel = 0 },
		ScrollingFrame = {
			BorderSizePixel = 0,
			BackgroundTransparency = 1,
			ScrollBarThickness = 3,
			ScrollingDirection = Enum.ScrollingDirection.Y,
		},
		TextLabel = { BorderSizePixel = 0, BackgroundTransparency = 1, Text = "", TextSize = 13 },
		TextButton = { BorderSizePixel = 0, AutoButtonColor = false, Text = "", TextSize = 13 },
		TextBox = {
			BorderSizePixel = 0,
			BackgroundTransparency = 1,
			ClearTextOnFocus = false,
			Text = "",
			TextSize = 13,
		},
		ImageLabel = { BorderSizePixel = 0, BackgroundTransparency = 1 },
		ImageButton = { BorderSizePixel = 0, BackgroundTransparency = 1, AutoButtonColor = false },
	}
	local TEXTUAL = { TextLabel = true, TextButton = true, TextBox = true }

	-- properties.Theme = { BackgroundColor3 = "Panel" }; properties.Weight picks the font weight;
	-- properties.Display = true makes it a title in the display font;
	-- properties.Face is a Font of its own that no font setting changes
	function X.make(class, properties, parent)
		local object = Instance.new(class)
		for key, value in pairs(DEFAULTS[class] or {}) do
			object[key] = value
		end
		local slots, weight, display, face = nil, Enum.FontWeight.Regular, false, nil
		for key, value in pairs(properties or {}) do
			if key == "Theme" then
				slots = value
			elseif key == "Weight" then
				weight = value
			elseif key == "Display" then
				display = value == true
			elseif key == "Face" then
				face = value
			else
				object[key] = value
			end
		end
		if TEXTUAL[class] then
			-- every text size in the library is a design size; this makes them all a little bigger
			object.TextSize = math.floor(object.TextSize * X.TEXT_SCALE + 0.5)
			watch(object)
			if face then
				object.FontFace = face
			else
				texts[object] = weight
				object.FontFace = Font.new(X.fontFamily, weight)
			end
			if display then
				displays[object] = object.TextSize
				object.FontFace = Font.new(X.displayFamily or X.fontFamily, weight)
				object.TextSize = math.floor(object.TextSize * X.displayScale + 0.5)
			end
			-- Roblox's Text Size setting would push text out of its card: cap it at the
			-- design size. The window's UI scale can enlarge it where the screen has room;
			-- narrow screens, the dashboard and notifications stay at the design size.
			local cap = Instance.new("UITextSizeConstraint")
			cap.MaxTextSize = object.TextSize
			cap.Parent = object
			object:GetPropertyChangedSignal("TextSize"):Connect(function()
				cap.MaxTextSize = object.TextSize
			end)
		end
		if slots then
			for property, slot in pairs(slots) do
				X.bind(object, property, slot)
			end
		end
		object.Parent = parent
		return object
	end

	-- corner styles. A scaled corner keeps the radius it was made with in its name ("R7"), so a new
	-- style never drifts; round things (dots, avatars) are left round, unless `follows` is set (knobs)
	X.CORNER_STYLES = { "Soft", "Round", "Sharp" }
	local CORNER_SCALE = { Soft = 1, Round = 1.6, Sharp = 0.3 }
	X.cornerScale = 1

	function X.round(object, radius, follows)
		radius = radius or 7
		local size = object.Size
		local circle = not follows
			and size
			and size.X.Scale == 0
			and size.Y.Scale == 0
			and size.X.Offset > 0
			and size.X.Offset == size.Y.Offset
			and radius * 2 >= size.X.Offset - 1
		X.make("UICorner", {
			Name = circle and "Circle" or ("R" .. radius),
			CornerRadius = UDim.new(0, circle and radius or radius * X.cornerScale),
		}, object)
		return object
	end

	function X.setCorners(root, style)
		X.cornerScale = CORNER_SCALE[style] or 1
		for _, corner in ipairs(root:GetDescendants()) do
			local radius = corner:IsA("UICorner") and tonumber(corner.Name:match("^R([%d%.]+)$"))
			if radius then
				corner.CornerRadius = UDim.new(0, radius * X.cornerScale)
			end
		end
	end

	function X.stroke(object, slot, transparency, thickness)
		return X.make("UIStroke", {
			Thickness = thickness or 1,
			Transparency = transparency or 0,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Theme = { Color = slot or "Outline" },
		}, object)
	end

	function X.list(parent, padding, extra)
		local properties = { Padding = UDim.new(0, padding or 0), SortOrder = Enum.SortOrder.LayoutOrder }
		for key, value in pairs(extra or {}) do
			properties[key] = value
		end
		return X.make("UIListLayout", properties, parent)
	end

	function X.pad(parent, left, top, right, bottom)
		return X.make("UIPadding", {
			PaddingLeft = UDim.new(0, left),
			PaddingTop = UDim.new(0, top or left),
			PaddingRight = UDim.new(0, right or left),
			PaddingBottom = UDim.new(0, bottom or top or left),
		}, parent)
	end

	-- ---- icons ----
	local ICONS = {
		home = 10723407389,
		info = 10723415903,
		swords = 10734975692,
		sword = 10734975486,
		lock = 10723434711,
		sliders = 10734963191,
		scroll = 10734943448,
		clipboard = 10709798792,
		shield = 10734951847,
		hammer = 10723405360,
		crosshair = 10709818534,
		move = 10734900011,
		wrench = 10747383470,
		box = 10709782497,
		user = 10747373176,
		users = 10747373426,
		skull = 10734962068,
		eye = 10723346959,
		["eye-off"] = 10723346871,
		activity = 10709752035,
		["map-pin"] = 10734886004,
		map = 10734886202,
		camera = 10709789686,
		gauge = 10723395708,
		settings = 10734950309,
		folder = 10723387563,
		palette = 10734910430,
		search = 10734943674,
		["chevron-down"] = 10709790948,
		["chevron-right"] = 10709791437,
		["chevron-up"] = 10709791523,
		check = 10709790644,
		x = 10747384394,
		minus = 10734896206,
		pointer = 10734898194,
		star = 10734966248,
		server = 10734949856,
		lightbulb = 10723425852,
		hand = 10723405649,
		chart = 10709770431,
		timer = 10734984606,
		trophy = 10747363809,
		target = 10734977012,
		trending = 10747363465,
		gem = 10723396000,
		coins = 10709811110,
		clock = 10709805144,
		["life-buoy"] = 10723425685,
		heart = 10723406885,
		send = 10734943902,
		layers = 10723424505,
		menu = 10734887784,
		fish = 124360663785796,
		waves = 96340135183647,
		apple = 104349242902442,
		sprout = 10734965572,
		bag = 10734952273,
		package = 10734909540,
		gift = 10723396402,
		monitor = 10734896881,
		list = 10723433811,
		bell = 10709775704,
		alert = 10709753149,
		plus = 10734924532,
		play = 10734923549,
		tag = 10734976528,
		gamepad = 10723395215,
		link = 10723426722,
		copy = 10709812159,
		save = 10734941499,
		trash = 10747362241,
		refresh = 10734933222,
		power = 10734930466,
		maximize = 10734886496,
	}
	function X.iconId(name)
		if type(name) == "number" then
			return "rbxassetid://" .. name
		end
		if type(name) ~= "string" or name == "" then
			return nil
		end
		if name:match("^rbx") then
			return name
		end
		return ICONS[name] and ("rbxassetid://" .. ICONS[name]) or nil
	end
	function X.icon(parent, name, size, slot, properties)
		local base = {
			Image = X.iconId(name) or X.iconId("layers"),
			Size = UDim2.fromOffset(size, size),
			Theme = { ImageColor3 = slot or "DimText" },
		}
		for key, value in pairs(properties or {}) do
			base[key] = value
		end
		return X.make("ImageLabel", base, parent)
	end

	-- an accent icon on a tinted tile: marks a card, in the menu and on the dashboard
	function X.iconTile(parent, name, size, iconSize, position)
		local tile = X.round(
			X.make("Frame", {
				Name = "CardIconTile",
				Position = position,
				Size = UDim2.fromOffset(size, size),
				BackgroundTransparency = 0.82,
				Theme = { BackgroundColor3 = "Accent" },
			}, parent),
			7
		)
		X.stroke(tile, "Accent", 0.65)
		return X.icon(tile, name, iconSize, "Accent", {
			Name = "CardIcon",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
		}),
			tile
	end

	-- ---- motion ----
	X.instant = false
	function X.stopMotion(object)
		local motion = motions[object]
		if motion then
			motions[object] = nil
			if motion.tween.Cancel then
				motion.tween:Cancel()
			end
		end
	end
	function X.setInstant(value)
		X.instant = value == true
		if X.instant then
			for object, motion in pairs(motions) do
				X.stopMotion(object)
				for key, current in pairs(motion.goal) do
					object[key] = current
				end
			end
		end
	end
	function X.tween(object, seconds, goal, style)
		X.stopMotion(object)
		if X.instant or not X.TweenService then
			for key, value in pairs(goal) do
				object[key] = value
			end
			return
		end
		local tween =
			X.TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Quint), goal)
		watch(object)
		motions[object] = { tween = tween, goal = goal }
		if tween.Completed then
			tween.Completed:Once(function()
				if motions[object] and motions[object].tween == tween then
					motions[object] = nil
				end
			end)
		end
		tween:Play()
	end

	-- moves a themed colour across instead of snapping to it
	function X.fade(object, property, slot, seconds)
		local from = object[property]
		X.bind(object, property, slot)
		if X.instant then
			return
		end
		local goal = object[property]
		object[property] = from
		X.tween(object, seconds or 0.2, { [property] = goal })
	end

	-- grows a UIScale back to full size
	function X.pop(scaler, from, full, seconds, style)
		full = full or 1
		X.stopMotion(scaler)
		if X.instant then
			scaler.Scale = full
			return
		end
		scaler.Scale = full * from
		X.tween(scaler, seconds or 0.32, { Scale = full }, style or Enum.EasingStyle.Quint)
	end

	-- a pressed control: shrinks quickly while held, then springs back a little past full size
	function X.pressable(scope, object, scaler, amount)
		amount = amount or 0.96
		local function release()
			X.tween(scaler, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
		end
		scope:Connect(object.InputBegan, function(input)
			if X.isPress(input) and not X.instant then
				X.tween(scaler, 0.07, { Scale = amount }, Enum.EasingStyle.Quad)
			end
		end)
		scope:Connect(object.InputEnded, release)
		scope:Connect(object.MouseLeave, release)
	end

	-- a short lift of the accent colour on a control that was just used; it settles back by itself
	function X.confirm(object, property)
		if X.instant then
			return
		end
		local rest = object[property]
		object[property] = X.colors.Accent:Lerp(rest, 0.5)
		X.tween(object, 0.4, { [property] = rest })
	end

	-- briefly lights up a reading that just changed
	function X.flash(label)
		if X.instant then
			return
		end
		X.stopMotion(label)
		label.TextColor3 = X.colors.Accent
		X.tween(label, 0.7, { TextColor3 = X.colors.Text })
	end

	-- turns an arrow into the direction its new picture points
	function X.spin(icon, from)
		X.stopMotion(icon)
		if X.instant then
			icon.Rotation = 0
			return
		end
		icon.Rotation = from
		X.tween(icon, 0.3, { Rotation = 0 }, Enum.EasingStyle.Quint)
	end

	-- ---- pointer input ----
	function X.resizeGrip(parent, name)
		local grip = X.make("TextButton", {
			Name = name,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.fromScale(1, 1),
			Size = UDim2.fromOffset(22, 22),
			ZIndex = 8,
		}, parent)
		for index = 1, 3 do
			X.round(
				X.make("Frame", {
					Size = UDim2.fromOffset(3, 3),
					Position = UDim2.new(1, -20 + index * 4, 1, -4 - index * 4),
					Theme = { BackgroundColor3 = "DimText" },
				}, grip),
				2
			)
		end
		return grip
	end

	function X.isPress(input)
		return input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
	end

	-- Follows exactly the pointer that started on `handle`, even outside of it.
	function X.drag(scope, handle, start, move, finish)
		local active
		scope:Connect(handle.InputBegan, function(input)
			if active or not X.isPress(input) then
				return
			end
			if start and start(input) == false then
				return
			end
			local mouse = input.UserInputType == Enum.UserInputType.MouseButton1
			local from = input.Position
			local changed, ended, gone
			local function stop(cancelled)
				if not active then
					return
				end
				active = nil
				changed:Disconnect()
				ended:Disconnect()
				gone:Disconnect()
				if finish then
					finish(cancelled)
				end
			end
			active = stop
			changed = X.Input.InputChanged:Connect(function(other)
				if other == input or (mouse and other.UserInputType == Enum.UserInputType.MouseMovement) then
					move(other.Position - from, other.Position)
				end
			end)
			ended = X.Input.InputEnded:Connect(function(other)
				if other == input or (mouse and other.UserInputType == Enum.UserInputType.MouseButton1) then
					stop(false)
				end
			end)
			gone = handle.Destroying:Connect(function()
				stop(true)
			end)
			move(Vector3.zero, input.Position)
		end)
		scope:Add(function()
			if active then
				active(true)
			end
		end)
	end

	-- a soft circle spreading from where the button was pressed
	function X.ripple(scope, button)
		scope:Connect(button.InputBegan, function(input)
			if X.instant or not X.isPress(input) then
				return
			end
			-- Roblox can only clip to a rectangle, so a circle spreading in a rounded button would
			-- poke out of its corners. A rounded button lights up as a whole and fades instead.
			local corner = button:FindFirstChildOfClass("UICorner")
			if corner and (corner.CornerRadius.Offset >= 4 or corner.CornerRadius.Scale > 0) then
				local glow = X.make("Frame", {
					Name = "Ripple",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 0.78,
					Theme = { BackgroundColor3 = "Accent" },
				}, button)
				X.make("UICorner", { CornerRadius = corner.CornerRadius }, glow)
				X.tween(glow, 0.45, { BackgroundTransparency = 1 })
				task.delay(0.5, function()
					glow:Destroy()
				end)
				return
			end
			button.ClipsDescendants = true
			local at, size = button.AbsolutePosition, button.AbsoluteSize
			local x = math.clamp((input.Position.X - at.X) / math.max(1, size.X), 0, 1)
			local y = math.clamp((input.Position.Y - at.Y) / math.max(1, size.Y), 0, 1)
			local circle = X.round(
				X.make("Frame", {
					Name = "Ripple",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(x, y),
					Size = UDim2.fromOffset(6, 6),
					BackgroundTransparency = 0.7,
					Theme = { BackgroundColor3 = "Accent" },
				}, button),
				999
			)
			local reach = math.max(size.X, size.Y) * 2
			X.tween(circle, 0.5, { Size = UDim2.fromOffset(reach, reach), BackgroundTransparency = 1 })
			task.delay(0.55, function()
				circle:Destroy()
			end)
		end)
	end

	-- toggles that are doing something right now, in the order they were added
	function X.activeActions(library)
		local result = {}
		for _, id in ipairs(library.order) do
			local option = library.Options[id]
			if option and option.Type == "Toggle" and option.Action and option.Value == true then
				table.insert(result, option)
			end
		end
		return result
	end

	function X.inside(object, point)
		local at, size = object.AbsolutePosition, object.AbsoluteSize
		return point.X >= at.X and point.X <= at.X + size.X and point.Y >= at.Y and point.Y <= at.Y + size.Y
	end

	-- true when the object and every ancestor up to the ScreenGui is visible
	function X.shown(object)
		while object and object:IsA("GuiObject") do
			if not object.Visible then
				return false
			end
			object = object.Parent
		end
		return object ~= nil
	end

	function X.commas(number)
		local text = tostring(math.floor(tonumber(number) or 0))
		return (text:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^(%-?),", "%1"))
	end

	function X.duration(seconds)
		local total = math.max(0, math.floor(seconds))
		if total >= 3600 then
			return ("%dh %02dm"):format(total // 3600, total % 3600 // 60)
		end
		return ("%dm %02ds"):format(total // 60, total % 60)
	end

	-- a live readout of time: 2:08, or 1:04:09 past the hour (the island and the watermark)
	function X.clockText(seconds)
		local whole = math.max(0, math.floor(seconds))
		local hours, minutes, rest = whole // 3600, (whole % 3600) // 60, whole % 60
		if hours > 0 then
			return ("%d:%02d:%02d"):format(hours, minutes, rest)
		end
		return ("%d:%02d"):format(minutes, rest)
	end

	function X.finite(value)
		return type(value) == "number" and value == value and math.abs(value) < math.huge
	end

	function X.copy(text)
		local write = setclipboard or toclipboard
		return type(write) == "function" and pcall(write, text)
	end
end
