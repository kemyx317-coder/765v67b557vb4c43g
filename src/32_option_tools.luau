-- What every control can do besides its own job: know its default, show that it was changed, go back
-- to the default, and hide while another control makes it useless.
do
	local Section = X.Section

	local function copied(value)
		return type(value) == "table" and table.clone(value) or value
	end
	-- plain values, colours, and the flat sets and pairs that dropdowns and range sliders use
	function X.same(a, b)
		if type(a) == "number" and type(b) == "number" then
			return math.abs(a - b) < 1e-6
		end
		if type(a) ~= "table" or type(b) ~= "table" then
			return a == b
		end
		for key, value in pairs(a) do
			if b[key] ~= value then
				return false
			end
		end
		for key in pairs(b) do
			if a[key] == nil then
				return false
			end
		end
		return true
	end

	-- the card a control is in, also from a small tab or a gear popout
	local function cardOf(option)
		return option.Section.Card or option.Section.Root
	end

	local function track(option)
		local library = option.Section.window.library
		option.Default, option.HasDefault = copied(option.Value), true
		function option:IsChanged()
			return not X.same(self.Value, self.Default)
		end
		function option:Reset()
			return self:SetValue(copied(self.Default))
		end
		library:_optionMoved(option)
		return option
	end
	for _, name in ipairs({
		"AddToggle",
		"AddSlider",
		"AddDropdown",
		"AddInput",
		"AddKeybind",
		"AddColorpicker",
		"AddRangeSlider",
	}) do
		local make = Section[name]
		Section[name] = function(self, id, config)
			return track(make(self, id, config))
		end
	end

	-- Settings a user made themselves: not running features, not the interface's own, and not the ones a
	-- host keeps in its own file (their "default" would only be the last saved value).
	function X.isSetting(option)
		local window = option.Section.window
		return option.HasDefault == true
			and option.Save
			and not option.Action
			and not option.Interface
			and not option.Local
			and not window.hostSaves
	end
	function X.isChanged(option)
		return X.isSetting(option) and option:IsChanged()
	end

	-- the label that carries the setting's name
	local function titleOf(option)
		for _, object in ipairs(option.Frame:GetDescendants()) do
			if object:IsA("TextLabel") and object.Text == option.Title then
				return object
			end
		end
		return nil
	end

	-- a small dot right behind the name of a changed setting
	local function mark(option)
		local window = option.Section.window
		local on = window.markChanged ~= false and X.isChanged(option)
		local dot = option.changedDot
		if on and dot == nil then
			local title = titleOf(option)
			if not title then
				option.changedDot = false
				return
			end
			dot = X.round(
				X.make("Frame", {
					Name = "ChangedDot",
					AnchorPoint = Vector2.new(0, 0.5),
					Size = UDim2.fromOffset(4, 4),
					Theme = { BackgroundColor3 = "Accent" },
				}, title),
				2
			)
			option.changedDot = dot
			-- follows the name when the font or the interface scale changes
			local function place()
				local wide = title.TextBounds and title.TextBounds.X or 0
				dot.Position = UDim2.new(0, math.ceil(wide / window.scale) + 6, 0.5, 0)
			end
			window.scope:Connect(title:GetPropertyChangedSignal("TextBounds"), place)
			place()
		end
		if dot then
			dot.Visible = on
		end
	end

	-- ---- hide a control while another one makes it useless ----
	-- condition: "Fly" (that switch is on), { Mode = "Walk" }, { Mode = { "Walk", "Glide" }, Fly = true }
	-- (all of them must hold), or a function that returns true or false
	local function holds(library, condition)
		if type(condition) == "function" then
			local ok, result = pcall(condition)
			return not ok or result == true
		end
		for id, wanted in pairs(condition) do
			local option = library.Options[id]
			if option then
				local value, met = option.Value, false
				for _, choice in ipairs(type(wanted) == "table" and wanted or { wanted }) do
					if type(value) == "table" then
						met = met or value[choice] == true
					else
						met = met or value == choice
					end
				end
				if not met then
					return false
				end
			end
		end
		return true
	end
	local function show(library, rule)
		local window = library.Window
		local visible = window == nil or window.hideUnused == false or holds(library, rule.condition)
		for _, target in ipairs(rule.targets) do
			local handle = type(target) == "table" and target or library.Options[target]
			local frame = handle and (handle.Frame or handle.Root)
			if frame and frame.Visible ~= visible then
				frame.Visible = visible
			end
			if handle and handle.tab then
				handle.hiddenByRule = not visible -- a whole card
			end
		end
	end
	function X.optionTools(library, window, options)
		window.hostSaves = options.HostSavesSettings == true
		library.showRules = {}

		-- targets: a control id, a handle an Add call returned, a section (the whole card), or a list of them
		function X.showWhen(targets, condition)
			local list = targets
			if type(targets) ~= "table" or targets.Frame or targets.Root then
				list = { targets }
			end
			if type(condition) == "string" then
				condition = { [condition] = true }
			end
			assert(type(condition) == "table" or type(condition) == "function", "ShowWhen needs a condition")
			local rule = { targets = list, condition = condition }
			table.insert(library.showRules, rule)
			show(library, rule)
		end
		function library:ShowWhen(targets, condition)
			X.showWhen(targets, condition)
		end
		-- a search result jumps to its control even while it is hidden
		function window:RefreshShown()
			for _, rule in ipairs(library.showRules) do
				show(library, rule)
			end
		end
		function window:RefreshMarks()
			for _, id in ipairs(library.order) do
				mark(library.Options[id])
			end
		end

		-- ---- reset, with a way back ----
		-- message, then a function that puts things back
		function window:OfferUndo(message, undo)
			return self:Notify({
				Title = self.title,
				Content = message,
				Duration = 10,
				Action = { Title = "Undo", Callback = undo },
			})
		end
		-- keep: the options to reset; returns how many changed
		local function reset(list, message)
			local before = {}
			for _, option in ipairs(list) do
				table.insert(before, { option = option, value = copied(option.Value) })
				option:Reset()
			end
			window:OfferUndo(message, function()
				for _, entry in ipairs(before) do
					if library.Options[entry.option.Id] == entry.option then
						entry.option:SetValue(entry.value)
					end
				end
			end)
		end
		local function changedIn(card)
			local list = {}
			for _, id in ipairs(library.order) do
				local option = library.Options[id]
				if (card == nil or cardOf(option) == card) and X.isChanged(option) then
					table.insert(list, option)
				end
			end
			return list
		end
		function window:ChangedSettings()
			return changedIn(nil)
		end
		function window:ResetSettings()
			local list = changedIn(nil)
			if #list > 0 then
				reset(list, #list == 1 and "1 setting reset." or #list .. " settings reset.")
			end
			return #list
		end

		local function wording(value)
			if type(value) == "boolean" then
				return value and "on" or "off"
			elseif type(value) == "number" then
				return tostring(value)
			elseif type(value) == "string" and value ~= "" and #value <= 18 then
				return value
			end
			return "default"
		end
		local menu, choice, picked
		local function offer(anchor, text, action)
			if not menu then
				menu = X.popupFrame(window, 190, 32)
				menu.Name = "ResetMenu"
				choice = X.make("TextButton", {
					Name = "Reset",
					BackgroundTransparency = 1,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Size = UDim2.fromScale(1, 1),
					Weight = Enum.FontWeight.Medium,
					Theme = { TextColor3 = "Text" },
				}, menu)
				window.scope:Connect(choice.Activated, function()
					window:ClosePopup(menu)
					X.playSound(window, "click")
					picked()
				end)
			end
			choice.Text, picked = text, action
			window:OpenPopup(anchor, menu, { width = 190 })
		end
		local function inside(object, point)
			local at, size = object.AbsolutePosition, object.AbsoluteSize
			return point.X >= at.X and point.X < at.X + size.X and point.Y >= at.Y and point.Y < at.Y + size.Y
		end
		-- right click, or a long press on a phone: a control offers its default, a card header all of them
		function window:ResetMenuAt(point)
			if not self.root.Visible or self.modal or not inside(self.root, point) then
				return false
			end
			for _, id in ipairs(library.order) do
				local option = library.Options[id]
				local popout = option.Section.popout == true
				-- a popup covers the cards below it
				if
					X.isChanged(option)
					and (popout or #self.popups == 0)
					and X.shown(option.Frame)
					and inside(option.Frame, point)
				then
					offer(option.Frame, "Reset to " .. wording(option.Default), function()
						reset({ option }, option.Title .. " reset.")
					end)
					return true
				end
			end
			for _, section in ipairs(#self.popups == 0 and self.sections or {}) do
				local header = section.Root:FindFirstChild("Header")
				if header and X.shown(header) and inside(header, point) then
					local list = changedIn(section.Root)
					if #list > 0 then
						offer(header, ("Reset card (%d changed)"):format(#list), function()
							reset(list, section.title .. " reset.")
						end)
					end
					return #list > 0
				end
			end
			return false
		end
		window.scope:Connect(X.Input.InputBegan, function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton2 then
				window:ResetMenuAt(input.Position)
			end
		end)
		if X.Input.TouchLongPress then
			window.scope:Connect(X.Input.TouchLongPress, function(points, state)
				if state == Enum.UserInputState.Begin and points[1] then
					window:ResetMenuAt(points[1])
				end
			end)
		end
	end

	-- runs after every value change, silent ones too
	function X.optionMoved(library, option)
		if option.HasDefault then
			mark(option)
		end
		for _, rule in ipairs(library.showRules or {}) do
			if type(rule.condition) == "function" or rule.condition[option.Id] ~= nil then
				show(library, rule)
			end
		end
	end
end
