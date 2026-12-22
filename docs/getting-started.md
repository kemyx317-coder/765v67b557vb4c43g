# Getting started

## 1. Load the library

```lua
local Exorion = loadstring(game:HttpGet("https://raw.githubusercontent.com/kemyx317-coder/765v67b557vb4c43g/main/ExorionUI.luau"))()
```

`ExorionUI.luau` **returns** the library. If the script is auto-executed before your player exists, loading waits for it.

## 2. Create a window

```lua
local window = Exorion:CreateWindow({
	Title = "My Panel",
	Version = "v1.0",
	Folder = "MyPanel", -- give every panel its own folder
})
```

## 3. Add tabs, sections and elements

```lua
local tab = window:AddTab({ Title = "Main", Icon = "wrench", Group = "Main" })
local section = tab:AddSection({ Title = "Basics", Icon = "check", Column = 1 })

section:AddSlider("Delay", {
	Title = "Delay",
	Min = 0,
	Max = 5,
	Default = 1.5,
	Rounding = 1,
	Suffix = "s",
	Callback = function(value) end,
})
```

## 4. Start

```lua
window:Start()
```

Call it **once, after every tab has been added**. It adds the Settings tab (and the Session tab only if you called `window:AddSessionTabs()` first), restores saved choices and runs autoload.

## Loading it in a panel you ship

The one-line load above is fine for a test. In a panel you ship, load the library **in memory only**, with backup addresses, and check that it is the version your panel was written for. Never save the library to a file: nothing deletes it when the game closes, and anyone can read it.

```lua
local ADDRESSES = {
	"https://raw.githubusercontent.com/kemyx317-coder/765v67b557vb4c43g/main/ExorionUI.luau",
	"https://cdn.jsdelivr.net/gh/kemyx317-coder/765v67b557vb4c43g@main/ExorionUI.luau",
	"https://github.com/kemyx317-coder/765v67b557vb4c43g/raw/main/ExorionUI.luau",
}

local function download(url)
	local ok, body = pcall(game.HttpGet, game, url)
	if ok and type(body) == "string" and #body > 0 then return body end
	local send = request or http_request -- some executors only have this
	if send then
		local sent, response = pcall(send, { Url = url, Method = "GET" })
		if sent and response.StatusCode == 200 and #response.Body > 0 then return response.Body end
	end
end

local Exorion
for index, url in ipairs(ADDRESSES) do
	-- a changing suffix on the first address fetches the newest file instead of a cached one
	local source = download(index == 1 and (url .. "?t=" .. os.time()) or url)
	local chunk = source and loadstring(source, "@ExorionUILibrary")
	local ok, library = pcall(chunk or error, "no download")
	if ok and type(library) == "table" and library.CreateWindow and library.IntegrationVersion == 1 then
		Exorion = library
		break
	end
end
assert(Exorion, "Exorion UI could not be downloaded")
```

Updates need nothing from your users: every start downloads the newest file. After you publish, the load link can serve the old version for a few minutes (the backup addresses can lag longer), so a start in that time may still get the previous build. `IntegrationVersion` only changes when something your panel relies on breaks, so a panel that checks it never loads a library it cannot use.

## What needs executor support

| Feature | Needs | Without it |
|---|---|---|
| Loading the library | `loadstring`, `game:HttpGet` | cannot load |
| Saving between sessions | `readfile`, `writefile`, `isfile`, `makefolder`, `isfolder`, `listfiles` (`delfile` to delete) | settings last for the session |
| Copy buttons | `setclipboard` | a notice says it is unavailable |
| Webhook (only if you add the tabs) | `request` or `http_request` | the status says it cannot send |
| UI sounds, image links | `writefile`, `getcustomasset` | silent, no picture |

## Using values

Every value element is stored in `Exorion.Options` under its id.

```lua
Exorion.Options.Delay:SetValue(2)
print(Exorion.Options.Delay.Value)
Exorion.Options.Delay:OnChanged(function(value) end) -- also runs once immediately
```

## Ids

Ids must be unique. The library uses `ConfigName`, `ConfigList`, `ThemeColor`, `FarmDashboard`, `Watermark` and many ids beginning with `Exorion`; a duplicate id raises an error.

Next: [Windows](windows.md)
