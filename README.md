<p align="center">
  <a href="docs/getting-started.md"><img src="assets/readme/banner.webp" width="100%" alt="Exorion"></a>
</p>

<h1 align="center">Exorion UI</h1>

<p align="center">
  A clean, fast interface library for Roblox scripts.<br>
  Windows, live dashboards, saving and themes, loaded with one line.
</p>

<p align="center">
  <a href="docs/getting-started.md"><b>Get started</b></a> &nbsp;·&nbsp;
  <a href="docs/elements.md"><b>Elements</b></a> &nbsp;·&nbsp;
  <a href="#documentation"><b>Docs</b></a> &nbsp;·&nbsp;
  <a href="examples/quickstart.luau"><b>Example</b></a> &nbsp;·&nbsp;
  <a href="https://discord.gg/cnVgGqusgX"><b>Discord</b></a>
</p>

<br>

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

window:Start() -- once, after every tab has been added
```

Press **Right Alt** to open the menu. Shipping a panel to other people? Use the [loader with backup addresses](docs/getting-started.md#loading-it-in-a-panel-you-ship).

## What you get

| | |
|---|---|
| **Every control you need** | Toggles, sliders, range sliders, dropdowns, player pickers, inputs, keybinds, colours, banners, live lists and small tabs inside a card. |
| **Command bar** | Ctrl+K anywhere: type `fly` or `speed 80` and press Enter. |
| **Pull-out cards** | Drag a card out of the menu and it stays on screen while you play. |
| **Exorion Island** | A pill at the top of the screen that shows what is running, with stop, resume, rejoin and server hop. |
| **Live dashboard** | Cards for targets, progress, stats and materials that users move and resize. |
| **Saves itself** | Named configs, autoload, and short codes to share a setup with a friend. |
| **Short, calm cards** | Settings hide until they matter, changed ones get a dot, and any reset can be undone. |
| **Borders and pets** | Three edge styles, and a cat, slime, ghost or lens drone that shows whether something is running. |
| **Themes** | 14 presets, custom colours, wallpapers and Liquid Glass. |
| **Quick bar** | Buttons over the game for phones: tap to switch, hold to aim. |
| **Works anywhere** | Phone-sized controls, search, streamer mode and a performance saver. |

## Documentation

| Start here | Go further |
|---|---|
| [Getting started](docs/getting-started.md) | [Dashboard](docs/dashboard.md) |
| [Windows](docs/windows.md) | [Exorion Island](docs/island.md) |
| [Tabs and sections](docs/tabs-and-sections.md) | [Hooks for panels with their own state](docs/hooks.md) |
| [Elements](docs/elements.md) | [Session recap and webhook](docs/session-and-webhook.md) |
| [Saving and sharing](docs/saving.md) | [Library reference](docs/reference.md) |
| [Themes](docs/themes.md) | [One-page guide for AI assistants](AGENTS.md) |

<br>

<p align="center">
  <a href="https://discord.gg/cnVgGqusgX"><img src="assets/readme/discord.webp" width="100%" alt="Join the Exorion Discord"></a>
</p>

<details>
<summary><b>Working on the library itself</b></summary>

<br>

Edit `src/`, never `ExorionUI.luau`: that file is built.

```powershell
powershell -ExecutionPolicy Bypass -File build.ps1
```

The build compiles, runs every offline test, lints and checks the format. Pass the folder with the build tools as `-ToolDir`.

| Path | What it is |
|---|---|
| `ExorionUI.luau` | The built library that the load link serves |
| `src/` | The source, in load order |
| `tests/` | Offline tests against a fake engine |
| `docs/`, `examples/` | Guides, a quick start and a full demo panel |
| `assets/` | Theme logos, panel banners, sounds and the pictures on this page |
| `tools/` | Publishing, and the scripts that draw the assets |

</details>
