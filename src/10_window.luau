-- Window shell: sidebar with tab groups, header with search, two card columns, popups,
-- tooltips, dialogs and notifications.
do
	local Window = {}
	Window.__index = Window

	local RAISE = 12
	local SIDEBAR, HEADER = 196, 52

	function X.createWindow(library, options)
		local self = setmetatable({
			library = library,
			options = options,
			scope = X.scope(),
			tabs = {},
			groups = {},
			sections = {},
			popups = {},
			searchable = {},
			title = options.Title or "Exorion Hub",
			version = options.Version or options.SubTitle or "",
			toggleKey = options.ToggleKey or options.MinimizeKey or Enum.KeyCode.RightAlt,
			scale = 1,
			userScale = 1,
			autoScale = options.AutoScale ~= false,
			visible = true,
			draggableCards = true,
			sidebarCollapsed = false,
			baseSize = Vector2.new(840, 520),
		}, Window)
		if options.Size then
			self.baseSize = Vector2.new(options.Size.X.Offset, options.Size.Y.Offset)
		end
		library.building = self -- lets a failed start clean up after itself
		local scope = self.scope

		local parent = options.Parent
			or (type(gethui) == "function" and gethui())
			or X.player:WaitForChild("PlayerGui")
		local gui = X.make("ScreenGui", {
			Name = "ExorionUI",
			ResetOnSpawn = false,
			ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
			DisplayOrder = 100,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		}, parent)
		self.gui = gui
		self.touchLayouts = {}
		scope:Add(gui)

		-- The main gui stays inside the safe area. Screen-wide shading has nothing
		-- to press, so it lives in its own gui that also covers the top bar.
		local backdrop = X.make("ScreenGui", {
			Name = "ExorionBackdrop",
			ResetOnSpawn = false,
			ScreenInsets = Enum.ScreenInsets.None,
			ClipToDeviceSafeArea = false,
			SafeAreaCompatibility = Enum.SafeAreaCompatibility.None,
			DisplayOrder = 99,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		}, parent)
		self.backdrop = backdrop
		scope:Add(backdrop)

		local function layer(name, z)
			return X.make("Frame", {
				Name = name,
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				ZIndex = z,
			}, gui)
		end
		self.backLayer = layer("Back", 1)
		local root = X.make("Frame", {
			Name = "Window",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(self.baseSize.X, self.baseSize.Y),
			ZIndex = 5,
		}, gui)
		self.root = root
		self.Root = root
		self.popupLayer = layer("Popups", 50)
		self.modalLayer = layer("Modals", 70)
		self.noticeLayer = layer("Notices", 80)
		self.tipLayer = layer("Tips", 90)
		self.cursorLayer = layer("Cursor", 100)
		self.uiScale = X.make("UIScale", {}, root)

		local glow = X.make("ImageLabel", {
			Name = "Glow",
			Image = "rbxassetid://8992230677",
			ScaleType = Enum.ScaleType.Slice,
			SliceCenter = Rect.new(99, 99, 99, 99),
			Size = UDim2.new(1, 90, 1, 90),
			Position = UDim2.fromOffset(-45, -45),
			ImageTransparency = 0.45,
			ZIndex = 0,
		}, root)
		self.glow = glow
		self.windowGlow = false
		scope:Add(X.paint(function()
			glow.ImageColor3 = self.windowGlow and X.colors.Accent or Color3.new(0, 0, 0)
		end))

		local surface = X.round(
			X.make("Frame", {
				Name = "Surface",
				Size = UDim2.fromScale(1, 1),
				ClipsDescendants = true,
				Active = true,
				Theme = { BackgroundColor3 = "Background" },
			}, root),
			12
		)
		self.surface = surface
		local surfaceEdge = X.stroke(surface, "Outline", 0.25)
		surfaceEdge.BorderStrokePosition = Enum.BorderStrokePosition.Inner
		self.surfaceEdge = surfaceEdge
		self.decor = X.make("Frame", {
			Name = "Decor",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 0,
		}, surface)

		-- ---- sidebar ----
		-- it stands a little proud of the window, above and below
		local sidebar = X.round(
			X.make("Frame", {
				Name = "Sidebar",
				Position = UDim2.fromOffset(0, -RAISE),
				Size = UDim2.new(0, SIDEBAR, 1, RAISE * 2),
				Active = true,
				ZIndex = 6,
				Theme = { BackgroundColor3 = "Panel" },
			}, root),
			16
		)
		self.sidebarEdge = X.stroke(sidebar, "Outline", 0.2)
		self.sidebar = sidebar
		local brand = X.make("TextButton", {
			Name = "Brand",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 54),
		}, sidebar)
		-- the logo stands on its own, no tile behind it
		local badge = X.make("Frame", {
			Name = "Logo",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(40, 40),
			Position = UDim2.fromOffset(10, 7),
		}, brand)
		self.brandImage = X.make("ImageLabel", {
			Size = UDim2.fromScale(1, 1),
			ScaleType = Enum.ScaleType.Fit,
		}, badge)
		local letter = X.make("TextLabel", {
			Text = self.title:sub(1, 1):upper(),
			TextSize = 17,
			Weight = Enum.FontWeight.SemiBold,
			Size = UDim2.fromScale(1, 1),
			Theme = { TextColor3 = "Accent" },
		}, badge)
		local logoViews = {}
		local function paintLogo(view)
			local image = (view.image == self.brandImage and self.brandOverride) or self.logo
			view.image.Image = image or ""
			view.image.Visible = image ~= nil
			view.fallback.Visible = not image
		end
		function self:BindLogo(image, fallback)
			local view = { image = image, fallback = fallback }
			table.insert(logoViews, view)
			paintLogo(view)
		end
		function self:SetIcon(source)
			self.brandOverride = source
			paintLogo(logoViews[1])
		end
		self:BindLogo(self.brandImage, letter)
		local function paintLogos()
			self.logo = options.Logo or (X.logo and X.logo.asset(X.logoTheme)) or nil
			for _, view in ipairs(logoViews) do
				paintLogo(view)
			end
		end
		scope:Add(X.paint(paintLogos))
		-- a theme's logo that had to be downloaded
		X.logo.changed = function()
			if not scope.dead then
				paintLogos()
			end
		end
		self.brandText = X.make("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(58, 10),
			Size = UDim2.new(1, -64, 0, 34),
		}, brand)
		X.make("TextLabel", {
			Text = self.title,
			TextSize = 15,
			Weight = Enum.FontWeight.SemiBold,
			Display = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Size = UDim2.new(1, 0, 0, 18),
			Theme = { TextColor3 = "Text" },
		}, self.brandText)
		X.make("TextLabel", {
			Text = self.version,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(0, 18),
			Size = UDim2.new(1, 0, 0, 15),
			Theme = { TextColor3 = "DimText" },
		}, self.brandText)

		-- a hairline between the name and the groups, inset like the one above the profile
		X.make("Frame", {
			Name = "BrandLine",
			Size = UDim2.new(1, -24, 0, 1),
			Position = UDim2.fromOffset(12, 54),
			Theme = { BackgroundColor3 = "Outline" },
		}, sidebar)
		local tabList = X.make("ScrollingFrame", {
			Name = "Tabs",
			Position = UDim2.fromOffset(8, 58),
			Size = UDim2.new(1, -12, 1, -126),
			CanvasSize = UDim2.fromOffset(0, 0),
			ScrollBarImageTransparency = 0.5,
			Theme = { ScrollBarImageColor3 = "Outline" },
		}, sidebar)
		self.tabList = tabList
		local tabLayout = X.list(tabList, 2)
		scope:Connect(tabLayout:GetPropertyChangedSignal("AbsoluteContentSize"), function()
			tabList.CanvasSize = UDim2.fromOffset(0, tabLayout.AbsoluteContentSize.Y / self.scale + 6)
		end)
		-- one accent bar for the selected tab: it glides from tab to tab, and follows the list
		-- while groups fold or it scrolls (it sits beside the list, which would lay it out as a row)
		self.tabIndicator = X.round(
			X.make("Frame", {
				Name = "TabIndicator",
				Visible = false,
				Size = UDim2.fromOffset(3, 18),
				ZIndex = 2,
				Theme = { BackgroundColor3 = "Accent" },
			}, sidebar),
			2
		)
		scope:Connect(X.RunService.Heartbeat, function()
			if self.root.Visible then
				self:_placeIndicator(false)
			end
		end)
		X.make("Frame", {
			Size = UDim2.new(1, -24, 0, 1),
			Position = UDim2.new(0, 12, 1, -62),
			Theme = { BackgroundColor3 = "Outline" },
		}, sidebar)

		local footer = options.Footer or {}
		local profile = X.make("TextButton", {
			Name = "Profile",
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 0, 1, -58),
			Size = UDim2.new(1, 0, 0, 54),
		}, sidebar)
		local face = X.round(
			X.make("ImageLabel", {
				BackgroundTransparency = 0,
				Size = UDim2.fromOffset(32, 32),
				Position = UDim2.fromOffset(14, 11),
				Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(X.player.UserId) .. "&w=150&h=150",
				Theme = { BackgroundColor3 = "Element" },
			}, profile),
			16
		)
		self.face = face
		local name = X.player.Name
		self.maskedName = name:sub(1, 2) .. string.rep("*", math.max(3, #name - 2))
		self.profileText = X.make("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(54, 10),
			Size = UDim2.new(1, -60, 0, 34),
		}, profile)
		local who = X.make("TextLabel", {
			Text = footer.Name or self.maskedName,
			Weight = Enum.FontWeight.Medium,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Size = UDim2.new(1, 0, 0, 17),
			Theme = { TextColor3 = "Text" },
		}, self.profileText)
		self.realName = self.maskedName
		self.identity = {}
		self:TrackIdentity(who, face)
		local detail = X.make("TextLabel", {
			RichText = true,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(0, 17),
			Size = UDim2.new(1, 0, 0, 16),
			Theme = { TextColor3 = "DimText" },
		}, self.profileText)
		local function plan()
			-- the value reads in the text colour; the accent stays for state
			detail.Text = ('%s <font color="#%s">%s</font>'):format(
				footer.Label or "Plan:",
				X.colors.Text:ToHex(),
				footer.Value or "Free"
			)
		end
		scope:Add(X.paint(plan))
		self.planText = detail
		self.setPlan = function(text)
			footer.Value = text
			plan()
		end
		scope:Connect(profile.Activated, function()
			X.call("footer", footer.Callback)
		end)

		-- ---- header ----
		local header = X.make("TextButton", {
			Name = "Header",
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(SIDEBAR, 0),
			Size = UDim2.new(1, -SIDEBAR, 0, HEADER),
			ZIndex = 2,
		}, surface)
		self.header = header
		local crumb = X.make("TextLabel", {
			Name = "Breadcrumb",
			RichText = true,
			TextSize = 15,
			Weight = Enum.FontWeight.SemiBold,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(14, 0),
			Size = UDim2.new(1, -260, 0, HEADER),
			Theme = { TextColor3 = "Text" },
		}, header)
		self.crumb = crumb
		scope:Add(X.paint(function()
			self:_crumb()
		end))

		local function windowButton(name2, icon, right, action)
			local button = X.round(
				X.make("TextButton", {
					Name = name2,
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -right, 0, HEADER / 2),
					Size = UDim2.fromOffset(30, 30),
					Theme = { BackgroundColor3 = "Panel" },
				}, header),
				8
			)
			X.icon(button, icon, 14, "DimText", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
			})
			self:TrackTouch(button, function(extra)
				local size = extra or 30
				local offset = right == 12 and 12 or size + 18
				button.Size = UDim2.fromOffset(size, size)
				button.Position = UDim2.new(1, -offset, 0, (self.headingHeight or HEADER) / 2)
			end)
			local edge = X.stroke(button, "Outline", 0.3)
			edge.BorderStrokePosition = Enum.BorderStrokePosition.Inner
			X.ripple(scope, button)
			scope:Connect(button.MouseEnter, function()
				X.fade(button, "BackgroundColor3", "Hover", 0.15)
				X.tween(edge, 0.15, { Transparency = 0 })
			end)
			scope:Connect(button.MouseLeave, function()
				X.fade(button, "BackgroundColor3", "Panel", 0.25)
				X.tween(edge, 0.25, { Transparency = 0.3 })
			end)
			scope:Connect(button.Activated, action)
			return button
		end
		windowButton("Close", "x", 12, function()
			X.playSound(self, "close")
			self:Dialog({
				Title = "Unload " .. self.title,
				Content = "Stop all features and close the interface?",
				Buttons = {
					{ Title = "Cancel" },
					{
						Title = "Unload",
						Callback = function()
							library:Destroy()
						end,
					},
				},
			})
		end)
		windowButton("Minimize", "minus", 48, function()
			self:SetVisible(false)
		end)

		local searchBox = X.round(
			X.make("Frame", {
				Name = "Search",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -88, 0.5, 0),
				Size = UDim2.fromOffset(150, 30),
				Theme = { BackgroundColor3 = "Panel" },
			}, header),
			8
		)
		local searchEdge = X.stroke(searchBox, "Outline", 0.35)
		searchEdge.BorderStrokePosition = Enum.BorderStrokePosition.Inner
		X.icon(searchBox, "search", 14, "DimText", { Position = UDim2.fromOffset(10, 8) })
		local search = X.make("TextBox", {
			PlaceholderText = "Find a control…",
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(32, 0),
			Size = UDim2.new(1, -38, 1, 0),
			Theme = { TextColor3 = "Text", PlaceholderColor3 = "DimText" },
		}, searchBox)
		self.search = search
		self.searchIcon = searchBox
		X.make("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 12, 1, 0),
			Size = UDim2.new(1, -24, 0, 1),
			BackgroundTransparency = 0.36,
			Theme = { BackgroundColor3 = "Outline" },
		}, header)

		self.pages = X.make("Frame", {
			Name = "Pages",
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(SIDEBAR + 12, HEADER),
			Size = UDim2.new(1, -SIDEBAR - 20, 1, -HEADER - 8),
			ClipsDescendants = true,
			ZIndex = 1,
		}, surface)

		self:_buildSearch(searchBox)
		self:_buildTooltip()
		self:_buildNotices()
		self:_buildRestore()
		self:_buildResize()

		-- drag by the header or the brand block
		for _, handle in ipairs({ header, brand }) do
			local origin
			X.drag(scope, handle, function(input)
				if searchBox.Visible and X.inside(searchBox, input.Position) then
					return false
				end
				origin = self.position
				self:ClosePopups()
			end, function(delta)
				-- a fast mouse reports many moves per frame; moving the window once per frame is enough
				self.pendingPosition = origin + Vector2.new(delta.X, delta.Y)
			end)
		end

		scope:Connect(X.Input.InputBegan, function(input, processed)
			self:_input(input, processed)
		end)
		scope:Connect(X.RunService.RenderStepped, function()
			self:_follow()
		end)
		local camera = workspace.CurrentCamera
		if camera then
			scope:Connect(camera:GetPropertyChangedSignal("ViewportSize"), function()
				self:Fit()
			end)
		end
		scope:Connect(gui:GetPropertyChangedSignal("AbsoluteSize"), function()
			self:Fit()
		end)
		self:Fit(true)
		return self
	end

	function Window:Viewport()
		local safe = self.gui and self.gui.AbsoluteSize
		if safe and safe.X > 0 and safe.Y > 0 then
			return safe
		end
		local camera = workspace.CurrentCamera
		return camera and camera.ViewportSize or Vector2.new(1280, 720)
	end

	-- every place that shows who is playing registers here
	function Window:TrackIdentity(label, face)
		table.insert(self.identity, { label = label, face = face, text = label.Text })
		if self.library.Streamer then
			label.Text = "Hidden"
			face.ImageTransparency = 1
		end
	end

	-- "29 days 4 h", "5 h 12 min", "12 min"
	local function left(seconds)
		if seconds <= 0 then
			return "Ended"
		end
		seconds = math.ceil(seconds / 60) * 60
		local days, hours = seconds // 86400, seconds % 86400 // 3600
		if days > 0 then
			return ("%d %s %d h"):format(days, days == 1 and "day" or "days", hours)
		end
		local minutes = seconds % 3600 // 60
		return hours > 0 and ("%d h %d min"):format(hours, minutes) or minutes .. " min"
	end

	-- who uses the panel, from a key system: { Plan, Name, Avatar, Expires }, every field optional.
	-- Expires: the Unix time when the key ends, or "never". Home shows how long it still works.
	-- Avatar is a Discord picture link. Streamer mode hides the name and the picture.
	function Window:SetMember(member)
		self.showKeyTime = self.showKeyTime
			or function()
				self.keyStats:Set(
					"Key works for",
					self.keyEnds == "never" and "Lifetime" or left(math.floor(self.keyEnds - os.time()))
				)
			end
		local function text(value, limit)
			value = type(value) == "string" and value:gsub("[<>&%c]", ""):sub(1, limit) or ""
			return value ~= "" and value or nil
		end
		local plan, name = text(member.Plan, 40), text(member.Name, 32)
		local ends = member.Expires
		if (type(ends) == "number" or ends == "never") and self.welcomeCard then
			self.keyEnds = ends
			if not self.keyStats then
				self.keyStats = self.welcomeCard:AddStats({ "Plan", "Key works for" }, 2)
				task.spawn(function()
					while not self.scope.dead do
						self.showKeyTime()
						task.wait(20)
					end
				end)
			end
			-- the plan without its days: they stand right next to it
			self.keyStats:Set("Plan", plan and plan:gsub(",.*$", "") or "-")
			self.showKeyTime()
		end
		if plan then
			self.setPlan(plan)
		end
		if name then
			self.realName = name
			for _, entry in ipairs(self.identity) do
				entry.text = name
			end
			self:SetStreamer(self.library.Streamer)
		end
		-- Discord also hands out webp and gif, which Roblox cannot show: the same link as .png always works
		local link = type(member.Avatar) == "string"
			and member.Avatar:match("^(https://cdn%.discordapp%.com/[%w_/%-]+)%.?%a*%??[%w=&]*$")
		if link then
			task.spawn(function()
				local image = X.resolveImage(link .. ".png?size=128")
				if image and image ~= "" and not self.scope.dead then
					for _, entry in ipairs(self.identity) do
						entry.face.Image = image
					end
				end
			end)
		end
	end

	function Window:SetStreamer(on)
		on = on == true
		self.library.Streamer = on
		self.maskedName = on and "Hidden" or self.realName
		for _, entry in ipairs(self.identity) do
			entry.label.Text = on and "Hidden" or entry.text
			entry.face.ImageTransparency = on and 1 or 0
		end
		local input = self.webhookInput
		if input then
			for _, object in ipairs(input.Frame:GetDescendants()) do
				if object:IsA("TextBox") then
					object.TextTransparency = on and 1 or 0
				end
			end
		end
	end

	-- The Session and Webhook tabs are not part of a normal window. A script that wants them (a
	-- sniper, a farm that reports to Discord) calls this before window:Start().
	function Window:AddSessionTabs()
		-- too late once started: the tabs would miss the saved choices. Returns false
		if self.ready then
			return false
		end
		self.wantSessionTabs = true
		return true
	end

	-- the open menu has the screen to itself, unless the user prefers otherwise
	function Window:Covered()
		return self.hideOverlays == true and self.visible and self.ready == true
	end

	function Window:RefreshOverlays()
		if self.dashboard and self.dashboard.Refresh then
			self.dashboard.Refresh()
		end
		if self.island then
			self.island.Refresh()
		end
		if self.keyList then
			self.keyList.Refresh()
		end
	end

	function Window:IsNarrow()
		local view = self:Viewport()
		return view.X < 720 or (X.Input.TouchEnabled == true and math.min(view.X, view.Y) < 600)
	end

	function Window:TouchTarget()
		local view = self:Viewport()
		-- a tablet is wide, but without a mouse it is still worked by finger
		local fingers = X.Input.TouchEnabled == true and (X.Input.MouseEnabled == false or self:IsNarrow())
		if view.X < 620 or fingers then
			return math.max(44, math.ceil(44 / self.scale))
		end
		return nil
	end

	function Window:TrackTouch(object, layout)
		self.touchLayouts[object] = layout
		object.Destroying:Connect(function()
			self.touchLayouts[object] = nil
		end)
		layout(self:TouchTarget())
	end

	function Window:SetPosition(at)
		local view = self:Viewport()
		local width = self.root.Size.X.Offset * self.scale
		local height = self.root.Size.Y.Offset * self.scale
		local x = math.clamp(at.X, 0, math.max(0, view.X - width))
		local raise = RAISE * self.scale
		local y = math.clamp(at.Y, raise, math.max(raise, view.Y - height - raise))
		self.position = Vector2.new(x, y)
		self.root.Position = UDim2.fromOffset(x, y)
	end

	function Window:Fit(center)
		local view = self:Viewport()
		local narrow = self:IsNarrow()
		local padX, padY = narrow and 12 or 32, narrow and 12 or 24
		local availW = math.max(240, view.X - padX)
		local availH = math.max(200, view.Y - padY)
		local base = self.size or self.baseSize
		local scale = self.userScale
		local size

		if narrow then
			local portrait = view.Y >= view.X
			if self.autoScale then
				if portrait then
					scale *= math.clamp(view.X / 440, 0.72, 0.95)
				else
					scale *= math.clamp(view.Y / 500, 0.65, 0.90)
				end
			end
			scale = math.clamp(scale, 0.5, 1.35)
			local targetW = portrait and math.min(base.X, availW / scale)
				or math.min(base.X, 740, availW / scale)
			local targetH = portrait and math.min(math.max(base.Y, 580), availH / scale - RAISE * 2)
				or math.min(base.Y, availH / scale - RAISE * 2)
			size = Vector2.new(math.max(300, math.floor(targetW)), math.max(260, math.floor(targetH)))
			scale = math.max(0.4, math.min(scale, availW / size.X, availH / (size.Y + RAISE * 2)))
		else
			if self.autoScale then
				local desktop
				if view.Y <= 1020 then
					desktop = math.clamp(0.82 + (view.Y - 680) / (1020 - 680) * 0.18, 0.78, 1)
				else
					desktop = math.clamp(1 + (view.Y - 1020) / 1650, 1, 1.5)
				end
				scale *= desktop
			end
			size = base
			scale = math.max(0.4, math.min(scale, availW / size.X, availH / (size.Y + RAISE * 2)))
		end

		self.scale = scale
		X.stopMotion(self.uiScale)
		self.uiScale.Scale = scale
		if self.pullouts then
			self.pullouts.Refresh()
		end
		self.root.Size = UDim2.fromOffset(size.X, size.Y)
		self:_layout()
		if center or not self.position then
			self:SetPosition((view - size * scale) / 2)
		else
			self:SetPosition(self.position)
		end
		if self.restoreAt then
			self:_placeRestore(self.restoreAt)
		end
		self:ClosePopups()
		self:RefreshOverlays()
	end

	function Window:_layout()
		local width = self.root.Size.X.Offset
		local icons = self.sidebarCollapsed or width < 560 or self:IsNarrow()
		local side = icons and 60 or SIDEBAR
		self.sidebarWidth = side
		self.sidebar.Size = UDim2.new(0, side, 1, RAISE * 2)
		if self.sidebarPlate then
			self.sidebarPlate.Size = self.sidebar.Size
		end
		self.header.Position = UDim2.fromOffset(side, 0)
		local touch = self:TouchTarget()
		local headingHeight = math.max(HEADER, touch and touch + 8 or 0)
		self.headingHeight = headingHeight
		local compact = width - side < 420
		local searchHeight = touch or 32
		local headerHeight = compact and headingHeight + searchHeight + 6 or headingHeight
		self.header.Size = UDim2.new(1, -side, 0, headerHeight)
		self.pages.Position = UDim2.fromOffset(side + 12, headerHeight + 8)
		self.pages.Size = UDim2.new(1, -side - 20, 1, -headerHeight - 16)
		self.brandText.Visible = not icons
		self.profileText.Visible = not icons
		local search = self.searchIcon
		if compact then
			search.Position = UDim2.new(1, -12, 0, headingHeight + searchHeight / 2)
			search.Size = UDim2.new(1, -24, 0, searchHeight)
		else
			local rightButtons = touch and (2 * touch + 26) or 88
			search.Position = UDim2.new(1, -rightButtons, 0, headingHeight / 2)
			search.Size = UDim2.fromOffset(touch and 160 or 150, touch or 30)
		end
		local rightClear = compact and (touch and (2 * touch + 38) or 100)
			or (touch and (2 * touch + 200) or 260)
		self.crumb.Size = UDim2.new(1, -rightClear, 0, headingHeight)
		for object, resize in pairs(self.touchLayouts) do
			if object.Parent then
				resize(touch)
			end
		end
		for _, tab in ipairs(self.tabs) do
			tab.label.Visible = not icons
		end
		for _, group in pairs(self.groups) do
			group.header.Visible = not icons
			self:_groupVisible(group)
		end
		for _, tab in ipairs(self.tabs) do
			tab:_arrange()
		end
	end

	function Window:SetSidebarCollapsed(collapsed)
		self.sidebarCollapsed = collapsed == true
		self:_layout()
	end

	function Window:SetScale(value)
		self.userScale = math.clamp(value, 0.6, 1.6)
		self:Fit()
	end

	function Window:_buildResize()
		local grip = X.resizeGrip(self.surface, "ResizeGrip")
		local origin
		X.drag(self.scope, grip, function()
			if self:IsNarrow() then
				return false
			end
			origin = Vector2.new(self.root.Size.X.Offset, self.root.Size.Y.Offset)
			self:ClosePopups()
		end, function(delta)
			local view = self:Viewport()
			-- applied once per frame in _follow: resizing a window this big is the costly part
			self.pendingSize = Vector2.new(
				math.clamp(origin.X + delta.X / self.scale, 460, math.max(460, view.X / self.scale)),
				math.clamp(origin.Y + delta.Y / self.scale, 340, math.max(340, view.Y / self.scale))
			)
		end)
		self.grip = grip
	end

	-- ---- visibility ----
	function Window:_placeRestore(at)
		local view = self:Viewport()
		self.restoreAt = Vector2.new(
			math.clamp(at.X, 4, math.max(4, view.X - 56)),
			math.clamp(at.Y, 4, math.max(4, view.Y - 56))
		)
		self.restore.AnchorPoint = Vector2.zero
		self.restore.Position = UDim2.fromOffset(self.restoreAt.X, self.restoreAt.Y)
	end

	function Window:_buildRestore()
		local button = X.round(
			X.make("TextButton", {
				Name = "Restore",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -12, 0.5, 0),
				Size = UDim2.fromOffset(48, 48),
				Visible = false,
				Theme = { BackgroundColor3 = "Panel" },
			}, self.noticeLayer),
			14
		)
		-- a rounded square, like an app icon: flat face, hairline edge, a plain menu icon
		X.stroke(button, "Outline", 0.35)
		X.icon(button, "menu", 20, "Text", {
			Name = "RestoreIcon",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
		})
		self.restore = button
		self.restorePop = X.make("UIScale", {}, button)
		self.mobileButton = false
		local origin, moved
		X.drag(self.scope, button, function()
			origin, moved = button.AbsolutePosition - self.noticeLayer.AbsolutePosition, false
		end, function(delta)
			if delta.Magnitude > 6 then
				moved = true
				self:_placeRestore(origin + Vector2.new(delta.X, delta.Y))
			end
		end)
		self.scope:Connect(button.Activated, function()
			if not moved then
				self:Toggle()
			end
			moved = false
		end)
	end

	function Window:SetMobileButton(always)
		self.mobileButton = always == true
		self.restore.Visible = self.mobileButton and not self.visible
	end

	function Window:SetVisible(visible)
		local opening = visible == true and not self.visible
		if self.ready and self.visible ~= (visible == true) then
			X.playSound(self, opening and "open" or "close")
		end
		self.visible = visible == true
		self.root.Visible = self.visible
		if self.effects and self.effects.refreshBlur then
			self.effects.refreshBlur()
		end
		if opening and self.ready and not X.instant then
			self.uiScale.Scale = self.scale * 0.9
			X.tween(self.uiScale, 0.34, { Scale = self.scale }, Enum.EasingStyle.Quint)
		end
		if not self.visible then
			self:ClosePopups()
			self.search:ReleaseFocus()
		end
		self.restore.Visible = self.mobileButton and not self.visible
		if self.restore.Visible then
			X.pop(self.restorePop, 0.3, 1, 0.45)
		end
		if self.ready and self.hideOverlays then
			self:RefreshOverlays()
		end
		if self.onVisible then
			self.onVisible(self.visible)
		end
	end

	function Window:Toggle()
		self:SetVisible(not self.visible)
	end
	Window.Minimize = Window.Toggle

	function Window:_input(input, processed)
		if X.isPress(input) then
			self:_pressOutside(input.Position)
			return
		end
		if input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape and not self.capturing then
			local top = self.popups[#self.popups]
			if top then
				self:ClosePopup(top.frame)
			end
			return
		end
		if X.Input:GetFocusedTextBox() or self.capturing then
			return
		end
		local control = X.Input:IsKeyDown(Enum.KeyCode.LeftControl)
			or X.Input:IsKeyDown(Enum.KeyCode.RightControl)
		if control and input.KeyCode == Enum.KeyCode.K then
			if self.commands and self.commands.enabled then
				self.commands:Open()
			elseif self.visible then
				self.search:CaptureFocus()
			end
		elseif self.toggleKey and input.KeyCode == self.toggleKey and not (processed and self.modal) then
			self:Toggle()
		end
	end

	-- ---- popups: persistent frames shown in a screen layer, one chain at a time ----
	function Window:IsOpen(frame)
		for _, popup in ipairs(self.popups) do
			if popup.frame == frame then
				return true
			end
		end
		return false
	end

	function Window:OpenPopup(anchor, frame, options)
		options = options or {}
		-- keep only the popups the new anchor lives in (a dropdown inside a gear popout)
		for index = #self.popups, 1, -1 do
			if not anchor:IsDescendantOf(self.popups[index].frame) then
				self:ClosePopup(self.popups[index].frame)
			end
		end
		local popup = { frame = frame, anchor = anchor, options = options }
		table.insert(self.popups, popup)
		frame.Parent = self.popupLayer
		frame.ZIndex = #self.popups
		local scale = frame:FindFirstChildOfClass("UIScale") or X.make("UIScale", {}, frame)
		scale.Scale = self.scale
		frame.Visible = true
		self:_place(popup)
		X.pop(scale, 0.88, self.scale, 0.26)
		-- fades in to its resting fill: nearly solid glass while Liquid Glass is on
		local rest = (self.effects and self.effects.glassOn and frame:FindFirstChild("GlassSheen"))
				and X.GLASS.popup
			or 0
		if not X.instant then
			frame.BackgroundTransparency = 0.28
			X.tween(frame, 0.15, { BackgroundTransparency = rest })
		else
			frame.BackgroundTransparency = rest
		end
	end

	function Window:ClosePopup(frame)
		for index = #self.popups, 1, -1 do
			local popup = self.popups[index]
			table.remove(self.popups, index)
			popup.frame.Visible = false
			if popup.options.closed then
				popup.options.closed()
			end
			if popup.frame == frame then
				return
			end
		end
	end

	function Window:ClosePopups()
		local first = self.popups[1]
		if first then
			self:ClosePopup(first.frame)
		end
		if self.hideTip then
			self.hideTip()
		end
	end

	-- closes the popups `object` is not inside, keeping the chain it lives in (a slider in a gear
	-- popout keeps its popout open)
	function Window:ClosePopupsOutside(object)
		for index = #self.popups, 1, -1 do
			local popup = self.popups[index]
			if popup and not object:IsDescendantOf(popup.frame) then
				self:ClosePopup(popup.frame)
			end
		end
		if self.hideTip then
			self.hideTip()
		end
	end

	function Window:_place(popup)
		local anchor, frame = popup.anchor, popup.frame
		local origin = self.popupLayer.AbsolutePosition
		local at, size = anchor.AbsolutePosition - origin, anchor.AbsoluteSize
		local view = self:Viewport()
		local scale = self.scale
		local width = math.min(popup.options.width or size.X / scale, math.max(1, (view.X - 12) / scale))
		local height = frame.Size.Y.Offset
		if frame.Size.X.Offset ~= width then
			frame.Size = UDim2.fromOffset(width, height)
		end
		local x = math.clamp(at.X + size.X - width * scale, 6, math.max(6, view.X - width * scale - 6))
		local y = at.Y + size.Y + 4
		if y + height * scale > view.Y - 6 then
			y = at.Y - height * scale - 4
		end
		y = math.clamp(y, 6, math.max(6, view.Y - height * scale - 6))
		frame.Position = UDim2.fromOffset(x, y)
	end

	function Window:_follow()
		-- drag and resize arrive as many small moves; apply only the latest one each frame
		local size = self.pendingSize
		if size then
			self.pendingSize = nil
			self.size = size
			self.root.Size = UDim2.fromOffset(size.X, size.Y)
			self:_layout()
		end
		local position = self.pendingPosition
		if position then
			self.pendingPosition = nil
			self:SetPosition(position)
		end
		for _, popup in ipairs(self.popups) do
			if not X.shown(popup.anchor) then
				self:ClosePopup(popup.frame)
				return
			end
			self:_place(popup)
		end
	end

	function Window:_pressOutside(point)
		for index = #self.popups, 1, -1 do
			local popup = self.popups[index]
			if X.inside(popup.frame, point) or X.inside(popup.anchor, point) then
				return
			end
			self:ClosePopup(popup.frame)
		end
	end

	function X.popupFrame(window, width, height)
		local frame = X.round(
			X.make("TextButton", {
				Name = "Popup",
				Visible = false,
				Size = UDim2.fromOffset(width, height),
				Theme = { BackgroundColor3 = "Element" },
			}, window.popupLayer),
			8
		)
		X.stroke(frame, "Outline")
		-- Liquid Glass: kept nearly solid, since a list sits over the controls below it. The
		-- search popup is made before the effects exist, so it waits in a queue for them.
		if window.effects then
			window.effects.addGlass(frame, 8, "popup")
		else
			window.glassQueue = window.glassQueue or {}
			table.insert(window.glassQueue, frame)
		end
		return frame
	end

	-- ---- tooltip ----
	function Window:_buildTooltip()
		local tip = X.round(
			X.make("TextLabel", {
				Visible = false,
				BackgroundTransparency = 0,
				AutomaticSize = Enum.AutomaticSize.XY,
				TextSize = 12,
				Theme = { BackgroundColor3 = "Panel", TextColor3 = "Text" },
			}, self.tipLayer),
			6
		)
		X.pad(tip, 9, 6)
		X.stroke(tip, "Outline")
		local owner, pending = nil, 0
		self.hideTip = function()
			pending += 1
			owner = nil
			tip.Visible = false
		end
		function self:Tooltip(object, text)
			if not text or text == "" then
				return
			end
			local function show(delay)
				self.hideTip()
				owner = object
				local ticket = pending
				task.delay(delay, function()
					if ticket ~= pending or owner ~= object or not X.shown(object) then
						return
					end
					local at = object.AbsolutePosition - self.tipLayer.AbsolutePosition
					tip.Text = text
					tip.Position = UDim2.fromOffset(at.X + 12, at.Y + object.AbsoluteSize.Y + 2)
					tip.Visible = true
				end)
			end
			self.scope:Connect(object.MouseEnter, function()
				show(0.45)
			end)
			self.scope:Connect(object.MouseLeave, self.hideTip)
			if object:IsA("GuiButton") then
				self.scope:Connect(object.TouchLongPress, function()
					show(0)
					task.delay(2.5, self.hideTip)
				end)
			end
		end
	end

	-- ---- notifications ----
	function Window:_buildNotices()
		local stack = X.make("Frame", {
			Name = "Stack",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -14, 1, -14),
			Size = UDim2.new(0, 280, 1, -28),
		}, self.noticeLayer)
		X.list(stack, 8, { VerticalAlignment = Enum.VerticalAlignment.Bottom })
		local live, order = {}, 0
		function self:Notify(config)
			X.playSound(self, "notice")
			if self.scope.dead then
				return nil
			end
			if config.Good and self.pet then
				self.pet.Cheer()
			end
			local duration = config.Duration or 4
			-- the same message again, while its card is still up, counts on that card
			local key = tostring(config.Title or self.title) .. "\0" .. tostring(config.Content or "")
			for _, open in ipairs(live) do
				if open.key == key and not config.Action then
					open.count += 1
					open.countLabel.Text = "x" .. open.count
					open.countLabel.Visible = true
					open.closeAt = os.clock() + duration
					return open
				end
			end
			order += 1
			local card = X.round(
				X.make("TextButton", {
					Name = "Notice",
					LayoutOrder = order,
					AutomaticSize = Enum.AutomaticSize.Y,
					Size = UDim2.new(1, 0, 0, 0),
					Theme = { BackgroundColor3 = "Panel" },
				}, stack),
				9
			)
			X.stroke(card, "Outline")
			self.effects.glassSurface(card, "notice")
			X.pad(card, 14, 10)
			X.list(card, 3)
			local heading = X.make("TextLabel", {
				Text = tostring(config.Title or self.title),
				Weight = Enum.FontWeight.SemiBold,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextWrapped = true,
				AutomaticSize = Enum.AutomaticSize.Y,
				Size = UDim2.new(1, -28, 0, 16),
				LayoutOrder = 1,
				Theme = { TextColor3 = "Text" },
			}, card)
			-- how many times this message came in, as quiet text at the heading's end
			local countLabel = X.make("TextLabel", {
				Name = "NoticeCount",
				Visible = false,
				TextSize = 11,
				TextXAlignment = Enum.TextXAlignment.Right,
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, 28, 0, 0),
				Size = UDim2.fromOffset(28, 16),
				Theme = { TextColor3 = "DimText" },
			}, heading)
			X.make("TextLabel", {
				Text = tostring(config.Content or ""),
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextWrapped = true,
				AutomaticSize = Enum.AutomaticSize.Y,
				Size = UDim2.new(1, 0, 0, 15),
				LayoutOrder = 2,
				Theme = { TextColor3 = "Text" },
			}, card)
			local notice
			if config.Action then
				local act = X.round(
					X.make("TextButton", {
						Name = "NoticeAction",
						Text = config.Action.Title,
						TextSize = 12,
						Weight = Enum.FontWeight.Medium,
						Size = UDim2.fromOffset(72, 24),
						LayoutOrder = 3,
						Theme = { BackgroundColor3 = "Element", TextColor3 = "Accent" },
					}, card),
					6
				)
				act.Activated:Connect(function()
					notice:Close()
					X.call(config.Action.Title, config.Action.Callback)
				end)
			end
			-- arrives with a short pop and fade instead of appearing all at once
			local arrival = card.BackgroundTransparency
			X.pop(X.make("UIScale", { Scale = 1 }, card), 0.9, 1, 0.34, Enum.EasingStyle.Back)
			if not X.instant then
				card.BackgroundTransparency = 1
				X.tween(card, 0.22, { BackgroundTransparency = arrival })
			end
			notice = { key = key, count = 1, countLabel = countLabel, closeAt = os.clock() + duration }
			function notice:Close()
				local index = table.find(live, notice)
				if index then
					table.remove(live, index)
					card:Destroy()
				end
			end
			table.insert(live, notice)
			while #live > 5 do
				live[1]:Close()
			end
			card.Activated:Connect(function()
				notice:Close()
			end)
			-- a repeat pushes closeAt back, so the card stays while the message keeps coming
			local function expire()
				local left = notice.closeAt - os.clock()
				if left > 0.05 then
					task.delay(left, expire)
				else
					notice:Close()
				end
			end
			task.delay(duration, expire)
			return notice
		end
	end

	-- ---- dialog ----
	function Window:Dialog(config)
		if self.modal or self.scope.dead then
			return nil
		end
		self:ClosePopups()
		local shade = X.make("TextButton", {
			Name = "Shade",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Modal = true,
		}, self.modalLayer)
		local veil = X.make("Frame", {
			Name = "ModalDim",
			Size = UDim2.fromScale(1, 1),
			ZIndex = 3,
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.45,
		}, self.backdrop)
		self.modal = shade
		local box = X.round(
			X.make("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				AutomaticSize = Enum.AutomaticSize.Y,
				Size = UDim2.fromOffset(math.min(340, self:Viewport().X - 30), 0),
				Theme = { BackgroundColor3 = "Panel" },
			}, shade),
			12
		)
		X.stroke(box, "Outline")
		self.effects.glassSurface(box, "dialog")
		X.pad(box, 16)
		X.pop(X.make("UIScale", {}, box), 0.82)
		if not X.instant then
			veil.BackgroundTransparency = 1
			X.tween(veil, 0.25, { BackgroundTransparency = 0.45 })
		end
		X.list(box, 10)
		X.make("TextLabel", {
			Text = config.Title or "Confirm",
			TextSize = 16,
			Weight = Enum.FontWeight.SemiBold,
			TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.new(1, 0, 0, 20),
			LayoutOrder = 1,
			Theme = { TextColor3 = "Text" },
		}, box)
		X.make("TextLabel", {
			Text = config.Content or "",
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 16),
			LayoutOrder = 2,
			Theme = { TextColor3 = "DimText" },
		}, box)
		local row = X.make("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 32),
			LayoutOrder = 3,
		}, box)
		self:TrackTouch(row, function(touch)
			row.Size = UDim2.new(1, 0, 0, touch and 44 or 32)
			box.Size = UDim2.fromOffset(math.max(1, math.min(340, self:Viewport().X - 30)), 0)
		end)
		local buttons = config.Buttons or { { Title = "OK" } }
		local dialog = {}
		function dialog.Close()
			if self.modal == shade then
				self.modal = nil
			end
			shade:Destroy()
			veil:Destroy()
		end
		for index, entry in ipairs(buttons) do
			local primary = index == #buttons
			local button = X.round(
				X.make("TextButton", {
					Name = entry.Title,
					Text = entry.Title,
					Weight = Enum.FontWeight.Medium,
					Position = UDim2.new((index - 1) / #buttons, index > 1 and 4 or 0, 0, 0),
					Size = UDim2.new(1 / #buttons, #buttons > 1 and -4 or 0, 1, 0),
					Theme = {
						BackgroundColor3 = primary and "Accent" or "Element",
						TextColor3 = primary and "Background" or "Text",
					},
				}, row),
				7
			)
			local edge = X.stroke(button, primary and "Text" or "Outline", primary and 0.72 or 0.25)
			edge.BorderStrokePosition = Enum.BorderStrokePosition.Inner
			X.ripple(self.scope, button)
			button.Activated:Connect(function()
				dialog.Close()
				X.call("dialog", entry.Callback)
			end)
		end
		return dialog
	end

	-- ---- tabs and groups ----
	-- shows or hides one sidebar button. `animate` slides it open or closed; without it the
	-- final state is set at once (layout passes, resizing, startup).
	local function showTabButton(tab, shown, animate, step, count)
		local button = tab.button
		local full = tab.fullHeight or 34
		if tab.slide then
			for _, running in ipairs(tab.slide) do
				if running.Cancel then
					running:Cancel()
				end
			end
			tab.slide = nil
		end
		local fits = animate and not X.instant and X.TweenService ~= nil
		if not fits or (not shown and not button.Visible) then
			button.Visible = shown
			button.Size = UDim2.new(1, -4, 0, full)
			tab.icon.ImageTransparency = 0
			tab.label.TextTransparency = 0
			return
		end
		-- a light cascade: opening runs top to bottom, closing runs bottom to top
		local wait = (shown and step - 1 or count - step) * 0.02
		if shown then
			button.Size = UDim2.new(1, -4, 0, 0)
			button.Visible = true
			tab.icon.ImageTransparency = 1
			tab.label.TextTransparency = 1
		end
		local function tween(object, seconds, style, direction, delay, goal)
			return X.TweenService:Create(
				object,
				TweenInfo.new(seconds, style, direction, 0, false, delay),
				goal
			)
		end
		-- the height folds with an ease-out (quick start, soft stop); the icon and name fade a
		-- little after it opens and quickly as it closes, so text is never squashed
		local slide = {
			tween(
				button,
				0.3,
				Enum.EasingStyle.Quint,
				Enum.EasingDirection.Out,
				wait,
				{ Size = UDim2.new(1, -4, 0, shown and full or 0) }
			),
			tween(
				tab.icon,
				shown and 0.2 or 0.12,
				Enum.EasingStyle.Sine,
				Enum.EasingDirection.Out,
				shown and wait + 0.06 or wait,
				{ ImageTransparency = shown and 0 or 1 }
			),
			tween(
				tab.label,
				shown and 0.2 or 0.12,
				Enum.EasingStyle.Sine,
				Enum.EasingDirection.Out,
				shown and wait + 0.06 or wait,
				{ TextTransparency = shown and 0 or 1 }
			),
		}
		tab.slide = slide
		if slide[1].Completed then
			slide[1].Completed:Once(function()
				if tab.slide == slide then
					tab.slide = nil
					button.Visible = shown
					button.Size = UDim2.new(1, -4, 0, full)
					tab.icon.ImageTransparency = 0
					tab.label.TextTransparency = 0
				end
			end)
		end
		for _, running in ipairs(slide) do
			running:Play()
		end
	end

	function Window:_groupVisible(group, animate)
		local icons = (self.sidebarWidth or SIDEBAR) < 100
		for step, tab in ipairs(group.tabs) do
			showTabButton(tab, not tab.hidden and (icons or group.open), animate, step, #group.tabs)
		end
		-- one arrow that simply turns: down while open, right while closed
		local turn = group.open and 0 or -90
		if animate and not X.instant then
			X.tween(group.chevron, 0.25, { Rotation = turn }, Enum.EasingStyle.Quint)
		else
			X.stopMotion(group.chevron)
			group.chevron.Rotation = turn
		end
	end

	function Window:_group(name)
		local group = self.groups[name]
		if group then
			return group
		end
		self.groupCount = (self.groupCount or 0) + 1
		local order = (name == "Settings" or name == "Other") and 900 or self.groupCount
		group = { name = name, open = true, tabs = {}, order = order * 1000 }
		group.header = X.make("TextButton", {
			Name = "Group_" .. name,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, -4, 0, 38),
			LayoutOrder = group.order,
		}, self.tabList)
		-- a group name is a quiet label above its tabs, smaller than the tabs themselves
		X.make("TextLabel", {
			Text = name,
			TextSize = 16,
			Weight = Enum.FontWeight.Bold,
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(10, 3),
			Size = UDim2.new(1, -34, 1, 0),
			Theme = { TextColor3 = "Text" },
		}, group.header)
		group.chevron = X.icon(group.header, "chevron-down", 12, "DimText", {
			Position = UDim2.new(1, -20, 0.5, -5),
		})
		self.scope:Connect(group.header.Activated, function()
			self:ClosePopups()
			group.open = not group.open
			self:_groupVisible(group, true)
		end)
		self.groups[name] = group
		return group
	end

	function Window:_crumb()
		local tab = self.selected
		if not tab then
			self.crumb.Text = ""
			return
		end
		local function escape(text)
			return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
		end
		self.crumb.Text = ('<font color="#%s">%s</font>  ›  %s'):format(
			X.colors.DimText:ToHex(),
			escape(tab.group.name),
			escape(tab.title)
		)
	end

	function Window:AddTab(config)
		local group = self:_group(config.Group or "Main")
		local tab = setmetatable({
			window = self,
			title = config.Title,
			Name = config.Title,
			group = group,
			sections = {},
		}, X.Tab)
		table.insert(self.tabs, tab)
		table.insert(group.tabs, tab)
		tab.index = #self.tabs
		tab.button = X.round(
			X.make("TextButton", {
				Name = "Tab_" .. config.Title,
				BackgroundTransparency = 1,
				Size = UDim2.new(1, -4, 0, 34),
				ClipsDescendants = true, -- so the button can slide shut without its content spilling out
				LayoutOrder = group.order + #group.tabs,
				Theme = { BackgroundColor3 = "Element" },
			}, self.tabList),
			8
		)
		tab.icon =
			X.icon(tab.button, config.Icon or "layers", 16, "DimText", { Position = UDim2.fromOffset(13, 9) })
		self:TrackTouch(tab.button, function(touch)
			local height = touch or 34
			tab.fullHeight = height
			tab.button.Size = UDim2.new(1, -4, 0, height)
			tab.icon.Position = UDim2.fromOffset(13, (height - 16) / 2)
		end)
		tab.label = X.make("TextLabel", {
			Text = config.Title,
			TextSize = 14,
			Weight = Enum.FontWeight.Medium,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(38, 0),
			Size = UDim2.new(1, -42, 1, 0),
			Theme = { TextColor3 = "DimText" },
		}, tab.button)
		tab:_page()
		X.ripple(self.scope, tab.button)
		self.scope:Connect(tab.button.Activated, function()
			self:SelectTab(tab)
		end)
		self.scope:Connect(tab.button.MouseEnter, function()
			if self.selected ~= tab then
				X.tween(tab.button, 0.15, { BackgroundTransparency = 0.5 })
			end
		end)
		self.scope:Connect(tab.button.MouseLeave, function()
			if self.selected ~= tab then
				X.tween(tab.button, 0.15, { BackgroundTransparency = 1 })
			end
		end)
		self:_layout()
		if not self.selected then
			self:SelectTab(tab, true)
		end
		return tab
	end

	function Window:SelectTab(which, instant)
		local tab = type(which) == "number" and self.tabs[which] or which
		if type(tab) ~= "table" or not table.find(self.tabs, tab) then
			return false
		end
		self:ClosePopups()
		local previous = self.selected
		self.selected = tab
		for _, other in ipairs(self.tabs) do
			local on = other == tab
			other.page.Visible = on
			-- only the open page stays in the window. A page that is hidden but still inside would be
			-- recalculated on every move, resize and show, which is what made dragging slow.
			other.page.Parent = on and self.pages or nil
			-- the highlight and the colours crossfade; nothing bounces or overshoots
			if instant or X.instant then
				X.stopMotion(other.button)
				other.button.BackgroundTransparency = on and 0.2 or 1
				X.bind(other.label, "TextColor3", on and "Text" or "DimText")
				X.bind(other.icon, "ImageColor3", on and "Accent" or "DimText")
			else
				X.tween(other.button, 0.2, { BackgroundTransparency = on and 0.2 or 1 })
				X.fade(other.label, "TextColor3", on and "Text" or "DimText", 0.2)
				X.fade(other.icon, "ImageColor3", on and "Accent" or "DimText", 0.2)
			end
		end
		if not tab.group.open then
			tab.group.open = true
			self:_groupVisible(tab.group, not instant)
		end
		self:_crumb()
		-- a tab left mid-entrance must not keep moving after it is arranged
		X.stopMotion(tab.page)
		X.stopMotion(tab.columns[2])
		tab.page.Position = UDim2.fromOffset(0, 0)
		tab:_arrange()
		if previous ~= tab and not instant then
			X.playSound(self, "tab")
			-- the accent bar glides from the old tab to this one
			self:_placeIndicator(true)
			tab:_enter()
		else
			self:_placeIndicator(false)
		end
		return true
	end

	-- where the accent bar belongs: beside the selected tab, in the sidebar's own units
	-- (the window's UIScale is taken out). Nil when that tab is folded away or scrolled off.
	function Window:_indicatorAt()
		local tab = self.selected
		local button = tab and tab.button
		local scale = self.uiScale.Scale
		if not button or not button.Visible or scale <= 0 then
			return nil
		end
		local size, at = button.AbsoluteSize, button.AbsolutePosition
		if size.Y < 12 * scale then
			return nil
		end
		local middle = at.Y + size.Y / 2
		local list = self.tabList
		if middle < list.AbsolutePosition.Y or middle > list.AbsolutePosition.Y + list.AbsoluteSize.Y then
			return nil
		end
		local origin = self.sidebar.AbsolutePosition
		return UDim2.fromOffset((at.X - origin.X) / scale, (middle - origin.Y) / scale - 9)
	end

	-- glide: tween there (a tab change); otherwise follow at once, unless a glide is still running
	function Window:_placeIndicator(glide)
		local bar = self.tabIndicator
		local at = self:_indicatorAt()
		if not at then
			bar.Visible = false
			return
		end
		if glide and bar.Visible and not X.instant then
			self.indicatorUntil = os.clock() + 0.32
			X.tween(bar, 0.3, { Position = at }, Enum.EasingStyle.Quint)
		elseif os.clock() >= (self.indicatorUntil or 0) and bar.Position ~= at then
			bar.Position = at
		end
		bar.Visible = true
	end

	-- ---- search ----
	function Window:_buildSearch(box)
		local popup = X.popupFrame(self, 260, 40)
		local results = X.make("ScrollingFrame", {
			Position = UDim2.fromOffset(4, 4),
			Size = UDim2.new(1, -8, 1, -8),
			CanvasSize = UDim2.fromOffset(0, 0),
		}, popup)
		X.list(results, 2)
		local function build()
			for _, child in ipairs(results:GetChildren()) do
				if not child:IsA("UIListLayout") then
					child:Destroy()
				end
			end
			local query = self.search.Text:lower()
			if query == "" then
				self:ClosePopup(popup)
				return
			end
			local count = 0
			for _, entry in ipairs(self.searchable) do
				local text = (entry.title .. " " .. entry.section.title .. " " .. entry.section.tab.title):lower()
				if text:find(query, 1, true) and entry.row.Parent then
					count += 1
					local row = X.round(
						X.make("TextButton", {
							LayoutOrder = count,
							Size = UDim2.new(1, -4, 0, 38),
							Theme = { BackgroundColor3 = "Panel" },
						}, results),
						6
					)
					X.make("TextLabel", {
						Text = entry.title,
						TextXAlignment = Enum.TextXAlignment.Left,
						TextTruncate = Enum.TextTruncate.AtEnd,
						Position = UDim2.fromOffset(9, 3),
						Size = UDim2.new(1, -14, 0, 17),
						Theme = { TextColor3 = "Text" },
					}, row)
					X.make("TextLabel", {
						Text = entry.section.tab.title .. " › " .. entry.section.title,
						TextSize = 11,
						TextXAlignment = Enum.TextXAlignment.Left,
						TextTruncate = Enum.TextTruncate.AtEnd,
						Position = UDim2.fromOffset(9, 20),
						Size = UDim2.new(1, -14, 0, 14),
						Theme = { TextColor3 = "DimText" },
					}, row)
					row.Activated:Connect(function()
						self:ClosePopups()
						self.search.Text = ""
						self.search:ReleaseFocus()
						self:Reveal(entry)
					end)
					if count >= 30 then
						break
					end
				end
			end
			if count == 0 then
				X.make("TextLabel", {
					Text = "Nothing found",
					Size = UDim2.new(1, 0, 0, 32),
					Theme = { TextColor3 = "DimText" },
				}, results)
			end
			results.CanvasSize = UDim2.fromOffset(0, math.max(1, count) * 40)
			popup.Size = UDim2.fromOffset(260, math.min(6, math.max(1, count)) * 40 + 8)
			if not self:IsOpen(popup) then
				self:OpenPopup(box, popup, { width = 260 })
			end
		end
		self.scope:Connect(self.search:GetPropertyChangedSignal("Text"), build)
		self.scope:Connect(self.search.Focused, function()
			if self.search.Text ~= "" then
				build()
			end
		end)
	end

	function Window:Reveal(entry)
		local section = entry.section
		-- a card pulled out of the menu is on screen already
		if not section.out then
			self:SelectTab(section.tab, true)
		end
		section:SetCollapsed(false)
		task.delay(0.05, function()
			if self.scope.dead or not entry.row.Parent then
				return
			end
			-- found by search while another setting hides it
			entry.row.Visible = true
			if section.hiddenByRule then
				section.Root.Visible = true
			end
			local page = section:GetScroller()
			local offset = (entry.row.AbsolutePosition.Y - page.AbsolutePosition.Y) / self.scale
			page.CanvasPosition = Vector2.new(0, math.max(0, page.CanvasPosition.Y + offset - 20))
			local flash = X.round(
				X.make("Frame", {
					Size = UDim2.new(1, 8, 1, 4),
					Position = UDim2.fromOffset(-4, -2),
					BackgroundTransparency = 0.8,
					Theme = { BackgroundColor3 = "Accent" },
				}, entry.row),
				6
			)
			task.delay(1.1, function()
				flash:Destroy()
			end)
		end)
	end

	function Window:Destroy()
		if not self.library.Unloaded then
			self.library:Destroy()
			return
		end
		self:ClosePopups()
		-- pages that are not open sit outside the window, so destroying the window would miss them
		for _, tab in ipairs(self.tabs) do
			if tab.page and tab.page.Parent == nil then
				tab.page:Destroy()
			end
		end
		self.scope:Destroy()
	end
end
