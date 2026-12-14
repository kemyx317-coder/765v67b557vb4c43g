-- Offline test that the code in README.md (Quick start, the five steps, Session tab, dashboard, Options) really runs.
-- It reuses the fake engine of tests/smoke.luau and runs the built library.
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

local Exorion = build()

-- Quick start, then steps 2 to 5 of "How to use it"
local window = Exorion:CreateWindow({ Title = "My Panel", Version = "v1.0", Folder = "MyPanel", Storage = storage })
local tab = window:AddTab({ Title = "Main", Icon = "wrench", Group = "Main" })

tab:AddSection("Basics"):AddToggle("AutoTask", {
	Title = "Auto task",
	Action = true,
	Callback = function(on) end,
})

local section = tab:AddSection({ Title = "More", Icon = "check", Column = 1 })
section:AddButton({ Title = "Say hello", Callback = function()
	window:Notify({ Title = "My Panel", Content = "Hello!" })
end })
section:AddSlider("Delay", { Title = "Delay", Min = 0, Max = 5, Default = 1.5, Rounding = 1, Suffix = "s" })
section:AddDropdown("Mode", { Title = "Mode", Values = { "Nearest", "Lowest" }, Default = "Nearest" })

-- optional Session tab, asked for before Start
window:AddSessionTabs()
window:Start()

assert(Exorion.Options.Delay.Value == 1.5, "slider default")
Exorion.Options.Delay:SetValue(2)
assert(Exorion.Options.Delay.Value == 2, "SetValue")
local seen
Exorion.Options.Mode:OnChanged(function(mode)
	seen = mode
end)
assert(seen == "Nearest", "OnChanged did not run once at once")
assert(type(Exorion.Version) == "string" and Exorion.IntegrationVersion == 1, "version fields")
assert(Exorion.Unloaded == false or Exorion.Unloaded == nil, "Unloaded flag")

window.dashboard:Set({
	running = true,
	mode = "Farming",
	status = "Collecting",
	stats = { { id = "coins", label = "Coins", value = 120, icon = "coins", track = true } },
	hudStats = { "coins" },
})
window.recap:Note("error", "Something your script wants to report")
window:SelectTab(tab, true)

assert(#Exorion.Errors == 0, "errors: " .. tostring(Exorion.Errors[1] and Exorion.Errors[1].message))
Exorion:Destroy()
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
	print("FAIL readme: " .. tostring(result))
	process.exit(1)
end
if #warnings > 0 then
	print("FAIL readme warned: " .. table.concat(warnings, "; "))
	process.exit(1)
end
print("readme test passed")
process.exit(0)
]]
luau.load(fixture, { debugName = "readme", injectGlobals = true })()
