# Windows

## `Exorion:CreateWindow(options)`

Every option is optional.

| Option | Type | Default | Meaning |
|---|---|---|---|
| `Title` | string | `"Exorion Hub"` | Window title. |
| `Version` | string | `""` | Shown under the title. |
| `Folder` | string | `"ExorionPanel"` | Workspace folder for saved files. Running a panel with the same folder replaces the earlier one. |
| `ConfigId` | string | `Folder` | Identity written into configs. A config is refused when its identity differs, so keep it when you rename `Folder`. |
| `Hub` | string | | One shared folder for every panel, e.g. `ExorionHub`. Saves go to `<Hub>/<Folder>/`, logos and images to `<Hub>/assets/`. See [Saving](saving.md). |
| `MigrateFrom` | string | | Only with `Hub`: the panel's old `Folder`. Its configs are copied once into the new place. |
| `ToggleKey` | `Enum.KeyCode` | `RightAlt` | Opens and closes the menu. |
| `Size` | `UDim2` (offsets) | 840 × 520 | Starting size. |
| `AutoScale` | boolean | `true` | Scale with the screen. |
| `Logo` | asset string | Exorion logo | Image next to the title. |
| `Footer` | table | | `{ Label, Value, Name, Callback }` for the profile area. |
| `Home` | boolean | `true` | `false` if your panel has its own Home tab. |
| `HomeDetail` | string | `Version` | Line under the name in the Home card. |
| `HomeName` | string | masked player name | Name shown in the Home card. Change it later with `window.HomeWelcome:SetName("name")`, for example after a key system returns the Discord name. Streamer mode hides it. |
| `DiscordBanner` | bool | `true` | The Discord banner across the top of Home. `false` leaves it out. |
| `HomeBanner` | `false` or table | game banner | The "Game" card on Home: the current game's thumbnail, name and creator. `false` removes it. A table `{ Title, Subtitle, Image, Style }` replaces any part. Change it later through `window.HomeBanner` (a [banner](elements.md#banner)). |
| `Settings` | boolean | `true` | `false` removes Settings (and the optional Session tab). |

A key system can set the plan, the name and the picture at once (2.29.0): `window:SetMember({ Plan = "Premium, 12 days", Name = "kemy", Avatar = link, Expires = unixTime })` (`Expires = "never"` for lifetime; Home then shows how long the key still works), or the same table in `getgenv().EXORION_MEMBER` before the panel starts. Only pictures from `cdn.discordapp.com` are loaded. Streamer mode hides the name and the picture.

State-related options are listed under [Hooks](hooks.md).

## Window methods

| Method | Meaning |
|---|---|
| `window:Start()` | Finish setup. Call once, last. |
| `window:Toggle()` / `window:SetVisible(bool)` | Show or hide the menu. |
| `window:SelectTab(tabOrIndex)` | Switch tab. |
| `window:SetScale(0.6 – 1.6)` | Interface scale. |
| `window:SetSidebarCollapsed(bool)` | Icons-only sidebar. |
| `window:SetMobileButton(bool)` | Round button that brings a hidden menu back. |
| `window:Notify({ Title, Content, Duration })` | Toast. Duration defaults to 4 seconds. |
| `window:Dialog({ Title, Content, Buttons })` | Modal. `Buttons = { { Title, Callback }, ... }`; the last is highlighted. |
| `window:OpenErrorLog()` | Errors caught by the library (after `Start`). |
| `window:AddSessionTabs()` | Optional Session tab (recap and Discord webhook in one tab). Call it **before** `Start`; it returns `false` if called later. See [Session recap and webhook](session-and-webhook.md). |

```lua
window:Dialog({
	Title = "Reset",
	Content = "Reset everything?",
	Buttons = { { Title = "Cancel" }, { Title = "Reset", Callback = function() end } },
})
```

## Built into every window

- **Home** (unless `Home = false`): the Discord banner across the top, Welcome and Tip on the left, Game, Status and Server on the right. The banner draws the EXORION wordmark and the Discord icon as 3D shapes made of characters, in the theme's colours, with the server's name and live member count (read from the invite when the panel starts; without HTTP it shows plain words). Clicking the icon or **Copy invite** copies the invite. It pauses whenever Home is not on the screen and stands still with **Reduce UI motion** or **Performance saver**.
- **Search** in the header over every tab.
- Drag cards by their header; resize the window from the bottom-right dots.
- While the menu is open, the dashboard and Island are hidden. Users can turn this off in **Settings → Menu**.

## Menu settings your users get

Toggle key, auto hide, watermark, mobile button, custom cursor, dim background, weather, draggable cards, collapse sidebar, reduce UI motion, **performance saver**, **streamer mode**, UI scale, font, **title font** for the window name, card titles and banner titles (the same as the text by default; Michroma, Montserrat, Oswald, Titillium Web, Sarpanch, Jura, Zekton, Builder Extended, Denk One, Fredoka One or Press Start 2P), a **keybind list** (off by default: a small panel over the game with every bound key, the dot lit while that feature is on; drag it by its title) **UI sounds** with a volume and a **sound style** (Soft, Crisp or Glass; on by default), a **pet** and a **stop all key** that switches every running feature off.

## Command bar

**Ctrl+K** opens it anywhere, also while the menu is hidden. It finds every setting, button and tab by itself; a panel does not have to register anything.

| Typed | Result |
|---|---|
| `fly` | Flips the switch; `fly on` and `fly off` set it |
| `fly speed 80` | Sets the slider, kept inside its limits |
| `mode glide` | Picks that choice in the dropdown |
| `land` | Presses the button; `Risky` buttons are only shown, never pressed |
| `movement` | Opens the tab |
| `stop all` | Switches every feature off |

`window.commands:Open("text")` opens it from code. Users switch it off in **Settings > Menu**; then Ctrl+K goes to the search box again.

## Guard

The panel closes itself when a script explorer or remote spy is opened next to it. Pass `Guard = false` to `CreateWindow` to turn that off, for example while you are building a panel.

## Quick bar

A row of buttons over the game, for phones and for anyone who prefers buttons to keys. It shows by default on touch screens only.

```lua
window:AddQuickBar(section, {
	Items = {
		{ Name = "Fly", Icon = "move", Id = "Fly" }, -- flips that switch
		{ Name = "Aim", Icon = "crosshair", Touch = true, Hold = function(down) end }, -- touch screens only, while held
		{ Name = "Up", Icon = "chevron-up", When = "Fly", Hold = function(down) end }, -- only while Fly is on
		{ Name = "Rejoin", Icon = "refresh", Run = function() end }, -- a press
	},
	Default = { "Aim", "Fly", "Up" },
})
```

Its settings go into `section`. **Menu**, **Search** (the command bar) and **Stop all** are always on offer. Players choose the buttons, drag the bar by its dots and tap them to fold it.
