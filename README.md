<p align="center">
  <img src="assets/aperture/Exorion.png" width="96" alt="Exorion logo">
</p>

<h1 align="center">Exorion UI</h1>

<p align="center">One interface library for Roblox executor scripts: a window, a live dashboard, the Exorion Island, saving, themes and more.</p>

---

## Quick start

```lua
local Exorion = loadstring(game:HttpGet("https://raw.githubusercontent.com/kemyx317-coder/765v67b557vb4c43g/main/ExorionUI.luau"))()

local window = Exorion:CreateWindow({ Title = "My Panel", Folder = "MyPanel" })

local tab = window:AddTab({ Title = "Main", Icon = "wrench", Group = "Main" })

tab:AddSection("Basics"):AddToggle("AutoTask", {
	Title = "Auto task",
	Action = true,
	Callback = function(on) print(on) end,
})

window:Start() -- call once, after every tab has been added
```

Run it and press **Right Alt** to open the menu. That is the whole model: create a window, add tabs, fill them with sections and elements, then call `Start`.

## Loading it in a real panel (memory only)

The one-line load above is fine for a test. In a panel you ship, load the library **in memory only**, with backup addresses, and check that it is the version your panel was written for. Never save the library to a file: nothing deletes it when the game closes, and anyone can read it.

```lua
local ADDRESSES = {
	"https://raw.githubusercontent.com/kemyx317-coder/765v67b557vb4c43g/main/ExorionUI.luau",
	"https://cdn.jsdelivr.net/gh/kemyx317-coder/765v67b557vb4c43g@main/ExorionUI.luau",
	"https://github.com/kemyx317-coder/765v67b557vb4c43g/raw/main/ExorionUI.luau",
}

local function download(url)
	local ok, body = pcall(game.HttpGet, game, url)
	if ok and type(body) == "string" and #body > 0 then return body end
	local send = request or http_request -- some executors only have this
	if send then
		local sent, response = pcall(send, { Url = url, Method = "GET" })
		if sent and response.StatusCode == 200 and #response.Body > 0 then return response.Body end
	end
end

local Exorion
for index, url in ipairs(ADDRESSES) do
	-- a changing suffix on the first address fetches the newest file instead of a cached one
	local source = download(index == 1 and (url .. "?t=" .. os.time()) or url)
	local chunk = source and loadstring(source, "@ExorionUILibrary")
	local ok, library = pcall(chunk or error, "no download")
	if ok and type(library) == "table" and library.CreateWindow and library.IntegrationVersion == 1 then
		Exorion = library
		break
	end
end
assert(Exorion, "Exorion UI could not be downloaded")
```

Updates need nothing from your users: every start downloads the newest file. After you publish, the load link can serve the old version for a few minutes (the backup addresses can lag longer), so a start in that time may still get the previous build. `IntegrationVersion` only changes when something your panel relies on breaks, so a panel that checks it never loads a library it cannot use.

## How to use it

### 1. Load the library

`ExorionUI.luau` **returns** the library, so load it with `loadstring` and keep the result:

```lua
local Exorion = loadstring(game:HttpGet("https://raw.githubusercontent.com/kemyx317-coder/765v67b557vb4c43g/main/ExorionUI.luau"))()
```

### 2. Create a window

```lua
local window = Exorion:CreateWindow({
	Title = "My Panel",
	Version = "v1.0",
	Folder = "MyPanel", -- give every panel its own folder; it is where saved files go
})
```

Every option is optional. See [Windows](docs/windows.md) for the full list.

### 3. Add tabs, sections and elements

A window has **tabs**, a tab has **sections** (cards), and a section holds **elements**.

```lua
local tab = window:AddTab({ Title = "Main", Icon = "wrench", Group = "Main" })
local section = tab:AddSection({ Title = "Basics", Icon = "check", Column = 1 })

section:AddButton({ Title = "Say hello", Callback = function()
	window:Notify({ Title = "My Panel", Content = "Hello!" })
end })

section:AddSlider("Delay", { Title = "Delay", Min = 0, Max = 5, Default = 1.5, Rounding = 1, Suffix = "s" })
section:AddDropdown("Mode", { Title = "Mode", Values = { "Nearest", "Lowest" }, Default = "Nearest" })
```

