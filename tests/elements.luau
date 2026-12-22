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
	assert(window.brandImage.Image:find("aperture-Exorion", 1, true), "no default logo")
	library.Options.ThemeColor:SetValue("Mint")
	assert(window.brandImage.Image:find("aperture-Mint", 1, true), "the theme's logo did not arrive")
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
