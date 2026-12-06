<p align="center">
  <img src="assets/logo.png" width="96" alt="Exorion logo">
</p>

<h1 align="center">Exorion UI</h1>

<p align="center">One interface library for every panel: a window, a live dashboard, the Exorion Island, saving, themes and more.</p>

---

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

Create a window, add tabs, fill them with sections and elements, then call `Start`. That is the whole model.

## Highlights

| | |
|---|---|
| **Exorion Island** | A pill at the top that shows what is running and opens into controls: stop, resume, rejoin, server hop, stop timer. |
| **Live dashboard** | Resizable cards for targets, progress, stats with gains and hourly rates, materials and lists. Users reorder and hide them. |
| **Saves itself** | Named configs, autoload, autosave, share codes and remembered interface choices. |
| **Themed at runtime** | Built-in presets, try before applying, custom themes. |
| **Session and webhook** | A recap of the session, and optional Discord messages the user configures. |
| **Server tools** | The Home tab shows the place and Job ID, copies the Job ID or a join script, joins another server by pasted Job ID (a bare id, a join script or a link all work) and copies the Discord invite. |
| **Comfort** | Search, pins, favorites, streamer mode, performance saver, reduced motion, phone-sized controls. |

## Start here

1. [Getting started](docs/getting-started.md)
2. [Windows](docs/windows.md)
3. [Tabs and sections](docs/tabs-and-sections.md)
4. [Elements](docs/elements.md)
5. [Saving](docs/saving.md)
6. [Themes](docs/themes.md)
7. [Dashboard](docs/dashboard.md)
8. [Exorion Island](docs/island.md)
9. [Session recap and webhook](docs/session-and-webhook.md)
10. [Hooks for panels with their own state](docs/hooks.md)
11. [Library reference](docs/reference.md)
12. [Rayfield-style API](docs/rayfield.md): `CreateWindow({ Name })`, `CreateTab`, `CreateToggle` and the rest, so a Rayfield script runs on Exorion

A full script with every element: [`examples/quickstart.luau`](examples/quickstart.luau).

## What needs executor support

| Feature | Needs | Without it |
|---|---|---|
| Loading the library | `loadstring`, `game:HttpGet` | cannot load |
| Saving between sessions | `readfile`, `writefile`, `isfile`, `makefolder`, `isfolder`, `listfiles` (`delfile` to delete) | settings last for the session |
| Copy buttons | `setclipboard` | a notice says it is unavailable |
| Webhook | `request` or `http_request` | the status says it cannot send |

Phone and tablet layouts are covered by automated tests but have had little testing on real devices.

## Building

`src/` holds the library; `ExorionUI.luau` is generated from it. Do not edit it by hand.

```powershell
powershell -ExecutionPolicy Bypass -File build.ps1
```

The build needs [Lune](https://github.com/lune-org/lune), [Selene](https://github.com/Kampfkarren/selene) and [StyLua](https://github.com/JohnnyMorganz/StyLua) (pass their folder with `-ToolDir`). It compiles, runs the offline tests, lints, format-checks and refreshes `ExorionUI.luau`.

## Credits

Icons: [Lucide](https://github.com/lucide-icons/lucide) (ISC).
