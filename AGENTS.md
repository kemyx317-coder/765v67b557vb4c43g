# Exorion UI: guide for AI assistants

This page is for an AI that writes a Roblox panel with Exorion UI or changes the library itself. It covers the whole model, the API, the rules and the mistakes that break panels. The details live in [`docs/`](docs/); when in doubt, read the linked page instead of guessing. Never invent a method that is not listed here or in `docs/`.

## The model in five lines

1. `ExorionUI.luau` **returns** the library: `local Exorion = loadstring(source)()`.
2. `Exorion:CreateWindow(options)` makes the one window of the panel.
3. A window has **tabs** (sidebar, in groups), a tab has **sections** (cards, two columns), a section has **elements**.
4. Every value element takes a unique string **id** first and is stored in `Exorion.Options[id]`.
5. `window:Start()` is called **once, last**, after every tab exists. It adds the Settings tab, restores saved values and runs autoload.

```lua
local Exorion = loadstring(game:HttpGet("https://raw.githubusercontent.com/kemyx317-coder/765v67b557vb4c43g/main/ExorionUI.luau"))()

local window = Exorion:CreateWindow({ Title = "My Panel", Version = "v1.0", Folder = "MyPanel" })
local tab = window:AddTab({ Title = "Farm", Icon = "sprout", Group = "Main" })
local section = tab:AddSection({ Title = "Fishing", Icon = "target", Column = 1 })

section:AddBanner({ Title = "Fishing", Image = 1234567890 })
section:AddToggle("AutoFish", { Title = "Auto fish", Action = true, Callback = function(on) end })
section:AddSlider("CastDelay", { Title = "Cast delay", Min = 0, Max = 5, Default = 1, Rounding = 1, Suffix = "s" })

window:Start()
```

