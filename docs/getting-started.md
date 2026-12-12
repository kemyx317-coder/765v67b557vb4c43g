# Getting started

## 1. Load the library

```lua
local Exorion = loadstring(game:HttpGet("https://raw.githubusercontent.com/kemyx317-coder/765v67b557vb4c43g/main/ExorionUI.luau"))()
```

`ExorionUI.luau` **returns** the library. If the script is auto-executed before your player exists, loading waits for it.

## 2. Create a window

```lua
local window = Exorion:CreateWindow({
	Title = "My Panel",
	Version = "v1.0",
	Folder = "MyPanel", -- give every panel its own folder
})
```

## 3. Add tabs, sections and elements

```lua
local tab = window:AddTab({ Title = "Main", Icon = "wrench", Group = "Main" })
local section = tab:AddSection({ Title = "Basics", Icon = "check", Column = 1 })

section:AddSlider("Delay", {
	Title = "Delay",
	Min = 0,
	Max = 5,
	Default = 1.5,
	Rounding = 1,
	Suffix = "s",
	Callback = function(value) end,
})
```

## 4. Start

```lua
window:Start()
```

Call it **once, after every tab has been added**. It adds the Settings tab (and Session and Webhook only if you called `window:AddSessionTabs()` first), restores saved choices and runs autoload.

## Using values

Every value element is stored in `Exorion.Options` under its id.

```lua
Exorion.Options.Delay:SetValue(2)
print(Exorion.Options.Delay.Value)
Exorion.Options.Delay:OnChanged(function(value) end) -- also runs once immediately
```

## Ids

Ids must be unique. The library uses `ConfigName`, `ConfigList`, `ThemeColor`, `FarmDashboard`, `Watermark` and many ids beginning with `Exorion`; a duplicate id raises an error.

Next: [Windows](windows.md)
