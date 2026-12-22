# Saving

Saving is automatic; users manage it in **Settings → Configs**.

## Where files go

With a **Hub** (recommended when you have several panels), everything sits in one folder named after your hub, one subfolder per game:

```lua
Exorion:CreateWindow({ Title = "My Panel", Hub = "MyHub", Folder = "BloxFruits" })
```

```
<Hub>/
    assets/               logos and downloaded images, shared by every panel
    <Folder>/
        configs/<name>.json   named configs (a .bak keeps the previous version)
        startup.json          autoload choice
        library.json          interface preferences, card and dashboard layout, custom themes
```

`Exorion.SupportsHub` is `true` in libraries that know about Hubs. A panel that must also run on an older cached copy should check it and fall back to its old `Folder` when it is not set.

Moving an existing panel into a Hub? Add `MigrateFrom = "OldFolder"` and `ConfigId = "OldFolder"`: the configs, autoload choice and preferences are copied once from `<OldFolder>/universe-<GameId>/`, and the old files are left where they are.

Without a `Hub` the layout is the older one:

```
<Folder>/universe-<GameId>/
    configs/<name>.json   named configs (a .bak keeps the previous version)
    startup.json          autoload choice
    library.json          interface preferences, card and dashboard layout, custom themes
```

## Named configs

- **Create / Save / Load / Delete.** Save and Delete ask first. Names use letters, numbers, spaces, `-` and `_`, up to 48 characters.
- **Autoload:** a chosen config, either settings only or including actions; or the last used one (settings only). Global or per account. Per account, every account on the PC has its own autoload config and its own last used one (`Accounts` and `LastByAccount` in `startup.json`, keyed by UserId), so accounts that hop servers each load their own. Deleting a config removes it from every account's autoload and last used.
- **Autosave** writes changes into the loaded config. It is paused after a settings-only load.
- **Share codes:** Copy code / Import code. Imports apply settings but never switch actions on.

## What is not in configs

Device-only choices (such as the webhook address and its options, UI scale and toggle key) stay on the device. Dashboard and card layout are interface preferences, not part of a named config.

## Damaged files

A damaged config falls back to its backup. A damaged preferences file is reported and left untouched.

## Sharing

**Copy code** in Settings makes one short line that starts with `EXO1.` and holds only the settings that differ from their defaults. It leaves out running features, the theme and menu, player names, and web addresses such as a webhook. **Import code** checks the line first (cut off, another panel, another game), asks, and can be undone. Settings the code does not name go back to their defaults, so both users end up with the same setup. Longer codes copied from versions before 2.11.0 still work.

## From code

```lua
local configs = Exorion.Configs
configs.save("farming")
configs.load("farming", false) -- true = settings only
configs.names()
configs.delete("farming")
local code = configs.export()
configs.import(code)
```

These raise an error with a readable message when something is wrong; wrap them in `pcall`.

## Opting out

Use `Save = false` on an element, or `ConfigIgnore = { Id = true }` on the window.
