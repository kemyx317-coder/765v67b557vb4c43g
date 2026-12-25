-- Offline test of the pickable boxes in the Exorion Island. It reuses the fake engine of tests/smoke.luau
-- and runs the built library.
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

local library = build()
local window = library:CreateWindow({ Title = "Island Panel", Folder = "IslandPanel", Storage = storage })
window:AddTab({ Title = "Main", Group = "Main" }):AddSection("Farm"):AddToggle("Run", { Title = "Run", Default = true })
window:Start()

for _, id in ipairs({ "ExorionIslandShows", "ExorionDashboardIdle", "ExorionDashboardCard", "ExorionDashboardHud1" }) do
	assert(not library.Options[id], "this setting is back: " .. id)
end
assert(library.Options.FarmDashboard.Value and library.Options.ExorionIsland.Value, "the two switches are missing")
-- a panel picks the boxes from its script
local pick = {
	SetValue = function(_, names)
		window.island:SetTiles(names)
	end,
}
local function find(name)
	for _, object in ipairs(window.gui:GetDescendants()) do
		if object.Name == name then
			return object
		end
	end
end
local box = assert(find("IslandServer"), "island boxes missing")
local function shown()
	local count = 0
	for index = 1, 7 do
		if find("IslandVital" .. index).Visible then
			count += 1
		end
	end
	return count
end
assert(shown() == 3 and box.Size.Y.Offset == 42, "default should be one row of three: " .. shown())
pick:SetValue({ "FPS", "Ping", "Players", "Server age", "Features on", "Memory" })
assert(shown() == 6 and box.Size.Y.Offset == 90, "six boxes should make two rows")
pick:SetValue({ "FPS", "Ping", "Players", "Server age", "Features on", "Memory", "Session time" })
assert(shown() == 7 and box.Size.Y.Offset == 138, "seven boxes should make three rows")
window.island:SetOpen(true)
window.island.Refresh()
local holder = assert(find("Island"), "island holder missing")
assert(holder.Size.X.Offset <= 330, "open island is too wide: " .. tostring(holder.Size.X.Offset))
pick:SetValue({})
assert(shown() == 0 and box.Visible == false, "no boxes should hide the row")
pick:SetValue({ "Features on" })
assert(shown() == 1 and box.Visible, "one box")
window.island.Refresh()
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
	print("FAIL island tiles: " .. tostring(result))
	process.exit(1)
end
if #warnings > 0 then
	print("FAIL island tiles warned: " .. table.concat(warnings, "; "))
	process.exit(1)
end
print("island tiles test passed")
process.exit(0)
]]
luau.load(fixture, { debugName = "tiles", injectGlobals = true })()
