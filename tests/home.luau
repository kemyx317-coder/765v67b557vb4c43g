-- Offline test of the shared Home tab (server and community sections). It reuses the fake engine of tests/smoke.luau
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
local window = library:CreateWindow({ Title = "Home Panel", Folder = "HomePanel", Storage = storage })
window:AddTab({ Title = "Main", Group = "Main" }):AddSection("Farm")
window:Start()

local home = window.HomeTab
assert(home and #home.sections == 8, "Home should have the game, server and community sections")
assert(window.HomeBanner and window.HomeBanner.Type == "Banner", "Home game banner missing")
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
