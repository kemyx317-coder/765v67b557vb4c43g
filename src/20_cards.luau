-- Tabs (two columns of cards) and sections (collapsible, draggable cards).
do
	local Tab = {}
	Tab.__index = Tab
	X.Tab = Tab

	local Section = {}
	Section.__index = Section
	X.Section = Section

	-- hides the sidebar button only; the tab, its controls and its saved values keep working
	function Tab:SetHidden(hidden)
		self.hidden = hidden == true
		self.window:_groupVisible(self.group)
	end

	function Tab:_page()
		local window = self.window
		self.page = X.make("ScrollingFrame", {
			Name = "Page_" .. self.title,
			Visible = false,
			Size = UDim2.fromScale(1, 1),
			CanvasSize = UDim2.fromOffset(0, 0),
			ScrollingEnabled = false,
			ScrollBarImageTransparency = 0.3,
			Theme = { ScrollBarImageColor3 = "Outline" },
		}, window.pages)
		self.columns, self.layouts = {}, {}
		for side = 1, 2 do
			local column = X.make("ScrollingFrame", {
				Name = "Column" .. side,
				BackgroundTransparency = 1,
				Size = UDim2.new(0.5, -5, 1, 0),
				CanvasSize = UDim2.fromOffset(0, 0),
				ScrollBarImageTransparency = 0.3,
				Theme = { ScrollBarImageColor3 = "Outline" },
			}, self.page)
			X.pad(column, 0, 0, 6, 0)
			self.columns[side] = column
			self.layouts[side] = X.list(column, 10)
			window.scope:Connect(column:GetPropertyChangedSignal("CanvasPosition"), function()
				window:ClosePopups()
			end)
			window.scope:Connect(
				self.layouts[side]:GetPropertyChangedSignal("AbsoluteContentSize"),
				function()
					self:_canvas()
				end
			)
		end
		window.scope:Connect(self.page:GetPropertyChangedSignal("CanvasPosition"), function()
			window:ClosePopups()
		end)
	end

	-- how much of the page the full-width banner above the columns takes (Tab.hero)
	function Tab:_heroSpace()
		return self.hero and self.hero.height + 10 or 0
	end

	function Tab:_canvas()
		local scale = self.window.scale
		local top = self:_heroSpace()
		local first = self.layouts[1].AbsoluteContentSize.Y / scale
		local second = self.layouts[2].AbsoluteContentSize.Y / scale
		if self.single then
			self.page.CanvasSize = UDim2.fromOffset(0, top + first + second + 20)
			self.columns[1].Size = UDim2.new(1, -8, 0, first + 10)
			self.columns[2].Size = UDim2.new(1, -8, 0, second + 10)
			self.columns[2].Position = UDim2.fromOffset(0, top + first + 10)
			for _, column in ipairs(self.columns) do
				column.CanvasSize = UDim2.fromOffset(0, 0)
			end
		else
			self.page.CanvasSize = UDim2.fromOffset(0, 0)
			self.columns[1].CanvasSize = UDim2.fromOffset(0, first + 10)
			self.columns[2].CanvasSize = UDim2.fromOffset(0, second + 10)
		end
	end

	function Tab:_arrange()
		local window = self.window
		local width = window.root.Size.X.Offset - (window.sidebarWidth or 176) - 20
		local hero, top = self.hero, self:_heroSpace()
		-- a short page (a phone held sideways) scrolls as one, so the banner never crowds out the cards
		local height = window.root.Size.Y.Offset + (window.pages.Size.Y.Offset or 0)
		local single = width < 480 or (hero ~= nil and height < 300)
		local changed = self.single ~= single
		self.single = single
		self.page.ScrollingEnabled = single
		for _, column in ipairs(self.columns) do
			column.ScrollingEnabled = not single
			if changed then
				column.CanvasPosition = Vector2.zero
			end
		end
		if changed then
			self.page.CanvasPosition = Vector2.zero
		end
		if not self.single then
			self.columns[1].Size = UDim2.new(0.5, -5, 1, -top)
			self.columns[2].Size = UDim2.new(0.5, -5, 1, -top)
			self.columns[2].Position = UDim2.new(0.5, 1, 0, top)
		end
		self.columns[1].Position = UDim2.fromOffset(0, top)
		if hero then
			hero.arrange(width - (single and 14 or 10))
		end
		self:_canvas()
	end

	-- Every tab arrives the same way: one short, straight rise of the whole page,
	-- so no column or card sways against another.
	function Tab:_enter()
		self.page.Position = UDim2.fromOffset(0, 8)
		X.tween(self.page, 0.18, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Quint)
	end

	function Section:GetScroller()
		return self.out and self.out.scroll
			or self.tab.single and self.tab.page
			or self.tab.columns[self.column]
	end

	function Tab:_renumber()
		for side = 1, 2 do
			local order = 0
			for _, section in ipairs(self.sections) do
				if section.column == side then
					order += 1
					section.Root.LayoutOrder = order * 10
					if section.out then
						section.out.stub.LayoutOrder = order * 10
					end
				end
			end
		end
	end

	-- moves a card to a column, before the card that is currently below `y`
	function Tab:Move(section, column, y)
		local list = self.sections
		table.remove(list, table.find(list, section))
		local position = #list + 1
		for index, other in ipairs(list) do
			if other.column == column then
				local shown = other.out and other.out.stub or other.Root
				local middle = shown.AbsolutePosition.Y + shown.AbsoluteSize.Y / 2
				if y < middle then
					position = index
					break
				end
			end
		end
		table.insert(list, position, section)
		section.column = column
		section.Root.Parent = self.columns[column]
		self:_renumber()
		self:_canvas()
	end

	function Tab:ResetLayout()
		table.sort(self.sections, function(a, b)
			return a.created < b.created
		end)
		for _, section in ipairs(self.sections) do
			self.window.pullouts.Back(section, true)
			section.column = section.homeColumn
			section.Root.Parent = self.columns[section.column]
			section:SetCollapsed(section.startCollapsed)
		end
		self:_renumber()
	end

	function Tab:AddSection(spec)
		spec = type(spec) == "table" and spec or { Title = spec }
		local window = self.window
		local title = assert(spec.Title or spec.Name, "section needs a title")
		local column = (spec.Column == 1 or spec.Column == 2) and spec.Column or (#self.sections % 2) + 1
		local section = setmetatable({
			tab = self,
			window = window,
			title = title,
			column = column,
			homeColumn = column,
			startCollapsed = spec.Collapsed == true,
			count = 0,
		}, Section)
		window.sectionCount = (window.sectionCount or 0) + 1
		section.created = window.sectionCount
		section.key = self.title .. "/" .. title

		local root = X.round(
			X.make("Frame", {
				Name = "Card_" .. title,
				AutomaticSize = Enum.AutomaticSize.Y,
				Size = UDim2.new(1, 0, 0, 0),
				BackgroundTransparency = window.cardTransparency or 0,
				Theme = { BackgroundColor3 = "Panel" },
			}, self.columns[column]),
			12
		)
		section.Root = root
		section.stroke = X.stroke(root, "Outline", 0.7, 1)
		-- Keep the entire rounded border inside the card: a centered stroke
		-- loses its top/left halves against the scrolling column's clip rect.
		section.stroke.BorderStrokePosition = Enum.BorderStrokePosition.Inner
		section.stroke.LineJoinMode = Enum.LineJoinMode.Round
		local effects = window.effects
		if effects then
			-- Liquid Glass: the card and the controls inside it turn translucent
			effects.addGlassTile(root, "Panel", false, true)
			window.scope:Connect(root.DescendantAdded, function(object)
				if effects.glassOn then
					task.defer(effects.frost, object)
				end
			end)
		end
		-- the pointer brightens the outline a step
		local hover
		window.scope:Connect(root.MouseEnter, function()
			hover(true)
			X.tween(section.stroke, 0.25, { Transparency = 0.45 })
		end)
		window.scope:Connect(root.MouseLeave, function()
			hover(false)
			X.bind(section.stroke, "Color", effects and effects.edgeSlot() or "Outline")
			X.tween(section.stroke, 0.35, { Transparency = effects and effects.glassOn and 0.65 or 0.7 })
		end)
		X.list(root, 0)
		local header = X.make("TextButton", {
			Name = "Header",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 40),
			LayoutOrder = 1,
		}, root)
		window:TrackTouch(header, function(touch)
			header.Size = UDim2.new(1, 0, 0, touch or 40)
		end)
		-- a plain icon in the text colour, a step softer than the title so the title leads,
		-- lined up with the card's 12 px inset
		X.icon(header, spec.Icon or "layers", 16, "Text", {
			Name = "CardIcon",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 12, 0.5, 0),
			ImageTransparency = 0.2,
		})
		X.make("TextLabel", {
			Text = title,
			TextSize = 14,
			Weight = Enum.FontWeight.SemiBold,
			Display = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(34, 0),
			Size = UDim2.new(1, -92, 1, 0),
			Theme = { TextColor3 = "Text" },
		}, header)
		section.chevron =
			X.icon(header, "chevron-down", 14, "DimText", { Position = UDim2.new(1, -26, 0.5, -7) })
		-- sends the card out of the menu, or back into its tab
		local pull = X.make("TextButton", {
			Name = "PullOut",
			BackgroundTransparency = 1,
			Position = UDim2.new(1, -58, 0, 0),
			Size = UDim2.new(0, 28, 1, 0),
			ZIndex = 3,
		}, header)
		section.pullIcon = X.icon(pull, "maximize", 13, "DimText", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
		})
		window:Tooltip(pull, "Keep on screen, or put back")
		local hovered = false
		local function showPull()
			section.pullIcon.ImageTransparency = (hovered or section.out or window:TouchTarget()) and 0 or 1
		end
		section.showPull = showPull
		window:TrackTouch(pull, showPull)
		function hover(on)
			hovered = on
			showPull()
		end
		window.scope:Connect(pull.Activated, function()
			X.playSound(window, "click")
			window.pullouts.Switch(section)
			showPull()
		end)

		local body = X.make("Frame", {
			Name = "Body",
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			LayoutOrder = 2,
		}, root)
		X.pad(body, 12, 0, 12, 12)
		X.list(body, 6)
		section.Container = body
		table.insert(self.sections, section)
		table.insert(window.sections, section)
		self:_renumber()
		section:SetCollapsed(section.startCollapsed)

		-- tap collapses; dragging the header moves the card
		local dragging, moved, ghost, at, start, last
		X.drag(window.scope, header, function(input)
			-- the corner button is not a handle
			if X.inside(pull, input.Position) then
				return false
			end
			dragging, moved = false, false
			start = section.out and section.out.at
		end, function(delta, point)
			at, last = point, delta
			if not window.draggableCards or delta.Magnitude < 8 then
				return
			end
			if start then
				if not dragging then
					dragging, moved = true, true
					window:ClosePopups()
				end
				window.pullouts.Move(section, start, delta)
				return
			end
			if not dragging then
				dragging, moved = true, true
				window:ClosePopups()
				self.page.ScrollingEnabled = false
				for _, scroll in ipairs(self.columns) do
					scroll.ScrollingEnabled = false
				end
				ghost = X.round(
					X.make("TextLabel", {
						Text = title,
						Weight = Enum.FontWeight.SemiBold,
						BackgroundTransparency = 0.15,
						Size = UDim2.fromOffset(root.AbsoluteSize.X, 36),
						Theme = { BackgroundColor3 = "Element", TextColor3 = "Accent" },
					}, window.tipLayer),
					10
				)
				root.BackgroundTransparency = 0.6
			end
			ghost.Text = window.pullouts.Outside(point) and "Let go to keep it on screen" or title
			local origin = window.tipLayer.AbsolutePosition
			ghost.Position =
				UDim2.fromOffset(point.X - origin.X - ghost.Size.X.Offset / 2, point.Y - origin.Y - 18)
		end, function(cancelled)
			if not dragging then
				return
			end
			dragging = false
			if start then
				window.pullouts.Move(section, start, last, true)
				return
			end
			self.page.ScrollingEnabled = self.single
			for _, scroll in ipairs(self.columns) do
				scroll.ScrollingEnabled = not self.single
			end
			ghost:Destroy()
			root.BackgroundTransparency = window.cardTransparency or 0
			if not cancelled and at and window.pullouts.Outside(at) then
				window.pullouts.Drop(section, at)
				showPull()
			elseif not cancelled and at then
				local middle = self.page.AbsolutePosition.X + self.page.AbsoluteSize.X / 2
				local target = self.single and section.column or (at.X < middle and 1 or 2)
				self:Move(section, target, at.Y)
				if window.onLayout then
					window.onLayout()
				end
			end
		end)
		window.scope:Connect(header.Activated, function()
			if moved then
				return
			end
			window:ClosePopups()
			section:SetCollapsed(body.Visible)
			if window.onLayout then
				window.onLayout()
			end
		end)
		return section
	end
	Tab.CreateSection = Tab.AddSection

	function Section:SetCollapsed(collapsed)
		local changed = self.collapsed ~= nil and self.collapsed ~= (collapsed == true)
		self.collapsed = collapsed == true
		self.Container.Visible = not self.collapsed
		self.chevron.Image = X.iconId(self.collapsed and "chevron-right" or "chevron-down")
		if changed then
			X.spin(self.chevron, self.collapsed and 90 or -90)
		end
	end

	function Section:SetVisible(visible)
		self.Root.Visible = visible == true
		self.tab:_canvas()
	end

	-- transparency is what the cards rest at, glass included; everything else reads it from the window
	function X.setCardAppearance(window, transparency, glow)
		window.cardTransparency, window.cardGlow = transparency, glow
		local glass = window.effects and window.effects.glassOn
		for _, section in ipairs(window.sections) do
			section.Root.BackgroundTransparency = transparency
			section.stroke.Transparency = glass and 0.65 or 0.7
			section.stroke.Thickness = 1
			X.bind(section.stroke, "Color", window.effects and window.effects.edgeSlot() or "Outline")
		end
		for _, tab in ipairs(window.tabs) do
			if tab.hero then
				tab.hero.Root.BackgroundTransparency = transparency
			end
		end
		-- Element glow lights only toggles and sliders
		X.refreshElementGlow(window)
	end
end
