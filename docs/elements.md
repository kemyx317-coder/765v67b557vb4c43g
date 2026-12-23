# Elements

All elements are created on a section.

## Common to value elements

Toggle, slider, dropdown, input, keybind and color picker take an **id** first and share:

| Option | Meaning |
|---|---|
| `Title`, `Description` | Label and tooltip. |
| `Default` | Starting value. |
| `Callback(value)` | Runs on change. |
| `Save = false` | Leave it out of saved files. |
| `Shortcut = false` | Cannot be pinned to the island. |

Handles have `.Value`, `:SetValue(value, silent)`, `:OnChanged(fn)` and `:Destroy()`.

## Button

```lua
local button = section:AddButton({ Title = "Say hello", Callback = function() end, Risky = false })
button:SetTitle("Hi")
button:Fire()

section:AddButtonPair({ Title = "Left", Callback = function() end }, { Title = "Right", Callback = function() end })
```

## Toggle

```lua
local feature = section:AddToggle("AutoTask", {
	Title = "Auto task",
	Default = false,
	Action = true,
	Callback = function(on) end,
})
feature:AddKeybind("AutoTaskKey", { Title = "Hotkey", Default = "None" })
```

- `Action = true` marks something that *does* things. **Pause / Stop all** switches it off, it appears in the Island and the running list, and "settings only" config loads never switch it on.
- `Risky = true` colors it as a warning and keeps it out of pins.
- `feature:Settings(function(sub) ... end)` adds a gear popout; add elements to `sub`.

## Slider

```lua
section:AddSlider("Delay", { Title = "Delay", Min = 0, Max = 5, Default = 1.5, Rounding = 1, Suffix = "s" })
```

`Rounding` is the number of decimals. Users can also type a value.

## Dropdown

```lua
section:AddDropdown("Mode", { Title = "Mode", Values = { "Nearest", "Lowest" }, Default = "Nearest" })

local several = section:AddDropdown("Several", {
	Title = "Several",
	Values = { "Alpha", "Bravo", "Charlie" },
	Multi = true,
	Default = { "Alpha" },
	Callback = function(selected) end, -- { Alpha = true }
})
several:SetValues({ "Delta", "Echo" })
```

| Option | Meaning |
|---|---|
| `Multi` | Select several; the value is a set. |
| `Searchable`, `SearchPlaceholder` | Search box (automatic above 6 entries). |
| `Display(value)` | Text shown for a value. |
| `AllowNull` | Clicking the selected entry clears it. |
| `Retain` | Keep saved names that are not in the list yet. |
| `Label = false` | No title above the field. |

## Player picker

A dropdown of the players in the server, with their pictures. It follows joins and leaves on its own.

```lua
local target = section:AddPlayerPicker("Target", { Title = "Target", Callback = function(name) end })
print(target:GetPlayer()) -- the Player, or nil when nobody is picked or they left
```

`Multi = true` picks several (`:GetPlayers()` lists the ones who are here). `IncludeSelf = true` adds the user. A pick is not saved unless you pass `Save = true`.

## Range slider

Two knobs for a lowest and a highest value. The value is `{ Min = number, Max = number }`.

```lua
section:AddRangeSlider("Distance", { Title = "Distance", Min = 0, Max = 100, Default = { 20, 60 }, Suffix = "studs", Callback = function(range)
	print(range.Min, range.Max)
end })
```

## Small tabs in a card

```lua
local tabs = section:AddTabs({ "Aim", "Checks" })
tabs.Aim:AddToggle("Aim", { Title = "Aim" })
tabs.Checks:AddSlider("Range", { Title = "Range", Min = 0, Max = 100 })
tabs:Select("Checks")
```

Every page takes the same elements as a section. A page whose name is also a method, such as `Select`, is reached by number: `tabs.Pages[1]`.

## Live list

For drops, kills or players nearby. Call `Set` and `Add` as often as you like: rows are reused and redrawn at most five times a second.

```lua
local drops = section:AddList({ Title = "Drops", Rows = 5, Max = 100, Empty = "No drops yet", Callback = function(item) end })
drops:Add({ Title = "Ruby", Detail = "x3", Icon = "gem", Color = "Accent" }) -- newest on top
drops:Set({ "Coin", "Gem" })
drops:Clear()
```

An item is a string or `{ Title, Detail, Image or Icon or Player, Color }`; `Color` is a theme slot. `Callback` runs when a row is clicked.

## Hide what is not in use

A setting that only matters while something else is on can hide until then, so cards stay short.

