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

-- places saved for the old Home (Community on the right, no homeLayout) are dropped once;
-- folded cards stay folded
seed = '{"layout":{"Home/Community":{"column":2,"order":30},"Home/Welcome":{"column":1,"order":10,"collapsed":true}}}'
do
	local old = build()
	local oldWindow = old:CreateWindow({ Title = "Old Home", Folder = "OldHome", Storage = storage })
	oldWindow:Start()
	local column = columnOf(oldWindow, "Community")
	local _, folded = columnOf(oldWindow, "Welcome")
	assert(column == 1, "an old saved layout kept Community on the right")
	assert(folded == true, "an old saved layout lost a folded card")
	old:Destroy()
end
-- a layout saved for this Home is kept, moves included
seed = '{"homeLayout":2,"layout":{"Home/Community":{"column":2,"order":30}}}'
do
	local current = build()
	local currentWindow = current:CreateWindow({ Title = "New Home", Folder = "NewHome", Storage = storage })
	currentWindow:Start()
	assert(columnOf(currentWindow, "Community") == 2, "a current saved layout was ignored")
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
assert(home and #home.sections == 6, "Home should have welcome, game, status, community, server and tip")
assert(window.HomeBanner and window.HomeBanner.Type == "Banner", "Home game banner missing")
assert(library.Options.ThemeColor.Value == "Exorion", "a fresh panel does not start on the Exorion theme")
-- Community shows the Discord server as a wide banner tinted by the theme's accent; offline
-- it keeps its plain words
do
	local banner
	for _, section in ipairs(home.sections) do
		if section.title == "Community" then
			for _, object in ipairs(section.Container:GetDescendants()) do
				if object.Name == "BannerImage" then
					banner = object
				end
			end
		end
	end
	assert(banner and banner.Size.X.Scale == 1, "Community has no wide Discord banner")
	assert(banner.ImageColor3 == library:GetPalette().Accent, "the Discord banner does not take the accent")
	local words = {}
	for _, object in ipairs(banner.Parent:GetChildren()) do
		if object:IsA("TextLabel") then
			table.insert(words, object.Text)
		end
	end
	assert(table.concat(words, " / ") == "Discord / Updates, support and new panels", "Discord banner words changed")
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
