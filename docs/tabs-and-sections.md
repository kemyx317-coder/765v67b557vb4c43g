# Tabs and sections

## Tabs

```lua
local tab = window:AddTab({ Title = "Main", Icon = "wrench", Group = "Main" })
```

| Field | Meaning |
|---|---|
| `Title` | Required. |
| `Icon` | Icon name or asset id. |
| `Group` | Sidebar heading. Defaults to `"Main"`. |

### Icon names

`home info swords sword lock sliders scroll clipboard shield hammer crosshair move wrench box user users skull eye eye-off activity map-pin map camera gauge settings folder palette search chevron-down chevron-right chevron-up check x minus pointer star server lightbulb hand chart timer trophy target trending gem coins clock life-buoy heart send layers menu sprout bag package gift monitor list bell alert plus play tag gamepad link copy save trash refresh power maximize`

An asset id number or an `rbx…` string also works.

## Sections (cards)

```lua
local section = tab:AddSection("Basics")
local other = tab:AddSection({ Title = "Display", Icon = "list", Column = 2, Collapsed = false })
```

| Method | Meaning |
|---|---|
| `section:SetCollapsed(bool)` | Fold or unfold. |
| `section:SetVisible(bool)` | Show or hide the card. |

Columns, order and folded cards are remembered between sessions.

## Pull-out cards

Users drag a card out of the menu, or press the button in its corner, and it stays on screen as its own small window, also while the menu is hidden. The real card moves, so every control and every handle keeps working. A row in the tab puts it back, and the place is saved. A phone keeps one card out at a time.

From code: `window.pullouts.Out(section, Vector2.new(x, y))` and `window.pullouts.Back(section)`. Do not look for a section by its parent; keep the handle `AddSection` returned.
