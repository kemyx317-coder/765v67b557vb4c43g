# Rayfield-style API

Exorion also understands the calls of the Rayfield library. A script written for Rayfield
runs on Exorion with its own look, Settings tab, dashboard and saving, and needs few changes.

Nothing else changes: a window created with `Title` (see [Windows](windows.md)) works exactly as
before. The Rayfield path is used only when the options have `Name` and no `Title`.

```lua
local Rayfield = loadstring(game:HttpGet("https://raw.githubusercontent.com/kemyx317-coder/765v67b557vb4c43g/main/ExorionUI.luau"))()

local Window = Rayfield:CreateWindow({
	Name = "My Hub",
	ToggleUIKeybind = "K",
	ConfigurationSaving = { Enabled = true, FolderName = "MyHub", FileName = "main" },
})

local Tab = Window:CreateTab("Combat", "swords") -- title, Lucide icon name
Tab:CreateSection("Aim")

Tab:CreateToggle({
	Name = "Lock on",
	CurrentValue = false,
	Flag = "LockOn",
	Callback = function(value) end,
})

Rayfield:LoadConfiguration() -- starts the window
```

`LoadConfiguration()` finishes the window (Settings tab, saved choices). If a script never calls it,
the window starts by itself about a second after the script stops adding elements.

## Window

| Rayfield option | What Exorion does |
|---|---|
| `Name` | Window title. |
| `LoadingSubtitle` | Shown as the version text. |
| `ToggleUIKeybind` | Key that shows and hides the window (`"K"` or an `Enum.KeyCode`). |
| `ConfigurationSaving.FolderName`, `.FileName` | Folder used for saved files. `Enabled = false` skips the autoload. |
| `Icon`, `LoadingTitle`, `ShowText`, `Theme`, `Discord`, `DisableRayfieldPrompts`, `ScriptID` | Accepted and ignored. Themes live in Settings. |
| `KeySystem` | **Not supported.** A warning is printed and the key screen is skipped. |

Also accepted from Exorion: `Storage`, `Parent`, `Request`, `Home`, `OnUnload`.

## Elements

All of these are created on a tab. Elements that come before the first `CreateSection` go into a card
named after the tab. Sections with the same name in one tab get a number added.

| Call | Handle |
|---|---|
| `Tab:CreateSection(name)` | `:Set(name)` |
| `Tab:CreateDivider()` | `:Set(visible)` |
| `Tab:CreateButton({ Name, Callback })` | `:Set(text)` |
| `Tab:CreateToggle({ Name, CurrentValue, Flag, Callback })` | `:Set(bool)`, `.CurrentValue` |
| `Tab:CreateSlider({ Name, Range, Increment, Suffix, CurrentValue, Flag, Callback })` | `:Set(number)`, `.CurrentValue` |
| `Tab:CreateInput({ Name, CurrentValue, PlaceholderText, RemoveTextAfterFocusLost, Flag, Callback })` | `:Set(text)`, `.CurrentValue` |
| `Tab:CreateDropdown({ Name, Options, CurrentOption, MultipleOptions, Flag, Callback })` | `:Set({...})`, `:Refresh({...})`, `.CurrentOption` |
| `Tab:CreateKeybind({ Name, CurrentKeybind, HoldToInteract, Flag, Callback })` | `:Set(key)`, `.CurrentKeybind` |
| `Tab:CreateColorPicker({ Name, Color, Flag, Callback })` | `:Set(color3)`, `.CurrentValue` |
| `Tab:CreateLabel(text, icon, color, ignoreTheme)` | `:Set(text, ...)` |
| `Tab:CreateParagraph({ Title, Content })` | `:Set({ Title, Content })` |

Behaviour that matches Rayfield:

- A dropdown callback always receives an **array** of the chosen names, with or without `MultipleOptions`.
- A slider snaps to its `Increment`.
- A keybind with `HoldToInteract = true` calls back with `true` on press and `false` on release.
  Without it the callback receives the key name.
- `Set` runs the callback, like Rayfield.
- `Rayfield.Flags[flag]` returns the element. Flags are saved in Exorion's configs under `rf_<flag>`;
  a repeated flag gets a number added instead of failing.

## Library

| Call | Meaning |
|---|---|
| `Rayfield:Notify({ Title, Content, Duration })` | Notice in the corner. `Image` is ignored. |
| `Rayfield:SetVisibility(bool)`, `Rayfield:IsVisible()` | Show, hide, read. |
| `Rayfield:LoadConfiguration()` | Starts the window. |
| `Rayfield:Destroy()` | Unload. |
| `Rayfield.Flags` | Elements by flag. |

## Differences to know about

- Elements sit in Exorion's two-column cards, not one long list.
- Roblox image ids for icons are not used; pass a Lucide name or leave it out.
- Every Exorion option stays available on the handle: `element.Option` is the native control, so
  `element.Option:OnChanged(fn)` and the rest of [Elements](elements.md) work.
- You can mix both styles in one window: `Window:AddTab(...)` still works on a Rayfield-style window.
