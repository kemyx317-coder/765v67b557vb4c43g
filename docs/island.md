# Exorion Island

A small pill in Roblox's top bar, level with the Roblox buttons (just below the bar when there is no room). Collapsed, it shows what is running and for how long. Pressed, it opens:

- status, progress and up to four dashboard stats
- every running **action** with its own **Stop**
- **Stop all**, then **Resume** to switch exactly those back on
- show or hide the dashboard and menu
- **Rejoin** and **Server hop** (both ask first)
- **Copy Job ID**
- **Stop timer**: 15, 30, 60 or 120 minutes
- FPS, ping and player count

Nothing to set up: it reads your `Action = true` toggles and the [dashboard](dashboard.md) feed.

```lua
window.island:SetOpen(true)
window.island:SetEnabled(false) -- users have this switch in Settings → Dashboard
```

## Your own rejoin and server hop

```lua
Exorion:CreateWindow({
	OnRejoin = function() end,
	OnServerHop = function() end,
})
```

Without these, rejoin uses `TeleportService` and server hop picks another public server with room.