| Element | Call |
|---|---|
| Button | `AddButton({ Title, Callback })`, `AddButtonPair(left, right)` |
| Toggle | `AddToggle(id, { Title, Default, Action, Callback })` |
| Slider | `AddSlider(id, { Title, Min, Max, Default, Rounding, Suffix })` |
| Dropdown | `AddDropdown(id, { Title, Values, Default, Multi, Searchable })` |
| Range slider, player picker | `AddRangeSlider(id, { Title, Min, Max, Default = { low, high }, Suffix })`; `AddPlayerPicker(id, { Title, Multi, IncludeSelf })` with `:GetPlayer()` |
| Card tabs, live list | `AddTabs({ "Aim", "Checks" })`; `AddList({ Title, Rows, Max, Empty })` with `:Set`, `:Add`, `:Clear` |
| Input | `AddInput(id, { Title, Placeholder, MaxLength, Numeric })` |
| Keybind | `AddKeybind(id, { Title, Default, Pressed })` |
| Color picker | `AddColorpicker(id, { Title, Default })` |
| Display | `AddParagraph`, `AddProgress`, `AddStats`, `AddDivider`, `AddWelcome`, `AddPanel` |
| Banner | `AddBanner({ Title, Subtitle, Image, Style = "Wide" or "Compact" })` |

Every element that holds a value takes a unique **id** first. Details and options: [Elements](docs/elements.md), [Tabs and sections](docs/tabs-and-sections.md) (with the list of icon names).

### 4. Start

```lua
window:Start()
```

Call it **once, after every tab has been added**. It adds the Settings tab, restores saved choices and runs autoload.

### 5. Read and change values

Every value element is stored in `Exorion.Options` under its id:

```lua
print(Exorion.Options.Delay.Value)
Exorion.Options.Delay:SetValue(2)
Exorion.Options.Mode:OnChanged(function(mode) print(mode) end) -- also runs once at once
```

### Actions: the toggles that "do things"

Give a toggle `Action = true` and the library treats it as a running feature. It appears in the **Exorion Island** with its own Stop button, **Pause / Stop all** switches it off, and a settings-only config load never turns it on. Stop your own loops when the interface goes away:

```lua
task.spawn(function()
	while not Exorion.Unloaded do
		task.wait(0.5)
	end
end)
```

### Dashboard

Feed it a table and it draws cards for the target, progress, stats (with gains and hourly rates), materials and lists. Users can drag, resize, fold and hide cards.

```lua
window.dashboard:Set({
	running = true,
	mode = "Farming",
	status = "Collecting",
	stats = { { id = "coins", label = "Coins", value = 120, icon = "coins", track = true } },
	hudStats = { "coins" }, -- shown in the Island
})
```

Or let it ask you about five times a second: `window.dashboard:Bind(function() return snapshot end)`. See [Dashboard](docs/dashboard.md) and [Exorion Island](docs/island.md).

### Saving

Saving is automatic. Users get named configs, autoload, autosave, share codes and remembered interface choices under **Settings > Configs**, stored in `<Folder>/universe-<GameId>/`. Use `Save = false` on an element, or `ConfigIgnore = { Id = true }` on the window, to keep something out of saved files. See [Saving](docs/saving.md).

### Themes

Seventeen built-in presets (**Exorion**, the house theme, is the default), try-before-you-apply, custom themes and optional Liquid Glass. Make your own content follow the theme with `Exorion:BindTheme(object, property, slot)` and `Exorion:OnThemeChanged(fn)`. See [Themes](docs/themes.md).

### Optional: Session tab (recap and webhook)

A normal window does not have these. A script that wants them (a farm that reports to Discord, a sniper) asks before `Start`:

```lua
window:AddSessionTabs() -- before window:Start()
window:Start()
window.recap:Note("error", "Something your script wants to report")
```

The webhook is off until the user pastes a Discord address and switches it on. See [Session recap and webhook](docs/session-and-webhook.md).

### Panels that already keep their own state

`CreateWindow` takes hooks for pausing, unloading, config loading, custom rejoin and more: `Actions`, `Dashboard`, `OnPauseAll`, `OnUnload`, `OnConfigApply`, `ConfigIgnore`, `HostSavesSettings`, `Storage` and others. See [Hooks](docs/hooks.md).

