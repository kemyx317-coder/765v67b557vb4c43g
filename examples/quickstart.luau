-- The snippets from the docs in one script.
local Exorion = loadstring(
	game:HttpGet("https://raw.githubusercontent.com/kemyx317-coder/765v67b557vb4c43g/main/ExorionUI.luau")
)()

local window = Exorion:CreateWindow({
	Title = "My Panel",
	Version = "v1.0",
	Folder = "MyPanel",
	ToggleKey = Enum.KeyCode.RightAlt,
	Footer = { Label = "Plan:", Value = "Free" },
})

local tab = window:AddTab({ Title = "Main", Icon = "wrench", Group = "Main" })
local section = tab:AddSection({ Title = "Basics", Icon = "check", Column = 1 })

section:AddButton({
	Title = "Say hello",
	Callback = function()
		window:Notify({ Title = "My Panel", Content = "Hello!" })
	end,
})

section:AddButtonPair(
	{ Title = "Left", Callback = function() end },
	{ Title = "Right", Callback = function() end }
)

local feature = section:AddToggle("AutoTask", {
	Title = "Auto task",
	Description = "Shown as a tooltip",
	Default = false,
	Action = true,
	Callback = function(on)
		print("auto task", on)
	end,
})
feature:AddKeybind("AutoTaskKey", { Title = "Hotkey", Default = "None" })

section:AddSlider("Delay", {
	Title = "Delay",
	Min = 0,
	Max = 5,
	Default = 1.5,
	Rounding = 1,
	Suffix = "s",
	Callback = function(value) end,
})

section:AddDropdown("Mode", {
	Title = "Mode",
	Values = { "Nearest", "Lowest", "Highest" },
	Default = "Nearest",
	Callback = function(value) end,
})

section:AddDropdown("Several", {
	Title = "Several",
	Values = { "Alpha", "Bravo", "Charlie" },
	Multi = true,
	Default = { "Alpha" },
	Searchable = true,
	Callback = function(selected) end, -- { Alpha = true }
})

section:AddInput("Name", { Title = "Name", Placeholder = "type here", MaxLength = 32 })
section:AddKeybind("Boost", { Title = "Boost key", Default = "G", Pressed = function(key) end })
section:AddColorpicker("Colour", { Title = "Colour", Default = Color3.fromRGB(80, 200, 255) })

local info = tab:AddSection({ Title = "Display", Icon = "list", Column = 2 })
info:AddDivider("status")
local note = info:AddParagraph({ Title = "Status", Content = "Ready" })
note:SetValue("Still ready")
local meter = info:AddProgress({ Title = "Cycle" })
meter:Set(0.5, "halfway")
local tiles = info:AddStats({ "wins", "losses" }, 2)
tiles:Set("wins", 3)

window:Start()

Exorion.Options.Delay:SetValue(2)
Exorion.Options.Mode:OnChanged(function(mode) end)

window.dashboard:Set({
	running = true,
	mode = "Farming",
	status = "Collecting",
	elapsed = 95,
	target = { name = "Training dummy", health = 80, maxHealth = 100 },
	health = { value = 100, max = 100 },
	segments = { title = "Stage", current = 2, total = 5, note = "Ready" },
	stats = { { id = "coins", label = "Coins", value = 120, icon = "coins", track = true } },
	hudStats = { "coins" },
	materials = { { title = "Stock", bars = { { label = "Copper", value = 14, max = 30 } } } },
	lists = { { title = "Items", icon = "bag", lines = { { label = "Tool kit", value = "x2" } } } },
})

window.island:SetOpen(false)
window.recap:Note("error", "Something your script wants to report")
Exorion:OnThemeChanged(function(palette) end)
Exorion:OnUnload(function() end)
