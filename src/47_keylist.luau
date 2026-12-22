-- The keybind list: a small panel over the game that lists every key the panel has bound.
-- Each row is a dot, the feature's name and its key; the dot takes the accent while that
-- feature is on. Off by default (Settings → Menu → Keybind list). Drag it by its title; the
-- spot is saved with the other interface choices. Hidden while the menu covers the screen.
do
	local WIDTH, ROW, HEAD = 196, 22, 30

	function X.keyList(library, window)
		local scope = window.scope
		local self = { enabled = false }
		window.keyList = self

		local panel = X.round(
			X.make("Frame", {
				Name = "KeybindList",
				Visible = false,
				Active = true,
				Size = UDim2.fromOffset(WIDTH, HEAD),
				ZIndex = 5,
				Theme = { BackgroundColor3 = "Panel" },
			}, window.noticeLayer),
			10
		)
		X.stroke(panel, "Outline", 0.3)
		window.effects.addGlass(panel, 10, "float")
		local scaler = X.make("UIScale", {}, panel)
		-- glass adds its own children, so the rows live in an inner frame with the layout
		local inner = X.make("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 5,
		}, panel)
		local head = X.make("TextButton", {
			Name = "KeybindListHead",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, HEAD),
			ZIndex = 5,
		}, inner)
		X.make("TextLabel", {
			Text = "Keybinds",
			Weight = Enum.FontWeight.SemiBold,
			Display = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(1, -24, 1, 0),
			ZIndex = 5,
			Theme = { TextColor3 = "Text" },
		}, head)
		X.make("Frame", {
			Position = UDim2.fromOffset(12, HEAD - 1),
			Size = UDim2.new(1, -24, 0, 1),
			ZIndex = 5,
			Theme = { BackgroundColor3 = "Outline" },
		}, inner)

		local rows = {}
		local function rowAt(index)
			local row = rows[index]
			if row then
				return row
			end
			local frame = X.make("Frame", {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(0, HEAD + 4 + (index - 1) * ROW),
				Size = UDim2.new(1, 0, 0, ROW),
				ZIndex = 5,
			}, inner)
			local dot = X.round(
				X.make("Frame", {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 12, 0.5, 0),
					Size = UDim2.fromOffset(6, 6),
					ZIndex = 5,
					Theme = { BackgroundColor3 = "DimText" },
				}, frame),
				3
			)
			local name = X.make("TextLabel", {
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Position = UDim2.fromOffset(26, 0),
				Size = UDim2.new(1, -90, 1, 0),
				ZIndex = 5,
				Theme = { TextColor3 = "Text" },
			}, frame)
			-- the key in a small cap, like the keybind control itself
			local key = X.round(
				X.make("TextLabel", {
					TextSize = 11,
					Weight = Enum.FontWeight.Medium,
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -12, 0.5, 0),
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, 16),
					BackgroundTransparency = 0,
					ZIndex = 5,
					Theme = { BackgroundColor3 = "Element", TextColor3 = "DimText" },
				}, frame),
				4
			)
			X.pad(key, 6, 0, 6, 0)
			X.make("UISizeConstraint", { MinSize = Vector2.new(20, 0), MaxSize = Vector2.new(64, 16) }, key)
			row = { frame = frame, dot = dot, name = name, key = key }
			rows[index] = row
			return row
		end

		-- every key the panel has bound, in the order the controls were made. The library's
		-- own keys (the menu key) are Local and left out; a panel's keys saved with the
		-- interface (Interface) are listed like any other
		local function bound()
			local list = {}
			for _, id in ipairs(library.order) do
				local option = library.Options[id]
				if
					option
					and option.Type == "Keybind"
					and not option.Local
					and option.Value ~= nil
					and option.Value ~= "None"
				then
					table.insert(list, option)
				end
			end
			return list
		end

		-- where it sits, in screen pixels; nil means the default spot at the left middle
		local spot
		local function place(height)
			local view = window:Viewport()
			local scale = window.scale or 1
			local width = WIDTH * scale
			local x, y
			if spot then
				x, y = spot.X, spot.Y
			else
				x, y = 16, view.Y / 2 - height * scale / 2
			end
			x = math.clamp(x, 0, math.max(0, view.X - width))
			y = math.clamp(y, 0, math.max(0, view.Y - height * scale))
			panel.Position = UDim2.fromOffset(x, y)
		end

		local lastCount
		local function render()
			local list = self.enabled and bound() or {}
			local shown = #list > 0 and not window.modal and not window:Covered()
			panel.Visible = shown
			if not shown then
				return
			end
			for index, option in ipairs(list) do
				local row = rowAt(index)
				row.frame.Visible = true
				local toggle = option.Toggle
				row.name.Text = toggle and toggle.Title or option.Title
				row.key.Text = option.Value
				X.bind(
					row.dot,
					"BackgroundColor3",
					(toggle and toggle.Value == true) and "Accent" or "DimText"
				)
			end
			for index = #list + 1, #rows do
				rows[index].frame.Visible = false
			end
			local height = HEAD + 8 + #list * ROW
			if #list ~= lastCount then
				lastCount = #list
				panel.Size = UDim2.fromOffset(WIDTH, height)
			end
			scaler.Scale = window.scale or 1
			place(height)
		end
		self.Refresh = render

		function self:SetEnabled(enabled)
			self.enabled = enabled == true
			render()
		end
		function self:GetPosition()
			return spot and { x = spot.X, y = spot.Y } or nil
		end
		function self:SetPosition(saved)
			if type(saved) == "table" and tonumber(saved.x) and tonumber(saved.y) then
				spot = Vector2.new(tonumber(saved.x), tonumber(saved.y))
			else
				spot = nil
			end
			render()
		end

		-- drag by the title; the new spot is saved
		local from
		X.drag(scope, head, function()
			from = panel.AbsolutePosition - window.noticeLayer.AbsolutePosition
		end, function(delta)
			if from then
				spot = Vector2.new(from.X + delta.X, from.Y + delta.Y)
				render()
			end
		end, function()
			from = nil
			if window.configs and window.configs.dirty then
				window.configs.dirty()
			end
		end)

		local nextRender = 0
		scope:Connect(X.RunService.Heartbeat, function()
			local now = os.clock()
			if now >= nextRender then
				nextRender = now + (window.saver and 1 or 0.25)
				render()
			end
		end)
		return self
	end
end
