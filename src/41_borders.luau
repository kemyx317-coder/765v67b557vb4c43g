-- Border styles for the window, the pulled-out cards, the island and the dashboard (Settings > Theme > Border).
-- One extra outline per surface, drawn over its hairline edge. A style only turns or fades a
-- gradient on that outline, and nothing runs while the style stands still or nothing is shown.
do
	local STYLES = { "None", "Flow", "Alive", "Frost" }
	X.BORDERS = STYLES

	local function points(list)
		local keys = {}
		for index = 1, #list, 2 do
			table.insert(keys, NumberSequenceKeypoint.new(list[index], list[index + 1]))
		end
		return NumberSequence.new(keys)
	end
	-- where a line shows along its gradient
	local FLOW = points({ 0, 0.9, 0.3, 0.9, 0.5, 0, 0.7, 0.9, 1, 0.9 })
	local FULL = NumberSequence.new(0)
	-- uneven on purpose, like ice that did not grow everywhere the same
	local ICE = points({
		0,
		0,
		0.09,
		0.5,
		0.16,
		0.05,
		0.27,
		0.7,
		0.36,
		0.1,
		0.48,
		0.55,
		0.57,
		0,
		0.68,
		0.65,
		0.77,
		0.1,
		0.88,
		0.5,
		1,
		0.05,
	})
	local WHITE = Color3.new(1, 1, 1)

	function X.borders(library, window)
		local self = { style = "None", list = {} }
		window.borders = self

		local function outline(entry, thickness)
			local line = X.make("UIStroke", {
				Thickness = thickness,
				Color = WHITE,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				BorderStrokePosition = Enum.BorderStrokePosition.Inner,
				LineJoinMode = Enum.LineJoinMode.Round,
			}, entry.frame)
			return line, X.make("UIGradient", {}, line)
		end

		local function paint(entry)
			local style, colors = self.style, X.colors
			local line, shade = entry.line, entry.shade
			entry.frame.Visible = style ~= "None"
			entry.soft.Visible = style == "Frost"
			line.Thickness, line.Transparency = 1.5, 0
			shade.Rotation = 45
			if style == "Flow" then
				shade.Color = ColorSequence.new(colors.Accent2, colors.Accent:Lerp(WHITE, 0.25))
				shade.Transparency = FLOW
			elseif style == "Alive" then
				line.Thickness = 2
				line.Transparency = 0.85
				shade.Color = ColorSequence.new(colors.Accent)
				shade.Transparency = FULL
			elseif style == "Frost" then
				line.Thickness = 2
				shade.Rotation = 25
				shade.Color = ColorSequence.new(WHITE, colors.Accent:Lerp(WHITE, 0.6))
				shade.Transparency = ICE
				entry.haze.Color = colors.Accent:Lerp(WHITE, 0.75)
			end
		end

		function self.Attach(host, radius)
			local entry = {}
			entry.frame = X.round(
				X.make("Frame", {
					Name = "Border",
					BackgroundTransparency = 1,
					Size = UDim2.fromScale(1, 1),
					ZIndex = 45,
				}, host),
				radius
			)
			entry.line, entry.shade = outline(entry, 1.5)
			entry.soft = X.round(
				X.make("Frame", {
					Name = "Haze",
					BackgroundTransparency = 1,
					Size = UDim2.fromScale(1, 1),
				}, entry.frame),
				radius
			)
			entry.haze = X.make("UIStroke", {
				Thickness = 6,
				Transparency = 0.88,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				BorderStrokePosition = Enum.BorderStrokePosition.Inner,
			}, entry.soft)
			table.insert(self.list, entry)
			entry.frame.Destroying:Connect(function()
				local at = table.find(self.list, entry)
				if at then
					table.remove(self.list, at)
				end
			end)
			paint(entry)
			return entry
		end

		local function repaint()
			for _, entry in ipairs(self.list) do
				paint(entry)
			end
		end
		function self.Set(style)
			self.style = table.find(STYLES, style) and style or "None"
			repaint()
		end
		window.scope:Add(X.paint(repaint))

		local nextStep, nextLook, live, level = 0, 0, false, 0.85
		window.scope:Connect(X.RunService.Heartbeat, function()
			local style = self.style
			if style ~= "Flow" and style ~= "Alive" then
				return
			end
			local now = os.clock()
			if now < nextStep then
				return
			end
			local still = X.instant or window.saver
			nextStep = now + (still and 0.5 or 1 / 30)
			if style == "Alive" then
				if now >= nextLook then
					nextLook, live = now + 0.5, X.anyRunning(library)
				end
				-- a slow breath while something runs, a quiet line while nothing does
				local goal = not live and 0.85 or still and 0.2 or 0.3 - math.cos(now * 1.6) * 0.22
				level = still and goal or level + (goal - level) * 0.12
			end
			for _, entry in ipairs(self.list) do
				if style == "Alive" then
					entry.line.Transparency = level
				elseif not still then
					entry.shade.Rotation = now * 40 % 360
				end
			end
		end)

		self.Attach(window.surface, 12)
		self.Attach(window.sidebar, 16)
		return self
	end
end
