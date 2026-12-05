# Themes

## Presets

Aurora, Afterglow, Paper, Mint, Mono, Blue, Blush, Crimson, Ember, Forest, Lavender, Ocean, Amethyst, Emerald, Black, Light. **Ocean** is the default.

Users can **try** a theme and then apply or cancel it, edit every color, add gradients, wallpapers and patterns, and create, share or import their own themes.

Set a first-run theme from your panel:

```lua
Exorion:CreateWindow({ InitialPreferences = { ThemeColor = "Ocean" } })
```

## Color slots

`Background, Panel, Element, Hover, Outline, Accent, Accent2, Text, DimText, Risky`

## Make your own content follow the theme

```lua
Exorion:BindTheme(myLabel, "TextColor3", "Text")

Exorion:OnThemeChanged(function(palette)
	myFrame.BackgroundColor3 = palette.Panel
end)

local colors = Exorion:GetPalette()
```
