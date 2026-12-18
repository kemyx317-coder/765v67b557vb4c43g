# Themes

## Presets

Exorion, Aurora, Afterglow, Paper, Mint, Mono, Blue, Blush, Crimson, Ember, Forest, Lavender, Ocean, Amethyst, Emerald, Black, Light. **Exorion** is the default: the house theme, near-black with a faint blue tint and the logo's blues as the accents.

Users can **try** a theme and then apply or cancel it, edit every color, add gradients, wallpapers and patterns, and create, share or import their own themes.

**Element glow** (off by default) gives cards an accent edge and lights the controls inside them: a soft glow that follows the shape of switched-on toggles, the filled part of sliders and the knob, and an accent edge on buttons and fields. **Window glow** lights the window's outline.

Turn on **Liquid Glass** in **Settings → Theme** for translucent surfaces, soft reflections and theme-colored edges. It works with every preset. **Glass blur** (on by default) blurs the game view while the window is open; turn it off to keep the game sharp. Turning it off restores the normal surface look and your saved opacity settings.

The built-in Aperture logo switches with the active or previewed preset. The 17 transparent PNGs are in `assets/aperture/` and are bundled at build time. s’s logo unless you pass a fixed `Logo` to `CreateWindow`. If local logo assets are unavailable, the existing letter or UI glyph is shown. To regenerate the PNGs after editing the preset colors, run `python assets/render_aperture.py` with Pillow installed.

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
