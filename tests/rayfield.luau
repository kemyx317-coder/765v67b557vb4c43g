-- Offline test of the Rayfield-style API. It reuses the fake engine of tests/smoke.luau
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
	list = function(folder)
		local result = {}
		for path in pairs(files) do
			if path:sub(1, #folder + 1) == folder .. "/" then
				table.insert(result, path)
			end
		end
		return result
	end,
	folder = function() end,
}

local seen = {}
local function open()
	local Rayfield = build()
	local Window = Rayfield:CreateWindow({
		Name = "Ray Panel",
		LoadingTitle = "Ray Panel",
		ToggleUIKeybind = "K",
		ConfigurationSaving = { Enabled = true, FolderName = "RayPanel", FileName = "main" },
		Storage = storage,
	})
	local Tab = Window:CreateTab("Combat", "swords")
	Tab:CreateSection("Aim")
	seen.toggle = Tab:CreateToggle({
		Name = "Lock on",
		CurrentValue = false,
		Flag = "LockOn",
		Callback = function(value)
			seen.lock = value
		end,
	})
	seen.slider = Tab:CreateSlider({
		Name = "Range",
		Range = { 10, 100 },
		Increment = 10,
		Suffix = "studs",
		CurrentValue = 40,
		Flag = "Range",
		Callback = function(value)
			seen.range = value
		end,
	})
	seen.fine = Tab:CreateSlider({
		Name = "Delay",
		Range = { 0, 1 },
		Increment = 0.05,
		CurrentValue = 0.25,
		Flag = "Delay",
		Callback = function(value)
			seen.delay = value
		end,
	})
	seen.dropdown = Tab:CreateDropdown({
		Name = "Mode",
		Options = { "Near", "Far" },
		CurrentOption = { "Near" },
		MultipleOptions = false,
		Flag = "Mode",
		Callback = function(options)
			seen.mode = options
		end,
	})
	seen.multi = Tab:CreateDropdown({
		Name = "Parts",
		Options = { "Head", "Torso", "Legs" },
		CurrentOption = { "Head" },
		MultipleOptions = true,
		Flag = "Parts",
		Callback = function(options)
			seen.parts = options
		end,
	})
	Tab:CreateSection("Extras")
	seen.input = Tab:CreateInput({
		Name = "Name",
		CurrentValue = "",
		PlaceholderText = "type",
		RemoveTextAfterFocusLost = false,
		Flag = "Name",
		Callback = function(text)
			seen.text = text
		end,
	})
	seen.keybind = Tab:CreateKeybind({
		Name = "Boost",
		CurrentKeybind = "Q",
		HoldToInteract = false,
		Flag = "Boost",
		Callback = function() end,
	})
	seen.color = Tab:CreateColorPicker({
		Name = "Tint",
		Color = Color3.fromRGB(255, 0, 0),
		Flag = "Tint",
		Callback = function(value)
			seen.tint = value
		end,
	})
	Tab:CreateButton({
		Name = "Go",
		Callback = function()
			seen.pressed = true
		end,
	})
	Tab:CreateLabel("A label")
	Tab:CreateParagraph({ Title = "Note", Content = "Some text" })
	Tab:CreateDivider()
	Rayfield:LoadConfiguration()
	return Rayfield, Window
end

local Rayfield, Window = open()
assert(Window.ready, "LoadConfiguration did not start the window")
assert(Rayfield.Flags.LockOn == seen.toggle, "Flags does not list the toggle")
assert(seen.toggle.CurrentValue == false, "toggle default")
seen.toggle:Set(true)
assert(seen.lock == true and seen.toggle.CurrentValue == true, "toggle Set did not run the callback")
assert(Rayfield.Options.rf_LockOn.Value == true, "toggle option out of step")
seen.slider:Set(55)
assert(seen.slider.CurrentValue == 60 and seen.range == 60, "slider did not snap to the increment: " .. tostring(seen.slider.CurrentValue))
seen.fine:Set(0.33)
assert(math.abs(seen.fine.CurrentValue - 0.35) < 1e-9, "fine slider snap: " .. tostring(seen.fine.CurrentValue))
assert(seen.dropdown.CurrentOption[1] == "Near", "dropdown default")
seen.dropdown:Set({ "Far" })
assert(seen.mode[1] == "Far" and #seen.mode == 1, "dropdown Set")
seen.multi:Set({ "Head", "Legs" })
assert(#seen.parts == 2 and seen.parts[1] == "Head" and seen.parts[2] == "Legs", "multi dropdown Set")
seen.dropdown:Refresh({ "A", "B" })
assert(#seen.dropdown.CurrentOption == 0, "Refresh should drop a choice that is gone")
seen.input:Set("hello")
assert(seen.text == "hello" and seen.input.CurrentValue == "hello", "input Set")
assert(seen.keybind.CurrentKeybind == "Q", "keybind default")
seen.keybind:Set("RightCtrl")
assert(seen.keybind.CurrentKeybind == "RightCtrl", "keybind Set")
seen.color:Set(Color3.fromRGB(0, 255, 0))
assert(seen.tint == Color3.fromRGB(0, 255, 0), "colour Set")

-- two elements with the same flag must not collide
local second = Window.tabs[1]:CreateToggle({ Name = "Again", CurrentValue = false, Flag = "LockOn" })
assert(second.Option ~= seen.toggle.Option, "duplicate flag reused an option")

-- visibility
Rayfield:SetVisibility(false)
assert(Rayfield:IsVisible() == false, "SetVisibility(false)")
Rayfield:SetVisibility(true)
assert(Rayfield:IsVisible() == true, "SetVisibility(true)")

-- a window without LoadConfiguration starts by itself once the script stops adding
local lazy = build()
local lazyWindow = lazy:CreateWindow({ Name = "Lazy", Storage = storage, ConfigurationSaving = { Enabled = false } })
lazyWindow:CreateTab("Only"):CreateToggle({ Name = "One", CurrentValue = true, Flag = "One" })
task.wait(2)
assert(lazyWindow.ready, "an idle Rayfield-style window never started")
assert(lazy.Flags.One.CurrentValue == true, "lazy toggle")

-- a native window is untouched
local native = build()
local nativeWindow = native:CreateWindow({ Title = "Native", Folder = "Native", Storage = storage })
assert(nativeWindow.CreateTab == nil, "a native window gained Rayfield methods")
native:Destroy()

assert(#Rayfield.Errors == 0, "errors: " .. tostring(Rayfield.Errors[1] and Rayfield.Errors[1].message))
Rayfield:Destroy()
lazy:Destroy()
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
	print("FAIL rayfield api: " .. tostring(result))
	process.exit(1)
end
if #warnings > 0 then
	print("FAIL rayfield api warned: " .. table.concat(warnings, "; "))
	process.exit(1)
end
print("rayfield api test passed")
process.exit(0)
]]
luau.load(fixture, { debugName = "rayfield", injectGlobals = true })()
