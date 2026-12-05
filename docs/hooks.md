# Hooks for panels with their own state

All are `CreateWindow` options.

| Option | Effect |
|---|---|
| `Actions` | `{ Id = true }`: ids that count as actions, for panels that register them in one place. |
| `Dashboard` | A function returning the dashboard table (polled), or a table. |
| `TaskPriority` | Adds a saved **Priority** card. Pass `Tasks = { { Id = "fruit", Label = "Collect fruit", Enabled = function() return fruitOn end }, ... }` and `OnChanged = function(order) ... end`. `Enabled` is optional and should return immediately. The card lets users move enabled tasks up and down; the saved order and callback include disabled tasks so they keep their rank. The panel decides what is ready and safe to interrupt. |
| `OnPauseAll` | Runs after Pause / Stop all has switched action toggles off. |
| `OnUnload` | Runs when the interface is unloaded. Stop your features here. |
| `OnConfigApply` | Called with `true` before a config is applied and `false` after. |
| `OnRejoin`, `OnServerHop` | Replace the Island's teleports. |
| `ReadOnly` | Actions can never be switched on; autoload is skipped. |
| `SkipAutoload` | Skip autoload for this run. |
| `ConfigIgnore` | `{ Id = true }`: controls that configs never save. |
| `HostSavesSettings` | The library remembers only its own choices between runs. Named configs still include everything. |
| `InitialPreferences` | `{ ThemeColor = "Ocean" }`, applied on the first run only. |
| `LegacyConfigs` | `{ Folder, Hub, Startup }`: copy configs from an older interface once. Originals are kept. |
| `Storage` | Replace file access: `{ persistent, exists, read, write, delete, list, folder }`. |
| `Request` | Replace the request function used by the webhook. |
| `Parent` | Where the interface is created. |

`Exorion.IntegrationVersion` is `1`.
