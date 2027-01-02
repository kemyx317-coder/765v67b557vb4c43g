-- Public entry point.
--
-- local Exorion = loadstring(readfile("ExorionUI.luau"))()
-- local window = Exorion:CreateWindow({ Title = "Exorion Hub", Version = "v2.0" })
-- local tab = window:AddTab({ Title = "Tools", Icon = "wrench", Group = "Main" })
-- tab:AddSection("Demo"):AddToggle("Example", { Title = "Example", Callback = print })
-- window:Start()
--
-- Every panel gets the same Settings tab and dashboard. Optional host hooks for a
-- panel that already has its own state (see docs/hooks.md):
--   Actions, ConfigIgnore, ReadOnly, OnPauseAll, OnUnload, OnConfigApply,
--   Dashboard, TaskPriority, HostSavesSettings, InitialPreferences, LegacyConfigs, SkipAutoload,
--   OnRejoin, OnServerHop (the island asks for confirmation before calling them),
--   Request (replaces the executor's request function for the webhook)
do
	Exorion.Version = "2.29.0"
	Exorion.IntegrationVersion = 1
	-- panels check this before asking for a Hub folder, so an older cached copy keeps the old paths
	Exorion.SupportsHub = true
	Exorion.Options = {}
	Exorion.order = {}
	Exorion.Actions = {}
	Exorion.Unloaded = false
	Exorion.ReadOnly = false
	Exorion.Errors = X.errors
	Exorion.cleanups = {}

	local INSTANCE = "ExorionUI_instance"

	local function assemble(self, options)
		self.actionSource = options.Actions
		self.ConfigIgnore = options.ConfigIgnore or {}
		self.ReadOnly = options.ReadOnly == true
		self.onPauseAll = options.OnPauseAll
		self.onRejoin = options.OnRejoin
		self.onServerHop = options.OnServerHop
		if options.OnUnload then
			self:OnUnload(options.OnUnload)
		end
		if type(getgenv) == "function" then
			local env = getgenv()
			local key = INSTANCE .. (options.Folder or "ExorionPanel")
			if env[key] then
				pcall(env[key].Destroy, env[key])
			end
			-- other scripts can read this, so it can only close the panel, not reach into it
			self.envHandle = {
				Destroy = function()
					self:Destroy()
				end,
			}
			env[key] = self.envHandle
			self.envKey = key
		end
		-- logos and downloaded images go in <Hub>/assets when the panel names a Hub
		X.assetFolder = type(options.Hub) == "string"
				and options.Hub:match("^[%w _%-]+$")
				and options.Hub .. "/assets"
			or nil
		local window = X.createWindow(self, options)
		self.Window = window
		X.effects(window)
		X.sounds(window)
		X.pullouts(window)
		X.borders(self, window)
		-- the floating mobile button joins the Liquid Glass look
		window.effects.addGlass(window.restore, 14, "float")
		X.dashboard(window)
		X.island(self, window)
		X.pet(self, window)
		X.keyList(self, window)
		X.optionTools(self, window, options)
		X.commandBar(self, window)
		X.quickBar(self, window)
		self.request = options.Request
		self.Streamer = false
		window.recap = X.recap(self, window)
		if type(options.Dashboard) == "function" then
			window.dashboard:Bind(options.Dashboard)
		elseif type(options.Dashboard) == "table" then
			window.dashboard:Set(options.Dashboard)
		end
		window.configs = X.configs(self, window, options)
		window.dashboard.onLayoutChanged = window.configs.dirty
		window.onLayout = window.configs.dirty
		self.Configs = window.configs
		self.Dashboard = window.dashboard
		if options.Home ~= false then
			window.HomeTab = X.home(self, window, options)
		end
		-- the key system leaves the plan and the Discord profile of the buyer here before the panel starts
		local member = type(getgenv) == "function" and getgenv().EXORION_MEMBER
		if type(member) == "table" then
			local ok, problem = pcall(window.SetMember, window, member)
			if not ok then
				X.report("member", problem)
			end
		end

		-- Call once every tab has been added.
		function window:Start()
			if self.ready or self.scope.dead then
				return
			end
			local selected = self.selected
			local function run(name, step)
				local ok, problem = pcall(step)
				if not ok then
					X.report(name, problem)
					self:Notify({ Title = self.title, Content = name .. " failed: " .. tostring(problem) })
				end
			end
			-- first, so the Settings controls show the imported autoload choice
			run("move saved configs", self.configs.migrate)
			run("import saved configs", self.configs.importLegacy)
			if options.Settings ~= false then
				self.SettingsTab = X.settings(Exorion, self, options)
				X.shortcuts(Exorion, self)
				-- the recap and webhook tabs are off unless a script asks for them (window:AddSessionTabs)
				if self.wantSessionTabs then
					X.session(Exorion, self)
				end
				-- streamer mode was applied before the address box existed
				self:SetStreamer(Exorion.Streamer)
			end
			for _, step in ipairs({
				{ "restore preferences", self.configs.restore },
				{ "autoload", self.configs.applyStartup },
				{
					"config list",
					function()
						if self.refreshConfigs then
							self.refreshConfigs(self.configs.loaded)
						end
					end,
				},
			}) do
				run(step[1], step[2])
			end
			self.ready = true
			self.configs.ready = true
			X.guard(Exorion, self, options)
			self:SelectTab(selected or 1, true)
			self:Fit()
			local hide = Exorion.Options.AutoHide
			if hide and hide.Value then
				self:SetVisible(false)
				self:Notify({
					Title = self.title,
					Content = "Hidden. Press "
						.. (self.toggleKey and self.toggleKey.Name or "the button")
						.. " to open.",
				})
			end
		end

		window.scope:Connect(window.gui.Destroying, function()
			task.defer(function()
				Exorion:Destroy()
			end)
		end)
		return window
	end

	function Exorion:CreateWindow(options)
		assert(not self.Unloaded, "this interface was unloaded; load the library again")
		if self.Window then
			return self.Window
		end
		local ok, result = pcall(assemble, self, options or {})
		local partial = self.building
		self.building = nil
		if ok then
			return result
		end
		-- never leave half a window on the screen
		if partial then
			partial.scope:Destroy()
		end
		self.Window = nil
		if self.envKey and getgenv()[self.envKey] == self.envHandle then
			getgenv()[self.envKey] = nil
		end
		error(result, 0)
	end

	function Exorion:_optionMoved(option)
		X.optionMoved(self, option)
	end

	function Exorion:_changed()
		local window = self.Window
		if window and window.configs then
			window.configs.dirty()
		end
	end

	function Exorion:Notify(config)
		return self.Window and self.Window:Notify(config)
	end

	function Exorion:GetIcon(name)
		return X.iconId(name)
	end

	function Exorion:GetDiscordLink()
		return "https://discord.gg/cnVgGqusgX"
	end

	-- Custom host content follows the same presets, pickers and imported themes.
	function Exorion:GetPalette()
		return table.clone(X.colors)
	end

	-- paints one property of a host object from a theme slot, now and after every change
	function Exorion:BindTheme(object, property, slot)
		assert(X.colors[slot], "unknown theme slot: " .. tostring(slot))
		return X.bind(object, property, slot)
	end

	function Exorion:OnThemeChanged(callback)
		assert(type(callback) == "function", "theme listener must be a function")
		local disconnect = X.paint(function()
			X.call("host theme", callback, self:GetPalette())
		end)
		self:OnUnload(disconnect)
		return disconnect
	end

	function Exorion:OnUnload(callback)
		table.insert(self.cleanups, callback)
	end

	-- switches every action off
	function Exorion:PauseAll()
		for id in pairs(self.Actions) do
			local option = self.Options[id]
			if option and option.Value == true then
				option:SetValue(false)
			end
		end
		X.call("pause all", self.onPauseAll)
	end

	function Exorion:Destroy()
		if self.Unloaded then
			return
		end
		local window = self.Window
		if window and window.configs then
			window.configs.flush()
		end
		self.Unloaded = true
		for index = #self.cleanups, 1, -1 do
			X.call("unload", self.cleanups[index])
		end
		if window then
			window:Destroy()
		end
		if self.envKey and getgenv()[self.envKey] == self.envHandle then
			getgenv()[self.envKey] = nil
		end
		table.clear(self.Options)
		table.clear(self.order)
		table.clear(self.Actions)
		X.instant = false
		self.Window = nil
	end
end
