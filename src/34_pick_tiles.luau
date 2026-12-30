-- Pick tiles: a dropdown shown as small pictures, so a look is chosen by seeing it.
-- The dropdown stays the one that holds, saves and checks the value; only its row is replaced.
do
	local GAP = 6

	-- config: Title, Columns, Height, Draw(tile, value) paints one tile
	function X.pickTiles(section, option, config)
		local window = section.window
		local list = option.Frame
		list.Visible = false
		local head = config.Title and 22 or 0
		local panel = section:AddPanel(head + config.Height)
		panel.Name = "PickTiles"
		if config.Title then
			X.make("TextLabel", {
				Text = config.Title,
				TextXAlignment = Enum.TextXAlignment.Left,
				Size = UDim2.new(1, 0, 0, 18),
				Theme = { TextColor3 = "Text" },
			}, panel)
		end
		-- search, reset and ShowWhen find the pictures instead of the hidden row
		for _, entry in ipairs(window.searchable) do
			if entry.row == list then
				entry.row = panel
			end
		end
		option.Frame, option.Root = panel, panel

		local tiles = {}
		local function mark()
			for value, tile in pairs(tiles) do
				local on = option.Value == value
				X.bind(tile.edge, "Color", on and "Accent" or "Outline")
				tile.edge.Transparency = on and 0 or 0.25
				tile.edge.Thickness = on and 2 or 1
			end
		end
		local function arrange()
			local height = math.max(config.Height, window:TouchTarget() or 0)
			local columns = config.Columns
			for index, value in ipairs(option.Values) do
				local column, line = (index - 1) % columns, math.floor((index - 1) / columns)
				tiles[value].button.Size = UDim2.new(1 / columns, -GAP * (columns - 1) / columns, 0, height)
				tiles[value].button.Position =
					UDim2.new(column / columns, column * GAP / columns, 0, head + line * (height + GAP))
			end
			local lines = math.ceil(#option.Values / columns)
			panel.Size = UDim2.new(1, 0, 0, head + math.max(0, lines * (height + GAP) - GAP))
		end
		local function build()
			for _, tile in pairs(tiles) do
				tile.button:Destroy()
			end
			table.clear(tiles)
			for _, value in ipairs(option.Values) do
				local button = X.round(
					X.make("TextButton", {
						Name = "Pick_" .. tostring(value),
						Text = "",
						ClipsDescendants = true,
						Theme = { BackgroundColor3 = "Element" },
					}, panel),
					7
				)
				local edge = X.stroke(button, "Outline", 0.25)
				edge.Name = "PickEdge"
				edge.BorderStrokePosition = Enum.BorderStrokePosition.Inner
				tiles[value] = { button = button, edge = edge }
				config.Draw(button, value)
				button.Activated:Connect(function()
					if option.Value ~= value then
						X.playSound(window, "click")
						option:SetValue(value)
					end
				end)
			end
			arrange()
			mark()
		end
		local setValues = option.SetValues
		function option:SetValues(...)
			local result = setValues(self, ...)
			build()
			return result
		end
		build()
		window:TrackTouch(panel, arrange)
		-- a silent change (a look that no longer fits) moves the mark too
		local setValue = option.SetValue
		function option:SetValue(...)
			local result = setValue(self, ...)
			mark()
			return result
		end
		return { Root = panel, Mark = mark }
	end

	-- the name under a picture, or alone in the middle of a tile
	function X.pickName(tile, text, alone)
		return X.make("TextLabel", {
			Name = "PickName",
			Text = text,
			TextSize = 12,
			Weight = Enum.FontWeight.Medium,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Position = alone and UDim2.fromOffset(4, 0) or UDim2.new(0, 4, 1, -20),
			Size = alone and UDim2.new(1, -8, 1, 0) or UDim2.new(1, -8, 0, 16),
			Theme = { TextColor3 = "Text" },
		}, tile)
	end

	-- The public control: a choice made from pictures.
	-- config: Title, Values, Default, Columns, Height, Save, Callback, and Draw(tile, value) for the
	-- picture above the name. Without Draw every tile is just its name. SetValue(nil) marks none.
	function X.Section:AddPictures(id, config)
		local option = self:AddDropdown(id, {
			Title = config.Title,
			Description = config.Description,
			Values = config.Values,
			Default = config.Default,
			AllowNull = true,
			Save = config.Save,
			Callback = config.Callback,
		})
		option.Pictures = X.pickTiles(self, option, {
			Title = config.Title,
			Columns = config.Columns or 4,
			Height = config.Height or (config.Draw and 54 or 30),
			Draw = function(tile, value)
				if config.Draw then
					local ok, problem = pcall(config.Draw, tile, value)
					if not ok then
						X.report("AddPictures", problem)
					end
				end
				X.pickName(tile, value, config.Draw == nil)
			end,
		})
		return option
	end

	-- a theme in its own colours: a card with a line of text and a switch that is on
	function X.drawTheme(tile, name, colours)
		X.unbind(tile, "BackgroundColor3")
		tile.BackgroundColor3 = colours.Background
		local function part(parent, colour, position, size, radius)
			local frame = X.make("Frame", { Position = position, Size = size }, parent)
			frame.BackgroundColor3 = colour
			return X.round(frame, radius)
		end
		local card = part(tile, colours.Element, UDim2.fromOffset(6, 6), UDim2.new(1, -12, 0, 18), 5)
		part(card, colours.DimText, UDim2.new(0, 6, 0.5, -1), UDim2.new(0.38, 0, 0, 3), 2)
		part(card, colours.Accent, UDim2.new(1, -21, 0.5, -4), UDim2.fromOffset(15, 8), 4)
		local label = X.pickName(tile, name)
		X.unbind(label, "TextColor3")
		label.TextColor3 = colours.Text
	end

	-- a small window in one of the styles
	function X.drawStyle(tile, name)
		local small = X.make("Frame", {
			Position = UDim2.new(0.5, -17, 0, 8),
			Size = UDim2.fromOffset(34, 20),
			Theme = { BackgroundColor3 = name == "Glass" and "Text" or "Background" },
		}, tile)
		if name ~= "Sharp" then
			X.round(small, name == "Glass" and 8 or 5)
		end
		if name == "Glass" then
			X.make("UIGradient", {
				Rotation = 60,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.45),
					NumberSequenceKeypoint.new(1, 0.92),
				}),
			}, small)
		end
		local slot = name == "Neon" and "Accent" or name == "Glass" and "Text" or "DimText"
		X.stroke(small, slot, name == "Glass" and 0.4 or name == "Neon" and 0 or 0.5)
		X.pickName(tile, name)
	end
end
