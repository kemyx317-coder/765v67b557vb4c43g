# Themes

## Presets

Exorion, Mint, Mono, Blue, Blush, Crimson, Ember, Forest, Lavender, Ocean, Amethyst, Emerald, Black and White. **Exorion** is the default: the house theme, near-black with a faint blue tint and the logo's blues as the accents.

Users can **try** a theme and then apply or cancel it, edit every color, add an accent gradient or a wallpaper, and create, share or import their own themes. **Style** (Clean, Glass, Neon, Sharp) sets glass, glow, border and corners in one pick, and **Corners** changes the rounding on its own.

**Element glow** (off by default) adds a soft accent glow behind switched-on toggles and slider fills and knobs (never on cards, tabs, buttons or fields). **Window glow** lights the window's outline.

**Border** draws the edge of the menu, the island and pulled-out cards: **Flow** (a light travels around), **Alive** (glows while a feature runs), **Frost** or **None**. A panel picks the first choice for new users with `CreateWindow({ Border = "Flow" })`.

## Pet

**Settings > Menu > Sound & pet** puts a **Cat**, **Slime**, **Orbit** (in the theme's colour) or **Ghost** on the top edge of the menu; while the menu is hidden it sits beside the island. It sleeps while nothing runs, moves while a feature does, and cheers when a feature starts or when you click it. The same page picks the UI **sound style**: Soft, Crisp or Glass. Each pet has a voice of its own (hello, happy, sleepy); **Pet sounds** switches it off.

Make it cheer at good news with `window:Notify({ Title = "Rare fruit", Content = name, Good = true })`, or `window.pet.Cheer()`. `CreateWindow({ Pet = "Slime" })` picks one for new users.

Turn on **Liquid Glass** in **Settings → Theme → Glass** for frosted, see-through surfaces in the theme's own colours with a soft lit edge. It works with every preset, and **Card opacity** and **Window opacity** make it clearer. **Glass blur** (on by default) blurs the game view while the window is open, as much as **Blur strength** says; turn it off to keep the game sharp. Performance saver switches the blur off. Turning it off restores the normal surface look and your saved opacity settings.

The built-in Aperture logo switches with the active preset. The 14 transparent PNGs are in `assets/aperture/`. Only the Exorion one travels inside the library; the others are downloaded once, when their theme is first used. Every window shows the theme's logo unless you pass a fixed `Logo` to `CreateWindow`. If local logo assets are unavailable, the existing letter or UI glyph is shown. To regenerate the PNGs after editing the preset colors, run `python tools/render_aperture.py` with Pillow installed.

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
