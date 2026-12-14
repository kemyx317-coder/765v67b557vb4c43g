# Exorion Island

A small pill in Roblox's top bar, level with the Roblox buttons (just below the bar when there is no room). Collapsed, it shows your logo, what is running and for how long. Pressed, it opens:

- a status card with timer, progress and up to four dashboard stats
- every running **action** with how long it has been on and its own **Stop**
- when nothing runs, a **Recently on** list with a one-press **Start**
- FPS, ping and player count, each with a small live graph
- **Stop all**, then **Resume** to switch exactly those back on
- **Board**, **Menu**, **Rejoin**, **Hop** (both ask first) and **Copy ID**
- **Stop timer**: one press for 15 minutes, 30 minutes, 1 hour or 2 hours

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

## Choosing the boxes

Settings -> Dashboard -> **Island shows** picks the boxes of live numbers in the open island: FPS, Ping, Players, Server age, Features on, Memory and Session time (three to a row; none hides them). The default is FPS, Ping and Players. `window.island:SetTiles({ "FPS", "Memory" })` does the same from a script.
