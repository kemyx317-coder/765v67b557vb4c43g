-- Pull-out cards: a card dragged out of the menu (or sent out with its corner button) stays on
-- screen as its own small window, also while the menu is hidden. The real card moves, nothing is
-- copied, so every control keeps working; a slim row in its tab brings it back.
do
	local EDGE = 6 -- kept free along the screen's edges
	local SNAP = 18
	local AWAY = 0.45 -- how see-through a card is while the pointer is elsewhere

	function X.pullouts(window)
		local self = { list = {} }
		window.pullouts = self
		-- above the menu, below its popups
		local layer = X.make("Frame", {
			Name = "PulledCards",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 6,
		}, window.gui)

		local function changed()
			if window.onLayout then
				window.onLayout()
			end
		end

		-- keeps a card on the screen; close to an edge it lines up with it
		local function put(out, at, snap)
			local view = window:Viewport()
			local size = Vector2.new(out.frame.Size.X.Offset, out.frame.Size.Y.Offset) * window.scale
			local function axis(value, length, total)
				local last = math.max(EDGE, total - length - EDGE)
				value = math.clamp(value, EDGE, last)
				if snap and value - EDGE < SNAP then
					return EDGE
				elseif snap and last - value < SNAP then
					return last
				end
				return value
			end
			out.at = Vector2.new(axis(at.X, size.X, view.X), axis(at.Y, size.Y, view.Y))
			out.frame.Position = UDim2.fromOffset(out.at.X, out.at.Y)
		end
		-- a long card scrolls inside its own window
		local function fit(out)
			local height = out.section.Root.AbsoluteSize.Y / window.scale
			local most = window:Viewport().Y * 0.6 / window.scale
			out.frame.Size = UDim2.fromOffset(out.width, math.max(36, math.min(height, most)))
			out.scroll.CanvasSize = UDim2.fromOffset(0, height)
			out.scroll.ScrollingEnabled = height > most
			put(out, out.wanted)
		end
		local function fade(out, away)
			-- Liquid Glass has its own see-through look
			if window.effects.glassOn or window:TouchTarget() then
				away = false
			end
			local rest = window.effects.glassOn and out.section.Root.BackgroundTransparency
				or window.cardTransparency
				or 0
			X.tween(out.section.Root, 0.25, { BackgroundTransparency = away and AWAY or rest })
			X.tween(out.frame, 0.25, { BackgroundTransparency = away and 1 or 0.08 })
		end

		function self.Back(section, quiet)
			local out = section.out
			if not out then
				return
			end
			window:ClosePopups()
			section.out = nil
			table.remove(self.list, table.find(self.list, out))
			X.stopMotion(section.Root)
			if not window.effects.glassOn then
				section.Root.BackgroundTransparency = window.cardTransparency or 0
			end
			section.Root.Parent = section.tab.columns[section.column]
			out.scope:Destroy()
			section.tab:_renumber()
			section.tab:_canvas()
			section.pullIcon.Image = X.iconId("maximize")
			section.showPull()
			if not quiet then
				changed()
			end
		end

		-- at: the card's top left corner in screen pixels
		function self.Out(section, at, quiet)
			if section.out then
				put(section.out, at, true)
				return
			end
			window:ClosePopups()
			-- a phone has room for one
			if window:IsNarrow() then
				while self.list[1] do
					self.Back(self.list[1].section, true)
				end
			end
			local root = section.Root
			local wide = root.AbsoluteSize.X / window.scale
			local out = {
				section = section,
				scope = X.scope(),
				width = math.clamp(wide > 0 and math.floor(wide) or 280, 230, 300),
				wanted = at,
			}
			section.out = out
			table.insert(self.list, out)
			out.frame = X.round(
				X.make("Frame", {
					Name = "Pulled_" .. section.title,
					Size = UDim2.fromOffset(out.width, 40),
					BackgroundTransparency = 0.08,
					Visible = root.Visible,
					Theme = { BackgroundColor3 = "Background" },
				}, layer),
				12
			)
			out.zoom = X.make("UIScale", { Scale = window.scale }, out.frame)
			out.scroll = X.make("ScrollingFrame", {
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				CanvasSize = UDim2.fromOffset(0, 0),
				ScrollBarImageTransparency = 0.3,
				Theme = { ScrollBarImageColor3 = "Outline" },
			}, out.frame)
			-- the row left behind in the tab
			out.stub = X.round(
				X.make("TextButton", {
					Name = "PulledRow",
					Text = "Put back: " .. section.title,
					TextSize = 12,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Size = UDim2.new(1, 0, 0, window:TouchTarget() or 34),
					LayoutOrder = root.LayoutOrder,
					BackgroundTransparency = 0.5,
					Theme = { BackgroundColor3 = "Panel", TextColor3 = "DimText" },
				}, root.Parent),
				10
			)
			window.borders.Attach(out.frame, 12)
			out.scope:Add(out.frame)
			out.scope:Add(out.stub)
			out.scope:Connect(out.stub.Activated, function()
				X.playSound(window, "click")
				self.Back(section)
			end)
			root.Parent = out.scroll
			section.pullIcon.Image = X.iconId("x")
			section.showPull()
			out.scope:Connect(root:GetPropertyChangedSignal("AbsoluteSize"), function()
				fit(out)
			end)
			out.scope:Connect(root:GetPropertyChangedSignal("Visible"), function()
				out.frame.Visible = root.Visible
				out.stub.Visible = root.Visible
			end)
			out.scope:Connect(out.scroll:GetPropertyChangedSignal("CanvasPosition"), function()
				window:ClosePopups()
			end)
			out.scope:Connect(out.frame.MouseEnter, function()
				fade(out, false)
			end)
			out.scope:Connect(out.frame.MouseLeave, function()
				fade(out, true)
			end)
			fit(out)
			put(out, at, true)
			out.wanted = out.at
			section.tab:_canvas()
			if not quiet then
				X.pop(out.zoom, 0.94, window.scale, 0.2)
				changed()
			end
		end

		-- a pulled card dragged by its header
		function self.Move(section, start, delta, ended)
			local out = section.out
			put(out, start + Vector2.new(delta.X, delta.Y), ended)
			out.wanted = out.at
			if ended then
				changed()
			end
		end

		-- the button in a card's corner: sends the card out beside the menu, or back
		function self.Switch(section)
			if section.out then
				self.Back(section)
				return
			end
			local root, view = window.root, window:Viewport()
			local origin = layer.AbsolutePosition
			local left = root.AbsolutePosition.X - origin.X
			local right = left + root.AbsoluteSize.X
			local width = section.Root.AbsoluteSize.X
			local y = section.Root.AbsolutePosition.Y - origin.Y
			-- the side with more room
			local x = view.X - right >= left and right + 10 or left - width - 10
			self.Out(section, Vector2.new(x, y))
		end

		function self.Drop(section, point)
			local origin = layer.AbsolutePosition
			local width = section.Root.AbsoluteSize.X
			self.Out(section, Vector2.new(point.X - origin.X - width / 2, point.Y - origin.Y - 18))
		end
		-- true when the pointer is off the menu
		function self.Outside(point)
			return not X.inside(window.root, point)
		end

		-- the screen or the interface scale changed
		function self.Refresh()
			for _, out in ipairs(self.list) do
				X.stopMotion(out.zoom)
				out.zoom.Scale = window.scale
				fit(out)
			end
		end

		-- saved as a share of the screen, so another window size puts it in the same place
		function self.Saved(section)
			local out, view = section.out, window:Viewport()
			return out and { x = out.wanted.X / view.X, y = out.wanted.Y / view.Y } or nil
		end
		function self.Restore(section, saved)
			if type(saved) == "table" and X.finite(saved.x) and X.finite(saved.y) then
				local view = window:Viewport()
				self.Out(section, Vector2.new(saved.x * view.X, saved.y * view.Y), true)
			end
		end
		return self
	end
end
