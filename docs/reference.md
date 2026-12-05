# Library reference

## `Exorion`

| Member | Meaning |
|---|---|
| `CreateWindow(options)` | Build the window (one per loaded library). |
| `Notify({ Title, Content, Duration })` | Toast. |
| `PauseAll()` | Switch every action off. |
| `Destroy()` | Unload the interface. |
| `OnUnload(fn)` | Run something on unload. |
| `GetPalette()` | Copy of the current colors. |
| `BindTheme(object, property, slot)` | Follow a color slot. |
| `OnThemeChanged(fn)` | Runs now and after every theme change. |
| `GetIcon(name)` | Asset string for an icon name. |
| `Options` | Elements by id. |
| `Configs` | See [Saving](saving.md). |
| `Dashboard` | Same as `window.dashboard`. |
| `Errors` | Errors the library caught. |
| `Unloaded` | `true` after `Destroy`. |
| `Version` | Library version. |

## Errors

Errors inside your callbacks are caught and listed in **Settings → Quick access → Open error log**.

## Loops

Stop your loops when the interface goes away:

```lua
task.spawn(function()
	while not Exorion.Unloaded do
		task.wait(0.5)
	end
end)
```
