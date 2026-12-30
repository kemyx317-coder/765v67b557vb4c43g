-- Offline test of the range slider, player picker, card tabs, live list, slider units and lazy
-- theme logos. It reuses the fake engine of tests/smoke.luau and runs the built library.
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local fixture = fs.readFile("tests/smoke.luau")
local boundary = assert(fixture:find("-- the previous panel's look", 1, true), "fixture boundary changed")
fixture = fixture:sub(1, boundary - 1)

local exercise = [==[
local files = {}
local storage = {
	persistent = true,
	exists = function(path)
		return files[path] ~= nil
	end,
	read = function(path)
		return files[path]
	end,
	write = function(path, text)
		files[path] = text
	end,
	delete = function(path)
		files[path] = nil
	end,
	list = function()
		return {}
	end,
	folder = function() end,
}
local function find(root, name)
	for _, object in ipairs(root:GetDescendants()) do
		if object.Name == name then
			return object
		end
	end
end
local players = game:GetService("Players")
local me = players.LocalPlayer
local function person(name, display, id)
	return { Name = name, DisplayName = display, UserId = id }
end
local ann, bob = person("ann01", "Ann", 11), person("bob02", "bob02", 12)
local present = { me, bob, ann }
players.GetPlayers = function()
	return present
end

local library = build()
local window = library:CreateWindow({ Title = "Elements", Folder = "Elements", Storage = storage })
local tab = window:AddTab({ Title = "Main", Group = "Main" })
local section = tab:AddSection({ Title = "Card", Column = 1 })

-- ---- units ----
do
	local studs = section:AddSlider("Studs", { Title = "Radius", Min = 0, Max = 1000, Default = 1000, Suffix = "studs" })
	local percent = section:AddSlider("Percent", { Title = "Opacity", Min = 0, Max = 100, Default = 50, Suffix = "%" })
	local times = section:AddSlider("Times", { Title = "Speed", Min = 1, Max = 3, Default = 1.5, Rounding = 1, Suffix = "x" })
	local spaced = section:AddSlider("Spaced", { Title = "Time", Min = 0, Max = 60, Default = 30, Suffix = " min" })
	local function box(slider)
		for _, object in ipairs(slider.Frame:GetChildren()) do
			if object:IsA("TextBox") then
				return object
			end
		end
	end
	assert(box(studs).Text == "1000 studs", "a unit is stuck to its number: " .. box(studs).Text)
	assert(box(percent).Text == "50%" and box(times).Text == "1.5x", "a symbol was pushed away from its number")
	assert(box(spaced).Text == "30 min", "a unit got two spaces")
	assert(box(studs).Size.X.Offset > box(percent).Size.X.Offset, "a long value does not get a wider box")
	box(studs).Text = "250 studs"
	box(studs).FocusLost:Fire()
	assert(studs.Value == 250, "a typed value with its unit was not read")
end

-- ---- range slider ----
do
	local calls = {}
	local range = section:AddRangeSlider("Range", {
		Title = "Distance",
		Min = 0,
		Max = 100,
		Default = { 20, 60 },
		Suffix = "studs",
		Callback = function(value)
			table.insert(calls, value)
		end,
	})
	assert(range.Value.Min == 20 and range.Value.Max == 60 and #calls == 1, "range default")
	assert(find(range.Frame, "Reading").Text == "20 – 60 studs", "range reading: " .. find(range.Frame, "Reading").Text)
	assert(range:SetValue({ Min = 90, Max = 10 }) and range.Value.Min == 10 and range.Value.Max == 90, "swapped ends")
	assert(range:SetValue({ Min = -5, Max = 500 }) and range.Value.Min == 0 and range.Value.Max == 100, "range limits")
	assert(not range:SetValue(5) and not range:SetValue({ Min = "x", Max = 2 }), "nonsense accepted")
	assert(not range:SetValue({ Min = 0 / 0, Max = 2 }), "NaN accepted")
	-- dragging moves the nearer knob and never past the other one
	range:SetValue({ Min = 20, Max = 60 })
	local hit = find(range.Frame, "RangeSlider")
	local track = hit:FindFirstChild("Track")
	track.AbsoluteSize, track.AbsolutePosition = Vector2.new(100, 5), Vector2.new(0, 0)
	local input = game:GetService("UserInputService")
	local function press(x)
		return { UserInputType = Enum.UserInputType.MouseButton1, Position = Vector3.new(x, 0, 0) }
	end
	local function move(x)
		input.InputChanged:Fire({ UserInputType = Enum.UserInputType.MouseMovement, Position = Vector3.new(x, 0, 0) })
	end
	local down = press(25)
	hit.InputBegan:Fire(down)
	assert(range.Value.Min == 25 and range.Value.Max == 60, "the nearer knob did not follow")
	move(80)
	assert(range.Value.Min == 60 and range.Value.Max == 60, "the knobs crossed")
	input.InputEnded:Fire(down)
	down = press(90)
	hit.InputBegan:Fire(down)
	input.InputEnded:Fire(down)
	assert(range.Value.Min == 60 and range.Value.Max == 90, "knobs on one spot cannot be parted")
end

-- ---- player picker ----
do
	local calls, last = 0, nil
	local picker = section:AddPlayerPicker("Target", {
		Title = "Target",
		Callback = function(value)
			calls += 1
			last = value
		end,
	})
	assert(#picker.Values == 2 and picker.Values[1] == "ann01", "the list has yourself, or is not sorted")
	assert(picker.Save == false, "a player pick is saved without being asked to")
	picker:SetValue("ann01")
	assert(last == "ann01" and picker:GetPlayer() == ann, "picking a player")
	find(picker.Frame, "Field").Activated:Fire()
	local popup = window.popups[#window.popups].frame
	local item = find(popup, "ann01")
	assert(find(item, "Picture").Image:find("id=11", 1, true), "no picture for a player")
	local caption
	for _, object in ipairs(item:GetChildren()) do
		caption = object:IsA("TextLabel") and object.Text or caption
	end
	assert(caption == "Ann (@ann01)", "player caption: " .. tostring(caption))
	window:ClosePopups()
	-- somebody joins: the pick stays and nothing fires
	local cat = person("cat03", "Cat", 13)
	table.insert(present, cat)
	players.PlayerAdded:Fire(cat)
	assert(#picker.Values == 3 and picker.Value == "ann01" and calls == 1, "a join disturbed the pick")
	-- the picked player leaves (still in GetPlayers while the event runs, like the engine)
	players.PlayerRemoving:Fire(ann)
	table.remove(present, table.find(present, ann))
	assert(picker.Value == nil and calls == 2 and last == nil and picker:GetPlayer() == nil, "a leave was not told")

	-- several: names stay picked while their player is away, for whitelists
	local list = section:AddPlayerPicker("Friends", { Title = "Friends", Multi = true })
	list:SetValue({ "bob02", "cat03" })
	players.PlayerRemoving:Fire(bob)
	table.remove(present, table.find(present, bob))
	assert(list.Value.bob02 and list.Value.cat03, "a whitelisted player was dropped on leaving")
	assert(#list:GetPlayers() == 1 and list:GetPlayers()[1] == cat, "GetPlayers lists somebody who left")
end

-- ---- card tabs ----
do
	local card = tab:AddSection({ Title = "Aimbot", Column = 2 })
	local pages = card:AddTabs({ "Aim", "Checks" })
	pages.Aim:AddToggle("AimOn", { Title = "Aim on" })
	pages.Checks:AddSlider("WallCheck", { Title = "Wall check distance", Min = 0, Max = 10 })
	assert(pages.Selected == "Aim", "the first page is not open")
	assert(pages.Aim.Container.Visible and not pages.Checks.Container.Visible, "both pages are shown")
	find(card.Root, "CardTab_Checks").Activated:Fire()
	assert(pages.Selected == "Checks" and not pages.Aim.Container.Visible, "a click did not switch the page")
	assert(pages:Select("Nope") == false and pages.Selected == "Checks", "an unknown page was opened")
	-- search opens the page the control is on
	card:SetCollapsed(true)
	for _, entry in ipairs(window.searchable) do
		if entry.title == "Aim on" then
			assert(entry.section.title == "Aimbot › Aim", "search caption")
			window:Reveal(entry)
		end
	end
	assert(pages.Selected == "Aim" and card.collapsed == false, "search did not open the page")
	assert(library.Options.WallCheck, "a control on a hidden page is missing")
	assert(not pcall(card.AddTabs, card, { "One" }), "one tab accepted")
end

-- ---- live list ----
do
	local clicked
	local list = section:AddList({
		Title = "Drops",
		Rows = 3,
		Max = 4,
		Empty = "No drops yet",
		Callback = function(item)
			clicked = item
		end,
	})
	assert(find(list.Frame, "Empty").Visible and find(list.Frame, "Empty").Text == "No drops yet", "empty words")
	task.wait(0.25)
	list:Set({ "Coin", { Title = "Gem", Detail = "x2", Icon = "gem", Color = "Accent" }, { Player = ann } })
	local scroll
	for _, object in ipairs(find(list.Frame, "List"):GetChildren()) do
		scroll = object:IsA("TextLabel") and scroll or (object.CanvasSize and object) or scroll
	end
	local function rows()
		local words = {}
		for _, object in ipairs(scroll:GetChildren()) do
			if object.Name == "Item" and object.Visible then
				for _, part in ipairs(object:GetChildren()) do
					if part:IsA("TextLabel") and part.TextXAlignment == Enum.TextXAlignment.Left then
						table.insert(words, part.Text)
					end
				end
			end
		end
		return table.concat(words, ",")
	end
	assert(rows() == "Coin,Gem,ann01", "list rows: " .. rows())
	assert(not find(list.Frame, "Empty").Visible and find(list.Frame, "Count").Text == "3", "list count")
	for index, object in ipairs(scroll:GetChildren()) do
		if object.Name == "Item" and index == 2 then
			object.Activated:Fire()
		end
	end
	assert(clicked and clicked.Title == "Gem", "a click gave the wrong item")
	-- many calls at once: one redraw later, newest first, never more than Max
	for index = 1, 50 do
		list:Add("Drop " .. index)
	end
	assert(rows() == "Coin,Gem,ann01", "the list redraws on every call")
	task.wait(0.3)
	assert(rows() == "Drop 50,Drop 49,Drop 48,Drop 47" and #list.Items == 4, "list after a burst: " .. rows())
	list:Clear()
	task.wait(0.3)
	assert(rows() == "" and find(list.Frame, "Empty").Visible, "a cleared list still shows rows")
	list:Add("Late")
	list:Destroy()
	task.wait(0.3)
end

window:Start()

-- ---- the range is saved and comes back ----
do
	local saved
	library.Options.Range:SetValue({ Min = 5, Max = 15 })
	window.configs.flush()
	for path, text in pairs(files) do
		if path:find("library.json", 1, true) and not path:find(".bak", 1, true) then
			saved = text
		end
	end
	assert(saved and saved:find('"Range":{', 1, true), "the range was not saved")
end

-- ---- logos: the default one at once, others when their theme is used ----
do
	assert(window.brandImage.Image:find("aperture-Mono", 1, true), "no default logo")
	library.Options.ThemeColor:SetValue("Mint")
	assert(window.brandImage.Image:find("aperture-Mint", 1, true), "the theme's logo did not arrive")
end

-- ---- hide unused settings, changed dots, reset and undo, config codes ----
do
	local card = tab:AddSection({ Title = "Tools", Column = 2 })
	local fly = card:AddToggle("T_Fly", { Title = "Fly" })
	local speed = card:AddSlider("T_Speed", { Title = "Fly speed", Min = 10, Max = 200, Default = 70 })
	local mode = card:AddDropdown("T_Mode", { Title = "Mode", Values = { "Walk", "Glide", "Teleport" }, Default = "Walk" })
	local glide = card:AddSlider("T_Glide", { Title = "Glide speed", Min = 10, Max = 200, Default = 50 })
	local press = card:AddButton({ Title = "Land now", Callback = function() end })
	local hook = card:AddInput("T_Hook", { Title = "Webhook" })
	local run = card:AddToggle("T_Run", { Title = "Run", Action = true })
	local mate = card:AddPlayerPicker("T_Mate", { Title = "Mates", Multi = true, Save = true })

	-- hiding
	library:ShowWhen({ "T_Speed", press }, "T_Fly")
	library:ShowWhen("T_Glide", { T_Mode = { "Glide", "Teleport" } })
	assert(not speed.Frame.Visible and not press.Frame.Visible and not glide.Frame.Visible, "unused settings show")
	fly:SetValue(true)
	mode:SetValue("Glide")
	assert(speed.Frame.Visible and press.Frame.Visible and glide.Frame.Visible, "used settings stay hidden")
	mode:SetValue("Walk", true)
	assert(not glide.Frame.Visible, "a silent change is ignored")
	library.Options.ExorionHideUnused:SetValue(false)
	assert(glide.Frame.Visible, "the switch in Settings does not show everything")
	library.Options.ExorionHideUnused:SetValue(true)
	assert(not glide.Frame.Visible, "the switch in Settings does not hide again")
	assert(not pcall(library.ShowWhen, library, "T_Speed", 5), "a bad condition was accepted")
	library:ShowWhen("T_NotHere", "T_AlsoNot")
	local whole = tab:AddSection({ Title = "Only while flying", Column = 2 })
	library:ShowWhen(whole, "T_Fly")
	assert(whole.Root.Visible, "a whole card is hidden while it is used")
	fly:SetValue(false)
	assert(not whole.Root.Visible, "a whole card stays while it is unused")
	fly:SetValue(true)

	-- dots
	local function dot(option)
		local found = option.changedDot
		return found ~= nil and found.Visible
	end
	assert(dot(fly) and not dot(speed), "the dot does not follow a change")
	assert(fly.changedDot.Parent.Text == fly.Title, "the dot is not behind the name")
	assert(fly.changedDot.Position.X.Offset > 0, "the dot hangs outside the card")
	fly:SetValue(false)
	assert(not dot(fly), "the dot stays at the default")
	run:SetValue(true)
	assert(not dot(run) and not run.changedDot, "a running feature is marked as a changed setting")
	run:SetValue(false)
	assert(not library.Options.ThemeColor.changedDot, "the interface's own settings are marked")

	-- the menu: right place, right text, and undo
	local input = game:GetService("UserInputService")
	local function rightClick(x, y)
		input.InputBegan:Fire({ UserInputType = Enum.UserInputType.MouseButton2, Position = Vector3.new(x, y, 0) })
	end
	local function notice()
		local actions = {}
		for _, object in ipairs(window.noticeLayer:GetDescendants()) do
			if object.Name == "NoticeAction" then
				table.insert(actions, object)
			end
		end
		return actions[#actions]
	end
	window:SelectTab(tab)
	window.root.AbsolutePosition, window.root.AbsoluteSize = Vector2.new(0, 0), Vector2.new(900, 600)
	for _, id in ipairs(library.order) do
		local frame = library.Options[id].Frame
		frame.AbsolutePosition, frame.AbsoluteSize = Vector2.new(5000, 5000), Vector2.new(10, 10)
	end
	fly:SetValue(true)
	speed.Frame.AbsolutePosition, speed.Frame.AbsoluteSize = Vector2.new(100, 100), Vector2.new(200, 40)
	rightClick(150, 120)
	assert(#window.popups == 0, "a setting at its default offers a reset")
	speed:SetValue(120)
	rightClick(150, 120)
	local menu = window.popups[#window.popups]
	assert(menu and menu.frame.Name == "ResetMenu", "right click opens no reset")
	local choice = find(menu.frame, "Reset")
	assert(choice.Text == "Reset to 70", "reset wording: " .. tostring(choice.Text))
	choice.Activated:Fire()
	assert(speed.Value == 70 and #window.popups == 0, "reset did not work")
	notice().Activated:Fire()
	assert(speed.Value == 120, "undo did not bring the value back")
	fly:SetValue(false)
	rightClick(150, 120)
	assert(#window.popups == 0, "a hidden setting offers a reset")

	-- codes: only what changed, never features, addresses or people
	speed:SetValue(120)
	hook:SetValue("https://discord.com/api/webhooks/1/secret")
	mate:SetValue({ ann01 = true })
	run:SetValue(true)
	mode:SetValue("Glide")
	local code, count = window.configs.code()
	local shared = window.configs.readCode("  `" .. code .. "`\n")
	assert(shared.count == count and shared.settings.T_Speed == 120 and shared.settings.T_Mode == "Glide", "code content")
	assert(shared.settings.T_Glide == nil, "a setting at its default is in the code")
	assert(shared.settings.T_Run == nil and shared.settings.ThemeColor == nil, "a feature or the theme is in the code")
	assert(shared.settings.T_Hook == nil and shared.settings.T_Mate == nil, "a webhook or a player name is in the code")
	assert(not pcall(window.configs.readCode, code:sub(1, #code - 3)), "a cut code was accepted")
	assert(not pcall(window.configs.readCode, "hello") and not pcall(window.configs.readCode, ""), "nonsense was accepted")
	-- somebody else's settings: theirs come in, what they left alone goes to its default
	run:SetValue(false)
	speed:SetValue(33)
	mode:SetValue("Walk")
	glide:SetValue(99)
	local undo = window.configs.snapshot()
	assert(window.configs.import(code) == 0, "import skipped something")
	assert(speed.Value == 120 and mode.Value == "Glide" and glide.Value == 50, "import result")
	assert(run.Value == false, "import started a feature")
	assert(hook.Value ~= "" and mate.Value.ann01, "import dropped a webhook or a friend")
	run:SetValue(true)
	undo()
	assert(speed.Value == 33 and mode.Value == "Walk" and glide.Value == 99, "undo after import")
	assert(run.Value == false, "undo left a feature running that was off")

	-- everything back to default, and back again
	local changed = #window:ChangedSettings()
	assert(changed >= 4 and window:ResetSettings() == changed, "reset all count")
	assert(#window:ChangedSettings() == 0 and speed.Value == 70 and glide.Value == 50, "reset all")
	notice().Activated:Fire()
	assert(speed.Value == 33 and #window:ChangedSettings() == changed, "undo after reset all")
end

-- ---- command bar ----
do
	local cards = window:AddTab({ Title = "Movement", Group = "Main" })
	local card = cards:AddSection("Flying")
	local fly = card:AddToggle("CbFly", { Title = "Soar", Action = true })
	local speed = card:AddSlider("CbSpeed", { Title = "Soar speed", Min = 0, Max = 200, Default = 50 })
	local mode = card:AddDropdown("CbMode", { Title = "Soar mode", Values = { "Glide", "Velocity" }, Default = "Velocity" })
	local pressed, danger = 0, 0
	card:AddButton({
		Title = "Land here",
		Callback = function()
			pressed += 1
		end,
	})
	card:AddButton({
		Title = "Wipe data",
		Risky = true,
		Callback = function()
			danger += 1
		end,
	})
	local hidden = window:AddTab({ Title = "Secret", Group = "Main" })
	hidden:AddSection("Secret"):AddToggle("CbSecret", { Title = "Hidden switch" })
	hidden:SetHidden(true)

	local commands = window.commands
	local function first(text)
		return commands:Find(text)[1]
	end
	-- types into the open bar and presses Enter
	local function enter(text)
		commands:Open()
		assert(commands:IsOpen(), "the command bar did not open")
		commands.field.Text = text
		commands.field:GetPropertyChangedSignal("Text"):Fire()
		commands.field.FocusLost:Fire(true)
		assert(not commands:IsOpen(), "the command bar stayed open")
	end
	card:AddToggle("CbSound", { Title = "Sound alarm" })
	local own = commands:Find("sound")
	assert(own[1].title == "Sound alarm", "a library setting came before a feature: " .. own[1].title)
	assert(first("soar").title == "Soar", "the exact name is not first: " .. first("soar").title)
	window:SetVisible(false)
	enter("soar")
	assert(fly.Value == true and not window.visible, "a switch did not flip with the menu hidden")
	enter("soar on")
	assert(fly.Value == true, "on switched it off")
	enter("soar off")
	assert(fly.Value == false, "off did not switch it off")
	enter("soar speed 80")
	assert(speed.Value == 80, "the number was not set: " .. speed.Value)
	enter("soar speed 9999")
	assert(speed.Value == 200, "a number past the end was not kept in range")
	enter("soar mode gli")
	assert(mode.Value == "Glide", "the choice was not picked")
	enter("land here")
	assert(pressed == 1, "the button was not pressed")
	enter("wipe")
	assert(danger == 0 and window.visible, "a risky button was pressed from the command bar")
	enter("movement")
	assert(window.selected == cards, "the tab did not open")
	assert(#commands:Find("hidden switch") == 0, "a hidden tab shows up")
	assert(#commands:Find("qqqq") == 0 and #commands:Find("") > 0, "empty searches")
	assert(first("").title == "Movement", "the last command is not first")
	fly:SetValue(true)
	enter("stop all")
	assert(fly.Value == false, "stop all left a feature on")
	-- arrows move the choice around the list
	commands:Open("soar")
	commands:Move(-1)
	assert(commands.picked == #commands.results, "up from the first does not reach the last")
	commands:Move(1)
	assert(commands.picked == 1, "down from the last does not reach the first")
	commands:Close()
	commands.enabled = false
	commands:Open()
	assert(not commands:IsOpen(), "a switched off command bar opened")
	commands.enabled = true
end

-- ---- looks picked from pictures ----
do
	local options = library.Options
	local before = options.ThemeColor.Value
	local function tile(option, name)
		return assert(option.Frame:FindFirstChild("Pick_" .. name), "no picture for " .. name)
	end
	tile(options.ThemeColor, "Forest").Activated:Fire()
	assert(options.ThemeColor.Value == "Forest", "a theme picture does not set the theme")
	options.ThemeColor:SetValue(before)
	assert(options.ExorionStyle.Value == "Clean", "a fresh panel is not marked Clean")
	tile(options.ExorionStyle, "Glass").Activated:Fire()
	assert(options.LiquidGlass.Value and options.WindowOpacity.Value == 85, "the Glass picture does not turn glass on")
	assert(options.ExorionStyle.Value == "Glass", "the picked style is not marked")
	options.LiquidGlass:SetValue(false)
	assert(options.ExorionStyle.Value == nil, "a changed style is still marked")
	tile(options.ExorionStyle, "Clean").Activated:Fire()
	assert(options.ExorionStyle.Value == "Clean" and options.WindowOpacity.Value == 100, "Clean does not put the look back")
end

-- ---- a panel's own pictures ----
do
	local tab = window:AddTab({ Title = "Pictures", Group = "Main" })
	local card = tab:AddSection("Pictures")
	local drawn, got = {}, {}
	local pick = card:AddPictures("PcLook", {
		Title = "Look",
		Values = { "One", "Two" },
		Save = false,
		Draw = function(tile, value)
			drawn[value] = tile
		end,
		Callback = function(value)
			table.insert(got, value or "none")
		end,
	})
	local function marked(value)
		return drawn[value]:FindFirstChild("PickEdge").Thickness == 2
	end
	assert(pick.Value == nil and not marked("One"), "a picture is chosen before anybody chose")
	drawn.Two.Activated:Fire()
	assert(pick.Value == "Two" and got[#got] == "Two" and marked("Two"), "a tap on a picture did nothing")
	local count = #got
	pick:SetValue(nil, true)
	assert(#got == count and not marked("Two"), "a silent change kept the mark or called back")
	assert(#library.Errors == 0, "errors: " .. tostring(library.Errors[1] and library.Errors[1].message))
end

-- ---- pull-out cards ----
do
	local input = game:GetService("UserInputService")
	local cards = window:AddTab({ Title = "Pull", Group = "Main" })
	local card = cards:AddSection({ Title = "Puller", Column = 1 })
	local other = cards:AddSection({ Title = "Other", Column = 1 })
	local switch = card:AddToggle("PuSwitch", { Title = "Pulled switch" })
	local choice = card:AddDropdown("PuChoice", { Title = "Pulled choice", Values = { "A", "B" } })
	local pull = window.pullouts
	local header = card.Root:FindFirstChild("Header")
	local mouse = { UserInputType = Enum.UserInputType.MouseMovement, Position = Vector3.new(0, 0, 0) }
	-- drags the header from one point to another
	local function drag(x1, y1, x2, y2)
		local press = { UserInputType = Enum.UserInputType.MouseButton1, Position = Vector3.new(x1, y1, 0) }
		header.InputBegan:Fire(press)
		mouse.Position = Vector3.new(x2, y2, 0)
		input.InputChanged:Fire(mouse)
		input.InputEnded:Fire(press)
	end
	window.gui.AbsoluteSize = Vector2.new(1920, 1080)
	window:Fit()
	window.root.AbsolutePosition, window.root.AbsoluteSize = Vector2.new(500, 200), Vector2.new(800, 520)
	local corner = header:FindFirstChild("PullOut")
	corner.AbsolutePosition = Vector2.new(5000, 5000)

	drag(600, 300, 700, 320)
	assert(not card.out, "a drop inside the menu pulled the card out")
	cards:ResetLayout()
	drag(600, 300, 1500, 400)
	assert(card.out and card.Root:IsDescendantOf(card.out.frame), "the card did not leave the menu")
	assert(#window.gui:GetDescendants() > 0 and not card.Root:IsDescendantOf(window.root), "it is still in the menu")
	assert(card.pullIcon.ImageTransparency == 0, "a pulled card shows no way back")
	assert(card.out.stub.Parent == cards.columns[1], "no row was left behind")

	-- it works with the menu hidden, and its dropdown opens
	window:SetVisible(false)
	switch:SetValue(true)
	assert(switch.Value == true, "a pulled switch stopped working")
	local field = choice.Frame:FindFirstChild("Field")
	field.Activated:Fire()
	assert(#window.popups == 1 and X == nil, "a pulled dropdown did not open")
	game:GetService("RunService").RenderStepped:Fire(1 / 60)
	assert(#window.popups == 1, "the dropdown closed by itself while the menu is hidden")
	window:ClosePopups()

	-- moved by its header, kept on the screen, lined up with a near edge
	local before = card.out.at
	drag(1500, 400, 1400, 450)
	assert(card.out.at == before + Vector2.new(-100, 50), "it did not follow the pointer: " .. tostring(card.out.at))
	drag(1500, 400, 9000, 9000)
	assert(card.out.at.X < 1920 and card.out.at.Y < 1080, "it left the screen")
	drag(1500, 400, -9000, -9000)
	assert(card.out.at == Vector2.new(6, 6), "it did not stop at the corner")

	-- the place is saved, and comes back in the next session
	window:SetVisible(true)
	window.configs.saveLibrary()
	-- the second panel would close this one: they share a folder
	local env, shared = getgenv(), "ExorionUI_instanceElements"
	local mine = env[shared]
	env[shared] = nil
	local again = build()
	local next = again:CreateWindow({ Title = "Elements", Folder = "Elements", Storage = storage })
	local nextTab = next:AddTab({ Title = "Pull", Group = "Main" })
	local nextCard = nextTab:AddSection({ Title = "Puller", Column = 1 })
	local nextOther = nextTab:AddSection({ Title = "Other", Column = 1 })
	next:Start()
	assert(nextCard.out and nextCard.out.at == Vector2.new(6, 6), "the pulled card did not come back")
	assert(not nextOther.out, "a card that was not pulled came out")
	again:Destroy()
	env[shared] = mine

	-- back in its tab, in its old place
	card.out.stub.Activated:Fire()
	assert(not card.out and card.Root.Parent == cards.columns[1], "the card did not go back")
	assert(card.Root.LayoutOrder < other.Root.LayoutOrder, "it lost its place")
	assert(cards.columns[1]:FindFirstChild("PulledRow") == nil, "the row stayed behind")
	-- the corner button, and Reset layout
	corner.Activated:Fire()
	assert(card.out, "the corner button does nothing")
	cards:ResetLayout()
	assert(not card.out and card.Root.Parent == cards.columns[1], "reset layout left the card out")
	-- a hidden card hides its window
	pull.Out(card, Vector2.new(300, 300))
	card.Root.Visible = false
	card.Root:GetPropertyChangedSignal("Visible"):Fire()
	assert(card.out.frame.Visible == false, "a hidden card left an empty window")
	card.Root.Visible = true
	card.Root:GetPropertyChangedSignal("Visible"):Fire()
	-- a phone keeps one card out
	window.gui.AbsoluteSize = Vector2.new(400, 700)
	window:Fit()
	pull.Out(other, Vector2.new(20, 20))
	assert(other.out and not card.out and #pull.list == 1, "a phone shows more than one pulled card")
	pull.Back(other)
	window.gui.AbsoluteSize = Vector2.new(1920, 1080)
	window:Fit()
end

-- ---- tabs that follow a switch ----
do
	local card = tab:AddSection({ Title = "Switched tabs", Column = 2 })
	local switch = card:AddToggle("StSwitch", { Title = "Switched feature" })
	local pages = card:AddTabs({ "One", "Two" })
	local deep = pages.Two:AddSlider("StDeep", { Title = "Deep setting", Min = 0, Max = 10, Default = 5 })
	library:ShowWhen(pages, "StSwitch")
	assert(pages.Frame.Visible == false, "the tabs show while their switch is off")
	switch:SetValue(true)
	assert(pages.Frame.Visible and pages.Selected == "One", "the tabs did not appear")
	switch:SetValue(false)
	-- a search result still gets there
	window:Reveal({ section = pages.Two, row = deep.Frame })
	assert(pages.Frame.Visible and pages.Selected == "Two", "search cannot reach a hidden page")
	window:RefreshShown()
	assert(not pages.Frame.Visible, "the tabs stayed")
end

-- ---- quick bar ----
do
	local input = game:GetService("UserInputService")
	local heartbeat = game:GetService("RunService").Heartbeat
	local card = tab:AddSection({ Title = "Quick", Column = 2 })
	card:AddToggle("QbFly", { Title = "Quick fly", Action = true })
	local held, pressed = {}, 0
	local bar = window:AddQuickBar(card, {
		Items = {
			{ Name = "Fly", Icon = "move", Id = "QbFly" },
			{ Name = "Up", Icon = "chevron-up", When = "QbFly", Hold = function(down) table.insert(held, down) end },
			{ Name = "Go", Icon = "play", Run = function() pressed += 1 end },
			{ Name = "Finger", Icon = "crosshair", Touch = true, Hold = function() end },
			{ Name = "Gone", Icon = "x", Id = "NoSuchOption" },
		},
		Default = { "Fly", "Up", "Go", "Finger", "Gone" },
	})
	local options = library.Options
	local frame = window.backLayer:FindFirstChild("QuickBar")
	local function tile(name)
		for _, entry in ipairs(bar.tiles) do
			if entry.item.Name == name then
				return entry
			end
		end
	end
	assert(options.QuickBar.Value == false and not frame.Visible, "it shows by default with a mouse")
	window:SetVisible(false)
	options.QuickBar:SetValue(true)
	assert(frame.Visible and tile("Menu") and tile("Fly") and tile("Stop all"), "the bar is not there")
	assert(not tile("Up") and not tile("Finger") and not tile("Gone"), "a button shows that should not")
	tile("Go").button.Activated:Fire()
	tile("Fly").button.Activated:Fire()
	assert(pressed == 1 and options.QbFly.Value == true and tile("Fly").on, "a tap did nothing")
	-- a button that is only there while something is on, and works while held
	bar.Refresh()
	local up = assert(tile("Up"), "the button for flying up is missing")
	local press = { UserInputType = Enum.UserInputType.MouseButton1, Position = Vector3.new(0, 0, 0) }
	up.button.InputBegan:Fire(press)
	assert(held[1] == true and #held == 1, "holding does nothing")
	input.InputEnded:Fire(press)
	assert(held[2] == false, "letting go does nothing")
	-- never stuck: it goes away while a finger is on it
	up.button.InputBegan:Fire(press)
	tile("Stop all").button.Activated:Fire()
	bar.Refresh()
	assert(options.QbFly.Value == false and not tile("Up") and held[4] == false, "a held button got stuck")
	input.InputEnded:Fire(press)
	-- a phone: bigger, finger buttons, and it wraps instead of running off the screen
	input.TouchEnabled = true
	window.gui.AbsoluteSize = Vector2.new(220, 700)
	window:Fit()
	bar.Refresh()
	assert(tile("Finger") and frame.Size.X.Offset * frame:FindFirstChildOfClass("UIScale").Scale <= 220, "it is wider than the phone")
	assert(tile("Stop all").button.Position.Y.Offset > tile("Menu").button.Position.Y.Offset, "it did not wrap")
	input.TouchEnabled = false
	window.gui.AbsoluteSize = Vector2.new(1920, 1080)
	window:Fit()
	-- a tap on the dots folds it, a drag moves it, and the place is kept
	bar.Refresh()
	local function grip()
		return frame:FindFirstChild("Content"):FindFirstChild("Grip")
	end
	grip().InputBegan:Fire(press)
	input.InputEnded:Fire(press)
	bar.Refresh()
	assert(bar.folded and #bar.tiles == 0, "a tap did not fold it")
	grip().InputBegan:Fire(press)
	input.InputEnded:Fire(press)
	bar.Refresh()
	local before = frame.Position
	grip().InputBegan:Fire(press)
	input.InputChanged:Fire({ UserInputType = Enum.UserInputType.MouseMovement, Position = Vector3.new(60, 90, 0) })
	input.InputEnded:Fire(press)
	assert(not bar.folded and frame.Position.X.Offset == before.X.Offset + 60, "it does not follow the drag")
	assert(bar.GetPosition().y > 0, "its place is not saved")
	-- away while the menu covers the screen
	window:SetVisible(true)
	bar.Refresh()
	assert(not frame.Visible, "it covers the menu")
	options.QuickBar:SetValue(false)
	heartbeat:Fire(1 / 60)
end

-- ---- pet ----
do
	local pet = window.pet
	local heartbeat = game:GetService("RunService").Heartbeat
	local pick = library.Options.ExorionPet
	local clock, now = os.clock, os.clock()
	os = setmetatable({
		clock = function()
			return now
		end,
	}, { __index = os })
	local function run(seconds)
		for _ = 1, seconds * 30 do
			now += 1 / 30
			heartbeat:Fire(1 / 30)
		end
	end
	local function find(root, name)
		for _, object in ipairs(root:GetDescendants()) do
			if object.Name == name then
				return object
			end
		end
	end
	assert(pick and pick.Value == false and not find(window.gui, "Pet"), "a pet shows by default")
	library:PauseAll()
	pick:SetValue(true)
	local robot = find(window.gui, "Pet")
	assert(robot and pet.frame == 0, "the robot did not appear")
	run(0.5)
	assert(pet.frame == 5, "it does not say hello")
	-- it wears the theme
	library.Options.ThemeColor:SetValue("Emerald")
	assert(find(robot, "Body").ImageColor3 == library:GetPalette().Accent, "the robot kept the old theme's colour")
	-- asleep while nothing runs, awake while something does
	run(12)
	assert(pet.frame == 3 or pet.frame == 4, "it does not fall asleep: " .. tostring(pet.frame))
	local feature = section:AddToggle("PetFeature", { Title = "Pet feature", Action = true })
	feature:SetValue(true)
	run(0.6)
	assert(pet.frame == 5, "it does not cheer when a feature starts")
	run(12)
	assert(pet.frame == 0 or pet.frame == 1, "it sleeps while a feature runs")
	-- good news, and only that
	feature:SetValue(false)
	run(12)
	window:Notify({ Title = "News", Content = "nothing much" })
	run(0.5)
	assert(pet.frame ~= 5, "it cheers at everything")
	window:Notify({ Title = "News", Content = "a rare fruit", Good = true })
	run(0.5)
	assert(pet.frame == 5, "it missed the good news")
	-- its voice: happy at good news, sleepy once per nap, silent when switched off
	do
		local said = {}
		local function voice(key)
			window.sounds.objects[key] = {
				Destroy = function() end,
				Play = function()
					table.insert(said, key)
				end,
			}
		end
		voice("petHappy")
		voice("petSleep")
		run(12)
		assert(table.concat(said, ",") == "petSleep", "wrong sounds while dozing off: " .. table.concat(said, ","))
		pet.Cheer()
		assert(said[2] == "petHappy", "it cheers without a sound")
		library.Options.ExorionPetSounds:SetValue(false)
		run(3)
		pet.Cheer()
		assert(#said == 2, "it talks with Pet sounds off")
		library.Options.ExorionPetSounds:SetValue(true)
	end
	-- Sharp reaches the knobs, and Soft brings them back round
	do
		local knob = find(window.gui, "SwitchThumb"):FindFirstChildOfClass("UICorner")
		library.Options.ExorionCorners:SetValue("Sharp")
		assert(knob.CornerRadius.Offset < 3, "the switch knob stays round on Sharp")
		library.Options.ExorionCorners:SetValue("Soft")
		assert(knob.CornerRadius.Offset == 6, "the switch knob did not get round again")
	end
	assert(find(robot, "Details").ImageRectOffset.Y == 96, "the face is missing")
	pick:SetValue(false)
	assert(not find(window.gui, "Pet"), "the pet stayed")
	-- a pet saved by name in an older version
	for name, on in pairs({ None = false, Cat = true, Slime = true, Orbit = true }) do
		assert(pick.Upgrade(name) == on, name .. " is read wrong")
	end
	assert(pick.Upgrade(true) == true and pick.Upgrade(false) == false, "the switch is read wrong")
	os = getmetatable(os).__index
end

-- ---- borders ----
do
	local borders = window.borders
	local heartbeat = game:GetService("RunService").Heartbeat
	local pick = library.Options.ExorionBorder
	assert(pick and pick.Value == "None" and not borders.list[1].frame.Visible, "a border shows by default")
	local count = #borders.list
	assert(count == 5, "window, sidebar, dashboard, island and quick bar should have one: " .. count)
	do
		local board = window.backLayer:FindFirstChild("Dashboard"):FindFirstChild("DashboardPanel")
		assert(board and board:FindFirstChild("Border"), "the dashboard has no border style")
		local tiles = 0
		for _, object in ipairs(board:GetDescendants()) do
			tiles += object.Name == "CardIconTile" and 1 or 0
		end
		assert(tiles >= 3, "the dashboard's cards have no icon tiles: " .. tiles)
	end
	for _, style in ipairs({ "Flow", "Alive", "Frost" }) do
		pick:SetValue(style)
		for _, entry in ipairs(borders.list) do
			assert(entry.frame.Visible and entry.soft.Visible == (style == "Frost"), style .. " is not drawn")
		end
		task.wait(0.05)
		heartbeat:Fire(1 / 60)
	end
	-- the island's line follows a theme change
	pick:SetValue("Frost")
	local before = borders.list[1].haze.Color
	library.Options.ThemeColor:SetValue("Crimson")
	assert(borders.list[1].haze.Color ~= before, "a border kept the old theme's colour")
	-- a pulled card gets one, and it goes away with the card
	window.pullouts.Out(section, Vector2.new(300, 300))
	assert(#borders.list == count + 1, "a pulled card has no border")
	window.pullouts.Back(section)
	borders.Set("Corners") -- a style that is gone
	assert(borders.style == "None" and not borders.list[1].frame.Visible, "an unknown style was kept")
	pick:SetValue("None")
end

-- ---- guard: a renamed Dex window closes the panel, ordinary windows do not ----
do
	local core = game:GetService("CoreGui")
	local function gui(name, tree)
		local screen = Instance.new("ScreenGui")
		screen.Name = name
		local function fill(parent, items)
			for child, inside in pairs(items) do
				local object = Instance.new("Frame")
				object.Name = child
				object.Parent = parent
				fill(object, inside)
			end
		end
		fill(screen, tree)
		screen.Parent = core
		core.ChildAdded:Fire(screen) -- the fake engine does not announce new children
		return screen
	end
	gui("Window", { Main = { Content = {}, TopBar = { Title = {} } } })
	gui("Shop", { Main = { Content = {}, TopBar = { Title = {}, Close = {} } } })
	task.wait(2.2)
	assert(not library.Unloaded, "an ordinary window closed the panel")

	local guarded = build()
	local closed = false
	local other = guarded:CreateWindow({
		Title = "Guard",
		Folder = "Guard",
		Storage = storage,
		OnUnload = function()
			closed = true
		end,
	})
	other:AddTab({ Title = "Main", Group = "Main" })
	other:Start()
	task.wait(0.1)
	assert(not closed, "the guard closed a clean start")
	local handle = getgenv()["ExorionUI_instanceGuard"]
	assert(handle and handle.Options == nil and handle.Window == nil, "the shared handle exposes the panel")
	local dex = gui("abc", {
		Main = {
			Content = {},
			Outlines = {},
			ResizeControls = {},
			TopBar = { Title = {}, Close = {}, Minimize = {} },
		},
	})
	task.wait(0.7)
	assert(closed and guarded.Unloaded, "a renamed explorer went unnoticed")
	dex:Destroy()
end

assert(#library.Errors == 0, "errors: " .. tostring(library.Errors[1] and library.Errors[1].message))
library:Destroy()

return true
]==]

local needle = 'local source = fs.readFile("dist/ExorionDemo.luau") .. "\\nreturn Exorion, window"'
local startAt, endAt = fixture:find(needle, 1, true)
assert(startAt and endAt, "fixture loader changed")
local source = "local function build()\n" .. fs.readFile("dist/ExorionUI.luau") .. "\nend\n" .. exercise
fixture = fixture:sub(1, startAt - 1)
	.. ("local source = %q"):format(source)
	.. fixture:sub(endAt + 1)
	.. [[
local ok, result = pcall(load)
if not ok or result ~= true then
	print("FAIL elements: " .. tostring(result))
	process.exit(1)
end
if #warnings > 0 then
	print("FAIL elements warned: " .. table.concat(warnings, "; "))
	process.exit(1)
end
print("elements test passed")
process.exit(0)
]]
luau.load(fixture, { debugName = "elements", injectGlobals = true })()
