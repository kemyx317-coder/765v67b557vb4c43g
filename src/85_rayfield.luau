-- Rayfield-style API on top of Exorion. Purely additive: a script written for Rayfield
--   local Window = Exorion:CreateWindow({ Name = "Hub" })
--   local Tab = Window:CreateTab("Main", "home")
--   Tab:CreateToggle({ Name = "Farm", CurrentValue = false, Flag = "Farm", Callback = function(v) end })
-- draws with Exorion's own look, Settings tab and dashboard. A window created with
-- `Title` (the native options) behaves exactly as before; only options that use `Name`
-- without `Title` take the Rayfield path. See v2\README.md, "Rayfield-style API".
do
	local Tab = X.Tab
	local NativeCreateWindow = Exorion.CreateWindow
	local FLAG_PREFIX = "rf_"
	local IDLE_SECONDS = 1.0

	Exorion.Flags = Exorion.Flags or {}

	local function keyName(value)
		if typeof(value) == "EnumItem" then
			return value.Name
		end
		if type(value) == "string" and value ~= "" then
			return value
		end
		return nil
	end

	local function keyCode(value)
		local name = keyName(value)
		if name and Enum.KeyCode[name] then
			return Enum.KeyCode[name]
		end
		return nil
	end

	local function decimals(step)
		if type(step) ~= "number" or step <= 0 then
			return 0
		end
		local text = string.format("%.6f", step):gsub("0+$", "")
		local fraction = text:match("%.(%d*)$")
		return fraction and #fraction or 0
	end

	-- every element needs a unique, saved id; a Rayfield flag becomes rf_<flag>
	local function nextId(window, flag)
		window.rfCount = (window.rfCount or 0) + 1
		local base = FLAG_PREFIX .. (flag and tostring(flag) or ("auto" .. window.rfCount))
		local id, index = base, 1
		while Exorion.Options[id] ~= nil do
			index += 1
			id = base .. "_" .. index
		end
		return id
	end

	local function register(window, flag, element)
		window.rfLast = os.clock()
		if flag ~= nil then
			Exorion.Flags[flag] = element
		end
		return element
	end

	local function call(callback, ...)
		if type(callback) == "function" then
			local ok, problem = pcall(callback, ...)
			if not ok then
				X.report("rayfield callback", problem)
			end
		end
	end

	-- elements without a CreateSection call go into one card named after the tab
	function Tab:_rfSection()
		if not self.rfSection then
			self:CreateSection(self.title)
		end
		return self.rfSection
	end

	function Tab:CreateSection(name)
		name = tostring(name or self.title)
		self.rfTitles = self.rfTitles or {}
		local title, index = name, 1
		while self.rfTitles[title] do
			index += 1
			title = name .. " " .. index
		end
		self.rfTitles[title] = true
		local section = self:AddSection({ Title = title })
		self.rfSection = section
		self.window.rfLast = os.clock()
		local handle = { Type = "Section", Section = section }
		function handle:Set(newName)
			-- Exorion cards keep their header; only the saved layout key changes
			section.title = tostring(newName)
		end
		return handle
	end

	function Tab:CreateDivider()
		local frame = self:_rfSection():AddDivider()
		self.window.rfLast = os.clock()
		local handle = { Type = "Divider" }
		function handle:Set(visible)
			frame.Visible = visible ~= false
		end
		return handle
	end

	function Tab:CreateLabel(text, _icon, color, ignoreTheme)
		local paragraph = self:_rfSection():AddParagraph({ Title = tostring(text or ""), Content = "" })
		self.window.rfLast = os.clock()
		local handle = { Type = "Label", Paragraph = paragraph }
		function handle:Set(newText, _newIcon, newColor, newIgnoreTheme)
			paragraph:SetTitle(tostring(newText or ""))
			handle.Color = newColor
			handle.IgnoreTheme = newIgnoreTheme
		end
		handle.Color, handle.IgnoreTheme = color, ignoreTheme
		return handle
	end

	function Tab:CreateParagraph(config)
		config = config or {}
		local paragraph = self:_rfSection():AddParagraph({ Title = config.Title, Content = config.Content })
		self.window.rfLast = os.clock()
		local handle = { Type = "Paragraph", Paragraph = paragraph }
		function handle:Set(new)
			new = new or {}
			if new.Title ~= nil then
				paragraph:SetTitle(tostring(new.Title))
			end
			if new.Content ~= nil then
				paragraph:SetValue(new.Content)
			end
		end
		return handle
	end

	function Tab:CreateButton(config)
		local window = self.window
		local button = self:_rfSection():AddButton({
			Title = config.Name or "Button",
			Callback = config.Callback,
		})
		local handle = { Type = "Button", Button = button }
		function handle:Set(text)
			button:SetTitle(tostring(text))
		end
		return register(window, nil, handle)
	end

	function Tab:CreateToggle(config)
		local window = self.window
		local element = { Type = "Toggle", Flag = config.Flag, CurrentValue = config.CurrentValue == true }
		local option = self:_rfSection():AddToggle(nextId(window, config.Flag), {
			Title = config.Name or "Toggle",
			Default = element.CurrentValue,
			Action = config.Action,
			Callback = function(value)
				element.CurrentValue = value
				call(config.Callback, value)
			end,
		})
		element.Option = option
		function element:Set(value)
			option:SetValue(value == true)
		end
		return register(window, config.Flag, element)
	end

	function Tab:CreateColorPicker(config)
		local window = self.window
		local element = { Type = "ColorPicker", Flag = config.Flag, CurrentValue = config.Color }
		local option = self:_rfSection():AddColorpicker(nextId(window, config.Flag), {
			Title = config.Name or "Color",
			Default = config.Color or Color3.new(1, 1, 1),
			Callback = function(value)
				element.CurrentValue = value
				call(config.Callback, value)
			end,
		})
		element.Option = option
		function element:Set(color)
			option:SetValue(color)
		end
		return register(window, config.Flag, element)
	end

	function Tab:CreateSlider(config)
		local window = self.window
		local range = config.Range or { 0, 100 }
		local low, high = range[1] or 0, range[2] or 100
		local step = config.Increment
		local digits = decimals(step)
		local element = { Type = "Slider", Flag = config.Flag, CurrentValue = config.CurrentValue or low }
		local option
		-- Exorion sliders round to decimals, so snap to the Rayfield increment here
		local function snap(value)
			if type(step) ~= "number" or step <= 0 then
				return value
			end
			local snapped = low + math.floor((value - low) / step + 0.5) * step
			return tonumber(string.format("%." .. digits .. "f", math.clamp(snapped, low, high))) or value
		end
		option = self:_rfSection():AddSlider(nextId(window, config.Flag), {
			Title = config.Name or "Slider",
			Min = low,
			Max = high,
			Default = snap(element.CurrentValue),
			Rounding = digits,
			Suffix = config.Suffix and (" " .. config.Suffix) or "",
			Callback = function(value)
				local snapped = snap(value)
				if option and snapped ~= value then
					option:SetValue(snapped)
					return
				end
				element.CurrentValue = value
				call(config.Callback, value)
			end,
		})
		element.Option = option
		function element:Set(value)
			option:SetValue(snap(value))
		end
		return register(window, config.Flag, element)
	end

	function Tab:CreateInput(config)
		local window = self.window
		local element = { Type = "Input", Flag = config.Flag, CurrentValue = config.CurrentValue or "" }
		local option
		option = self:_rfSection():AddInput(nextId(window, config.Flag), {
			Title = config.Name or "Input",
			Default = element.CurrentValue,
			Placeholder = config.PlaceholderText or "",
			Callback = function(text)
				element.CurrentValue = text
				call(config.Callback, text)
				if config.RemoveTextAfterFocusLost and option and text ~= "" then
					option:SetValue("", true)
					element.CurrentValue = ""
				end
			end,
		})
		element.Option = option
		function element:Set(text)
			option:SetValue(tostring(text or ""))
		end
		return register(window, config.Flag, element)
	end

	function Tab:CreateDropdown(config)
		local window = self.window
		local multi = config.MultipleOptions == true
		local options = config.Options or {}
		local element = { Type = "Dropdown", Flag = config.Flag, CurrentOption = {} }
		local option
		-- Rayfield always hands the callback an array of the chosen names
		local function chosen(value)
			local list = {}
			if multi then
				for _, name in ipairs(option and option.Values or options) do
					if type(value) == "table" and value[name] then
						table.insert(list, name)
					end
				end
			elseif value ~= nil then
				list[1] = value
			end
			return list
		end
		local default = config.CurrentOption
		if type(default) == "string" then
			default = { default }
		end
		option = self:_rfSection():AddDropdown(nextId(window, config.Flag), {
			Title = config.Name or "Dropdown",
			Values = options,
			Multi = multi,
			Default = multi and (default or {}) or (default and default[1]),
			Callback = function(value)
				element.CurrentOption = chosen(value)
				call(config.Callback, element.CurrentOption)
			end,
		})
		element.Option = option
		element.CurrentOption = chosen(option.Value)
		function element:Set(selected)
			if type(selected) == "string" then
				selected = { selected }
			end
			selected = selected or {}
			option:SetValue(multi and selected or selected[1])
		end
		function element:Refresh(newOptions)
			option:SetValues(newOptions or {})
			element.CurrentOption = chosen(option.Value)
		end
		return register(window, config.Flag, element)
	end

	function Tab:CreateKeybind(config)
		local window = self.window
		local hold = config.HoldToInteract == true
		local element = {
			Type = "Keybind",
			Flag = config.Flag,
			CurrentKeybind = keyName(config.CurrentKeybind) or "None",
		}
		local option = self:_rfSection():AddKeybind(nextId(window, config.Flag), {
			Title = config.Name or "Keybind",
			Default = element.CurrentKeybind,
			Pressed = function()
				if hold then
					call(config.Callback, true)
				else
					call(config.Callback, element.CurrentKeybind)
				end
			end,
		})
		option:OnChanged(function(value)
			element.CurrentKeybind = value
		end)
		if hold then
			window.scope:Connect(X.Input.InputEnded, function(input)
				if input.KeyCode.Name == element.CurrentKeybind then
					call(config.Callback, false)
				end
			end)
		end
		element.Option = option
		function element:Set(key)
			option:SetValue(keyName(key) or "None")
		end
		return register(window, config.Flag, element)
	end

	-- ---- window ----
	local function translate(options)
		local saving = type(options.ConfigurationSaving) == "table" and options.ConfigurationSaving or {}
		local folder = saving.FolderName or saving.FileName or options.Name
		return {
			Title = tostring(options.Name),
			Version = options.Version or options.LoadingSubtitle or "",
			Folder = (tostring(folder):gsub("[^%w _%-]", "")),
			ToggleKey = keyCode(options.ToggleUIKeybind) or keyCode(options.ToggleKey),
			SkipAutoload = saving.Enabled == false or nil,
			-- native options a Rayfield-style script may add on top
			OnUnload = options.OnUnload,
			Storage = options.Storage,
			Parent = options.Parent,
			Request = options.Request,
			Home = options.Home,
			DiscordBanner = options.DiscordBanner,
			-- one shared folder for every panel (see docs/saving.md)
			Hub = options.Hub,
			MigrateFrom = options.MigrateFrom,
			ConfigId = options.ConfigId,
		}
	end

	-- Rayfield scripts never call Start(): it runs on LoadConfiguration(), or once the
	-- script has stopped adding things for a moment.
	local function autoStart(window)
		window.rfLast = os.clock()
		task.spawn(function()
			while not window.ready and not window.scope.dead do
				if os.clock() - window.rfLast >= IDLE_SECONDS then
					window:Start()
					return
				end
				task.wait(0.25)
			end
		end)
	end

	function Exorion:CreateWindow(options)
		options = options or {}
		if options.Name == nil or options.Title ~= nil then
			return NativeCreateWindow(self, options)
		end
		if options.KeySystem == true then
			warn("[Exorion] KeySystem is not supported by the Rayfield-style API and was ignored")
		end
		local existing = self.Window
		local window = NativeCreateWindow(self, translate(options))
		if existing then
			return window
		end
		function window:CreateTab(name, icon)
			self.rfLast = os.clock()
			return self:AddTab({
				Title = tostring(name or "Tab"),
				Icon = type(icon) == "string" and icon or nil,
				Group = "Main",
			})
		end
		autoStart(window)
		return window
	end

	function Exorion:LoadConfiguration()
		local window = self.Window
		if window then
			window:Start()
		end
	end

	function Exorion:SetVisibility(visible)
		if self.Window then
			self.Window:SetVisible(visible == true)
		end
	end

	function Exorion:IsVisible()
		return self.Window ~= nil and self.Window.visible == true
	end
end
