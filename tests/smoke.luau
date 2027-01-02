-- Offline test: runs the real built demo (library included) against a minimal fake engine.
-- It catches runtime errors and logic faults. It cannot judge how anything looks.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local task = require("@lune/task")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local failures = {}
local function check(condition, message)
	if not condition then
		table.insert(failures, message)
	end
end
task.delay(900, function()
	print("FAIL timed out: " .. table.concat(failures, "; "))
	process.exit(1)
end)

local SIGNALS = {}
for _, name in ipairs({
	"Activated",
	"Heartbeat",
	"RenderStepped",
	"Destroying",
	"DescendantAdded",
	"ChildAdded",
	"InputBegan",
	"InputChanged",
	"InputEnded",
	"MouseEnter",
	"MouseLeave",
	"Focused",
	"FocusLost",
	"TouchLongPress",
	"PlayerAdded",
	"PlayerRemoving",
}) do
	SIGNALS[name] = true
end
local function signal()
	local listeners = {}
	return {
		Connect = function(_, callback)
			local listener = { callback = callback, alive = true }
			table.insert(listeners, listener)
			return {
				Disconnect = function()
					listener.alive = false
					local at = table.find(listeners, listener)
					if at then
						table.remove(listeners, at)
					end
				end,
			}
		end,
		Fire = function(_, ...)
			for _, listener in ipairs(table.clone(listeners)) do
				if listener.alive then
					listener.callback(...)
				end
			end
		end,
	}
end

local fakes = setmetatable({}, { __mode = "k" })
local methods = {}
local function reparent(self, value)
	local before = self._props.Parent
	if before then
		local at = table.find(before._children, self)
		if at then
			table.remove(before._children, at)
		end
	end
	self._props.Parent = value
	if value then
		table.insert(value._children, self)
	end
end
local GUI = {
	Frame = true,
	ScrollingFrame = true,
	TextLabel = true,
	TextButton = true,
	TextBox = true,
	ImageLabel = true,
	ViewportFrame = true,
}
local function new(className, name, props)
	local object = { _class = className, _children = {}, _props = props or {} }
	local p = object._props
	p.Name = name or className
	if GUI[className] then
		p.Visible = true
		p.Text = ""
		p.Position = roblox.UDim2.new()
		p.Size = roblox.UDim2.new()
		p.AbsolutePosition = roblox.Vector2.new(0, 0)
		p.AbsoluteSize = roblox.Vector2.new(200, 30)
		p.CanvasPosition = roblox.Vector2.new(0, 0)
		p.BackgroundTransparency = 0
	elseif className == "UIListLayout" then
		p.AbsoluteContentSize = roblox.Vector2.new(200, 100)
	end
	setmetatable(object, {
		__index = function(self, key)
			local value = rawget(self, "_props")[key]
			if value ~= nil then
				return value
			end
			if methods[key] then
				return methods[key]
			end
			if SIGNALS[key] then
				local created = signal()
				rawget(self, "_props")[key] = created
				return created
			end
			return nil
		end,
		__newindex = function(self, key, value)
			if key == "Parent" then
				reparent(self, value)
			else
				self._props[key] = value
				-- like the engine: tell listeners the text size changed
				local changes = key == "TextSize" and self._props._changes
				if changes and changes.TextSize then
					changes.TextSize:Fire()
				end
			end
		end,
	})
	fakes[object] = true
	return object
end
function methods:GetChildren()
	return table.clone(self._children)
