# Dashboard

A read-only panel that draws whatever your script gives it.

## Feeding it

```lua
window.dashboard:Set({
	running = true, -- false, or Set(nil), hides it
	mode = "Farming",
	status = "Collecting",
	elapsed = 95,
	target = { name = "Training dummy", health = 80, maxHealth = 100 },
	health = { value = 100, max = 100 },
	segments = { title = "Stage", current = 2, total = 5, note = "Ready" },
	stats = { { id = "coins", label = "Coins", value = 120, icon = "coins", track = true } },
	hudStats = { "coins" },
	materials = { { title = "Stock", bars = { { label = "Copper", value = 14, max = 30 } } } },
	lists = { { title = "Items", icon = "bag", lines = { { label = "Tool kit", value = "x2" } } } },
})
```

Or let it ask you (about five times a second):

```lua
window.dashboard:Bind(function()
	return currentSnapshot
end)
```

You can also pass `Dashboard = function() ... end` to `CreateWindow`.

## Fields

| Field | Shape |
|---|---|
| `target` | `{ title, name, model, health, maxHealth, distance }` |
| `preview` | `{ title, label, model, placeholder, live }`; shows any model. Without a model the preview box only appears if you give a `placeholder` |
| `health` | `{ value, max }` |
| `progress` | `{ { label, value, max, text, risky } }` |
| `materials` | `{ { id, title, icon, bars = { { label, value, max } } } }` |
| `segments` | `{ title, current, total, note }` |
| `lists` | `{ { id, title, icon, headline, lines, footer } }`; a line is text or `{ label, value, icon }` |
| `stats` | `{ { id, label, icon, value, delta, track } }` |
| `hudStats` | up to four stat ids shown in the Island |

`track = true` on a numeric stat with a stable `id` adds its change and hourly rate. Give cards a stable `id` so a user's layout survives renamed titles.

Limits per snapshot: 6 lists of 6 lines, 4 material cards of 6 bars, 8 progress rows, 12 stats.

## What users can do

Drag it, resize it from the bottom-right dots or fold it. What it shows is up to the panel; the player switches it on or off with **Settings → Menu → On screen → Show dashboard**.

## Readings between runs

Send `idle = true` instead of `running = true` to keep showing current readings with a faint (not lit) status dot. Gains are not counted, and the island treats the panel as not running.