### Coming from Rayfield?

Exorion understands the Rayfield calls (`CreateWindow({ Name })`, `CreateTab`, `CreateToggle`, `LoadConfiguration` ...), so a Rayfield script runs with Exorion's look, Settings tab, dashboard and saving. See [Rayfield-style API](docs/rayfield.md).

## Highlights

| | |
|---|---|
| **Exorion Island** | A pill at the top that shows what is running and opens into controls: stop, resume, rejoin, server hop, stop timer. |
| **Live dashboard** | Resizable cards for targets, progress, stats, materials and lists. |
| **Saves itself** | Named configs, autoload, autosave, share codes and remembered interface choices. |
| **Themed at runtime** | Built-in presets, try before applying, custom themes, Liquid Glass. |
| **Server tools** | The Home tab shows the place and Job ID, copies the Job ID or a join script, joins another server by pasted Job ID and copies the Discord invite. |
| **Comfort** | Search, pinned toggles in the island, streamer mode, performance saver, reduced motion, phone-sized controls. |

## Documentation

1. [Getting started](docs/getting-started.md)
2. [Windows](docs/windows.md)
3. [Tabs and sections](docs/tabs-and-sections.md)
4. [Elements](docs/elements.md)
5. [Saving](docs/saving.md)
6. [Themes](docs/themes.md)
7. [Dashboard](docs/dashboard.md)
8. [Exorion Island](docs/island.md)
9. [Session recap and webhook](docs/session-and-webhook.md) (optional tabs)
10. [Hooks for panels with their own state](docs/hooks.md)
11. [Library reference](docs/reference.md)
12. [Rayfield-style API](docs/rayfield.md)

Using an AI assistant to write or change a panel? Give it [`AGENTS.md`](AGENTS.md): the whole API, the rules and the common mistakes on one page.

A script using every element: [`examples/quickstart.luau`](examples/quickstart.luau). A full demo panel: [`examples/demo.luau`](examples/demo.luau).

## What needs executor support

| Feature | Needs | Without it |
|---|---|---|
| Loading the library | `loadstring`, `game:HttpGet` | cannot load |
| Saving between sessions | `readfile`, `writefile`, `isfile`, `makefolder`, `isfolder`, `listfiles` (`delfile` to delete) | settings last for the session |
| Copy buttons | `setclipboard` | a notice says it is unavailable |
| Webhook (only if you add the tabs) | `request` or `http_request` | the status says it cannot send |
| UI sounds, image links | `writefile`, `getcustomasset` | silent, no picture |

Phone and tablet layouts are covered by automated tests but have had little testing on real devices.

## What is in this repository

| Path | What it is |
|---|---|
| `ExorionUI.luau` | The built library. This is the file the load link serves. **Generated: do not edit it by hand.** |
| `src/` | The library source, in load order (`00_core` ... `85_rayfield`). |
| `docs/` | The guides linked above. |
| `AGENTS.md` | One-page guide for AI assistants: the API, the rules, common mistakes and how to change the library. |
| `examples/` | `quickstart.luau` and the demo panel `demo.luau`. |
| `tests/` | Offline tests, run by the build with [Lune](https://github.com/lune-org/lune). `readme.luau` runs the code samples from this README, so they cannot go stale. |
| `assets/` | The logo, the 17 Aperture logo PNGs, of which only the default is bundled (`render_aperture.py` regenerates them with Pillow), the shapes of the Discord banner on Home (`render_banner_shapes.html`), the Discord picture that versions before 2.10 download (`render_discord_banner.py`), and the UI sounds in `sounds/` (`render_sounds.py`). |
| `build.ps1`, `check.luau`, `selene.toml`, `stylua.toml` | The build and its checks. |

## Building

Edit `src/`, never `ExorionUI.luau`.

```powershell
powershell -ExecutionPolicy Bypass -File build.ps1
```

The build needs Lune, [Selene](https://github.com/Kampfkarren/selene) and [StyLua](https://github.com/JohnnyMorganz/StyLua) (pass their folder with `-ToolDir`). It compiles, runs every offline test, lints, format-checks and refreshes `ExorionUI.luau`. It also writes `dist/` (not committed), which holds the demo build.

## Credits

Icons: [Lucide](https://github.com/lucide-icons/lucide) (ISC).
