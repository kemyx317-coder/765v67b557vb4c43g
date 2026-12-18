-- Offline dashboard test against sources, without writing or relying on dist.
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local fixture = fs.readFile("tests/smoke.luau")
local boundary = assert(fixture:find("-- the previous panel's look", 1, true), "fixture boundary changed")
fixture = fixture:sub(1, boundary - 1)

local exercise = [==[
local screen = Vector2.new(960, 720)
local window = {
	scope = X.scope(),
	backLayer = Instance.new("Frame"),
	title = "Dashboard test",
	Viewport = function() return screen end,
	BindLogo = function(_, image)
		image.Visible = false
	end,
}
window.backLayer.Parent = Instance.new("ScreenGui")
local dashboard = X.dashboard(window)
local D = X.dashboardData
local children = window.backLayer:GetChildren()
local board = children[1]
assert(#children == 1, "the compact HUD was not removed")
local function find(parent, name, visible)
	local found = {}
	for _, object in ipairs(parent:GetDescendants()) do
		if object.Name == name and (not visible or X.shown(object)) then
			table.insert(found, object)
		end
	end
	return found
end
local function label(parent, text)
	for _, object in ipairs(parent:GetDescendants()) do
		if object._class == "TextLabel" and object.Text == text and X.shown(object) then
			return object
		end
	end
end

local published = {
	running = true,
	raid = { island = 1 },
	fishing = { caught = 3 },
	beli = 9999,
	preview = { title = "Scene", label = "Upper island", placeholder = "No model" },
	segments = { title = "Stage", current = 2, total = 5, note = "Ready" },
	playerHealth = 50,
	playerMaxHealth = 100,
	lists = {
		{ id = "inventory", title = "Inventory", icon = "bag", lines = { { label = "Twig", value = 2, icon = "sprout" }, {}, "Loose stone" } },
		false,
		{ title = "Activity", lines = { "Last cycle" }, footer = "Updated now" },
	},
	progress = { {}, false, { label = "Next level", value = 4, max = 5 } },
	materials = {
		{ title = "Crafting stock", icon = "layers", bars = { { label = "Ore", value = 25, max = 100 } } },
		{ title = "Other stock", bars = { { label = "Timber", value = 10 } } },
	},
	stats = {
		{ id = "unselected", label = "Unselected", value = 7, icon = 123 },
		{ id = "coins", label = "Coins", value = 100, icon = "coins", track = true },
		{ id = "rank", label = "Rank", value = "A", icon = {} },
		{ id = "fifths", label = "Fifths", value = 5 },
		{ id = "sixth", label = "Sixth", value = 6 },
	},
	hudStats = { "sixth", "coins", "rank", "fifths", "unselected" },
}
local function tick(now)
	testClock = now
	dashboard.Refresh()
end
dashboard:Set(published)
dashboard:SetEnabled(true)
dashboard:SetFeed(true)
tick(0)
local lists = find(board, "ListCard", true)
assert(#lists == 2 and label(lists[1], "Inventory") and label(lists[2], "Activity"), "independent list cards")
assert(#find(lists[1], "Icon", true) == 2 and #find(lists[2], "Icon", true) == 0, "list and row icons")
assert(label(lists[1], "Loose stone") and label(lists[1], "Twig") and label(lists[2], "Updated now"), "list contents")
local materials = find(board, "MaterialCard", true)
assert(#materials == 2 and label(materials[1], "25 / 100") and label(materials[2], "10"), "material bars")
assert(label(board, "Health") and #find(board, "HealthCard", true) == 1, "flat player health")
assert(label(board, "Next level") and label(board, "80%"), "regular progress")
assert(label(board, "Scene") and label(board, "Upper island") and label(board, "No model"), "generic preview")
assert(find(board, "PreviewStage", true)[1].Size.Y.Offset == 28, "empty preview was not compact")
assert(dashboard.snapshot.segments.current == 2, "island feed lost the stage")
assert(dashboard.snapshot.hud[1].label == "Sixth" and dashboard.snapshot.hud[2].label == "Coins", "stat order")
assert(dashboard.snapshot.hud[3].label == "Rank" and not dashboard.snapshot.hud[5], "explicit stat selection")
local stats = find(board, "StatTile", true)
assert(
	stats[1]:FindFirstChildOfClass("UIStroke").BorderStrokePosition == Enum.BorderStrokePosition.Inner,
	"stat tile outline would be clipped on the top row"
)
assert(find(stats[1], "Icon", true)[1].Image == "rbxassetid://123", "numeric stat icon")
assert(find(stats[2], "Icon", true)[1].Image == X.iconId("coins"), "named stat icon")
assert(not label(board, "Beli") and not label(board, "Raid island") and not label(board, "Fishing catch"), "host shortcuts leaked")

local grip = find(board, "DashboardResizeGrip", true)[1]
assert(grip and grip.Position.X.Scale == 1 and grip.Position.Y.Scale == 1, "bottom-right resize grip missing")
local pointer = { UserInputType = Enum.UserInputType.MouseButton1, Position = Vector3.zero }
local originalWidth, originalHeight = board.Size.X.Offset, board.Size.Y.Offset
local at = board.Position
local function drag(x, y)
	grip.InputBegan:Fire(pointer)
	X.Input.InputChanged:Fire({ UserInputType = Enum.UserInputType.MouseMovement, Position = Vector3.new(x, y, 0) })
	X.Input.InputEnded:Fire(pointer)
end
drag(125, 85)
assert(board.Size.X.Offset == originalWidth + 125 and board.Size.Y.Offset == originalHeight, "board grew past its cards")
assert(board.Position == at and dashboard:GetLayout().size.width == originalWidth + 125, "drag moved dashboard or did not record size")
drag(0, -40)
local shorter = board.Size.Y.Offset
assert(shorter < originalHeight, "drag did not shorten the board")
tick(0)
assert(board.Size.X.Offset == originalWidth + 125 and board.Size.Y.Offset == shorter, "live data overrode custom size")
local fold = find(board, "Collapse", true)[1]
fold.Activated:Fire()
assert(board.Size.Y.Offset == 52 and not grip.Visible, "resize grip still active when collapsed")
fold.Activated:Fire()
assert(board.Size.Y.Offset == shorter and grip.Visible, "expanding lost custom size")
drag(9000, 9000)
assert(board.Position.X.Offset + board.Size.X.Offset <= screen.X and board.Position.Y.Offset + board.Size.Y.Offset <= screen.Y, "resize extended offscreen")
dashboard:ResetSize()
assert(board.Size.X.Offset == originalWidth and board.Size.Y.Offset == originalHeight and not dashboard:GetLayout().size, "reset did not restore auto size")

local layoutChanges = 0
dashboard.onLayoutChanged = function() layoutChanges += 1 end
local catalog, readings, defaults = dashboard:GetLayoutChoices()
assert(#catalog == 10 and #readings == 5 and table.concat(defaults, ",") == "sixth,coins,rank,fifths", "editor catalog")
dashboard:SetLayout({
	order = { "list:Activity", false, "list:Activity", "list:inventory" },
	hidden = { "list:inventory", 12 },
	hud = { [2] = "missing", [3] = "coins", [4] = "coins", [5] = "rank" },
})
local saved = dashboard:GetLayout()
assert(table.concat(saved.order, ",") == "list:Activity,list:inventory" and #saved.hidden == 1, "invalid cards not sanitized")
assert(table.concat(saved.hud, ",") == "missing,coins" and layoutChanges == 1, "invalid HUD choices not sanitized")
saved.order[1] = "not changed"
published.lists[1].title = "Translated inventory"
tick(0)
assert(lists[2].LayoutOrder == 1 and not lists[1].Visible, "card order or stable ID masking")
assert(#dashboard.snapshot.hud == 1 and dashboard.snapshot.hud[1].label == "Coins", "unavailable stats should not leave gaps")
local hidden = {}
for _, card in ipairs(dashboard:GetLayoutChoices()) do table.insert(hidden, card.id) end
dashboard:SetLayout({ hidden = hidden, hud = {} }, true)
tick(0)
assert(label(board, "All cards are hidden") and #dashboard.snapshot.hud == 0, "explicit empty layout")
dashboard:SetLayout(false, true)
tick(0)
local originalHud = published.hudStats
published.hudStats = { "coins", "missing", "rank" }
tick(0)
local _, _, slots = dashboard:GetLayoutChoices()
assert(slots[1] == "coins" and slots[2] == nil and slots[3] == "rank", "editor HUD slots do not match the live HUD")
published.hudStats = originalHud
tick(0)
assert(lists[1].Visible and dashboard.snapshot.hud[1].label == "Sixth" and layoutChanges == 1, "invalid layout did not restore defaults")

published.stats[2].value = 110
published.stats[2].icon = nil
tick(2)
assert(label(board, "+10") and not label(board, "+18K/h"), "delta updates before the first full sample interval")
assert(#find(stats[2], "Icon", true) == 0, "removed icon did not clear pooled slots")
assert(#find(board, "TrendGraph") == 0 and #find(board, "Sample") == 0, "bar graphs are still drawn")
published.stats[2].value = 90
tick(5)
assert(label(board, "-10") and label(board, "-7,200/h"), "signed average per hour")
assert(D.short(5617609.74) == "5.6M" and D.short(46397.2) == "46.4K" and D.short(999999) == "1M", "large numbers were not rounded")
assert(D.short(1071.7) == "1,072" and D.short(0.25) == "0.3", "small numbers were not rounded")
assert(find(board, "DashboardHeader", true)[1].BackgroundTransparency == 1, "header covers the rounded corners")
do
	local logo = find(board, "DashboardLogo")[1]
	assert(logo.Size == UDim2.fromScale(1, 1), "dashboard logo is inset inside its tile")
	assert(logo.Parent.Size == UDim2.fromOffset(44, 44), "dashboard logo is not 44 px")
end
assert(stats[2].Size.Y.Offset == 62, "tracked tile did not stay compact")
assert(published.stats[2].delta == nil and published.stats[2].rate == nil, "host snapshot mutated")

dashboard:SetEnabled(false)
dashboard:SetFeed(false)
published.stats[2].value = 102
tick(10)
task.wait(0.3)
assert(not board.Visible and not dashboard.feed, "visibility toggles")
dashboard:SetEnabled(true)
tick(12)
assert(label(board, "+2"), "track while hidden")

-- A small fake model exercises cloning, stripping and lifecycle without Roblox.
local model = Instance.new("BasePart")
model.Name = "Example"
model.Parent = window.backLayer
model.Position, model.Size = Vector3.new(0, 0, 0), Vector3.new(2, 1, 2)
model.Archivable = false
model.DescendantAdded, model.DescendantRemoving = model.Activated, model.InputBegan
local replica
model.Clone = function()
	assert(model.Archivable, "unarchivable model was not enabled temporarily")
	replica = Instance.new("BasePart")
	replica.Position, replica.Size = model.Position, model.Size
	Instance.new("Script").Parent = replica
	return replica
end
published.preview.model = model
tick(510)
assert(replica and replica.Parent and replica.Anchored and not model.Archivable, "generic preview clone")
assert(#replica:GetChildren() == 0 and not label(board, "No model"), "preview sanitation/placeholder")
assert(find(board, "PreviewStage", true)[1].Size.Y.Offset == 130, "rendered preview did not expand")
local camera = find(board, "Camera")[1]
local fixed = camera.CFrame
testClock = 512
X.RunService.Heartbeat:Fire(0.1)
assert(camera.CFrame == fixed, "preview camera moved between frames")
dashboard.saver = true
tick(513)
assert(replica.Parent == nil and label(board, "Preview off (Performance saver)"), "saver did not hide the preview")
assert(find(board, "PreviewStage", true)[1].Size.Y.Offset == 28, "saver placeholder was not compact")
dashboard.saver = false
tick(514)
published.preview = nil
published.targetName, published.targetHealth, published.targetMaxHealth = "Flat target", 40, 100
tick(515)
assert(replica.Parent == nil and label(board, "Flat target") and label(board, "40 / 100") and not label(board, "40%"), "legacy target and preview cleanup")
assert(#find(board, "PreviewStage", true) == 0, "an empty preview stage was drawn for a target without a model")

local empty = setmetatable({}, { __index = function() error("metatable was read") end })
local item = { title = empty, icon = 0 / 0, lines = { false, 0 / 0, { value = "valid", icon = false } } }
published.stats = { false, { label = "Bad number", value = math.huge, track = true } }
published.elapsed = 1e300
published.lists = table.create(1000, item)
published.materials = { false, { title = "Mixed", bars = { 12, { value = 0 / 0, max = 2 }, {} } } }
tick(520)
assert(#find(board, "ListCard", true) == D.limits.lists and label(board, "valid"), "malformed and excess list input")
assert(label(board, "Bad number") and label(board, "No numeric data"), "malformed stat value")
local total = #board:GetDescendants()
tick(525)
assert(#board:GetDescendants() == total, "repeat renders allocated extra instances")

dashboard:Set(nil)
local knownCards = #dashboard:GetLayoutChoices()
tick(530)
task.wait(0.3)
assert(not board.Visible, "stop did not hide dashboard")
assert(#dashboard:GetLayoutChoices() == knownCards, "idle discarded last known catalog")
dashboard:SetShowIdle(true)
dashboard:SetFeed(true)
tick(531)
assert(board.Visible and not dashboard.snapshot and dashboard.State == "waiting", "idle board or stale feed")
assert(label(board, "Waiting for a session") and not label(board, "Bad number"), "idle state shows stale readings")
dashboard:Set({ idle = true, mode = "Resting", status = "Nothing running", stats = { { id = "gold", label = "Gold", value = 42, track = true } } })
tick(532)
assert(board.Visible and label(board, "Gold") and label(board, "Resting") and label(board, "Nothing running"), "idle readings were not shown")
assert(dashboard.State == "waiting" and not dashboard.snapshot, "idle readings looked live")
assert(not label(board, "No change") and not label(board, "Waiting for a session"), "idle readings were tracked")
dashboard:Set({ running = true, stats = { { id = "coins", value = 110, track = true } } })
tick(535)
-- an unchanged stat says nothing (no "No change" line), and the old run's rate is gone
assert(not label(board, "No change") and not label(board, "-7,200/h"), "new run inherited tracking history")
assert(dashboard.State == "live" and not label(board, "Waiting for a session"), "live data did not clear idle state")
screen = Vector2.new(375, 700)
tick(536)
assert(board.Position.X.Offset + board.Size.X.Offset <= screen.X, "compact board extends outside the viewport")
assert(grip.Size.X.Offset == 44, "compact resize target is too small")
window.TouchTarget = function() return 44 end
screen = Vector2.new(780, 245)
tick(537)
window.scope:Destroy()
return true
]==]

local needle = 'local source = fs.readFile("dist/ExorionDemo.luau") .. "\\nreturn Exorion, window"'
local startAt, endAt = fixture:find(needle, 1, true)
assert(startAt and endAt, "fixture loader changed")
local source = table.concat({
	"local X = {}\nlocal testClock = 0\nlocal os = { clock = function() return testClock end }",
	fs.readFile("src/00_core.luau"),
	fs.readFile("src/48_dashboard_layout.luau"),
	fs.readFile("src/49_dashboard_data.luau"),
	fs.readFile("src/50_dashboard.luau"),
	exercise,
}, "\n")
fixture = fixture:sub(1, startAt - 1)
	.. ("local source = %q"):format(source)
	.. fixture:sub(endAt + 1)
	.. [[
local ok, result = pcall(load)
if not ok or result ~= true or #warnings > 0 then
	print("FAIL dashboard: " .. tostring(result) .. " " .. table.concat(warnings, "; "))
	process.exit(1)
end
print("dashboard test passed")
process.exit(0)
]]
luau.load(fixture, { debugName = "dashboard fixture", injectGlobals = true })()
