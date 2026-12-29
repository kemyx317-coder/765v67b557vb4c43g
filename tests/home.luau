-- Offline test of the shared Home tab (server and community sections). It reuses the fake engine of tests/smoke.luau
-- and runs the built library.
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local fixture = fs.readFile("tests/smoke.luau")
local boundary = assert(fixture:find("-- the previous panel's look", 1, true), "fixture boundary changed")
fixture = fixture:sub(1, boundary - 1)

local exercise = [==[
local files = {}
-- a library.json from an earlier run (its card places), served until the panel writes its own
local seed
local function seeded(path)
	return files[path] or (seed and path:sub(-13) == "/library.json" and seed) or nil
end
local storage = {
	persistent = true,
	exists = function(path)
		return seeded(path) ~= nil
	end,
	read = function(path)
		return seeded(path)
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

local function columnOf(window, title)
	for _, section in ipairs(window.HomeTab.sections) do
		if section.title == title then
			return section.column, section.collapsed
		end
	end
end

-- places saved for the old Home (Server on the right, no homeLayout) are dropped once;
-- folded cards stay folded
seed = '{"layout":{"Home/Server":{"column":2,"order":30},"Home/Welcome":{"column":1,"order":10,"collapsed":true}}}'
do
	local old = build()
	local oldWindow = old:CreateWindow({ Title = "Old Home", Folder = "OldHome", Storage = storage })
	oldWindow:Start()
	local column = columnOf(oldWindow, "Server")
	local _, folded = columnOf(oldWindow, "Welcome")
	assert(column == 1, "an old saved layout kept Server on the right")
	assert(folded == true, "an old saved layout lost a folded card")
	old:Destroy()
end
-- a layout saved for this Home is kept, moves included
seed = '{"homeLayout":4,"layout":{"Home/Server":{"column":2,"order":30}}}'
do
	local current = build()
	local currentWindow = current:CreateWindow({ Title = "New Home", Folder = "NewHome", Storage = storage })
	currentWindow:Start()
	assert(columnOf(currentWindow, "Server") == 2, "a current saved layout was ignored")
	current:Destroy()
end
seed = nil

local library = build()
local window = library:CreateWindow({ Title = "Home Panel", Folder = "HomePanel", Storage = storage })
window:AddTab({ Title = "Main", Group = "Main" }):AddSection("Farm")
window:Start()

-- no start-up animation: the window is there as soon as Start returns
assert(window.root.Visible and not window.gui:FindFirstChild("ExorionIntro"), "the window is not shown right after Start")

-- keybinds are keycaps: a cap as wide as its name on a darker lip; an empty key is dimmed
do
	local section = window.tabs[1].sections[1]
	local bind = section:AddKeybind("HomeKeycapTest", { Title = "Key", Default = "G" })
	local cap = bind.Frame:FindFirstChild("Keycap")
	local key = cap and cap:FindFirstChild("Key")
	assert(key and cap:FindFirstChild("KeyLip") and key.Text == "G", "the keybind is not a keycap")
	assert(key.AutomaticSize == Enum.AutomaticSize.X, "the keycap does not fit its name")
	local bright = key.TextColor3
	-- the cross beside a bound key clears it, and hides once there is nothing to clear
	local clear = bind.Frame:FindFirstChild("Unbind")
	assert(clear and clear.Visible, "a bound key has no unbind cross")
	clear.Activated:Fire()
	assert(bind.Value == "None" and not clear.Visible, "the cross did not unbind the key")
	assert(key.TextColor3 ~= bright, "an empty keycap is not dimmed")
	bind:Destroy()
end

local home = window.HomeTab
assert(home and #home.sections == 4, "Home should have welcome, status, server and tip")
assert(window.HomeBanner == nil, "Home should omit the game banner by default")
assert(library.Options.ThemeColor.Value == "Mono", "a fresh panel does not start on the Mono theme")
-- the Discord banner: across the top of Home, above both columns, drawn in a handful of labels
do
	local hero = window.DiscordBanner
	assert(hero and hero.Root.Parent == home.page, "Home has no Discord banner")
	assert(home.columns[1].Position.Y.Offset == hero.height + 10, "the cards do not start under the banner")
	local function find(root, name)
		for _, object in ipairs(root:GetDescendants()) do
			if object.Name == name then
				return object
			end
		end
	end
	-- offline it keeps its plain words
	assert(find(hero.Root, "BannerTitle").Text == "Join our Discord", "the banner's title changed")
	assert(
		find(hero.Root, "BannerSubtitle").Text == "Updates, support and new panels",
		"the banner's words changed"
	)

	local heartbeat = game:GetService("RunService").Heartbeat
	local clock = os.clock
	local now = clock()
	os = setmetatable({
		clock = function()
			return now
		end,
	}, { __index = os })
	local writes = 0
	local function run(seconds)
		for _ = 1, seconds * 60 do
			now += 1 / 60
			heartbeat:Fire(1 / 60)
		end
	end
	local function labels(name)
		local list = {}
		for _, object in ipairs(find(hero.Root, name):GetChildren()) do
			if object.Name == "Rows" then
				table.insert(list, object)
			end
		end
		return list
	end
	local function ink(list)
		local total = 0
		for _, object in ipairs(list) do
			total += #object.Text:gsub("[ \n]", "")
		end
		return total
	end
	window:SelectTab(home, true)
	run(2)
	local word, icon = labels("Wordmark"), labels("DiscordIcon")
	assert(#word == 6 and #icon == 6, "a shape uses more labels than six")
	assert(find(hero.Root, "Wordmark").Parent:IsA("CanvasGroup"), "the characters are drawn again in every frame")
	assert(ink(word) > 200 and ink(icon) > 150, "the shapes are empty")
	-- every label has all its lines (or rows would slide up) and no blanks to lay out at their ends
	do
		local _, lines = word[1].Text:gsub("\n", "")
		for _, object in ipairs(word) do
			local _, count = object.Text:gsub("\n", "")
			assert(count == lines and lines > 5, "a label lost lines: " .. count)
			assert(not object.Text:find(" \n", 1, true), "blanks at the end of a line")
		end
	end
	assert(icon[3].TextColor3 == library:GetPalette().Accent, "the icon does not take the accent")
	library.Options.ThemeColor:SetValue("Mint")
	assert(icon[3].TextColor3 == library:GetPalette().Accent, "the icon did not follow the theme")

	-- while the menu still grows to its size the shapes stay away, and come back right after
	do
		local canvas = find(hero.Root, "Canvas")
		window.uiScale.Scale = window.scale * 0.95
		run(0.1)
		assert(canvas.GroupTransparency == 1, "the shapes show at a size they do not fit")
		window.uiScale.Scale = window.scale
		run(0.5)
		assert(canvas.GroupTransparency == 0, "the shapes did not come back")
	end

	-- nothing is redrawn while another tab is open or the menu is hidden
	local watched = setmetatable({}, { __mode = "k" })
	for _, object in ipairs(icon) do
		watched[object] = object.Text
	end
	local function changed()
		for object, text in pairs(watched) do
			if object.Text ~= text then
				return true
			end
		end
		return false
	end
	window:SelectTab(window.tabs[2], true)
	run(3)
	assert(not changed(), "the banner runs behind another tab")
	window:SelectTab(home, true)
	window:SetVisible(false)
	run(3)
	assert(not changed(), "the banner runs while the menu is hidden")
	window:SetVisible(true)
	run(3)
	assert(changed(), "the banner stands still on Home")

	-- Reduce UI motion holds one view
	library.Options.ExorionReduceMotion:SetValue(true)
	run(2)
	for _, object in ipairs(icon) do
		watched[object] = object.Text
	end
	run(4)
	assert(not changed(), "the banner moves with Reduce UI motion on")
	library.Options.ExorionReduceMotion:SetValue(false)

	-- a click copies the invite; letting go early keeps the icon; 6.7 seconds bursts it once
	local press = { UserInputType = Enum.UserInputType.MouseButton1, Position = Vector3.new(0, 0, 0) }
	local hit = find(hero.Root, "IconHit")
	local input = game:GetService("UserInputService")
	local notes = 0
	local notify = window.Notify
	window.Notify = function(self, note)
		notes += 1
		return notify(self, note)
	end
	hit.InputBegan:Fire(press)
	run(0.1)
	input.InputEnded:Fire(press)
	assert(notes == 1, "a click on the icon did not answer")
	hit.InputBegan:Fire(press)
	run(5)
	input.InputEnded:Fire(press)
	run(2)
	assert(find(hero.Root, "DiscordIcon").Visible, "the icon burst before its time")
	assert(icon[3].TextColor3 == library:GetPalette().Accent, "the icon did not cool down")
	hit.InputBegan:Fire(press)
	run(7)
	assert(not find(hero.Root, "DiscordIcon").Visible, "the icon did not burst")
	assert(find(hero.Root, "Burst"), "the burst has no pieces")
	run(4)
	assert(not find(hero.Root, "Burst"), "the burst was not cleaned up")
	input.InputEnded:Fire(press)
	assert(notes == 2, "the burst should say one thing: " .. notes)
	-- it stays gone after the window is arranged again
	window:Fit()
	run(1)
	assert(not find(hero.Root, "DiscordIcon").Visible, "the icon came back")

	-- dragging the corner changes the width every frame: the shape keeps its views while it only
	-- moves, and is redrawn whole when its size changes
	do
		local wide = window.root.Size.X.Offset
		local function shown()
			local text = {}
			for _, object in ipairs(word) do
				table.insert(text, object.Text)
			end
			return table.concat(text)
		end
		local frame = find(hero.Root, "Wordmark")
		for step = 1, 30 do
			window.pendingSize = Vector2.new(wide - step * 4, 520)
			game:GetService("RunService").RenderStepped:Fire(1 / 60)
			run(1 / 60)
		end
		run(1)
		local _, lines = word[1].Text:gsub("\n", "")
		assert(math.abs(lines * 2 * 2 - frame.Size.Y.Offset) <= 6, "the wordmark kept its old size after a resize")
		assert(#shown() > 200, "the wordmark vanished after a resize")
		window.pendingSize = Vector2.new(wide, 520)
		game:GetService("RunService").RenderStepped:Fire(1 / 60)
		run(1)
	end
	-- on a phone the banner scrolls with the page and never pushes the cards out
	window.gui.AbsoluteSize = Vector2.new(375, 700)
	window:Fit(true)
	assert(home.single and home.columns[1].Position.Y.Offset == hero.height + 10, "phone layout lost the banner")
	assert(not find(hero.Root, "Wordmark").Visible, "the wordmark runs into the words on a phone")
	-- a sideways phone has room for both columns, until a large interface scale leaves none
	input.TouchEnabled = true
	window.gui.AbsoluteSize = Vector2.new(844, 390)
	window:SetScale(1)
	assert(not home.single, "a sideways phone lost its two columns")
	window:SetScale(1.6)
	assert(home.single, "a short page keeps two crowded columns under the banner")
	input.TouchEnabled = false
	window:SetScale(1)
end
-- a panel can leave it out
do
	local plain = build()
	local plainWindow = plain:CreateWindow({ Title = "Plain", Folder = "Plain", Storage = storage, DiscordBanner = false })
	plainWindow:Start()
	assert(plainWindow.DiscordBanner == nil, "DiscordBanner = false still shows the banner")
	assert(plainWindow.HomeTab.columns[1].Position.Y.Offset == 0, "an empty space was left for the banner")
	plain:Destroy()
end
local input = library.Options.ExorionJoinJobId
assert(input and input.Type == "Input", "join-by-Job-ID input missing")
assert(input.Save == false, "the join box must never be saved in configs")
input:SetValue("game:GetService('TeleportService'):TeleportToPlaceInstance(1, '0123abcd-4567-89ab-cdef-0123456789ab', p)")
assert(input.Value:find("0123abcd", 1, true), "input did not keep the pasted text")
assert(library:GetDiscordLink() == "https://discord.gg/cnVgGqusgX", "discord link changed")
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
	print("FAIL home: " .. tostring(result))
	process.exit(1)
end
if #warnings > 0 then
	print("FAIL home warned: " .. table.concat(warnings, "; "))
	process.exit(1)
end
print("home test passed")
process.exit(0)
]]
luau.load(fixture, { debugName = "home", injectGlobals = true })()