For a panel that ships to users, load the library with the memory-only loader and backup addresses in the [getting started guide](docs/getting-started.md#loading-it-in-a-panel-you-ship), and check `library.IntegrationVersion == 1`. Never save the library to a file.

## API at a glance

### Window ([docs/windows.md](docs/windows.md))

| Call | Meaning |
|---|---|
| `Exorion:CreateWindow({ Title, Version, Folder, ToggleKey, Size, Logo, Footer, Home, HomeName, HomeDetail, HomeBanner, DiscordBanner, Settings, ... })` | Every option is optional. `Folder` must be unique per panel. Hooks such as `OnUnload`, `OnPauseAll`, `Dashboard`, `Actions`, `Storage` are in [docs/hooks.md](docs/hooks.md). |
| `window:AddTab({ Title, Icon, Group })` | `Group` is the sidebar heading (default `"Main"`). Icon names: [docs/tabs-and-sections.md](docs/tabs-and-sections.md). |
| `window:Start()` | Once, last. |
| `window:Notify({ Title, Content, Duration, Good })` | Toast (4 s default). `Good = true` makes the pet cheer. Repeats of the same message stack as "x2", "x3". |
| `window:Dialog({ Title, Content, Buttons = { { Title, Callback } } })` | Modal; the last button is highlighted. |
| `window:SetVisible(bool)`, `window:Toggle()`, `window:SelectTab(tabOrIndex)` | Menu control. |
| `window:AddQuickBar(section, { Items, Default })` | Buttons over the game, shown by default on phones. Items take `Id`, `Run` or `Hold`: [docs/windows.md](docs/windows.md#quick-bar). |
| `window.commands:Open(text)` | The command bar (Ctrl+K). It finds every element by itself; give buttons and settings clear titles. |
| `window:AddSessionTabs()` | Optional Session tab; only **before** `Start`. |
| `window.HomeWelcome:SetName(text)` | Name on the Home card (e.g. a Discord name from a key system). Streamer mode hides it. |
| `window:SetMember({ Plan, Name, Avatar, Expires })` | Plan, Discord name and Discord picture link of the buyer, in the sidebar and on Home. Runs by itself when `getgenv().EXORION_MEMBER` holds that table. Streamer mode hides name and picture. |
| `window.HomeBanner` | The game banner on Home (a banner handle, see below). `HomeBanner = false` removes it. |
| `window.dashboard:Set(table)` / `:Bind(fn)` | Dashboard feed: [docs/dashboard.md](docs/dashboard.md). |
| `window.island:SetOpen(bool)`, `:SetEnabled(bool)`, `:SetTiles(list)` | The island pill: [docs/island.md](docs/island.md). |

### Tab and section ([docs/tabs-and-sections.md](docs/tabs-and-sections.md))

| Call | Meaning |
|---|---|
| `tab:AddSection("Title")` or `tab:AddSection({ Title, Icon, Column = 1 or 2, Collapsed })` | A card. `Icon` is accepted but not drawn: a card shows its title only. Users can drag cards; positions are remembered. |
| `tab:SetHidden(bool)` | Hides only the sidebar button; the controls keep working. |
| `section:SetCollapsed(bool)`, `section:SetVisible(bool)` | Fold or hide a card. |

### Elements ([docs/elements.md](docs/elements.md))

| Element | Call |
|---|---|
| Button | `AddButton({ Title, Callback, Risky })`, `AddButtonPair(left, right)` |
| Toggle | `AddToggle(id, { Title, Default, Action, Risky, Callback })`; `toggle:AddKeybind(id, {...})`; `toggle:Settings(function(sub) ... end)` for a gear popout |
| Slider | `AddSlider(id, { Title, Min, Max, Default, Rounding, Suffix })` |
| Dropdown | `AddDropdown(id, { Title, Values, Default, Multi, Searchable, Display, AllowNull, Retain })`; `:SetValues(list)` |
| Range slider, player picker | `AddRangeSlider(id, { Title, Min, Max, Default = { low, high }, Suffix })`; `AddPlayerPicker(id, { Title, Multi, IncludeSelf })` with `:GetPlayer()` |
| Card tabs, live list | `AddTabs({ "Aim", "Checks" })`; `AddList({ Title, Rows, Max, Empty })` with `:Set`, `:Add`, `:Clear` |
| Pictures | `AddPictures(id, { Title, Values, Columns, Height, Draw = function(tile, value) end, Callback })` (2.28.0): a dropdown shown as tiles you tap; `Draw` paints the picture above the name; `SetValue(nil, true)` marks none |
| Hide unused, reset | `Exorion:ShowWhen(ids, "Fly")` or `(ids, { Mode = "Glide" })`; `option:Reset()`, `:IsChanged()`; `window:OfferUndo(message, fn)` |
| Input | `AddInput(id, { Title, Placeholder, MaxLength, Numeric })` |
| Keybind | `AddKeybind(id, { Title, Default, Pressed })` |
| Color picker | `AddColorpicker(id, { Title, Default })` |
| Banner | `AddBanner({ Title, Subtitle, Image, Style = "Wide" or "Compact", Height, Tint })`; `:SetTitle`, `:SetSubtitle`, `:SetImage` |
| Display | `AddParagraph({ Title, Content })`, `AddProgress({ Title })`, `AddStats(names, columns)`, `AddDivider(text)`, `AddWelcome({ Detail })`, `AddPanel(height)` |

Value elements share `Title`, `Description` (tooltip), `Default`, `Callback(value)`, `Save = false`, `Shortcut = false`. Handles have `.Value`, `:SetValue(value, silent)`, `:OnChanged(fn)` (also runs once right away) and `:Destroy()`.

### Banners

- `Style = "Wide"` (default): the image fills a 104 px row and the title stands on its left in big slanted capitals (written in sentence case, the library capitalises it) with the subtitle under it, on a dark fade. Use it at the top of a feature card, like a cover. The title is a short name ("Boss farm"), never a description; `Subtitle` is only for a short live fact.
- `Style = "Compact"`: a 48 px square image with the words beside it. Use it for a status line such as a boss timer.
- `Image` takes an asset id, `rbxassetid://`, `rbxthumb://` or a direct PNG/JPG link (downloaded once into `ExorionHub/assets/images/` and reused; change `?v=` in the link to replace it). The game's own pictures: `rbxthumb://type=GameThumbnail&id=<game.PlaceId>&w=768&h=432` (wide) and `rbxthumb://type=GameIcon&id=<game.GameId>&w=150&h=150` (square).
- `Tint = "Accent"` multiplies a theme colour into the image: use a grayscale picture and it matches every theme and follows theme changes.
- Banners do not react to clicks. Put the controls they describe right under them in the same card.

### Library

`Exorion.Options`, `Exorion:Notify(...)`, `Exorion:PauseAll()`, `Exorion:Destroy()`, `Exorion:OnUnload(fn)`, `Exorion.Unloaded`, `Exorion:BindTheme(object, property, slot)`, `Exorion:OnThemeChanged(fn)`, `Exorion:GetIcon(name)`, `Exorion.Version`, `Exorion.Errors`. See [docs/reference.md](docs/reference.md).

## Rules

- **Ids are unique and stable.** They are the keys in saved configs; renaming one loses the user's saved value.
- **`Action = true` on every toggle that does something in the game** (farms, auto-clickers, teleport loops). Actions show in the island with their own Stop, **Stop all** switches them off, and settings-only config loads never switch them on. Do not mark plain settings as actions.
- **Stop your loops** when the interface goes away: `while not Exorion.Unloaded do ... end`, or stop them in `OnUnload`.
- **`Start()` once, last.** Every tab, and `AddSessionTabs`, must exist before it.
- **Callbacks must not yield for long.** Spawn a thread for slow work: `task.spawn(function() ... end)`.
- **`Risky = true`** for anything that can get a player kicked or banned. It is coloured as a warning and cannot be pinned.
- Errors inside callbacks are caught and listed in Settings; read `Exorion.Errors` when debugging.
- Use the theme instead of fixed colours for your own content: `Exorion:BindTheme(label, "TextColor3", "Text")`. Slots include `Background`, `Panel`, `Element`, `Hover`, `Outline`, `Text`, `DimText`, `Accent`.

## Style the library expects

Quiet chrome, colour only for state. Sentence case titles ("Auto fish", not "AUTO FISH"), short labels, no emoji in titles, no exclamation marks. One accent; do not paint controls with your own colours. A banner is the one rich, visual moment in a card, so keep at most one Wide banner per card.

## Common mistakes

| Mistake | Fix |
|---|---|
| `loadstring(game:HttpGet(url))` without `()` | The file returns the library; call the chunk. |
| Two elements with the same id | Creation fails with "duplicate control id"; give each its own id. |
| `window:Start()` before the tabs | Add every tab first. |
| A feature toggle without `Action = true` | Stop all and the island cannot see it. |
| A loop that never checks `Exorion.Unloaded` | It keeps running after the panel closes. |
| Saving the library to a file | Load it in memory only. |
| Guessing method names from another library | Only the calls in this guide and in `docs/` exist. |

## Changing the library itself

- Edit `src/*.luau` (files are joined in name order). Never edit `ExorionUI.luau` or `dist/` by hand; they are generated.
- Build and test: `powershell -NoProfile -ExecutionPolicy Bypass -File build.ps1` (pass the build tools folder with `-ToolDir`). It builds `dist/`, runs every test in `tests/`, lints, format-checks, then copies `dist/ExorionUI.luau` to the root file that the load link serves.
- Format first if the check fails: `stylua --config-path tools/stylua.toml src tests examples`.
- Add a test in `tests/smoke.luau` (or the matching test file) for every behaviour you change.
- Anything new that has a visible surface joins Liquid Glass: `window.effects.addGlass(frame, radius, "float")` for panels (`"popup"` for lists), `window.effects.addGlassTile(frame)` for tiles. Every glass transparency lives in `X.GLASS` (`src/40_effects.luau`); add a name there instead of writing a number. Put list layouts in an inner frame, since glass adds child frames.
- Titles (window name, card titles, banner titles) use the display font: pass `Display = true` to `X.make` for any new title. Interactive controls call `X.playSound(window, name)`: `click` (buttons), `on` / `off` (switches), `tab`, `tick` (slider steps, list choices). `open`, `close` and `notice` play by themselves. Raise `VERSION` in `src/45_sounds.luau` when a sound file changes.
- Motion stays calm: Quint or Sine easing, no bounce or overshoot, no looping motion except the ring in the island while something runs, the Discord banner on Home and a border style or pet the user picked. Respect `X.instant` (Reduce UI motion) and `window.saver` (Performance saver).
- Bump `Exorion.Version` in `src/80_library.luau` for every published change, and update `docs/` and this file when the API changes.

| Path | What it is |
|---|---|
| `src/00_core.luau` | Helpers, themes, icons. |
| `src/05_logo.luau` | The Aperture logo per theme (PNGs from `assets/aperture/`; `build.ps1` bundles only the default, the rest download when their theme is used). |
| `src/10_window.luau` | Window, sidebar, tabs, popups, search, tooltips. |
| `src/20_cards.luau` | Tabs' pages and sections (cards). |
| `src/30_controls.luau` | The basic elements, banners included. |
| `src/31_more_controls.luau` | Range slider, player picker, card tabs, live list. |
| `src/32_option_tools.luau` | Defaults, changed dots, reset menu, undo and `ShowWhen`. |
| `src/34_pick_tiles.luau` | A dropdown shown as small pictures (`X.pickTiles`), used by the Theme card. |
| `src/33_pullouts.luau` | Cards pulled out of the menu (`window.pullouts`). |
| `src/40_effects.luau` | Liquid Glass, wallpaper, weather, watermark. |
| `src/47_keylist.luau` | The optional keybind list over the game (`window.keyList`). |
| `src/41_borders.luau` | Border styles (`window.borders`). |
| `src/42_pet.luau` | The pet (`window.pet`): a robot, from `assets/robot-v1.png` (drawn by `tools/render_robot.py`). |
| `src/43_quickbar.luau` | The quick bar (`window:AddQuickBar`). |
| `src/45_sounds.luau` | UI sounds (`X.playSound(window, name)`) in three sets (Soft, Crisp, Glass), downloaded from `assets/sounds/<set>/`; the robot's voice in `assets/sounds/pets/` (made with Mirli, Stable Audio 3.0 SFX). |
| `src/46_guard.luau` | Closes the panel when a script explorer or remote spy opens next to it. |
| `src/48_*`, `49_*`, `50_dashboard.luau` | Dashboard. |
| `src/60_configs.luau` | Saving and configs. |
| `src/69_task_priority.luau` | Optional Priority card. |
| `src/70_settings.luau`, `75_home.luau`, `76_shortcuts.luau` | Settings, Home (the Discord banner across the top; Welcome, Server on the left; Game, Status, Tip on the right), pinned toggles and the error log. |
| `src/74_discord_banner.luau` | The 3D character banner on Home (`window.DiscordBanner`). Its two shapes come from `tools/render_banner_shapes.html`. A tab with a `tab.hero` keeps that strip above both columns. |
| `src/77_island.luau` | The island pill. |
| `src/78_session.luau` | Session recap and webhook. |
| `src/79_command_bar.luau` | The Ctrl+K command bar (`window.commands`). |
| `src/80_library.luau` | `Exorion` itself and `CreateWindow`. |
| `tests/` | Offline tests against a fake engine. |
| `examples/` | `quickstart.luau` (every element) and `demo.luau` (built into `dist/ExorionDemo.luau`). |