```lua
Exorion:ShowWhen("FlySpeed", "Fly") -- shown while the switch "Fly" is on
Exorion:ShowWhen({ "GlideSpeed", "GlideHeight" }, { Mode = "Glide" })
Exorion:ShowWhen("Range", { Mode = { "Walk", "Glide" }, Fly = false }) -- every line must hold
Exorion:ShowWhen(section, "Fly") -- a whole card
Exorion:ShowWhen(section:AddTabs({ "Speed", "Look" }), "Fly") -- small tabs, with everything in them
```

The first value is a control id, a handle, a section, or a list of ids and handles. A function that returns true or false works as a condition too. Values are kept and saved while a control is hidden, and search still finds it. Users can show everything with **Settings → Menu → Hide unused settings**. Only hide what truly does nothing: check that no other feature reads the value.

## Defaults, reset and undo

Every control remembers its default. A dot marks a setting the user changed; right-clicking it (a long press on a phone) offers **Reset to …**, a card's header resets the whole card, and both can be undone. Running features (`Action = true`) and controls with `Save = false` are left out.

```lua
option:IsChanged()
option:Reset()
window:ResetSettings() -- all of them, with an Undo message
window:OfferUndo("Presets applied.", function() end) -- your own undo
```

## Input

```lua
section:AddInput("Name", { Title = "Name", Placeholder = "type here", MaxLength = 32, Numeric = false })
```

## Keybind

```lua
section:AddKeybind("Boost", { Title = "Boost key", Default = "G", Pressed = function(key) end })
```

It shows as a keycap that fits the key's name, with a small cross beside a bound key that unbinds it. Bound keys also appear in the optional keybind list (Settings → Menu); a key added with `toggle:AddKeybind` is listed under the toggle's name, with a dot that lights while the toggle is on. `Callback` runs when the bound key changes; `Pressed` runs when it is pressed. Backspace clears, Escape cancels.

## Color picker

```lua
section:AddColorpicker("Colour", { Title = "Colour", Default = Color3.fromRGB(80, 200, 255) })
```

## Display elements

```lua
section:AddDivider("status")

local note = section:AddParagraph({ Title = "Status", Content = "Ready" })
note:SetValue("Still ready")
note:SetTitle("State")

local meter = section:AddProgress({ Title = "Cycle" })
meter:Set(0.5, "halfway")

local tiles = section:AddStats({ "wins", "losses" }, 2)
tiles:Set("wins", 3)

local card = section:AddWelcome({ Detail = "v1.0" }) -- the name is the heading
card:SetName("Discord name") -- streamer mode still hides it

local frame = section:AddPanel(80) -- an empty row for your own content
```

## Banner

A picture with a title, at the top of a card or between its controls. Banners only show; they do not react to clicks.

```lua
local banner = section:AddBanner({
	Title = "Fishing",
	Image = 1234567890, -- asset id, "rbxassetid://…", "rbxthumb://…" or a direct PNG/JPG link
})
banner:SetTitle("Fishing")
banner:SetSubtitle("12 caught") -- "" hides the line and the title moves down
banner:SetImage("rbxthumb://type=GameIcon&id=" .. game.GameId .. "&w=150&h=150")

section:AddBanner({ Title = "Boss timer", Subtitle = "Next spawn in 4 min", Style = "Compact", Image = 1234567890 })
```

| Option | Meaning |
|---|---|
| `Style` | `"Wide"` (default): the image fills a 104 px row and the title stands on its left in big slanted capitals on a dark fade. `"Compact"`: a 48 px square image with the words beside it (56 px row). |
| `Title`, `Subtitle` | The words. Keep the title a short name ("Boss farm"); `Subtitle` is for a short live fact. `Description` also works for `Subtitle`. |
| `Image` | Optional. Without it the row shows the element colour. A link is downloaded once into `ExorionHub/assets/images/` (or the panel's own `Hub` folder) and reused on later starts; add `?v=2` to the link when the picture changes. Needs `writefile` and `getcustomasset`. |
| `Height` | Optional row height in pixels. |
| `Tint` | Optional theme slot, e.g. `"Accent"`, multiplied into the image. Give it a grayscale picture and it takes on every theme's colour, and follows theme changes. |

Useful images: `rbxthumb://type=GameThumbnail&id=<PlaceId>&w=768&h=432` (the wide game picture) and `rbxthumb://type=GameIcon&id=<GameId>&w=150&h=150` (the square game icon). The Home tab already shows a game banner; see `HomeBanner` in [Windows](windows.md).
