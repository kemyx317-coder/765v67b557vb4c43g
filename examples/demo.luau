-- Demo panel. Every control here is a placeholder: it shows the interface, not a game feature.
local window = Exorion:CreateWindow({
	Title = "Exorion Hub",
	Version = "v2.3",
	Folder = "ExorionPanel",
	ConfigId = "ExorionPanel",
	HomeDetail = "Demo build",
	Footer = {
		Label = "Plan:",
		Value = "Free",
		Callback = function()
			Exorion:Notify({ Title = "Exorion Hub", Content = "Put your profile action here." })
		end,
	},
})

local showcase = window:AddTab({ Title = "Controls", Icon = "sliders", Group = "Main" })
local basics = showcase:AddSection({ Title = "Toggles and sliders", Icon = "check", Column = 1 })
local feature =
	basics:AddToggle("DemoFeature", { Title = "Demo feature", Description = "Gear holds its keybind" })
feature:AddKeybind("DemoFeatureKey", { Title = "Hotkey", Default = "None" })
basics:AddToggle("DemoOther", { Title = "Second option", Default = true })
basics:AddSlider("DemoAmount", { Title = "Amount", Min = 0, Max = 200, Default = 100 })
basics:AddSlider(
	"DemoDelay",
	{ Title = "Delay", Min = 0, Max = 5, Default = 1.5, Rounding = 1, Suffix = "s" }
)
local pickers = showcase:AddSection({ Title = "Pickers", Icon = "list", Column = 2 })
pickers:AddDropdown(
	"DemoMode",
	{ Title = "Mode", Values = { "Nearest", "Lowest", "Highest" }, Default = "Nearest" }
)
pickers:AddDropdown("DemoMany", {
	Title = "Several",
	Values = { "Alpha", "Bravo", "Charlie", "Delta", "Echo", "Foxtrot", "Golf", "Hotel", "India" },
	Multi = true,
	Default = { "Alpha", "Charlie" },
})
pickers:AddInput("DemoName", { Title = "Name", Placeholder = "type something..." })
pickers:AddColorpicker("DemoColour", { Title = "Colour", Default = Color3.fromRGB(80, 200, 255) })
pickers:AddDivider("actions")
pickers:AddButton({
	Title = "Open a dialog",
	Callback = function()
		window:Dialog({
			Title = "Confirm",
			Content = "This is how a confirmation looks.",
			Buttons = { { Title = "Cancel" }, { Title = "Confirm" } },
		})
	end,
})

local farm = window:AddTab({ Title = "Dashboard Demo", Icon = "gauge", Group = "Farm" })
local run = farm:AddSection({ Title = "Run", Icon = "play", Column = 1 })
run:AddToggle("DemoRun", {
	Title = "Demo run",
	Description = "Feeds the dashboard and the compact HUD",
	Action = true,
})
local progress = farm:AddSection({ Title = "Progress", Icon = "trending", Column = 2 })
local meter = progress:AddProgress({ Title = "Cycle" })

window:Start()

local points, since = 0, nil
task.spawn(function()
	while not Exorion.Unloaded do
		local players = game:GetService("Players")
		local running = Exorion.Options.DemoRun and Exorion.Options.DemoRun.Value
		if running then
			since = since or os.clock()
			points += 7
			meter:Set((points % 100) / 100)
			window.dashboard:Set({
				running = true,
				mode = "Demo run",
				status = "Counting",
				elapsed = os.clock() - since,
				target = {
					name = "Training dummy",
					health = 100 - points % 100,
					maxHealth = 100,
					model = players.LocalPlayer.Character,
				},
				health = { value = 100, max = 100 },
				segments = {
					title = "Stage",
					current = points // 40 % 5 + 1,
					total = 5,
					note = "Demo stages",
				},
				stats = {
					{ label = "Time", value = ("%ds"):format(os.clock() - since) },
					{ id = "clears", label = "Clears", value = points // 100, track = true, icon = "trophy" },
					{ id = "credits", label = "Credits", value = points, track = true, icon = "coins" },
					{ id = "rank", label = "Rank", value = points // 40, track = true },
				},
				hudStats = { "rank", "credits", "clears", "Time" },
				materials = {
					{
						title = "Workshop stock",
						icon = "hammer",
						bars = {
							{ label = "Copper", value = points % 80, max = 80 },
							{ label = "Glass", value = 12, max = 40 },
						},
					},
				},
				lists = {
					{
						title = "Items found",
						icon = "bag",
						lines = {
							{ label = "Tool kit", value = "×2", icon = "box" },
							{ label = "Spare lens", value = "×1", icon = "eye" },
						},
					},
					{ title = "Workshop orders", icon = "clipboard", lines = { "Deliver the tool kit" } },
				},
			})
		else
			since = nil
			window.dashboard:Set(nil)
		end
		task.wait(0.5)
	end
end)
