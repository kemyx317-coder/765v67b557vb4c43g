-- Offline test of the host hooks, with a panel that is not Blox Fruits.
-- It reuses the fake engine of tests/smoke.luau and runs the built library.
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local fixture = fs.readFile("tests/smoke.luau")
local boundary = assert(fixture:find("-- the previous panel's look", 1, true), "fixture boundary changed")
fixture = fixture:sub(1, boundary - 1)

local exercise = [==[
local HttpService = game:GetService("HttpService")
local function encode(value)
	return HttpService:JSONEncode(value)
end
local files = {}
local storage = {
	persistent = true,
	exists = function(path)
		return files[path] ~= nil
	end,
	read = function(path)
		return files[path]
	end,
	write = function(path, text)
		files[path] = text
	end,
	delete = function(path)
		files[path] = nil
	end,
	list = function(folder)
		local result = {}
		for path in pairs(files) do
			if path:sub(1, #folder + 1) == folder .. "/" then
				table.insert(result, path)
			end
		end
		return result
	end,
	folder = function() end,
}
local original = encode({ Hub = "OldHub", Version = 1, Settings = { Amount = 33 } })
files["Old/configs/mine.json"] = original
files["Old/configs/other.json"] = encode({ Hub = "SomeoneElse", Version = 1, Settings = {} })
files["Old/startup.json"] = encode({ Config = "mine", Start = true, LoadLast = true })

local actions, applying, paused, unloads = { Run = true }, {}, 0, 0
local seen = {}
local gatherEnabled = true
local function open()
	local library = build()
	local window = library:CreateWindow({
		Title = "Other Panel",
		Folder = "OtherPanel",
		Home = false,
		Storage = storage,
		Actions = actions,
		HostSavesSettings = true,
		TaskPriority = {
			Tasks = {
				{ Id = "craft", Label = "Craft tools" },
				{ Id = "gather", Label = "Gather wood", Enabled = function() return gatherEnabled end },
				{ Id = "deliver", Label = "Deliver tools" },
			},
			OnChanged = function(order)
				seen.order = order
			end,
		},
		InitialPreferences = { ThemeColor = "Ocean" },
		LegacyConfigs = { Folder = "Old/configs", Hub = "OldHub", Startup = "Old/startup.json" },
		OnConfigApply = function(value)
			table.insert(applying, value)
		end,
		OnPauseAll = function()
			paused += 1
		end,
		OnUnload = function()
			unloads += 1
		end,
		Dashboard = function()
			return { running = true, mode = "Other game" }
		end,
	})
	local section = window:AddTab({ Title = "Main", Group = "Main" }):AddSection("Farm")
	section:AddToggle("Run", {
		Title = "Run",
		Callback = function(value)
			seen.run = value
			-- a farm loop inside a callback must not freeze the interface
			while value and not library.Unloaded do
				task.wait(0.05)
			end
		end,
	})
	section:AddSlider("Amount", {
		Title = "Amount",
		Min = 0,
		Max = 100,
		Default = 10,
		Callback = function(value)
			seen.amount = value
		end,
	})
	section:AddDropdown("Picks", { Title = "Picks", Values = { "A", "B" }, Multi = true })
	window:AddSessionTabs()
	window:Start()
	return library, window
end

local library, window = open()
local options = library.Options
local function priorityButton(win, title)
	for _, object in ipairs(win.PrioritySection.Root:GetDescendants()) do
		if object.Name == title and object._class == "TextButton" then
			object.Activated:Fire()
			return
		end
	end
	error("Missing priority button: " .. title)
end
assert(window.SettingsTab and #window.SettingsTab.sections == 5, "full Settings tab missing")
assert(table.concat(seen.order, ",") == "craft,gather,deliver", "default priority was not sent to host")
local taskPicker = options.ExorionTaskPriority
taskPicker:SetValue("gather")
priorityButton(window, "Move up")
assert(table.concat(seen.order, ",") == "gather,craft,deliver", "move up failed")
priorityButton(window, "Move down")
assert(table.concat(seen.order, ",") == "craft,gather,deliver", "move down failed")
gatherEnabled = false
window.RefreshTaskPriority()
assert(table.concat(taskPicker.Values, ",") == "craft,deliver", "disabled task remained selectable")
taskPicker:SetValue("deliver")
priorityButton(window, "Move up")
assert(table.concat(seen.order, ",") == "deliver,gather,craft", "moving enabled tasks disturbed disabled rank")
gatherEnabled = true
window.RefreshTaskPriority()
assert(table.concat(taskPicker.Values, ",") == "deliver,gather,craft", "enabled task lost its saved rank")
local copy = "OtherPanel/universe-1/configs/mine.json"
assert(files[copy], "earlier config was not imported")
assert(files["Old/configs/mine.json"] == original, "earlier config was modified")
assert(not files["OtherPanel/universe-1/configs/other.json"], "another hub's config was imported")
assert(options.Amount.Value == 33 and seen.amount == 33, "imported autoload did not apply")
assert(options.ThemeColor.Value == "Ocean", "first-run preference not applied")
assert(options.Run.Action, "host action list ignored")
assert(options.DefaultStarts.Value and options.LoadLast.Value, "autoload controls ignore the imported choice")
-- text copied from the earlier interface, and a selection that is not a list
options.ConfigImport:SetValue(encode({ Hub = "OldHub", Version = 1, Settings = { Amount = 55, Picks = "B" } }))
options.Picks:SetValue({ "A" })
assert(window.configs.import(options.ConfigImport.Value) == 1, "malformed selection was not skipped")
assert(options.Amount.Value == 55, "earlier exported text did not import")
assert(options.Picks.Value.A, "a malformed selection cleared the current one")
assert(
	not pcall(window.configs.import, encode({ Hub = "SomeoneElse", Version = 1, Settings = {} })),
	"another hub's text was imported"
)
window.dashboard:Bind(function()
	return { running = true, segments = { title = "Stage", current = 3, total = 5, note = "4 remaining · 01:20" } }
end)
options.ExorionHideOverlays:SetValue(false)
options.ExorionIsland:SetValue(true)
window.dashboard.Refresh()
window.island:SetOpen(true)
local left = {}
library.onRejoin = function()
	table.insert(left, "rejoin")
end
library.onServerHop = function()
	table.insert(left, "hop")
end
for _, spec in ipairs({ { "IslandRejoin", "Rejoin" }, { "IslandHop", "Server hop" } }) do
	for _, object in ipairs(window.gui:GetDescendants()) do
		if object.Name == spec[1] then
			object.Activated:Fire()
			break
		end
	end
	assert(window.modal, "no confirmation before " .. spec[2])
	for _, object in ipairs(window.modal:GetDescendants()) do
		if object.Name == spec[2] then
			object.Activated:Fire()
			break
		end
	end
end
assert(table.concat(left, ",") == "rejoin,hop", "host rejoin and hop hooks were not used")
window.island:SetOpen(true)
local raid = false
for _, object in ipairs(window.gui:GetDescendants()) do
	raid = raid or (object._class == "TextLabel" and tostring(object.Text):find("Stage 3 of 5", 1, true) ~= nil
		and tostring(object.Text):find("4 remaining", 1, true) ~= nil)
end
assert(raid, "island lost the raid progress")
window.island:SetOpen(false)
window.dashboard:Bind(function()
	return { running = true, mode = "Other game" }
end)
options.Run:SetValue(false)
assert(applying[1] == true and applying[#applying] == false, "config apply was not announced")
options.Run:SetValue(true)
assert(seen.run == true, "callback did not start at once")
library:PauseAll()
assert(options.Run.Value == false and paused == 1, "Pause All did not reach the host")
options.Amount:SetValue(71)

assert(window:AddSessionTabs() == false, "session tabs added after Start")

-- the webhook stays silent until switched on, and only talks to Discord
local posted = {}
library.request = function(call)
	table.insert(posted, call)
	return { StatusCode = 204 }
end
local secret = "https://discord.com/api/webhooks/123456/secret-token_1"
options.ExorionWebhookUrl:SetValue(secret)
window.recap:Note("start", "off test")
assert(#posted == 0, "webhook sent while switched off")
options.ExorionWebhookOn:SetValue(true)
options.ExorionHookName:SetValue(false)
window.recap:Note("start", "A session started")
task.wait(0.1)
assert(#posted == 1 and posted[1].Url == secret and posted[1].Method == "POST", "webhook did not send")
local body = HttpService:JSONDecode(posted[1].Body)
assert(body.embeds[1].fields[1].value == "A session started", "message does not say why it was sent")
assert(not posted[1].Body:find("tester123", 1, true), "username sent without being asked")
options.ExorionStreamer:SetValue(true)
options.ExorionHookName:SetValue(true)
options.ExorionHookJob:SetValue(true)
task.wait(3.2)
window.recap:Note("error", "streaming")
task.wait(0.2)
assert(#posted == 2 and not posted[2].Body:find("tester123", 1, true) and not posted[2].Body:find("Job ID", 1, true), "streamer mode leaked identity")
options.ExorionStreamer:SetValue(false)
options.ExorionWebhookUrl:SetValue("https://example.com/api/webhooks/1/x")
task.wait(3.2)
window.recap:Note("start", "wrong host")
task.wait(0.2)
assert(#posted == 2, "webhook sent to a host that is not Discord")
options.ExorionWebhookUrl:SetValue(secret)
assert(not window.configs.export or not tostring(window.configs.export()):find("secret%-token"), "address left in a shared config")
options.ExorionWebhookOn:SetValue(false)
options.ThemeColor:SetValue("Blue")
task.wait(0.1)
window.dashboard.Refresh()
local board
for _, object in ipairs(window.gui:GetDescendants()) do
	if object.Name == "Dashboard" then
		board = object
	end
end
assert(board and board.Visible, "host dashboard was not drawn")
local label = Instance.new("TextLabel")
library:BindTheme(label, "TextColor3", "Accent")
local before = label.TextColor3
options.ThemeColor:SetValue("Crimson")
assert(label.TextColor3 ~= before, "bound host colour did not follow the theme")
options.ThemeColor:SetValue("Blue")
window.dashboard:SetLayout({
	order = { "list:inventory", "stats:main" },
	hidden = { "stats:main" },
	hud = {},
	size = { width = 399, height = 201 },
})
window.configs.flush()
local saved = HttpService:JSONDecode(files["OtherPanel/universe-1/library.json"])
assert(saved.prefs.ThemeColor == "Blue" and saved.prefs.Amount == nil, "host values were saved as preferences")
assert(table.concat(saved.taskPriority, ",") == "deliver,gather,craft", "priority was not saved")
assert(saved.dashboardLayout.order[1] == "list:inventory" and saved.dashboardLayout.hidden[1] == "stats:main", "dashboard preferences were not saved")
library:Destroy()
assert(unloads == 1, "unload hook did not run once")

-- second run: deleted imports stay deleted, and saved interface choices win over first-run ones
files[copy] = nil
files["OtherPanel/universe-1/startup.json"] = encode({ Config = false })
saved.seenVersion = "2.1.0"
files["OtherPanel/universe-1/library.json"] = encode(saved)
local again, updatedWindow = open()
assert(not updatedWindow.modal, "a library update showed a popup")
updatedWindow:SetVisible(false)
updatedWindow:SetVisible(true)
assert(not updatedWindow.modal and not updatedWindow.ShowWhatsNew, "release notes are still exposed")
assert(not files[copy], "a deleted config was imported again")
assert(again.Options.ThemeColor.Value == "Blue", "saved theme lost to the first-run preference")
assert(table.concat(seen.order, ",") == "deliver,gather,craft", "priority was not restored")
priorityButton(updatedWindow, "Reset order")
assert(table.concat(seen.order, ",") == "craft,gather,deliver", "reset did not restore the default order")
updatedWindow:RestoreTaskPriority("gather")
assert(table.concat(seen.order, ",") == "gather,craft,deliver", "2.5.4 first choice did not migrate")
local restored = updatedWindow.dashboard:GetLayout()
assert(restored.size.width == 399 and restored.size.height == 201, "dashboard size lost on reopen")
assert(#restored.order == 0 and #restored.hidden == 0 and not restored.hud, "an old custom dashboard is stuck")
assert(again.Options.Amount.Value == 10, "a host value was restored from interface preferences")
assert(#again.Errors == 0, "errors: " .. tostring(again.Errors[1] and again.Errors[1].message))
again:Destroy()

-- a panel that moves into a Hub folder: configs are copied once and the old files are not touched
local oldConfig = "OtherPanel/universe-1/configs/keep.json"
files[oldConfig] = encode({ Hub = "OtherPanel", UniverseId = game.GameId, Version = 1, Settings = { Amount = 44 } })
local kept = files[oldConfig]
local function moved()
	local hubbed = build()
	local hubWindow = hubbed:CreateWindow({
		Title = "Moved Panel",
		Folder = "Moved",
		Hub = "TestHub",
		ConfigId = "OtherPanel",
		MigrateFrom = "OtherPanel",
		Home = false,
		Storage = storage,
	})
	hubWindow:Start()
	return hubbed, hubWindow
end
local hubbed = moved()
assert(files["TestHub/Moved/configs/keep.json"] == kept, "config was not copied into the Hub folder")
assert(files["TestHub/Moved/startup.json"] and files["TestHub/Moved/library.json"], "autoload choice or preferences were not copied")
assert(files[oldConfig] == kept, "the old config was modified")
assert(files["TestHub/Moved/migrated.json"], "the move was not recorded")
assert(table.concat(hubbed.Configs.names(), ",") == "keep", "the copied config is not listed")
hubbed.Configs.load("keep", true)
assert(hubbed.Configs.loaded == "keep", "the copied config was refused (wrong ConfigId?)")
hubbed.Configs.save("fresh")
assert(files["TestHub/Moved/configs/fresh.json"] and not files["TestHub/Moved/universe-1/configs/fresh.json"], "new configs do not use the Hub folder")
assert(#hubbed.Errors == 0, "errors: " .. tostring(hubbed.Errors[1] and hubbed.Errors[1].message))
hubbed:Destroy()
files["TestHub/Moved/configs/keep.json"] = nil
local again2 = moved()
assert(not files["TestHub/Moved/configs/keep.json"], "a deleted config was copied again")
again2:Destroy()

-- the Exorion theme is gone: whoever saved it gets Mono with Mono's colours, a colour of their own stays
local prefsFile = "TestHub/Moved/library.json"
local function reopened(changes)
	local document = HttpService:JSONDecode(files[prefsFile])
	document.prefs = document.prefs or {}
	for key, value in pairs(changes) do
		document.prefs[key] = value
	end
	files[prefsFile] = encode(document)
	local opened = moved()
	local result = { theme = opened.Options.ThemeColor.Value }
	for _, slot in ipairs({ "Background", "Panel", "Element", "Accent", "Text" }) do
		result[slot] = opened:GetPalette()[slot]:ToHex():lower()
	end
	assert(#opened.Errors == 0, "errors: " .. tostring(opened.Errors[1] and opened.Errors[1].message))
	opened:Destroy()
	return result
end
local old = { ThemeColor = "Exorion", Color_Background = "#080b10", Color_Accent = "#4C9BF0", Color_Text = "#eaf0f8" }
local look = reopened(old)
assert(look.theme == "Mono", "a saved Exorion theme became " .. tostring(look.theme))
assert(look.Background == "0b0b0c" and look.Accent == "ededed" and look.Text == "efefef", "blue is left over: " .. look.Accent)
old.Color_Accent = "#f012ab"
look = reopened(old)
assert(look.Accent == "f012ab" and look.Background == "0b0b0c", "a colour picked by hand was lost")
look = reopened({ ThemeColor = "Blue", Color_Background = "#080b10", Color_Accent = "#4c9bf0" })
assert(look.theme == "Blue" and look.Background == "080b10", "another theme was touched")
-- a colour saved before the layers moved apart follows its theme; one picked by hand stays
local steps = { ThemeColor = "Ocean", Color_Panel = "#101724", Color_Element = "#123456" }
look = reopened(steps)
assert(look.Panel ~= "101724" and look.Element == "123456", "saved layers did not move: " .. look.Panel)
-- Sakura was the first theme before Mono: whoever has it saved keeps it
look = reopened({ ThemeColor = "Sakura", Color_Background = "#09090b", Color_Accent = "#f4b6c8", Color_Text = "#f1f1f3" })
assert(look.theme == "Sakura" and look.Accent == "f4b6c8" and look.Background == "09090b", "a saved Sakura theme was changed")

-- a start that fails must not leave anything on screen
local holder = Instance.new("Folder")
local broken = build()
local started = pcall(broken.CreateWindow, broken, { Folder = "Broken", Parent = holder, Storage = storage, Footer = 5 })
assert(not started and #holder:GetChildren() == 0, "a failed start left half a window on screen")

-- an auto executed script can arrive before the player does
local players = game:GetService("Players")
local player = players.LocalPlayer
players.LocalPlayer = nil
task.delay(0.1, function()
	players.LocalPlayer = player
end)
assert(build() and players.LocalPlayer == player, "the library did not wait for the player")
return true
]==]

local needle = 'local source = fs.readFile("dist/ExorionDemo.luau") .. "\\nreturn Exorion, window"'
local startAt, endAt = fixture:find(needle, 1, true)
assert(startAt and endAt, "fixture loader changed")
local source = "local function build()\n" .. fs.readFile("dist/ExorionUI.luau") .. "\nend\n" .. exercise
fixture = fixture:sub(1, startAt - 1)
	.. ("local source = %q"):format(source)
	.. fixture:sub(endAt + 1)
	.. [[
local ok, result = pcall(load)
if not ok or result ~= true then
	print("FAIL host hooks: " .. tostring(result))
	process.exit(1)
end
if #warnings > 0 then
	print("FAIL host hooks warned: " .. table.concat(warnings, "; "))
	process.exit(1)
end
print("host hooks test passed")
process.exit(0)
]]
luau.load(fixture, { debugName = "hosts", injectGlobals = true })()
