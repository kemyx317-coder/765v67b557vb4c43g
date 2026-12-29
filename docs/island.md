# Exorion Island

A small pill in Roblox's top bar, level with the Roblox buttons (just below the bar when there is no room). Collapsed, it shows your logo, what is running and for how long. Its run light is a grey dot while idle. While something runs it is a spinning loading ring in the theme's accent (still under Reduce UI motion and Performance saver). When a feature starts, the pill widens for a moment and shows "<name> on" in the accent colour, then settles back. Pressed, it opens:

- what runs and the session time, progress and up to four dashboard stats
- up to four **pinned** toggles, a tap switches them (users pick them in **Settings → Quick access → Pin toggles**; toggles with `Risky = true` or `Shortcut = false` cannot be pinned)
- every running **action** with how long it has been on and its own **Stop**
- when nothing runs, a **Recently on** list with a one-press **Start**
- FPS, ping and player count (a figure turns amber or red only when it is poor)
- **Stop all**, then **Resume** to switch exactly those back on
- **Board**, **Menu**, **Rejoin**, **Hop** (both ask first) and **Copy ID**

Nothing to set up: it reads your `Action = true` toggles and the [dashboard](dashboard.md) feed.

```lua
window.island:SetOpen(true)
window.island:SetEnabled(false) -- users have this switch in Settings → Menu → On screen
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

`window.island:SetTiles({ "FPS", "Memory" })` picks the live numbers in the open island from a script: FPS, Ping, Players, Server age, Features on, Memory and Session time (three to a row; an empty list hides them). The default is FPS, Ping and Players. The player only switches the island on or off, under **Settings → Menu → On screen → Show island**.
