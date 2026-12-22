-- The Discord banner across the top of Home: the EXORION wordmark and the Discord icon as solid
-- 3D shapes drawn in characters, like the Exorion desktop app.
--
-- Built to cost next to nothing:
--   * a shape is six TextLabels (three shades, odd and even rows), never one object per character
--   * a view of a shape is worked out once and kept, so the sway only swaps ready strings
--   * new views are worked out in slices of a millisecond or less, less still at a high frame rate
--   * it steps at most 20 times a second (8 on a slow device) and not at all while Home is off screen
--   * Reduce UI motion and Performance saver show one still view
do
	-- bitmaps from assets/render_banner_shapes.html; one hex digit is four pixels, left to right.
	-- depth: half the thickness, in bitmap pixels
	local SHAPES = {
		word = {
			width = 224,
			height = 44,
			depth = 5,
			hex = "0000000000000000000000000000000000000000000000000000000001fff80000000000000000000000000000000000000000000000000003fff00000000000000000000000000000000000000000000000000007ffe0000000000000000000000000000000000000000000000000000fffc0000000000000000000000000000000000000000000000000001f8000000000000000000000000000000000000000000000000000003f0000000000000000000000000000000000000000000000000000007e0000000000000000000000000000000000000000000000000000007c00000000000000000003fc0000000000000000ff00000000000000780001fffff8ff807fc03fff800fffff007f800fffe003fc01fe0000780003fffff07fc0ff80ffffe00fffffc07f803ffff803fe01fe0000780003fffff07fc1ff01fffff01fffffc0ff807ffffc07fe01fe0000780003fffff03fe3fe03fffff01fffffe0ff00fffffc07ff01fe0000780003fc00003fe3fc07fffff81fe07fe0ff01fffffe07ff81fc0000780007fc00001fe7f80ff80ff81fe03fe0ff03fe03fe07ff83fc0000700007fc00001ffff01ff007f83fe03fc1ff07fc01fe0fffc3fc0000600007f800000fffe01fe007f83fe03fc1ff07f801fe0fffc3fc0000400007ffffc007ffc03fe007f83fc0ff81fe0ff801fe0fffe3f80000000007ffffc007ff803fc007f83fffff81fe0ff001fe0fffe7f8000000000fffff8007ff803fc007f83ffffe01fe0ff001fe0ffff7f8000000000fffff8007ff807fc007f87ffffc03fe1ff001fe1feffff8000000000ff800000fff807fc00ff87ffff003fc1ff003fe1fe7fff8000000000ff000001fffc07fc00ff07f9ff803fc1ff003fc1fe3fff0000000001ff000003fffc07fc01ff07f8ffc03fc1ff007fc1fc3fff0000000001ff000007fbfe07fc01fe07f87fe07fc1ff007f83fc1fff0000000001fe00000ff9ff07fe07fe0ff87fe07fc0ff81ff83fc1fff0000000001fffff81ff1ff03fffffc0ff03fe07f80ffffff03fc0ffe0000200001fffff83fe0ff83fffff80ff03ff07f80fffffe03fc0ffe0000600003fffff87fc0ff81fffff00ff01ff07f807ffffc03f807fe0000e00003fffff8ff807fc0ffffc01ff01ff0ff803ffff007f803fe0001e00003fffff1ff007fc03fff001fe01ff8ff000fffc007f803fe0001e000000000000000000003f00000000000000000fc00000000000001e0000000000000000000000000000000000000000000000000000001e0000000000000000000000000000000000000000000000000000001e0000000000000000000000000000000000000000000000000000001e0000000000000000000000000000000000000000000000000000003e0000000000000000000000000000000000000000000000000000007e000000000000000000000000000000000000000000000000000000fc000000000000000000000000000000000000000000000000000001f80000000000000000000000000000000000000000000000000003fff00000000000000000000000000000000000000000000000000007ffe0000000000000000000000000000000000000000000000000000fffc0000000000000000000000000000000000000000000000000001fff8000000000000000000000000000000000000000000000000000000000",
		},
		icon = {
			width = 72,
			height = 72,
			depth = 7,
			face = 26, -- the middle that is brighter than the frame around it
			hex = "0000000000000000000000000000000000000003ffffffffffc000001ffffffffffff800003f8000000001fc0000f800000000001f0001e00000000000078003c0000000000003c00780000000000001e00700000000000000e00e00000000000000701c00000000000000381c000000000000003818000000000000001838000000000000001c38000000000000001c38000000000000001c30000000000000000c30000000000000000c30000000000000000c3000003c003c00000c300001fe007f80000c300007ffffffe0000c30000ffffffff0000c30001ffffffff8000c30001ffffffff8000c30003ffffffffc000c30003ffffffffc000c30007ffffffffe000c30007ffffffffe000c3000ffffffffff000c3000ffffffffff000c3000ffffffffff000c3001ffffffffff800c3001ffc1ff83ff800c3001ff80ff01ff800c3003ff80ff01ffc00c3003ff807e01ffc00c3003ff807e01ffc00c3003ff80ff01ffc00c3003ff80ff01ffc00c3003ffc1ff83ffc00c3003ffe3ffc7ffc00c3003ffffffffffc00c3003ffffffffffc00c3003ffffffffffc00c3003ffffffffffc00c3003ff3ffffcffc00c3001ff8ffff1ff800c3000ffe03c07ff000c30003fe00007fc000c30000fe00007f0000c300003c00003c0000c30000000000000000c30000000000000000c38000000000000001c38000000000000001c38000000000000001c1800000000000000181c00000000000000381c00000000000000380e00000000000000700700000000000000e00780000000000001e003c0000000000003c001e00000000000078000f800000000001f00003f8000000001fc00001ffffffffffff8000003ffffffffffc000000000000000000000000000000000000000",
		},
	}
	local FONT = "rbxasset://fonts/families/RobotoMono.json"
	local HEIGHT = 104
	local PITCH = 3 -- pixels between two rows of characters
	local TURN = 0.05 -- views are kept per this many radians
	local HOLD = 6.7 -- seconds the icon can be held before it bursts
	local CLICK = 0.35
	local SPACE, BREAK = 32, 10
	local SOLID = { string.byte("#%@#%#@%", 1, -1) }
	local EDGE = { string.byte(":+*", 1, -1) } -- one, two or three of the cell's four corners filled
	local SIDE = { string.byte("=-:", 1, -1) } -- the sides, nearest layer first

	local function pixels(shape)
		if not shape.bits then
			local bits = buffer.create(shape.width * shape.height)
			for index = 1, #shape.hex do
				local digit = tonumber(shape.hex:sub(index, index), 16)
				for place = 0, 3 do
					if bit32.btest(digit, bit32.rshift(8, place)) then
						buffer.writeu8(bits, (index - 1) * 4 + place, 1)
					end
				end
			end
			shape.bits = bits
		end
		return shape.bits
	end

	-- a grid of characters split into labels: `shades` colours, each as odd and even rows, because a
	-- label's lines cannot sit closer together than its text size
	local function sheet(parent, shades, zindex)
		local self = { labels = {}, columns = 0, rows = 0 }
		self.frame = X.make("Frame", {
			Name = "Sheet",
			BackgroundTransparency = 1,
			ZIndex = zindex,
		}, parent)
		for index = 1, shades * 2 do
			-- not X.make: these keep their own font and size whatever the user picks in Settings
			local label = Instance.new("TextLabel")
			label.Name = "Rows"
			label.BackgroundTransparency = 1
			label.BorderSizePixel = 0
			label.FontFace = Font.new(FONT, Enum.FontWeight.Bold)
			label.TextXAlignment = Enum.TextXAlignment.Left
			label.TextYAlignment = Enum.TextYAlignment.Top
			label.Text = ""
			-- an outline in the same colour fills the gaps between characters, so shapes look solid
			label.TextStrokeTransparency = 0.65
			label.ZIndex = zindex
			label.Parent = self.frame
			self.labels[index] = label
		end
		function self.resize(columns, rows, cell)
			self.columns, self.rows = columns, rows
			self.half = math.ceil(rows / 2)
			self.stride = columns + 1
			self.frame.Size = UDim2.fromOffset(columns * cell.width, rows * cell.height)
			self.pages = {}
			for index, label in ipairs(self.labels) do
				label.TextSize = cell.size
				label.Position = UDim2.fromOffset(0, index % 2 == 0 and cell.height or 0)
				label.Size = UDim2.new(1, 24, 1, 24)
				self.pages[index] = buffer.create(self.stride * self.half)
			end
		end
		function self.clear()
			for _, page in ipairs(self.pages) do
				buffer.fill(page, 0, SPACE)
				for line = 1, self.half do
					buffer.writeu8(page, line * self.stride - 1, BREAK)
				end
			end
		end
		function self.put(shade, column, row, character)
			local page = self.pages[(shade - 1) * 2 + row % 2 + 1]
			buffer.writeu8(page, row // 2 * self.stride + column, character)
		end
		function self.take()
			local texts = table.create(#self.pages)
			for index, page in ipairs(self.pages) do
				-- blanks at the end of a line are never seen, only laid out
				texts[index] = buffer.tostring(page):gsub(" +\n", "\n")
			end
			return texts
		end
		function self.show(texts)
			if self.shown == texts then
				return
			end
			self.shown = texts
			for index, label in ipairs(self.labels) do
				if label.Text ~= texts[index] then
					label.Text = texts[index]
				end
			end
		end
		return self
	end

	-- One view of a shape, as a job that `advance` works on until it is done: for every character the
	-- slab is looked up from the front layer to the back one, so there are no holes at any angle.
	-- `wave` lifts and lights a column.
	local function begin(shape, target, cell, zoom, yaw, pitch, wave)
		target.clear()
		return {
			shape = shape,
			target = target,
			column = 0,
			stepX = cell.width / zoom,
			stepY = cell.height / zoom,
			yaw = yaw,
			cosYaw = math.cos(yaw),
			sinYaw = math.sin(yaw),
			cosPitch = math.cos(pitch),
			sinPitch = math.sin(pitch),
			wave = wave,
		}
	end
	local LAYERS = { 1, 1, 1 / 3, -1 / 3, -1 } -- the front twice: its left and right halves
	local NUDGE = { -0.25, 0.25, 0, 0, 0 }
	-- returns the texts when the view is finished, nil when `untilTime` came first
	local function advance(job, untilTime)
		local shape, target = job.shape, job.target
		local bits, width, height = pixels(shape), shape.width, shape.height
		local read, floor = buffer.readu8, math.floor
		local rows, columns = target.rows, target.columns
		local stepX, stepY = job.stepX, job.stepY
		local slope = 1 / job.cosPitch
		local pace = stepY * slope -- bitmap rows per character row
		local face = shape.face
		local at, base = table.create(5, 0), table.create(5, 0)
		while job.column < columns do
			local column = job.column
			local x = (column + 0.5 - columns / 2) * stepX
			local lift = job.wave and job.wave(x) or 0
			local touched = false
			for layer = 1, 5 do
				local z = shape.depth * LAYERS[layer]
				local u = (x + NUDGE[layer] * stepX - z * job.sinYaw) / job.cosYaw
				local source = floor(u + width / 2)
				local inside = source >= 0 and source < width
				touched = touched or inside
				at[layer] = inside and source or -1
				base[layer] = (
					(0.5 - rows / 2) * stepY
					+ lift * 5
					+ (z * job.cosYaw - u * job.sinYaw) * job.sinPitch
				)
						* slope
					+ height / 2
			end
			if touched then
				local left, right, leftBase, rightBase = at[1], at[2], base[1], base[2]
				-- lit from the upper left; turning the shape moves the light across it
				local light = 0.86 - x / width * (0.42 - job.yaw * 0.9) + lift * 0.6
				local inner = face and math.abs(x) < face
				local quarter = pace * 0.25
				for row = 0, rows - 1 do
					local down = row * pace
					local corners = 0
					if left >= 0 then
						local upper, lower =
							floor(leftBase + down - quarter), floor(leftBase + down + quarter)
						if upper >= 0 and upper < height then
							corners += read(bits, upper * width + left)
						end
						if lower >= 0 and lower < height then
							corners += read(bits, lower * width + left)
						end
					end
					if right >= 0 then
						local upper, lower =
							floor(rightBase + down - quarter), floor(rightBase + down + quarter)
						if upper >= 0 and upper < height then
							corners += read(bits, upper * width + right)
						end
						if lower >= 0 and lower < height then
							corners += read(bits, lower * width + right)
						end
					end
					if corners > 0 then
						local y = (row + 0.5 - rows / 2) * stepY
						local glow = light - y / height * 0.2 - (4 - corners) * 0.07
						if face then
							glow += inner and math.abs(y) < face and 0.2 or -0.24
						end
						local shade = glow > 0.86 and 3 or glow > 0.5 and 2 or 1
						local character = corners == 4 and SOLID[(column * 7 + row * 13) % #SOLID + 1]
							or EDGE[corners]
						target.put(shade, column, row, character)
					else
						for layer = 3, 5 do
							local source = at[layer]
							local line = floor(base[layer] + down)
							if
								source >= 0
								and line >= 0
								and line < height
								and read(bits, line * width + source) == 1
							then
								target.put(lift > 0.4 and 2 or 1, column, row, SIDE[layer - 2])
								break
							end
						end
					end
				end
			end
			job.column += 1
			if untilTime and os.clock() >= untilTime then
				break
			end
		end
		if job.column >= columns then
			return target.take()
		end
		return nil
	end

	function X.discordBanner(library, window, tab)
		local scope = window.scope
		local hero = X.round(
			X.make("Frame", {
				Name = "DiscordBanner",
				ClipsDescendants = true,
				BackgroundTransparency = window.cardTransparency or 0,
				Theme = { BackgroundColor3 = "Panel" },
			}, tab.page),
			12
		)
		X.stroke(hero, "Outline", 0.7).BorderStrokePosition = Enum.BorderStrokePosition.Inner
		-- a soft accent light behind the shapes
		local glow = X.round(
			X.make("Frame", { Size = UDim2.fromScale(1, 1), Theme = { BackgroundColor3 = "Accent" } }, hero),
			12
		)
		X.make("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.35, 1),
				NumberSequenceKeypoint.new(1, 0.86),
			}),
		}, glow)

		-- ---- words and the invite ----
		local title = X.make("TextLabel", {
			Name = "BannerTitle",
			Text = "Exorion",
			TextSize = 17,
			Weight = Enum.FontWeight.Bold,
			Display = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 4,
			Position = UDim2.fromOffset(16, 14),
			Size = UDim2.fromOffset(170, 20),
			Theme = { TextColor3 = "Text" },
		}, hero)
		local subtitle = X.make("TextLabel", {
			Name = "BannerSubtitle",
			Text = "Updates, support and new panels",
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 4,
			Position = UDim2.fromOffset(16, 35),
			Size = UDim2.fromOffset(190, 14),
			Theme = { TextColor3 = "DimText" },
		}, hero)
		local function invite()
			X.playSound(window, "click")
			window:Notify({
				Title = window.title,
				Content = X.copy(library:GetDiscordLink()) and "Discord invite copied."
					or "Clipboard unavailable.",
			})
		end
		local copy = X.round(
			X.make("TextButton", {
				Name = "CopyInvite",
				Text = "Copy invite",
				TextSize = 12,
				Weight = Enum.FontWeight.Medium,
				ZIndex = 5,
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 16, 1, -14),
				Size = UDim2.fromOffset(98, 28),
				Theme = { BackgroundColor3 = "Accent", TextColor3 = "Background" },
			}, hero),
			8
		)
		window:TrackTouch(copy, function(touch)
			copy.Size = UDim2.fromOffset(98, math.min(touch or 28, HEIGHT - 60))
		end)
		scope:Connect(copy.Activated, invite)

		-- ---- shapes ----
		-- a line of characters that is never seen: its real size gives the size of one character,
		-- which Roblox rounds to whole pixels differently at every interface scale
		local ruler = Instance.new("TextLabel")
		ruler.Name = "Ruler"
		ruler.BackgroundTransparency = 1
		ruler.TextTransparency = 1
		ruler.FontFace = Font.new(FONT, Enum.FontWeight.Bold)
		ruler.TextXAlignment = Enum.TextXAlignment.Left
		ruler.Text = ("#"):rep(100)
		ruler.Size = UDim2.fromOffset(600, 20)
		ruler.Parent = hero

		local function art(name, sway, tilt, reach)
			local item = { shape = SHAPES[name], sway = sway, tilt = tilt, reach = reach, views = {} }
			item.sheet = sheet(hero, 3, 2)
			item.sheet.frame.Name = name == "icon" and "DiscordIcon" or "Wordmark"
			item.sheet.frame.AnchorPoint = Vector2.new(0.5, 0.5)
			item.hit = X.make("TextButton", {
				Name = name == "icon" and "IconHit" or "WordmarkHit",
				BackgroundTransparency = 1,
				AnchorPoint = Vector2.new(0.5, 0.5),
				ZIndex = 4,
			}, hero)
			return item
		end
		local word = art("word", 0.1, 0.05, 0.12)
		local icon = art("icon", 0.28, 0.12, 0.3)
		local arts = { word, icon }
		local heroWidth, burst = 624, false
		local cell = { size = 8, width = 3.8, height = 4 }
		local pointer, wave, hold, blast
		local heat = 0

		local function shades()
			local colors = X.colors
			return {
				colors.Accent2:Lerp(colors.Panel, 0.35),
				colors.Accent,
				colors.Accent:Lerp(colors.Text, 0.72),
			}
		end
		local HEAT =
			{ Color3.fromRGB(255, 150, 50), Color3.fromRGB(255, 64, 52), Color3.fromRGB(255, 248, 236) }
		local function paint(item, amount)
			for shade, color in ipairs(shades()) do
				if amount > 0 then
					local hot = amount < 0.55 and HEAT[1] or amount < 0.88 and HEAT[2] or HEAT[3]
					color = color:Lerp(hot, math.min(1, amount * 1.2) * (0.55 + shade * 0.15))
				end
				for half = shade * 2 - 1, shade * 2 do
					item.sheet.labels[half].TextColor3 = color
					item.sheet.labels[half].TextStrokeColor3 = color
				end
			end
		end
		scope:Add(X.paint(function()
			paint(word, 0)
			paint(icon, 0)
		end))

		local function place(item, x, zoom, visible)
			local shape = item.shape
			-- room around the shape for its sides and for the wave
			local columns = math.ceil((shape.width + 10) * zoom / cell.width)
			local rows = math.ceil((shape.height + 10) * zoom / cell.height)
			item.zoom, item.x = zoom, x
			item.views, item.key, item.job = {}, nil, nil
			item.sheet.resize(columns, rows, cell)
			item.sheet.frame.Position = UDim2.new(0, x, 0.5, 0)
			item.hit.Position = UDim2.new(0, x, 0.5, 0)
			item.hit.Size = UDim2.fromOffset(shape.width * zoom, shape.height * zoom)
			item.sheet.frame.Visible, item.hit.Visible = visible, visible
			item.visible = visible
		end
		local function layout()
			local iconSize = 84
			local iconX = heroWidth - 18 - iconSize / 2
			local room = iconX - iconSize / 2 - 16 - 206 -- what is left between the words and the icon
			local wordWidth = math.min(300, room)
			place(icon, iconX, iconSize / icon.shape.width, not burst and heroWidth >= 300)
			place(
				word,
				iconX - iconSize / 2 - 16 - wordWidth / 2,
				math.max(wordWidth, 40) / word.shape.width,
				wordWidth >= 170
			)
		end

		-- true when the size of a character changed. A label's text is always a whole number of real
		-- pixels tall (TextSize is a whole number, and its product with the interface scale is
		-- rounded down), so the size is picked to come out even: odd rows then sit exactly halfway.
		local seen = {}
		local function measure()
			local scale = window.uiScale and tonumber(window.uiScale.Scale) or 1
			local bounds = ruler.TextBounds
			local wide, tall = bounds and bounds.X or 0, bounds and bounds.Y or 0
			if scale == seen.scale and wide == seen.wide and tall == seen.tall then
				return false
			end
			seen.scale, seen.wide, seen.tall = scale, wide, tall
			local even = math.max(6, 2 * math.floor(PITCH * scale + 0.5))
			cell.size = math.ceil(even / scale - 0.001)
			ruler.TextSize = cell.size
			local real = tall > 0 and tall or math.floor(cell.size * scale + 0.001)
			cell.height = real / 2 / scale
			cell.width = (wide > 0 and wide / 100 or real * 0.48) / scale
			return true
		end

		-- shows the view for these angles; a view that is not there yet is started and shown when done
		local function face(item, yaw, pitch)
			local a, b = math.floor(yaw / TURN + 0.5), math.floor(pitch / TURN + 0.5)
			local key = a * 100 + b
			if key == item.key then
				return
			end
			local view = item.views[key]
			if view then
				item.key = key
				item.sheet.show(view)
			elseif not item.job then
				item.job = begin(item.shape, item.sheet, cell, item.zoom, a * TURN, b * TURN)
				item.job.key = key
			end
		end
		-- works on whatever view is being made, for a small part of this frame
		local function work(dt)
			local untilTime = os.clock() + math.clamp(dt * 0.06, 0.0003, 0.001)
			for _, item in ipairs(arts) do
				local job = item.job
				local view = job and advance(job, untilTime)
				if view then
					item.job = nil
					item.key = job.key
					if job.key then
						item.views[job.key] = view
					end
					item.sheet.show(view)
				end
			end
		end

		-- ---- the burst: the icon's own characters fly apart ----
		local function explode(now)
			burst, hold, heat = true, nil, 0
			local pieces = {}
			local source = icon.sheet
			for index in ipairs(source.pages) do
				local text = source.shown and source.shown[index] or ""
				for at = 1, #text do
					local byte = text:byte(at)
					if byte ~= SPACE and byte ~= BREAK and (at + index) % 2 == 0 then
						local column = (at - 1) % source.stride
						local row = (at - 1) // source.stride * 2 + (index - 1) % 2
						local x = (column - source.columns / 2) * cell.width
						local y = (row - source.rows / 2) * cell.height
						local away = math.max(6, math.sqrt(x * x + y * y))
						local speed = 90 + math.random() * 260
						table.insert(pieces, {
							x = icon.x + x,
							y = HEIGHT / 2 + y,
							vx = x / away * speed + (math.random() - 0.5) * 90,
							vy = y / away * speed - 60 - math.random() * 110,
							byte = byte,
							shade = math.random() < 0.6 and 1 or 2,
							life = 0.7 + math.random() * 0.8,
						})
					end
				end
			end
			icon.sheet.frame.Visible, icon.hit.Visible, icon.visible = false, false, false
			local field = sheet(hero, 2, 3)
			field.frame.Name = "Burst"
			field.resize(math.floor(heroWidth / cell.width), math.floor(HEIGHT / cell.height), cell)
			for index, label in ipairs(field.labels) do
				label.TextColor3 = index <= 2 and HEAT[1] or HEAT[3]
				label.TextStrokeColor3 = label.TextColor3
			end
			local ring = X.round(
				X.make("Frame", {
					BackgroundTransparency = 1,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0, icon.x, 0.5, 0),
					Size = UDim2.fromOffset(20, 20),
					ZIndex = 3,
				}, hero),
				400
			)
			local edge = X.stroke(ring, "Accent", 0, 3)
			X.tween(ring, 0.7, { Size = UDim2.fromOffset(420, 420) })
			X.tween(edge, 0.7, { Transparency = 1 })
			blast = { pieces = pieces, field = field, ring = ring, last = now }
			wave = { from = word.shape.width / 2, at = now }
			window:Notify({
				Title = window.title,
				Content = "You held it too long. Run the panel again to rebuild the icon.",
			})
		end
		local function fly(now)
			local dt = math.min(0.05, now - blast.last)
			blast.last = now
			local field, alive = blast.field, 0
			field.clear()
			for _, piece in ipairs(blast.pieces) do
				piece.life -= dt
				if piece.life > 0 then
					alive += 1
					piece.vy += 620 * dt
					piece.x += piece.vx * dt
					piece.y += piece.vy * dt
					if piece.y > HEIGHT - 6 and piece.vy > 0 then
						piece.y, piece.vy, piece.vx = HEIGHT - 6, -piece.vy * 0.35, piece.vx * 0.7
					end
					local column, row = piece.x // cell.width, piece.y // cell.height
					if column >= 0 and row >= 0 and column < field.columns and row < field.rows then
						field.put(piece.shade, column, row, piece.life < 0.25 and 46 or piece.byte)
					end
				end
			end
			field.show(field.take())
			if alive == 0 then
				field.frame:Destroy()
				blast.ring:Destroy()
				blast = nil
			end
		end

		-- ---- pointer ----
		local function follow(input)
			if input.UserInputType == Enum.UserInputType.MouseMovement then
				local at = hero.AbsolutePosition
				pointer = Vector2.new(input.Position.X - at.X, input.Position.Y - at.Y) / (window.scale or 1)
			end
		end
		for _, object in ipairs({ hero, word.hit, icon.hit }) do
			scope:Connect(object.InputChanged, follow)
		end
		scope:Connect(hero.MouseLeave, function()
			pointer = nil
		end)
		scope:Connect(word.hit.Activated, function(input)
			X.playSound(window, "tick")
			if X.instant then
				return
			end
			local from = 0
			if input and input.Position then
				local middle = hero.AbsolutePosition.X + word.x * (window.scale or 1)
				from = (input.Position.X - middle) / (window.scale or 1) / word.zoom
			end
			wave = { from = from, at = os.clock() }
		end)
		-- a click copies the invite; holding it heats the icon until it bursts
		X.drag(scope, icon.hit, function()
			hold = { at = os.clock() }
		end, function(delta)
			if hold and delta.Magnitude > 24 then
				hold = nil
			end
		end, function(cancelled)
			local held = hold
			hold = nil
			if held and not cancelled and os.clock() - held.at < CLICK then
				invite()
			end
		end)

		-- ---- one step ----
		local nextStep, started = 0, os.clock()
		local function step(now)
			if measure() then
				layout()
			end
			local still = X.instant
			-- the wave: letters lift and light up as it rolls out from the click
			if wave and (still or not word.visible or (now - wave.at) * 260 > 250) then
				wave, word.key, word.job = nil, nil, nil
			end
			if wave and not (word.job and word.job.wave) then
				local from, front = wave.from, (now - wave.at) * 260
				local fade = 1 - front / 250
				word.key = nil
				word.job = begin(word.shape, word.sheet, cell, word.zoom, 0, 0, function(x)
					local off = math.abs(x - from) - front
					return math.exp(-(off * off) / 420) * fade
				end)
			end
			for _, item in ipairs(arts) do
				if item.visible and not (item == word and wave) then
					local yaw, pitch = 0.1, -0.05
					if not still then
						local clock = now - started
						yaw = math.sin(clock * 0.8 + (item == icon and 0 or 1.4)) * item.sway
						pitch = math.cos(clock * 0.6) * item.tilt
						if pointer then
							yaw += math.clamp((pointer.X - item.x) / 220, -1, 1) * item.reach
							pitch -= math.clamp((pointer.Y - HEIGHT / 2) / 60, -1, 1) * item.reach * 0.5
						end
					end
					face(item, yaw, pitch)
				end
			end
			-- heat while the icon is held, cooling down after it is let go
			if hold and not still and now - hold.at > CLICK then
				heat = math.min(1, (now - hold.at) / HOLD)
				if heat >= 1 then
					explode(now)
				end
			elseif heat > 0 then
				heat = math.max(0, heat - 0.12)
			end
			if icon.visible and (heat > 0 or icon.hot) then
				icon.hot = heat > 0
				paint(icon, heat)
				local shake = heat * heat * 5
				icon.sheet.frame.Position = UDim2.new(
					0,
					icon.x + (math.random() - 0.5) * 2 * shake,
					0.5,
					(math.random() - 0.5) * 2 * shake
				)
			end
			if blast then
				fly(now)
			end
		end
		scope:Connect(X.RunService.Heartbeat, function(dt)
			if not window.visible or window.selected ~= tab then
				return
			end
			if word.job or icon.job then
				work(tonumber(dt) or 1 / 60)
			end
			local now = os.clock()
			if now < nextStep then
				return
			end
			-- scrolled away on a narrow screen
			if tab.single and tab.page.CanvasPosition.Y > HEIGHT then
				nextStep = now + 0.25
				return
			end
			local fps = window.effects.fps or 60
			if X.instant then
				nextStep = now + 0.5
			elseif blast or wave or heat > 0 then
				nextStep = now + 1 / 30
			else
				nextStep = now + (fps > 0 and fps < 35 and 1 / 8 or 1 / 20)
			end
			step(now)
		end)

		-- ---- the page makes room for it ----
		tab.hero = {
			Root = hero,
			height = HEIGHT,
			arrange = function(width)
				hero.Size = UDim2.fromOffset(width, HEIGHT)
				if width ~= heroWidth then
					heroWidth = width
					layout()
				end
				local words = math.max(120, math.min(190, width - 32))
				title.Size = UDim2.fromOffset(words, 20)
				subtitle.Size = UDim2.fromOffset(words, 14)
			end,
		}
		measure()
		layout()
		if window.effects.addGlassTile then
			window.effects.addGlassTile(hero)
		end

		-- the server's name and live member counts, read from the invite; plain words offline
		task.spawn(function()
			local link = library:GetDiscordLink()
			local code = link:match("discord%.gg/([%w%-]+)") or link:match("invite/([%w%-]+)")
			local ok, reply = pcall(function()
				-- selene: allow(incorrect_standard_library_use)
				local body =
					game:HttpGet("https://discord.com/api/v10/invites/" .. code .. "?with_counts=true")
				return X.HttpService:JSONDecode(body)
			end)
			local guild = ok and type(reply) == "table" and reply.guild
			if type(guild) ~= "table" or library.Unloaded then
				return
			end
			if type(guild.name) == "string" and guild.name ~= "" then
				title.Text = guild.name
			end
			if reply.approximate_member_count then
				subtitle.Text = ("%s members · %s online"):format(
					X.commas(reply.approximate_member_count),
					X.commas(reply.approximate_presence_count)
				)
			end
		end)
		return tab.hero
	end
end