end
function methods:GetDescendants()
	local all = {}
	for _, child in ipairs(self._children) do
		table.insert(all, child)
		table.move(child:GetDescendants(), 1, #child:GetDescendants(), #all + 1, all)
	end
	return all
end
function methods:FindFirstChild(name)
	for _, child in ipairs(self._children) do
		if child.Name == name then
			return child
		end
	end
	return nil
end
function methods:WaitForChild(name)
	return self:FindFirstChild(name)
end
function methods:FindFirstChildOfClass(className)
	for _, child in ipairs(self._children) do
		if child._class == className then
			return child
		end
	end
	return nil
end
function methods:IsA(className)
	return self._class == className
		or (className == "GuiObject" and GUI[self._class] == true)
		or (className == "GuiButton" and self._class == "TextButton")
end
function methods:IsDescendantOf(ancestor)
	local current = self.Parent
	while current do
		if current == ancestor then
			return true
		end
		current = current.Parent
	end
	return false
end
function methods:GetPropertyChangedSignal(property)
	self._props._changes = self._props._changes or {}
	local changes = self._props._changes
	changes[property] = changes[property] or signal()
	return changes[property]
end
function methods:Destroy()
	if self._props._dead then
		return
	end
	self._props._dead = true
	if self._props.Destroying then
		self._props.Destroying:Fire()
	end
	for _, child in ipairs(self:GetChildren()) do
		child:Destroy()
	end
	reparent(self, nil)
end
function methods:ClearAllChildren()
	for _, child in ipairs(self:GetChildren()) do
		child:Destroy()
	end
end
function methods:CaptureFocus() end
function methods:ReleaseFocus() end

local services = {}
local function service(name)
	services[name] = services[name] or new(name, name)
	return services[name]
end
local camera = new("Camera", "Camera", { ViewportSize = roblox.Vector2.new(1920, 1080) })
local workspace = new("Workspace", "workspace", { CurrentCamera = camera })
local game = new("DataModel", "game", { GameId = 1, PlaceId = 2, JobId = "job" })
game._props.GetService = function(_, name)
	return service(name)
end
-- offline, except for the theme logos and the robot
game._props.HttpGet = function(_, address)
	assert(
		address:find("/assets/aperture/%w+%.png$")
			or address:find("/assets/robot%-v1%.png$")
			or address == "https://cdn.discordapp.com/avatars/123456789012345678/a_0f3c.png?size=128",
		"offline"
	)
	return "\137PNG\r\n\26\n"
end
local players = service("Players")
local player = new("Player", "tester123", { UserId = 42 })
player.Parent = players
new("PlayerGui", "PlayerGui").Parent = player
players._props.LocalPlayer = player
players._props.MaxPlayers = 12
players._props.GetPlayers = function()
	return { player }
end
service("HttpService")._props.JSONEncode = function(_, value)
	return serde.encode("json", value)
end
service("HttpService")._props.JSONDecode = function(_, text)
	return serde.decode("json", text)
end
local input = service("UserInputService")
input._props.TouchEnabled = false
input._props.MouseEnabled = true
input._props.MouseIconEnabled = true
input._props.GetFocusedTextBox = function()
	return nil
end
input._props.IsKeyDown = function()
	return false
end
input._props.IsMouseButtonPressed = function()
	return false
end
service("GuiService")._props.GetGuiInset = function()
	return roblox.Vector2.new(0, 58), roblox.Vector2.new(0, 0)
end
input._props.GetMouseLocation = function()
	return roblox.Vector2.new(10, 10)
end
service("TweenService")._props.Create = function(_, object, _, goal)
	return {
		Play = function()
			for key, value in pairs(goal) do
				object[key] = value
			end
		end,
	}
end

local files, folders, clipboard = {}, {}, nil
local maxAssetPath = nil
local environment = {}
local warnings = {}
local function load()
	local globals = {
		game = game,
		workspace = workspace,
		task = task,
		typeof = function(value)
			if fakes[value] then
				return "Instance"
			end
			return typeof(value)
		end,
		Vector2 = roblox.Vector2,
		Vector3 = roblox.Vector3,
		CFrame = roblox.CFrame,
		Color3 = roblox.Color3,
		ColorSequence = roblox.ColorSequence,
		ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
		NumberSequence = roblox.NumberSequence,
		NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
		UDim = roblox.UDim,
		UDim2 = roblox.UDim2,
		Rect = roblox.Rect,
		Enum = roblox.Enum,
		Font = roblox.Font,
		TweenInfo = {
			new = function()
				return {}
			end,
		},
		Random = {
			new = function()
				return {
					NextNumber = function(_, low, high)
						low, high = low or 0, high or 1
						return low + (high - low) * math.random()
					end,
				}
			end,
		},
		Instance = {
			new = function(class)
				return new(class)
			end,
		},
		warn = function(...)
			table.insert(warnings, table.concat({ ... }, " "))
		end,
		getgenv = function()
			return environment
		end,
		isfile = function(path)
			return files[path] ~= nil
		end,
		readfile = function(path)
			return files[path]
		end,
		writefile = function(path, text)
			files[path] = text
		end,
		getcustomasset = function(path)
			assert(not maxAssetPath or #path <= maxAssetPath, "Failed to publish asset file")
			assert(files[path]:sub(1, 8) == "\137PNG\r\n\26\n", "invalid embedded PNG")
			return "rbxasset://" .. path
		end,
		delfile = function(path)
			files[path] = nil
		end,
		isfolder = function(path)
			return folders[path] == true
		end,
		makefolder = function(path)
			folders[path] = true
		end,
		listfiles = function(folder)
			local result = {}
			for path in pairs(files) do
				if path:sub(1, #folder + 1) == folder .. "/" then
					table.insert(result, path)
				end
			end
			return result
		end,
		setclipboard = function(text)
			clipboard = text
		end,
	}
	local source = fs.readFile("dist/ExorionDemo.luau") .. "\nreturn Exorion, window"
	return luau.load(source, { debugName = "demo", environment = globals, injectGlobals = true })()
end

-- the previous panel's look is carried over on first run
local root = "ExorionPanel/universe-1"
files[root .. "/panel.json"] =
	serde.encode("json", { extra = { theme = "Ocean", appearance = { cardOpacity = 80 } } })

local started, library, window = pcall(load)
if not started then
	print("FAIL startup: " .. tostring(library))
	process.exit(1)
end
task.wait(0.3)

local function find(name)
	local result
	for _, object in ipairs(window.gui:GetDescendants()) do
		if object.Name == name and object._class == "TextButton" then
			result = object
		end
	end
	return result
end
local function click(name)
	local button = find(name)
	check(button ~= nil, "missing button: " .. name)
	if button then
		button.Activated:Fire()
		task.wait()
	end
end
local function set(id, value)
	local option = library.Options[id]
	check(option ~= nil, "missing control: " .. id)
	return option and option:SetValue(value)
end
local function value(id)
	return library.Options[id] and library.Options[id].Value
end
local function read(path)
	return files[path] and serde.decode("json", files[path]) or {}
end

check(window.ready, "window did not become ready")
local names = {}
for _, tab in ipairs(window.tabs) do
	table.insert(names, tab.title)
end
check(
	table.concat(names, ",") == "Home,Controls,Dashboard Demo,Settings",
	"unexpected tabs: " .. table.concat(names, ",")
)
check(window.selected == window.tabs[1], "Home is not selected on start")
check(
	value("ThemeColor") == "Ocean" and value("CardOpacity") == 80,
	"old panel.json look was not carried over"
)
for index in ipairs(window.tabs) do
	check(window:SelectTab(index, true), "tab did not open: " .. index)
end

-- the overlays stay up for these checks; hiding them has its own test below
set("ExorionHideOverlays", false)

-- controls
local settingsTab = window.tabs[4]
check(
	window.HomeTab == window.tabs[1] and #window.HomeTab.sections == 4,
	"shared Home missing or has extra cards"
)
do
	local function named(name)
		return window.gui:FindFirstChild(name)
			or (function()
				for _, object in ipairs(window.gui:GetDescendants()) do
					if object.Name == name then
						return object
					end
				end
			end)()
	end
	window:SelectTab(settingsTab, true)
	local pinPicker = library.Options.ExorionPins
	local pinField = pinPicker.Frame:FindFirstChild("Field")
	pinField.Activated:Fire()
	local pinPopup = window.popups[#window.popups].frame
	local pinSearch
	for _, object in ipairs(pinPopup:GetDescendants()) do
		if object.Name == "OptionSearch" then
			pinSearch = object
			break
		end
	end
	check(
		#pinPicker.Values <= 6 and pinSearch and pinSearch.Parent.Visible,
		"pin search missing for a short list"
	)
	if pinSearch then
		pinSearch.Text = "DeMo RuN"
		pinSearch:GetPropertyChangedSignal("Text"):Fire()
		local found = false
		for _, object in ipairs(pinPopup:GetDescendants()) do
			if object.Name == "DemoRun" then
				found = true
				object.Activated:Fire()
				break
			end
		end
		check(
			found and value("ExorionPins").DemoRun and pinSearch.Text == "DeMo RuN",
			"pin search did not filter by title or keep its query"
		)
		set("ExorionPins", {})
	end
	window:ClosePopups()
	set("ExorionPins", { DemoRun = true })
	-- no floating overlays any more: pins live in the island, running features too
	for _, object in ipairs(window.noticeLayer:GetDescendants()) do
		check(
			object.Name ~= "PinRail"
				and object.Name ~= "PinnedButtons"
				and object.Name ~= "QuickAccessOverlays",
			"a removed floating overlay is back: " .. object.Name
		)
	end
	check(
		library.Options.ExorionShowActive == nil and library.Options.ExorionShowKeys == nil,
		"the removed Running/Keybinds overlay switches are back"
	)
	-- Home has no Favorites or Quick actions cards; the profile column holds Welcome and Server
	local columns = { {}, {} }
	for _, section in ipairs(window.HomeTab.sections) do
		table.insert(columns[section.column], section.title)
	end
	check(
		library.Options.ExorionFavorites == nil and window.RefreshShortcuts == nil,
		"the removed favorites are back"
	)
	check(
		table.concat(columns[1], ",") == "Welcome,Server" and table.concat(columns[2], ",") == "Status,Tip",
		"Home layout changed: " .. table.concat(columns[1], ",") .. " | " .. table.concat(columns[2], ",")
	)
	window:SetPosition(roblox.Vector2.new(-900, 9999))
	check(
		window.position.X >= 0
			and window.position.Y + window.root.Size.Y.Offset * window.scale <= window:Viewport().Y + 0.01,
		"drag bounds left part of the window outside the viewport"
	)
	local old = window.gui.AbsoluteSize
	window.gui.AbsoluteSize = roblox.Vector2.new(375, 700)
	window:Fit(true)
	local target = window:TouchTarget()
	check(window:Viewport().X == 375 and target * window.scale >= 44, "safe bounds or minimum touch target")
	check(
		pinField.Size.Y.Offset * window.scale >= 44 and settingsTab.button.Size.Y.Offset * window.scale >= 44,
		"compact controls too small"
	)
	window:SelectTab(settingsTab, true)
	pinField.AbsoluteSize = roblox.Vector2.new(240, 44)
	pinField.AbsolutePosition = roblox.Vector2.new(100, 670)
	pinField.Activated:Fire()
	local popup = window.popups[#window.popups].frame
	check(
		popup.Position.Y.Offset + popup.Size.Y.Offset * window.scale <= 700,
		"popup extends below the safe area"
	)
	local swatch = library.Options.Color_Accent.Frame:FindFirstChild("Swatch")
	check(swatch.Size.X.Offset * window.scale >= 44, "compact color swatch too small")
	local dialog = window:Dialog({ Title = "Size check", Buttons = { { Title = "SizeCheck" } } })
	for _, object in ipairs(window.gui:GetDescendants()) do
		if object.Name == "SizeCheck" then
			check(object.Parent.Size.Y.Offset >= 44, "compact dialog buttons too small")
		end
	end
	dialog.Close()
	window.gui.AbsoluteSize = roblox.Vector2.new(900, 400)
	window:Fit(true)
	window:_placeRestore(roblox.Vector2.new(850, 350))
	window.gui.AbsoluteSize = roblox.Vector2.new(375, 700)
	window:Fit(true)
	check(window.restore.Position.X.Offset <= 375 - 46, "rotation stranded the restore button off screen")
	window.gui.AbsoluteSize = old
	window:Fit(true)
	check(
		#window.popups == 0 and not window:TouchTarget(),
		"resize did not close popup or restore desktop controls"
	)
	-- responsive scaling across phones and desktop resolutions
	local savedTouch, savedMouse = input._props.TouchEnabled, input._props.MouseEnabled
	input._props.TouchEnabled, input._props.MouseEnabled = true, false
	window.gui.AbsoluteSize = roblox.Vector2.new(844, 390)
	window:Fit(true)
	check(
		window.scale < 0.9
			and window.sidebarWidth == 60
			and window.header.Size.Y.Offset <= window.headingHeight + 2
			and window.root.Size.Y.Offset * window.scale <= 390,
		"landscape phone should scale down cleanly with icon sidebar and single-row header"
	)
	input._props.TouchEnabled, input._props.MouseEnabled = savedTouch, savedMouse
	window.gui.AbsoluteSize = roblox.Vector2.new(1280, 720)
	window:Fit(true)
	local scale720 = window.scale
	window.gui.AbsoluteSize = roblox.Vector2.new(1920, 1022)
	window:Fit(true)
	local scale1080 = window.scale
	window.gui.AbsoluteSize = roblox.Vector2.new(2560, 1382)
	window:Fit(true)
	local scale1440 = window.scale
	check(
		scale720 < scale1080 and math.abs(scale1080 - 1) <= 0.02 and scale1440 > 1.15 and scale1440 < 1.35,
		("desktop auto-scale out of range: 720p=%.2f 1080p=%.2f 1440p=%.2f"):format(
			scale720,
			scale1080,
			scale1440
		)
	)
	window.gui.AbsoluteSize = old
	window:Fit(true)
	set("ExorionPins", {})
	check(not window.ShowWhatsNew, "release notes API is still exposed")
end
check(window.SettingsTab == settingsTab, "shared Settings missing")
do
	local function press(title)
		for _, object in ipairs(window.gui:GetDescendants()) do
			if object:IsA("TextButton") and object.Name == title then
				object.Activated:Fire()
				return
			end
		end
		error("missing theme action: " .. title)
	end
	local themed = new("TextLabel")
	library:BindTheme(themed, "TextColor3", "Accent")
	local function checkLogo(preset)
		local expected = "rbxasset://ExorionHub/assets/aperture-" .. preset .. ".png"
		check(window.brandImage.Image == expected, "sidebar logo did not follow " .. preset)
		local descendants = window.gui:GetDescendants()
		for _, name in ipairs({ "DashboardLogo", "IslandLogo" }) do
			local image
			for _, object in ipairs(descendants) do
				if object.Name == name then
					image = object
					break
				end
			end
			check(
				image and image.Image == expected and image.BackgroundTransparency == 1,
				name .. " did not follow " .. preset
			)
		end
	end
	local hex = roblox.Color3.fromHex("F012AB")
	checkLogo("Ocean")
	window:SelectTab(settingsTab, true)
	set("Color_Accent", hex)
	-- a theme picked over hand-made colours offers them back
	local offered, offer = nil, window.OfferUndo
	window.OfferUndo = function(_, _, undo)
		offered = undo
	end
	set("ThemeColor", "Crimson")
	checkLogo("Crimson")
	check(themed.TextColor3 ~= hex and offered ~= nil, "a new theme did not offer the edited colours back")
	if offered then
		offered()
	end
	checkLogo("Ocean")
	check(
		value("ThemeColor") == "Ocean" and value("Color_Accent") == hex and themed.TextColor3 == hex,
		"undo did not bring the edited colours back"
	)
	press("Reset colors")
	offered = nil
	set("ThemeColor", "White")
	check(offered == nil, "an untouched theme offered an undo")
	window.OfferUndo = offer
	-- settings hide while the thing they belong to is off
	local function shown(id)
		return library.Options[id].Frame.Visible
	end
	for _, case in ipairs({
		{ "Weather", "Off", "Snow", { "WeatherArea", "WeatherAmount", "WeatherSize" } },
		{ "AccentGradient", false, true, { "GradientAngle" } },
		{ "Watermark", false, true, { "WatermarkPosition" } },
		{ "UISounds", false, true, { "UISoundVolume" } },
		{ "LiquidGlass", false, true, { "LiquidGlassBlur", "LiquidGlassBlurStrength" } },
	}) do
		local was = value(case[1])
		set(case[1], case[2])
		for _, id in ipairs(case[4]) do
			check(not shown(id), id .. " shows while it does nothing")
		end
		set(case[1], case[3])
		for _, id in ipairs(case[4]) do
			check(shown(id), id .. " stayed hidden")
		end
		set(case[1], was)
	end
	-- one bad reading does not stop the fps and ping for good
	do
		local fx = window.effects
		local sample, calls = fx.sample, 0
		fx.sample = function()
			calls += 1
			error("test reading")
		end
		task.wait(1.2)
		fx.sample = sample
		check(calls >= 2, "one failed reading stopped the fps and ping")
		local reports = 0
		for index = #warnings, 1, -1 do
			if tostring(warnings[index]):find("test reading", 1, true) then
				table.remove(warnings, index)
				reports += 1
			end
		end
		check(reports == 1, "a failing reading was reported " .. reports .. " times")
		for index = #library.Errors, 1, -1 do
			if tostring(library.Errors[index].message):find("test reading", 1, true) then
				table.remove(library.Errors, index)
			end
		end
	end
	set("ThemeColor", "Ocean")
	window:SetIcon("rbxassetid://123")
	set("ThemeColor", "Blue")
	check(window.brandImage.Image == "rbxassetid://123", "theme switch overwrote the custom sidebar icon")
	window:SetIcon(nil)
	checkLogo("Blue")
	for _, preset in ipairs({
		"Sakura",
		"Mint",
		"Mono",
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
	}) do
		set("ThemeColor", preset)
		checkLogo(preset)
	end
	set("ThemeColor", "Ocean")

	-- a theme change while a switch is still fading must not leave it on the old colours
	local tweenService = service("TweenService")
	local create, held = tweenService.Create, {}
	tweenService._props.Create = function(owner, object, spec, goal)
		local entry = { play = create(owner, object, spec, goal).Play }
		table.insert(held, entry)
		return {
			Play = function()
				entry.ready = true
			end,
			Cancel = function()
				entry.ready = false
			end,
		}
	end
	local was = value("DemoRun")
	set("DemoRun", not was)
	set("ThemeColor", "Ember")
	for _, entry in ipairs(held) do
		if entry.ready then
			entry.play()
		end
	end
	tweenService._props.Create = create
	local thumb
	for _, object in ipairs(library.Options.DemoRun.Frame:GetDescendants()) do
		if object.Name == "SwitchThumb" then
			thumb = object
		end
	end
	check(thumb ~= nil, "switch thumb not found")
	local expected = value(not was and "Color_Accent" or "Color_Element")
	check(
		thumb.Parent.BackgroundColor3 == expected,
		"switch kept the old theme after a mid-fade theme change"
	)
	set("DemoRun", was)
	set("ThemeColor", "Ocean")
end
for _, section in ipairs(window.sections) do
	check(
		section.stroke.BorderStrokePosition == roblox.Enum.BorderStrokePosition.Inner,
		"card border can be clipped by its scrolling column"
	)
end
check(not settingsTab.page.ScrollingEnabled, "wide page must not share scrolling")
for side = 1, 2 do
	check(settingsTab.columns[side]:IsA("ScrollingFrame"), "column is not independently scrollable")
	check(settingsTab.columns[side].ScrollingEnabled, "column scrolling disabled")
end
settingsTab.columns[1].CanvasPosition = roblox.Vector2.new(0, 120)
check(settingsTab.columns[2].CanvasPosition.Y == 0, "left scroll moved right column")
settingsTab.columns[2].CanvasPosition = roblox.Vector2.new(0, 80)
check(settingsTab.columns[1].CanvasPosition.Y == 120, "right scroll moved left column")
window.size = roblox.Vector2.new(460, 520)
window:Fit()
check(settingsTab.single and settingsTab.page.ScrollingEnabled, "narrow page does not scroll")
check(not settingsTab.columns[1].ScrollingEnabled, "narrow column steals outer scroll")
window.size = nil
window:Fit()
check(
	not settingsTab.single and settingsTab.columns[1].ScrollingEnabled,
	"wide column scrolling not restored"
)
check(settingsTab.sections[1]:GetScroller() == settingsTab.columns[1], "search targets wrong scroller")
check(set("DemoAmount", 999) and value("DemoAmount") == 200, "slider did not clamp")
do
	local frame = library.Options.DemoAmount.Frame
	local hit = frame:FindFirstChild("Slider")
	local grow
	for _, object in ipairs(hit:GetDescendants()) do
		if object.Name == "KnobGrow" then
			grow = object
		end
	end
	local pointer =
		{ UserInputType = roblox.Enum.UserInputType.MouseButton1, Position = roblox.Vector3.new() }
	hit.InputBegan:Fire(pointer)
	check(grow and grow.Scale > 1.4, "slider knob did not swell while held")
	input.InputEnded:Fire(pointer)
	check(grow.Scale == 1, "slider knob stayed swollen")
	set("DemoAmount", 200)
	local toggle = library.Options.DemoRun
	local was = toggle.Value
	toggle:SetValue(not was)
	local thumb
	for _, object in ipairs(toggle.Frame:GetDescendants()) do
		if object.Name == "SwitchThumb" then
			thumb = object
		end
	end
	check(
		thumb.Size.X.Offset == 11 and thumb.Position.X.Offset == (toggle.Value and 18 or 3),
		"switch did not settle after its animation"
	)
	toggle:SetValue(was)
end
-- dragging a slider inside a gear popout must not close that popout
do
	local section = library.Options.DemoAmount.Section
	local gearSlider
	local host = section:AddToggle("TestGearHost", { Title = "Gear host", Save = false })
	host:Settings(function(sub)
		gearSlider =
			sub:AddSlider("TestGearSlider", { Title = "Gear slider", Min = 0, Max = 10, Save = false })
	end)
	window:ClosePopups()
	host.Frame:FindFirstChild("Gear").Activated:Fire()
	check(#window.popups == 1, "gear popout did not open")
	local hit = gearSlider.Frame:FindFirstChild("Slider")
	local pointer =
		{ UserInputType = roblox.Enum.UserInputType.MouseButton1, Position = roblox.Vector3.new() }
	hit.InputBegan:Fire(pointer)
	check(#window.popups == 1, "dragging a slider closed its gear popout")
	input.InputEnded:Fire(pointer)
	check(#window.popups == 1, "releasing a slider closed its gear popout")
	window:ClosePopups()
	gearSlider:Destroy()
	host:Destroy()
end
check(not set("DemoMode", "Nope") and value("DemoMode") == "Nearest", "dropdown accepted an unknown value")
check(
	set("DemoMany", { "Bravo", "Zulu" }) and value("DemoMany").Bravo and not value("DemoMany").Zulu,
	"multi dropdown selection wrong"
)
local field
for _, object in ipairs(library.Options.DemoMany.Frame:GetDescendants()) do
	if object.Name == "Field" then
		field = object
	end
end
field.Activated:Fire()
check(#window.popups == 1, "dropdown did not open")
click("Delta")
check(value("DemoMany").Delta, "clicking a row did not select it")
window:SelectTab(1, true)
check(#window.popups == 0, "changing tab left a popup open")

-- keybind capture, then the bound key flips the toggle
local keybind = library.Options.DemoFeatureKey
for _, object in ipairs(keybind.Frame:GetDescendants()) do
	if object._class == "TextButton" then
		object.Activated:Fire()
	end
end
local function press(key)
	input.InputBegan:Fire(
		{ UserInputType = roblox.Enum.UserInputType.Keyboard, KeyCode = key, Position = roblox.Vector3.new() },
		false
	)
	task.wait(0.05)
end
press(roblox.Enum.KeyCode.G)
check(keybind.Value == "G", "key was not captured: " .. tostring(keybind.Value))
local before = value("DemoFeature")
press(roblox.Enum.KeyCode.G)
check(value("DemoFeature") ~= before, "hotkey did not flip the toggle")
press(roblox.Enum.KeyCode.RightAlt)
check(not window.visible, "menu key did not hide the window")
check(window.restore.Visible, "mobile button is not on by default")
window:SetMobileButton(true)
check(window.restore.Visible, "enabled mobile button missing while minimized")
window:SetMobileButton(false)
check(not window.restore.Visible, "disabling mobile button while minimized left it visible")
press(roblox.Enum.KeyCode.RightAlt)
check(window.visible, "menu key did not show the window")
window:SetMobileButton(true)
check(not window.restore.Visible, "mobile button visible while menu is open")
window:SetMobileButton(false)
local oldScale = window.userScale
window:SetScale(1.28)
window.island.Refresh()
check(
	window.noticeLayer:FindFirstChild("Island"):FindFirstChildOfClass("UIScale").Scale == window.uiScale.Scale,
	"island does not follow UI scale"
)
window:SetScale(oldScale)

-- the island: shows running actions, stops them through the real control, pauses everything
do
	local island = window.island
	local pill = window.noticeLayer:FindFirstChild("Island")
	local function part(name)
		for _, object in ipairs(pill:GetDescendants()) do
			if object.Name == name then
				return object
			end
		end
	end
	set("ExorionIsland", true)
	island:SetOpen(false)
	island.Refresh()
	local idleWidth = pill.Size.X.Offset
	set("DemoRun", true)
	check(pill.Visible and not part("IslandBody").Visible, "island pill missing or already open")
	island.Refresh()
	check(pill.Size.X.Offset >= 140 and pill.Size.X.Offset <= 320, "closed island does not fit its words")
	check(
		pill.Size.X.Offset <= idleWidth + 24,
		("toggling an action bloated the island pill from %d to %d"):format(idleWidth, pill.Size.X.Offset)
	)
	part("IslandHeader").Activated:Fire()
	check(island.open and part("IslandRow1").Visible, "island did not open with the running action")
	local height = pill.Size.Y.Offset
	check(height > 42, "island did not grow")
	part("IslandStop1").Activated:Fire()
	check(value("DemoRun") == false, "island stop did not use the original control")
	set("DemoRun", true)
	part("IslandPause").Activated:Fire()
	check(value("DemoRun") == false, "island pause all failed")
	check(part("IslandPause").Text:match("^Resume"), "stop all offers no resume")
	part("IslandPause").Activated:Fire()
	check(value("DemoRun") == true, "resume did not restore what was on")
	part("IslandPause").Activated:Fire()
	local boardWas = value("FarmDashboard")
	part("IslandDashboard").Activated:Fire()
	check(value("FarmDashboard") ~= boardWas, "island did not toggle the dashboard")
	part("IslandDashboard").Activated:Fire()
	part("IslandCopy").Activated:Fire()
	check(clipboard == "job", "job id was not copied")
	for _, name in ipairs({ "IslandRejoin", "IslandHop" }) do
		part(name).Activated:Fire()
		check(window.modal ~= nil, name .. " left without asking")
		if name == "IslandHop" then
			local low
			for _, object in ipairs(window.modal:GetDescendants()) do
				if object.Name == "Low player" then
					low = object
					break
				end
			end
			check(low ~= nil, "IslandHop dialog missing Low player option")
		end
		for _, object in ipairs(window.modal:GetDescendants()) do
			if object.Name == "Cancel" then
				object.Activated:Fire()
				break
			end
		end
		check(window.modal == nil, name .. " could not be cancelled")
		island:SetOpen(true)
	end
	local shown = window.visible
	part("IslandMenu").Activated:Fire()
	check(window.visible ~= shown, "island menu button did nothing")
	part("IslandMenu").Activated:Fire()
	part("IslandHeader").Activated:Fire()
	check(not island.open and pill.Size.Y.Offset == 42, "island did not shrink back")
	local body, arrow = part("IslandBody"), part("IslandChevron")
	-- The normal mock finishes tweens immediately; hold the shell in flight to exercise reversals.
	local tweenService = service("TweenService")
	local create, finish = tweenService.Create, nil
	tweenService._props.Create = function(owner, object, spec, goal)
		local tween = create(owner, object, spec, goal)
		if object == pill then
			return {
				Play = function()
					finish = tween.Play
				end,
				Cancel = function()
					finish = nil
				end,
			}
		end
		return tween
	end
	island:SetOpen(true)
	finish()
	check(body.Position.Y.Offset == 42 and arrow.Rotation == 180, "open content moved into the header")
	island:SetOpen(false)
	check(
		body.Visible and not body.ScrollingEnabled and arrow.Rotation == 0,
		"collapse cut the content early"
	)
	island:SetOpen(true)
	finish()
	check(body.Visible and body.ScrollingEnabled, "reopening left the content hidden")
	island:SetOpen(false)
	finish()
	service("RunService").Heartbeat:Fire(0.03)
	check(not body.Visible and pill.Size.Y.Offset == 42, "collapse did not settle")
	tweenService._props.Create = create

	-- rows slide in one after another each time the island opens
	local function wait(seconds)
		local until_ = os.clock() + seconds
		while os.clock() < until_ do
		end
		service("RunService").Heartbeat:Fire(0.03)
	end
	island:SetOpen(true)
	local first = part("IslandRow1")
	check(first.Visible, "island test needs at least one row")
	local card = first:FindFirstChild("IslandCard")
	check(not card.Visible or card.Position.X.Offset > 0, "row did not start its slide")
	wait(0.8)
	check(card.Visible and card.Position.X.Offset == 0, "row did not finish its slide")
	island:SetOpen(false)

	-- phones and tablets: the open island fits, and everything on it is big enough to tap
	local desktop = window.gui.AbsoluteSize
	local fingers = service("UserInputService")
	fingers._props.TouchEnabled = true
	fingers._props.MouseEnabled = false
	for _, screen in ipairs({ { 375, 667 }, { 390, 844 }, { 844, 390 }, { 768, 1024 }, { 1180, 820 } }) do
		local label = screen[1] .. "x" .. screen[2]
		window.gui.AbsoluteSize = roblox.Vector2.new(screen[1], screen[2])
		window:Fit(true)
		island:SetOpen(true)
		wait(0.8)
		local target = window:TouchTarget()
		check(target ~= nil, label .. ": no touch sizes on a touch screen")
		local scale = window.scale
		check(
			pill.Size.X.Offset * scale <= screen[1] and pill.Size.Y.Offset * scale <= screen[2],
			label .. ": open island is larger than the screen"
		)
		local wide = pill.Size.X.Offset - 20
		for _, name in ipairs({ "IslandPause", "IslandHop", "IslandCopy" }) do
			local button = part(name)
			local width = button.Size.X.Scale * wide + button.Size.X.Offset
			check(width * scale >= 44, label .. ": " .. name .. " too narrow to tap")
			check(button.Size.Y.Offset * scale >= 43.9, label .. ": " .. name .. " too short to tap")
		end
		island:SetOpen(false)
	end
	fingers._props.TouchEnabled = false
	fingers._props.MouseEnabled = true
	window.gui.AbsoluteSize = desktop
	window:Fit(true)
	island:SetOpen(false)

	local confirm = window:Dialog({ Title = "Island check" })
	island.Refresh()
	check(not pill.Visible, "island covers a dialog")
	confirm.Close()
	set("ExorionIsland", false)
	check(not pill.Visible, "island ignored its switch")
	set("ExorionIsland", true)
end

-- an open menu hides the dashboard and island; closing it brings them back
do
	local pill = window.noticeLayer:FindFirstChild("Island")
	local board = window.backLayer:FindFirstChild("Dashboard")
	set("FarmDashboard", true)
	window.dashboard:SetShowIdle(true)
	set("ExorionHideOverlays", true)
	window:SetVisible(true)
	task.wait(0.3)
	check(not pill.Visible and not board.Visible, "overlays stayed over the open menu")
	window:SetVisible(false)
	task.wait(0.3)
	check(pill.Visible and board.Visible, "overlays did not return after closing the menu")
	window:SetVisible(true)
	set("ExorionHideOverlays", false)
	window.dashboard:SetShowIdle(false)
end

-- the sidebar stands proud of the window and the window still fits the screen
check(window.sidebar.Parent == window.root and window.sidebar.Position.Y.Offset < 0, "sidebar is not raised")
window:SetPosition(roblox.Vector2.new(0, -500))
check(window.position.Y >= 12 * window.scale - 0.01, "raised sidebar can leave the screen")

-- window opacity fades the window only
do
	local before = value("WindowOpacity")
	local solid = window.sidebar.BackgroundTransparency
	set("WindowOpacity", 70)
	check(
		math.abs(window.surface.BackgroundTransparency - 0.3) < 0.001
			and window.sidebar.BackgroundTransparency == solid,
		"window opacity also faded the sidebar"
	)
	set("WindowOpacity", before)
end

-- Glass is orthogonal to the palette and restores both opacity sliders on exit.
do
	local oldCard, oldWindow = value("CardOpacity"), value("WindowOpacity")
	-- what 40_effects.luau's X.GLASS says; change both together
	local GLASS = { window = 0.12, sidebar = 0.1, card = 0.28, tile = 0.4, control = 0.55, float = 0.04 }
	local function near(a, b)
		return math.abs(a - b) < 0.001
	end
	local card = window.sections[1].Root
	local lighting = game:GetService("Lighting")
	local function blur()
		return lighting:FindFirstChild("ExorionGlassBlur")
	end
	-- each opacity slider leaves the other one alone
	set("CardOpacity", 70)
	set("WindowOpacity", 90)
	check(near(card.BackgroundTransparency, 0.3), "window opacity reset the card opacity")
	local sheen = window.decor:FindFirstChild("GlassSheen")
	local sidebarSheen = window.sidebar:FindFirstChild("GlassSheen")
	local rim = window.surface:FindFirstChild("GlassRim")
	check(
		not value("LiquidGlass") and not sheen.Visible and not rim.Enabled,
		"glass should be off by default"
	)
	local function hud(name)
		for _, object in ipairs(window.backLayer:GetDescendants()) do
			if object.Name == name then
				return object
			end
		end
		error("dashboard part missing: " .. name)
	end
	local plate, hudCard, hudStage = hud("DashboardPanel"), hud("PreviewCard"), hud("PreviewStage")
	local statHolder = hud("StatsCard")
	local cardSolid = hudCard.BackgroundTransparency or 0
	set("CardOpacity", 100)
	set("WindowOpacity", 100)
	-- a switch that is off when glass comes on, then turned on, must look like any other on switch
	local switchWas = value("DemoRun")
	set("DemoRun", false)
	-- a button under the pointer when glass comes on must be frosted like the others
	local hovered
	for _, object in ipairs(window.SettingsTab.page:GetDescendants()) do
		if object._class == "TextButton" and object.Text == "Reset card layout" then
			hovered = object
		end
	end
	check(hovered ~= nil, "test needs the Reset card layout button")
	hovered.MouseEnter:Fire()
	set("LiquidGlass", true)
	check(hovered.BackgroundTransparency == GLASS.control, "a hovered button was skipped by the glass frost")
	hovered.MouseLeave:Fire()
	local switchBox
	for _, object in ipairs(library.Options.DemoRun.Frame:GetDescendants()) do
		if object.Name == "SwitchBox" then
			switchBox = object
		end
	end
	check(
		switchBox and switchBox.BackgroundTransparency == GLASS.control,
		"an off switch is not frosted on glass"
	)
	set("DemoRun", true)
	check(switchBox.BackgroundTransparency == 0, "an on switch stayed frosted on glass")
	set("DemoRun", false)
	check(switchBox.BackgroundTransparency == GLASS.control, "a switch turned off again was not frosted")
	set("DemoRun", switchWas)
	check(
		plate.BackgroundTransparency == GLASS.float
			and hudCard.BackgroundTransparency == GLASS.tile
			and hudStage.BackgroundTransparency == GLASS.tile
			and statHolder.BackgroundTransparency == 1,
		"glass did not reach the dashboard cards"
	)
	local function isle(name)
		for _, object in ipairs(window.noticeLayer:GetDescendants()) do
			if object.Name == name then
				return object
			end
		end
		error("island part missing: " .. name)
	end
	local islandParts = { isle("IslandVital1"), isle("IslandDashboard"), isle("IslandCopy") }
	for _, part in ipairs(islandParts) do
		check(part.BackgroundTransparency == GLASS.tile, "glass did not reach the island's " .. part.Name)
	end
	check(isle("Island").BackgroundTransparency == GLASS.float, "island shell is not glass")
	check(
		sheen.Visible and sidebarSheen.Visible and rim.Enabled and not window.surfaceEdge.Enabled,
		"glass reflections and rim did not toggle"
	)
	check(
		near(window.surface.BackgroundTransparency, GLASS.window)
			and near(window.sidebar.BackgroundTransparency, GLASS.sidebar)
			and near(card.BackgroundTransparency, GLASS.card),
		"glass did not tint all three surfaces"
	)
	-- small grey text over a white game view, darkened by the window's own shadow
	do
		local function channel(v)
			return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
		end
		local function light(c)
			return 0.2126 * channel(c.R) + 0.7152 * channel(c.G) + 0.0722 * channel(c.B)
		end
		local function contrast(a, b)
			local x, y = light(a), light(b)
			return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05)
		end
		local function over(object, behind)
			return object.BackgroundColor3:Lerp(behind, object.BackgroundTransparency)
		end
		local scene = roblox.Color3.new(0.45, 0.45, 0.45)
		local themeWas = value("ThemeColor")
		for _, name in ipairs({ "Mono", "Blue", "Mint", "Crimson", "Lavender", "Black" }) do
			set("ThemeColor", name)
			local grey = library:GetPalette().DimText
			local page = over(window.surface, scene)
			for where, back in pairs({
				page = page,
				card = over(card, page),
				sidebar = over(window.sidebar, over(window.sidebarPlate, scene)),
			}) do
				local got = contrast(grey, back)
				check(got >= 4, ("%s: grey text on the glass %s is only %.2f:1"):format(name, where, got))
			end
		end
		set("ThemeColor", themeWas)
	end
	-- the blur follows its strength, and stays off in Performance saver and with the menu closed
	check(blur() ~= nil and blur().Size == 18, "glass blur is missing")
	set("LiquidGlassBlurStrength", 30)
	check(blur().Size == 30, "blur strength did not respond")
	set("LiquidGlassBlurStrength", 18)
	set("ExorionPerformance", true)
	task.wait(0.35)
	check(blur() == nil, "Performance saver kept the blur")
	set("ExorionPerformance", false)
	check(blur() ~= nil, "the blur did not come back after Performance saver")
	window:SetVisible(false)
	window:SetVisible(true)
	task.wait(0.35)
	check(blur() ~= nil and blur().Size == 18, "reopening the menu during the fade lost the blur")
	-- the controls inside a card turn translucent too, and come back when glass goes off
	local frostedControls = 0
	for _, section in ipairs(window.sections) do
		for _, object in ipairs(section.Root:GetDescendants()) do
			if object.BackgroundTransparency == GLASS.control then
				frostedControls += 1
			end
		end
	end
	check(frostedControls > 0, "glass did not reach the controls inside cards")
	-- the small tabs, a text box and the header's search are glass too
	local bar = library.Options.ThemeColor.Section.Root:FindFirstChild("CardTabs", true)
	local box = library.Options.ConfigName.Frame:FindFirstChild("InputField")
	local searchBox = window.header:FindFirstChild("Search")
	local parts = { bar, bar and bar:FindFirstChild("Pill"), box, searchBox }
	check(#parts == 4, "a small glass part is missing")
	for _, part in ipairs(parts) do
		check(near(part.BackgroundTransparency, GLASS.control), part.Name .. " stayed solid on glass")
	end
	local gradient = rim:FindFirstChildOfClass("UIGradient")
	local originalEdge = gradient.Color.Keypoints[1].Value
	set("ThemeColor", "White")
	check(
		gradient.Color.Keypoints[1].Value ~= originalEdge and value("LiquidGlass"),
		"glass did not follow theme"
	)
	set("ThemeColor", "Ocean")
	-- a slider step changes the window alone: it does not repaint every control of the menu
	local frost, repainted = window.effects.frost, 0
	window.effects.frost = function(object)
		repainted += 1
		return frost(object)
	end
	set("WindowOpacity", 70)
	window.effects.frost = frost
	check(repainted == 0, "a window opacity step repainted " .. repainted .. " controls")
	check(near(window.surface.BackgroundTransparency, GLASS.window + 0.3), "window slider is dead on glass")
	set("CardOpacity", 70)
	check(near(card.BackgroundTransparency, GLASS.card + 0.3), "card slider did not respond with glass on")
	set("WindowOpacity", 71)
	check(near(card.BackgroundTransparency, GLASS.card + 0.3), "window opacity reset the glass cards")
	set("WindowOpacity", 70)
	local wallpaper = window.decor:FindFirstChild("Wallpaper")
	check(sheen.ZIndex > wallpaper.ZIndex and sidebarSheen.ZIndex == 0, "glass layering changed")
	-- the opaque plate under the raised sidebar must narrow and widen with it, or it hides the pages
	local sidebarPlate = window.root:FindFirstChild("GlassPlate")
	check(sidebarPlate ~= nil and sidebarPlate.Visible, "glass sidebar plate is missing")
	window:SetSidebarCollapsed(true)
	check(
		window.sidebar.Size.X.Offset < 100 and sidebarPlate.Size == window.sidebar.Size,
		"glass plate stayed wide when the sidebar collapsed"
	)
	window:SetSidebarCollapsed(false)
	check(sidebarPlate.Size == window.sidebar.Size, "glass plate did not follow the sidebar back")
	-- a hidden tab loses only its sidebar button, also while the sidebar collapses
	local hideTab = window.tabs[#window.tabs]
	hideTab:SetHidden(true)
	check(not hideTab.button.Visible, "hidden tab still shows its sidebar button")
	window:SetSidebarCollapsed(true)
	check(not hideTab.button.Visible, "collapsing the sidebar brought a hidden tab back")
	window:SetSidebarCollapsed(false)
	hideTab:SetHidden(false)
	check(hideTab.button.Visible, "unhiding a tab did not bring its button back")
	set("CardOpacity", 65)
	set("LiquidGlass", false)
	check(
		not sheen.Visible
			and not sidebarSheen.Visible
			and not rim.Enabled
			and window.surfaceEdge.Enabled
			and math.abs(window.surface.BackgroundTransparency - 0.3) < 0.001
			and window.sidebar.BackgroundTransparency == 0
			and searchBox.BackgroundTransparency == 0
			and box.BackgroundTransparency == 0
			and math.abs(window.sections[1].Root.BackgroundTransparency - 0.35) < 0.001,
		"glass did not restore the normal surface settings"
	)
	check(
		plate.BackgroundTransparency == 0
			and hudCard.BackgroundTransparency == cardSolid
			and statHolder.BackgroundTransparency == 1,
		"dashboard cards stayed see-through with glass off"
	)
	for _, part in ipairs(islandParts) do
		check(part.BackgroundTransparency ~= GLASS.tile, "island stayed see-through: " .. part.Name)
	end
	set("CardOpacity", oldCard)
	set("WindowOpacity", oldWindow)
end

-- streamer mode and performance saver
do
	local before = window.maskedName
	set("ExorionStreamer", true)
	check(
		window.maskedName == "Hidden" and window.face.ImageTransparency == 1,
		"streamer mode shows the player"
	)
	set("ExorionStreamer", false)
	check(window.maskedName == before and window.face.ImageTransparency == 0, "streamer mode did not restore")
	-- a name the host sets later (a key system's Discord name) is hidden by streamer mode too
	local home = window.HomeWelcome
	check(home ~= nil and home.Name.Text == before, "home card does not show the player name")
	home:SetName("Discord name")
	check(home.Name.Text == "Discord name", "SetName did not change the home card")
	set("ExorionStreamer", true)
	check(home.Name.Text == "Hidden", "streamer mode left a host-set name visible")
	set("ExorionStreamer", false)
	check(home.Name.Text == "Discord name", "streamer mode lost the host-set name")
	home:SetName(before)
	-- plan, name and Discord picture of a buyer
	local oldFace = window.face.Image
	window:SetMember({
		Plan = "Premium, 12 days",
		Name = "buyer<b>",
		Expires = os.time() + 12 * 86400 + 4 * 3600 + 30,
		Avatar = "https://cdn.discordapp.com/avatars/123456789012345678/a_0f3c.gif?size=1024",
	})
	check(window.planText.Text:find(">Premium, 12 days<", 1, true) ~= nil, "the plan is not shown")
	local function onHome(text)
		for _, object in ipairs(window.gui:GetDescendants()) do
			if object:IsA("TextLabel") and object.Text == text then
				return true
			end
		end
		return false
	end
	check(onHome("12 days 4 h") and onHome("Premium"), "Home does not show how long the key works")
	window:SetMember({ Expires = os.time() + 3600 + 600 })
	check(onHome("1 h 10 min"), "the last hours are not shown")
	window:SetMember({ Expires = os.time() - 5 })
	check(onHome("Ended"), "an ended key is not shown")
	window:SetMember({ Plan = "Premium, 12 days", Expires = "never" })
	check(onHome("Lifetime"), "a lifetime key is not shown")
	check(home.Name.Text == "buyerb" and window.maskedName == "buyerb", "the member name is not shown")
	check(
		window.face.Image:find("^rbxasset://") ~= nil,
		"the Discord picture is not shown: " .. window.face.Image
	)
	check(home.Face.Image == window.face.Image, "Home shows another picture")
	set("ExorionStreamer", true)
	check(home.Name.Text == "Hidden" and window.face.ImageTransparency == 1, "streamer mode shows the member")
	set("ExorionStreamer", false)
	local discord = window.face.Image
	for _, bad in ipairs({ "https://example.com/a.png", "file", 5 }) do
		window:SetMember({ Avatar = bad })
		check(window.face.Image == discord, "a picture from elsewhere was loaded")
	end
	window:SetMember({})
	check(window.planText.Text:find("Premium", 1, true) ~= nil, "an empty member changed the plan")
	window:SetMember({ Plan = "Free", Name = before })
	for _, entry in ipairs(window.identity) do
		entry.face.Image = oldFace
	end
	set("ExorionPerformance", true)
	check(window.dashboard.saver and window.saver, "performance saver did not apply")
	set("ExorionPerformance", false)
	check(not window.saver, "performance saver stayed on")
end

-- the recap records what happened
window.recap:Update()
set("DemoRun", true)
window.recap:Update()
set("DemoRun", false)
window.recap:Update()
check(#window.recap:Summary().timeline >= 2, "session recap recorded nothing")
check(window.RefreshSession == nil, "session tab code ran without being asked for")

-- the island sits in the Roblox top bar, and steps below it when the bar is crowded
do
	local gui = service("GuiService")
	local pill = window.noticeLayer:FindFirstChild("Island")
	local function bar(width)
		gui._props.TopbarInset = {
			Min = roblox.Vector2.new(0, 0),
			Max = roblox.Vector2.new(width, 58),
			Width = width,
			Height = 58,
		}
		window.island.Refresh()
	end
	set("ExorionIsland", true)
	bar(1920)
	local top = pill.Position.Y.Offset
	check(top < 0 and top + 42 * window.scale <= 0.01, "island is not level with the top bar")
	bar(60)
	check(pill.Position.Y.Offset == 8, "island did not step below a crowded top bar")
	gui._props.TopbarInset = nil
	window.island.Refresh()
end

-- animations are on unless this version's own switch says otherwise
check(
	value("ExorionReduceMotion") == false and library.Options.ReduceTabMotion == nil,
	"motion is muted by default"
)

-- every tab opens the same way and settles in place, however tall its cards are
do
	for _, tab in ipairs({ window.tabs[2], settingsTab, window.tabs[1] }) do
		window:SelectTab(tab)
		-- Home's columns start under its banner; every other tab starts at the top
		local top = tab.hero and tab.hero.height + 10 or 0
		check(
			tab.page.Position.Y.Offset == 0 and tab.columns[2].Position.Y.Offset == top,
			"tab did not settle after opening: " .. tab.title
		)
		for _, section in ipairs(tab.sections) do
			check(not section.Root:FindFirstChild("CardPop"), "cards still resize while a tab opens")
		end
	end
	window:SelectTab(settingsTab, true)
end

-- a slider's limits can move while the panel runs, down to a single value
do
	local amount = library.Options.DemoAmount
	local before = amount.Value
	check(amount:SetRange(1, 1) and amount.Value == 1, "slider did not shrink to one value")
	check(
		amount:SetRange(0, 200) and amount:SetValue(before) and amount.Value == before,
		"slider did not widen"
	)
	check(amount:SetRange(5, 1) == false, "an upside down range was accepted")
end

-- search
window.search.Text = "amount"
window.search:GetPropertyChangedSignal("Text"):Fire()
check(#window.popups == 1, "search showed no results")
window:ClosePopups()

-- dashboard
set("DemoRun", true)
task.wait(0.7)
service("RunService").Heartbeat:Fire(0.03)
local dashboard
for _, object in ipairs(window.gui:GetDescendants()) do
	if object.Name == "Dashboard" then
		dashboard = object
	end
end
check(dashboard and dashboard.Visible, "dashboard did not appear while running")
-- Roblox's Text Size setting enlarges any text that has no maximum
local texts, uncapped = 0, 0
for _, object in ipairs(window.gui:GetDescendants()) do
	if object._class == "TextLabel" or object._class == "TextButton" or object._class == "TextBox" then
		texts += 1
		local cap = object:FindFirstChildOfClass("UITextSizeConstraint")
		if not cap or cap.MaxTextSize ~= object.TextSize then
			uncapped += 1
		end
	end
end
check(
	texts > 20 and uncapped == 0,
	"text can be enlarged by the Roblox setting: " .. uncapped .. " of " .. texts
)
set("ExorionIsland", true)
window.dashboard:Set({
	running = true,
	mode = "Legacy",
	targetName = "Bandit",
	targetHealth = 5,
	targetMaxHealth = 10,
	kills = 3,
	segments = { title = "Stage", current = 2, total = 5, note = "4 remaining" },
})
service("RunService").Heartbeat:Fire(0.03)
window.dashboard:Set({
	running = true,
	lists = {
		{ title = "Recent catch", lines = { { label = "Cod", value = "2 kg" } } },
	},
})
task.wait(0.25)
service("RunService").Heartbeat:Fire(0.03)
service("RunService").RenderStepped:Fire(0.03)

-- appearance and effects
for _, weather in ipairs({ "Snow", "Rain", "Petals", "Hearts", "Stars", "Leaves", "Off" }) do
	check(set("Weather", weather), "weather failed: " .. weather)
	service("RunService").RenderStepped:Fire(0.03)
end
do
	-- whole-screen weather can outlive a minimized menu; inside weather cannot
	local screen = window.backdrop:FindFirstChild("WeatherScreen")
	local function minimized(area, keep)
		set("Weather", "Snow")
		set("WeatherArea", area)
		set("WeatherMinimized", keep)
		local was = window.visible
		window.visible = false
		service("RunService").RenderStepped:Fire(0.03)
		local seen = screen.Visible
		window.visible = was
		return seen
	end
	check(not minimized("Whole screen", false), "weather stayed on although the setting is off")
	check(minimized("Whole screen", true), "weather vanished with the minimized menu")
	check(not minimized("Inside UI", true), "inside weather leaked onto the screen")
	set("WeatherMinimized", false)
	set("WeatherArea", "Inside UI")
	set("Weather", "Off")
end
set("AccentGradient", true)
set("CustomCursor", true)
set("DimBackground", true)
service("RunService").RenderStepped:Fire(0.03)
check(not input.MouseIconEnabled, "custom cursor did not hide the mouse icon")
check(
	window.cursorLayer:GetChildren()[1].Position.Y.Offset == 10 - 58 - 2,
	"cursor ignores the top bar inset"
)
local screenDim = window.backdrop:FindFirstChild("Dim")
check(
	screenDim and screenDim.Visible and window.backdrop.ScreenInsets == roblox.Enum.ScreenInsets.None,
	"dim background does not cover the top bar"
)
local confirm = window:Dialog({ Title = "Shade check" })
check(window.backdrop:FindFirstChild("ModalDim") ~= nil, "dialog shade does not cover the top bar")
confirm.Close()
check(window.backdrop:FindFirstChild("ModalDim") == nil, "dialog shade stayed on screen")
set("CustomCursor", false)
service("RunService").RenderStepped:Fire(0.03)
check(input.MouseIconEnabled, "mouse icon was not restored")
set("CollapseSidebar", true)
set("CollapseSidebar", false)
set("Font", "Gotham")
set("UIScale", 1.3)
check(set("Wallpaper", "12345"), "wallpaper id rejected")
task.wait(0.05)

-- configs: same version-one format, verified writes, backups
local path = root .. "/configs/one.json"
set("ThemeColor", "Blue")
set("DemoAmount", 50)
set("DemoColour", "#112233")
library.Options.ConfigName:SetValue("one")
click("Create")
local document = read(path)
check(
	document.Hub == "ExorionPanel" and document.UniverseId == 1 and document.Version == 1,
	"config scope missing"
)
check(
	document.Settings
		and document.Settings.DemoAmount == 50
		and document.Settings.DemoColour == "#112233"
		and document.Settings.DemoFeatureKey == "G"
		and document.Settings.DemoName ~= nil,
	"config lost values"
)
check(
	document.Settings
		and document.Settings.Wallpaper == nil
		and document.Settings.MenuKey == nil
		and document.Settings.ConfigName == nil,
	"config kept local or one-off values"
)
set("DemoAmount", 10)
set("DemoColour", "#FFFFFF")
set("ThemeColor", "Mint")
set("DemoRun", false)
click("Load")
check(
	value("DemoAmount") == 50 and value("ThemeColor") == "Blue" and value("DemoRun") == true,
	"load did not restore values"
)
check(value("DemoColour"):ToHex() == "112233", "load did not restore the colour")
local original = files[path]
set("DemoAmount", 60)
click("Save")
click("Confirm")
check(
	files[path .. ".bak"] == original and read(path).Settings.DemoAmount == 60,
	"overwrite did not keep a backup"
)
click("Copy code")
check(clipboard and clipboard:sub(1, 5) == "EXO1." and not clipboard:find("%s"), "copy code failed")
set("DemoRun", false)
library.Options.ConfigImport:SetValue(serde.encode("json", {
	Hub = "ExorionPanel",
	UniverseId = 1,
	Version = 1,
	Settings = { DemoRun = true, CardOpacity = -5, DemoAmount = "bad" },
}))
click("Import code")
click("Confirm")
check(
	value("DemoRun") == false and value("CardOpacity") == 65 and value("DemoAmount") == 60,
	"import started an action or accepted bad values"
)
click("Load on start")
check(read(root .. "/startup.json").Config == "one", "autoload not written")

-- per account autoload: every account on the PC keeps its own config and its own last used one
library.Options.AutoloadMode:SetValue("Per account")
click("Load on start")
do
	local startup = read(root .. "/startup.json")
	check(
		startup.Mode == "Per account" and startup.Accounts and startup.Accounts["42"] == "one",
		"per account autoload not written for this account"
	)
	-- another account (7) on the same PC autoloads and last used a different config
	startup.Accounts["7"], startup.LastByAccount, startup.Last = "two", { ["7"] = "two" }, "two"
	files[root .. "/startup.json"] = serde.encode("json", startup)
end
click("Load")
do
	local startup = read(root .. "/startup.json")
	check(
		startup.Accounts["7"] == "two" and startup.LastByAccount["7"] == "two",
		"another account's autoload or last used config was lost"
	)
	check(startup.LastByAccount["42"] == "one", "this account's last used config was not kept apart")
end
-- a throwaway config set to autoload, then deleted
library.Options.ConfigName:SetValue("gone")
click("Create")
click("Load on start")
check(read(root .. "/startup.json").Accounts["42"] == "gone", "the new autoload was not set for this account")
click("Delete")
click("Confirm")
do
	local startup = read(root .. "/startup.json")
	check(
		startup.Accounts["42"] == nil and startup.LastByAccount["42"] == nil,
		"a deleted config stayed set to autoload or last used"
	)
	check(startup.Accounts["7"] == "two", "deleting a config cleared another account's choice")
end
-- back to "one" for this account: the restart below must load it in Per account mode
library.Options.ConfigName:SetValue("one")
click("Load on start")
check(read(root .. "/startup.json").Accounts["42"] == "one", "per account autoload not restored")

-- themes
library.Options.ThemeName:SetValue("Mine")
set("Color_Accent", "#FF00AA")
click("Create theme")
check(value("ThemeColor") == "Mine" and value("Color_Accent"):ToHex() == "ff00aa", "custom theme not created")
click("Copy theme code")
set("ThemeColor", "Mint")
library.Options.ThemeName:SetValue("Copy")
library.Options.ThemeCode:SetValue(clipboard)
click("Import theme code")
check(
	value("ThemeColor") == "Copy" and value("Color_Accent"):ToHex() == "ff00aa",
	"theme code did not import"
)

-- a sidebar group's arrow turns (no image swap): right while closed, down while open
do
	local group = window.tabs[1].group
	local arrow = group.chevron
	local image = arrow.Image
	group.header.Activated:Fire()
	check(
		not group.open and arrow.Rotation == -90 and arrow.Image == image,
		"closed group arrow did not turn"
	)
	group.header.Activated:Fire()
	check(group.open and arrow.Rotation == 0 and arrow.Image == image, "opened group arrow did not turn back")
end

-- Element glow lights only switched-on toggles and sliders (never cards, tabs, buttons or
-- fields), and every button keeps a visible outline whether glow is on or off
do
	local section = window.tabs[1]:AddSection({ Title = "Glow test", Column = 1 })
	local on = section:AddToggle("GlowTestOn", { Title = "On", Default = true, Save = false })
	local off = section:AddToggle("GlowTestOff", { Title = "Off", Default = false, Save = false })
	local slider = section:AddSlider(
		"GlowTestSlider",
		{ Title = "Amount", Min = 0, Max = 10, Default = 5, Save = false }
	)
	local pressed = section:AddButton({ Title = "Glow test button" })
	local left, right = section:AddButtonPair({ Title = "Glow left" }, { Title = "Glow right" })
	local drop = section:AddDropdown(
		"GlowTestDrop",
		{ Title = "Drop", Values = { "A", "B" }, Default = "A", Save = false }
	)
	local function lights(root)
		local shown = 0
		for _, object in ipairs(root:GetDescendants()) do
			if object.Name == "ElementGlow" and object.Visible then
				shown += 1
			end
		end
		return shown
	end
	local buttonEdge = pressed.Button:FindFirstChildOfClass("UIStroke")
	local leftEdge = left.Button:FindFirstChildOfClass("UIStroke")
	local rightEdge = right.Button:FindFirstChildOfClass("UIStroke")
	local closeButton = find("Close")
	local minButton = find("Minimize")
	check(
		buttonEdge
			and buttonEdge.Transparency < 1
			and leftEdge
			and leftEdge.Transparency < 1
			and rightEdge
			and rightEdge.Transparency < 1,
		"card buttons do not have visible outlines"
	)
	check(
		closeButton:FindFirstChildOfClass("UIStroke") ~= nil
			and minButton:FindFirstChildOfClass("UIStroke") ~= nil,
		"window header buttons do not have outlines"
	)
	local previous = library.Options.CardGlow.Value
	local outlineColour = value("Color_Outline")
	library.Options.CardGlow:SetValue(true)
	check(
		lights(on.Frame) == 1 and lights(off.Frame) == 0,
		"Element glow did not light only the switched-on toggle"
	)
	check(lights(slider.Frame) == 2, "Element glow did not light the slider fill and knob")
	check(
		lights(pressed.Button) == 0 and lights(drop.Frame) == 0,
		"Element glow leaked onto non-toggle/slider controls"
	)
	check(
		section.stroke.Thickness == 1 and section.stroke.Color == outlineColour,
		"Element glow painted the card border"
	)
	check(
		buttonEdge.Color == outlineColour and buttonEdge.Transparency < 1,
		"Element glow painted or hid the button outline"
	)
	check(lights(window.sidebar) == 0, "Element glow leaked onto tabs")
	off:SetValue(true)
	check(lights(off.Frame) == 1, "a toggle switched on later did not light up")
	library.Options.CardGlow:SetValue(false)
	check(
		lights(on.Frame) + lights(off.Frame) + lights(slider.Frame) == 0,
		"Element glow stayed after it was switched off"
	)
	check(buttonEdge.Transparency < 1, "button outline disappeared when Element glow switched off")
	library.Options.CardGlow:SetValue(previous)
	for _, option in ipairs({ on, off, slider, drop }) do
		option:Destroy()
	end
	section.Root:Destroy()
end

-- titles start in the body font; a display font (each at its own size) can replace it
do
	local cardTitle
	for _, object in ipairs(window.sections[1].Root:GetDescendants()) do
		if object:IsA("TextLabel") and object.Text == window.sections[1].title then
			cardTitle = object
		end
	end
	check(
		cardTitle
			and library.Options.TitleFont.Value == "Same as text"
			and not cardTitle.FontFace.Family:find("Michroma", 1, true),
		"titles do not start in the body font"
	)
	local size = cardTitle.TextSize
	library.Options.TitleFont:SetValue("Michroma")
	check(
		cardTitle.FontFace.Family:find("Michroma", 1, true) and cardTitle.TextSize < size,
		"Michroma did not reach the titles at its smaller size"
	)
	library.Options.TitleFont:SetValue("Oswald")
	check(cardTitle.FontFace.Family:find("Oswald", 1, true), "another title font did not apply")
	library.Options.TitleFont:SetValue("Same as text")
	check(cardTitle.TextSize == size, "Same as text did not bring titles back at full size")
end

-- the selected tab is marked by one thin accent bar (no corner brackets)
check(
	window.tabIndicator.Size == roblox.UDim2.fromOffset(3, 18) and #window.tabIndicator:GetChildren() == 1,
	"the selected-tab accent bar changed"
)

-- the keybind list: every bound key (not the library's own), a toggle's name and state on its dot
do
	local section = window.tabs[1]:AddSection({ Title = "Keylist test", Column = 1 })
	local farm = section:AddToggle("KeylistFarm", { Title = "Keylist farm", Default = true, Save = false })
	farm:AddKeybind("KeylistFarmKey", { Title = "Hotkey", Default = "F", Save = false })
	section:AddKeybind("KeylistLoose", { Title = "Keylist loose", Default = "G", Save = false })
	section:AddKeybind("KeylistNone", { Title = "Keylist none", Default = "None", Save = false })
	-- a panel key saved with the interface (like a Hotkeys tab) is still the panel's key
	local saved = section:AddKeybind("KeylistSaved", { Title = "Keylist saved", Default = "H", Save = false })
	saved.Interface = true
	library.Options.KeybindList:SetValue(true)
	local panel = window.noticeLayer:FindFirstChild("KeybindList")
	local shown = {}
	for _, object in ipairs(panel:GetDescendants()) do
		if object:IsA("TextLabel") and object.Parent.Visible and object.Text ~= "" then
			table.insert(shown, object.Text)
		end
	end
	local text = table.concat(shown, " ")
	check(panel.Visible, "the keybind list did not show")
	check(
		text:find("Keylist farm F", 1, true) ~= nil,
		"a toggle's key is not listed under the toggle's name: " .. text
	)
	check(text:find("Keylist loose G", 1, true) ~= nil, "a plain keybind is not listed")
	check(not text:find("Keylist none", 1, true), "an unbound key is listed")
	check(text:find("Keylist saved H", 1, true) ~= nil, "a key saved with the interface is not listed")
	check(not text:find("Menu key", 1, true), "the library's own menu key is listed")
	library.Options.KeybindList:SetValue(false)
	check(not panel.Visible, "the keybind list stayed after it was switched off")
	for _, id in ipairs({ "KeylistFarmKey", "KeylistLoose", "KeylistNone", "KeylistSaved", "KeylistFarm" }) do
		library.Options[id]:Destroy()
	end
	section.Root:Destroy()
end

-- UI sounds: a press plays a click; switched off, nothing plays
do
	local played = 0
	local fake = {
		Play = function()
			played += 1
		end,
	}
	window.sounds.objects.click = fake
	local section = window.tabs[1]:AddSection({ Title = "Sound test", Column = 1 })
	local pressed = section:AddButton({ Title = "Sound test button" })
	pressed.Button.Activated:Fire()
	check(played == 1 and fake.Volume == 0.25, "a button press did not play the click at half volume")
	library.Options.UISounds:SetValue(false)
	task.wait(0.05)
	pressed.Button.Activated:Fire()
	check(played == 1, "the click played with UI sounds off")
	library.Options.UISounds:SetValue(true)
	window.sounds.objects.click = nil
	section.Root:Destroy()
end

-- banners: a wide picture with words on it, or a compact row; the title drops without a subtitle
do
	local section = window.tabs[1]:AddSection({ Title = "Banner test", Column = 1 })
	local wide = section:AddBanner({ Title = "Fishing bot", Subtitle = "Sea of Fish", Image = 123 })
	check(wide.Image.Image == "rbxassetid://123", "banner image id not resolved")
	check(wide.Frame.Size.Y.Offset == 104, "wide banner has the wrong height")
	local titleOnImage = wide.Image:FindFirstChild("BannerTitle")
	check(titleOnImage and titleOnImage.Text == "FISHING BOT", "wide banner title is not on the picture")
	local small =
		section:AddBanner({ Title = "Boss", Style = "Compact", Image = "rbxthumb://type=Asset&id=1" })
	check(small.Frame.Size.Y.Offset == 56, "compact banner has the wrong height")
	check(small.Image.Image == "rbxthumb://type=Asset&id=1", "rbxthumb source changed")
	check(window.HomeBanner == nil, "Home should omit the game banner by default")
	-- a saved image whose path is too long for an executor's ExtraContent limit still loads
	-- through a short temporary staging copy that is removed right after publishing
	local longPath = "ExorionHub/assets/images/discord-banner-1e851b.png"
	files[longPath] = "\137PNG\r\n\26\nfake"
	maxAssetPath = 47
	local longBanner = section:AddBanner({
		Title = "Discord",
		Image = "https://raw.githubusercontent.com/kemyx317-coder/765v67b557vb4c43g/main/assets/discord-banner.png",
	})
	task.wait(0.05)
	maxAssetPath = nil
	check(
		longBanner.Image.Image:find("^rbxasset://ex%-") ~= nil,
		"long-path banner image did not publish through a short staging copy"
	)
	check(files[longPath] ~= nil, "long-path banner removed its saved workspace file")
	local leftoverStage
	for savedPath in pairs(files) do
		if savedPath:find("^ex%-") then
			leftoverStage = savedPath
		end
	end
	check(leftoverStage == nil, "staging copy was left behind: " .. tostring(leftoverStage))
	files[longPath] = nil
	section.Root:Destroy()
end

-- every popup joins Liquid Glass, the search one too (made before the effects)
do
	local plain = 0
	for _, popup in ipairs(window.popupLayer:GetChildren()) do
		if popup.Name == "Popup" and not popup:FindFirstChild("GlassSheen") then
			plain += 1
		end
	end
	check(plain == 0, plain .. " popups have no glass")
	check(window.sidebar:FindFirstChild("BrandLine") ~= nil, "no line under the brand")
end

-- the watermark opens into a card of readings when pressed, and closes again
set("Watermark", true)
do
	local mark = window.noticeLayer:FindFirstChild("Watermark")
	local details
	for _, object in ipairs(mark:GetDescendants()) do
		if object.Name == "WatermarkDetails" then
			details = object
		end
	end
	check(details and not details.Visible, "watermark starts opened")
	mark.Activated:Fire()
	check(details.Visible, "pressing the watermark did not open its details")
	mark.Activated:Fire()
	check(not details.Visible, "pressing the watermark again did not close it")
	-- left open, it closes by itself so it does not sit on the player list
	mark.Activated:Fire()
	task.wait(6.4)
	check(not details.Visible, "the opened watermark did not close by itself")
end

-- the same notification twice counts on one card instead of stacking copies
do
	local function notices()
		local found = {}
		for _, object in ipairs(window.noticeLayer:GetDescendants()) do
			if object.Name == "Notice" then
				table.insert(found, object)
			end
		end
		return found
	end
	local before = #notices()
	window:Notify({ Title = "Fruit", Content = "Fruit spawned" })
	window:Notify({ Title = "Fruit", Content = "Fruit spawned" })
	local after = notices()
	check(#after == before + 1, "a repeated notification stacked a second card")
	local count
	for _, object in ipairs(after[#after]:GetDescendants()) do
		if object.Name == "NoticeCount" then
			count = object
		end
	end
	check(count and count.Visible and count.Text == "x2", "a repeated notification was not counted")
end

-- pinned toggles show in the open island, and a tap switches the feature
do
	local island = window.island
	set("ExorionIsland", true)
	set("ExorionPins", { DemoRun = true })
	local was = value("DemoRun")
	island:SetOpen(true)
	local pin
	for _, object in ipairs(window.noticeLayer:GetDescendants()) do
		if object.Name == "IslandPin1" then
			pin = object
		end
	end
	check(pin and pin.Visible, "a pinned toggle is missing from the island")
	pin.Activated:Fire()
	check(value("DemoRun") ~= was, "tapping a pinned toggle in the island did nothing")
	set("DemoRun", was)
	set("ExorionPins", {})
	island.Refresh()
	check(not pin.Visible, "an unpinned toggle stayed in the island")
	island:SetOpen(false)

	-- the run light: grey with nothing running, the theme's accent while something runs
	local light, loader
	for _, object in ipairs(window.noticeLayer:GetDescendants()) do
		if object.Name == "IslandRunLight" then
			light = object
		elseif object.Name == "IslandLoader" then
			loader = object
		end
	end
	library:PauseAll()
	island.Refresh()
	check(light and light.BackgroundColor3 == value("Color_DimText"), "run light is not grey while idle")
	check(loader and not loader.Visible, "the loading ring shows while nothing runs")
	set("DemoRun", true)
	island.Refresh()
	check(light.BackgroundColor3 == value("Color_Accent"), "run light did not take the accent while running")
	check(loader.Visible and light.BackgroundTransparency == 1, "no loading ring while something runs")
	local glow = loader:FindFirstChild("IslandLoaderGlow")
	local glowed = library.Options.CardGlow.Value
	library.Options.CardGlow:SetValue(true)
	check(glow and glow.Visible, "Element glow does not reach the loading ring")
	library.Options.CardGlow:SetValue(false)
	check(not glow.Visible, "the loading ring glows with Element glow off")
	library.Options.CardGlow:SetValue(glowed)
	set("DemoRun", was)
	island.Refresh()
end

-- unload saves preferences and releases everything
set("LiquidGlass", true)
set("DemoRun", false)
library:Destroy()
task.wait(0.2)
check(library.Unloaded and #window.gui:GetChildren() == 0, "unload left the interface behind")
check(input.MouseIconEnabled, "unload left the mouse hidden")
check(next(environment) == nil, "unload left the instance registered")
local saved = read(root .. "/library.json")
check(
	saved.prefs and saved.prefs.Watermark == true and saved.themes and saved.themes.Copy,
	"preferences were not saved"
)
check(saved.prefs and saved.prefs.DemoRun == nil, "an action was saved as a preference")
check(saved.prefs and saved.prefs.LiquidGlass == true, "Liquid Glass preference was not saved")

game.PlaceId = 3 -- same universe, different place
local again, second, secondWindow = pcall(load)
check(again, "restart failed: " .. tostring(second))
if again then
	library, window = second, secondWindow
	task.wait(0.2)
	-- local preferences come back; the autoload config then wins for what it contains
	check(
		value("Wallpaper") == "12345" and window.configs.themes.Copy ~= nil,
		"restart did not restore preferences"
	)
	check(value("ThemeColor") == "Blue", "autoload config did not apply over preferences")
	check(
		value("LiquidGlass") and window.decor:FindFirstChild("GlassSheen").Visible,
		"Liquid Glass appearance did not survive a restart"
	)
	check(value("DemoAmount") == 60 and value("DemoRun") == false, "autoload was not applied passively")
	window:Destroy()
	check(
		library.Unloaded and library.Window == nil and window.scope.dead,
		"window destroy did not unload library"
	)
end

game.GameId = 2
local otherOk, other, otherWindow = pcall(load)
check(otherOk, "other universe startup failed: " .. tostring(other))
if otherOk then
	check(#otherWindow.configs.names() == 0, "another universe can list the saved config")
	check(not otherWindow.configs.startup().Config, "another universe inherited autoload")
	check(not pcall(otherWindow.configs.import, files[path]), "another universe accepted imported config")
	check(other.Options.DemoAmount.Value == 100, "another universe inherited saved settings")
	otherWindow:Destroy()
end

for _, text in ipairs(warnings) do
	table.insert(failures, "warning: " .. text)
end
if #failures > 0 then
	for _, failure in ipairs(failures) do
		print("FAIL " .. failure)
	end
	process.exit(1)
end
print("smoke test passed")
process.exit(0)
