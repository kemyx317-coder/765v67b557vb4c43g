-- The pet: a small animal on the top edge of the menu, or beside the island while the menu is
-- hidden (Settings > Menu > Pet, off by default). It sleeps while nothing runs, moves while a
-- feature does, and jumps for joy when one is switched on, when it is clicked, and at good news
-- (window:Notify({ ..., Good = true }) or window.pet.Cheer()).
-- Two images from one small sheet that travels inside the script (X.petSheet, build.ps1): the
-- body takes the theme's colour, the details keep theirs.
do
	local ROWS = { Slime = 0, Ghost = 1 }
	X.PETS = { "None", "Slime", "Ghost" }
	local FRAME = 16
	local AWAKE, BREATH, BLINK, ASLEEP, HAPPY = 0, 1, 2, 3, 5
	local CHEER = 1.3 -- seconds
	local TIRED = 8 -- seconds without anything to do before it falls asleep
	local WHITE = Color3.new(1, 1, 1)

	-- true while any feature is on
	function X.anyRunning(library)
		for id in pairs(library.Actions) do
			local option = library.Options[id]
			if option and option.Value == true then
				return true
			end
		end
		return false
	end

	local asset
	-- nil when the executor cannot load local files: then there is no pet
	local function sheet()
		if asset == nil then
			local ok, result = pcall(function()
				local folder = X.assetDir()
				local path = folder .. "/pets-v1.png"
				X.makeFolders(folder)
				writefile(path, X.logo.decode(X.petSheet))
				return X.registerAsset(path)
			end)
			asset = ok and type(result) == "string" and result or false
		end
		return asset or nil
	end

	function X.pet(library, window)
		local self = { kind = "None" }
		window.pet = self
		local body, details, button, art
		local cheering, awakeSince, running, nextLook, nextStep = 0, os.clock(), false, 0, 0

		local function paint()
			if not button then
				return
			end
			local accent = X.colors.Accent
			if self.kind == "Ghost" then
				body.ImageColor3 = WHITE:Lerp(accent, 0.14)
			else
				-- a nearly black accent would swallow the face
				local light = accent.R * 0.3 + accent.G * 0.59 + accent.B * 0.11
				body.ImageColor3 = light < 0.3 and accent:Lerp(WHITE, 0.4) or accent
			end
		end
		window.scope:Add(X.paint(paint))

		local function show(frame, lift)
			if self.frame ~= frame then
				self.frame = frame
				local row = ROWS[self.kind] * FRAME * 2
				body.ImageRectOffset = Vector2.new(frame * FRAME, row)
				details.ImageRectOffset = Vector2.new(frame * FRAME, row + FRAME)
			end
			-- whole art pixels, so it moves like the rest of its drawing
			art.Position = UDim2.fromScale(0, -math.floor(lift + 0.5) / FRAME)
		end

		-- on the menu's edge, or beside the island
		local function place()
			local holder = window.island and window.island.holder
			if window.visible then
				local size = 48
				button.Parent = window.root
				button.AnchorPoint = Vector2.new(1, 1)
				button.Size = UDim2.fromOffset(size, size)
				-- one art pixel of its outline rests on the edge
				button.Position = UDim2.new(1, -26, 0, 3)
				local top = window.root.AbsolutePosition.Y - window.noticeLayer.AbsolutePosition.Y
				button.Visible = top >= size * window.scale * 0.8
			elseif holder and holder.Visible then
				local size = 32
				local at = holder.AbsolutePosition - window.noticeLayer.AbsolutePosition
				local x = at.X + holder.AbsoluteSize.X + 6
				if x + size > window:Viewport().X then
					x = at.X - size - 6
				end
				button.Parent = window.noticeLayer
				button.AnchorPoint = Vector2.zero
				button.Size = UDim2.fromOffset(size, size)
				button.Position = UDim2.fromOffset(x, at.Y + 2)
				button.Visible = true
			else
				button.Visible = false
			end
		end

		local function build()
			button =
				X.make("TextButton", { Name = "Pet", BackgroundTransparency = 1, ZIndex = 20 }, window.root)
			art = X.make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, button)
			local function picture(name, zindex)
				return X.make("ImageLabel", {
					Name = name,
					Image = sheet(),
					ImageRectSize = Vector2.new(FRAME, FRAME),
					ResampleMode = Enum.ResamplerMode.Pixelated,
					Size = UDim2.fromScale(1, 1),
					ZIndex = zindex,
				}, art)
			end
			body, details = picture("Body", 1), picture("Details", 2)
			button.Activated:Connect(function()
				X.playSound(window, "tick")
				self.Cheer()
			end)
		end

		function self.Cheer()
			if button then
				cheering, awakeSince, nextStep = os.clock() + CHEER, os.clock(), 0
			end
		end
		function self.Set(kind)
			kind = ROWS[kind] and kind or "None"
			if kind == self.kind then
				return
			end
			self.kind, self.frame = kind, nil
			if kind == "None" or not sheet() then
				if button then
					button:Destroy()
					button = nil
				end
				return
			end
			if not button then
				build()
			end
			paint()
			place()
			show(AWAKE, 0)
			self.Cheer()
		end

		window.scope:Connect(X.RunService.Heartbeat, function()
			local now = os.clock()
			if not button or now < nextStep then
				return
			end
			if now >= nextLook then
				nextLook = now + 0.4
				local before = running
				running = X.anyRunning(library)
				if running and not before then
					self.Cheer()
				end
				if running then
					awakeSince = now
				end
			end
			place()
			local still = X.instant or window.saver
			if not button.Visible then
				nextStep = now + 0.25
			elseif now < cheering then
				-- two jumps
				local part = 1 - (cheering - now) / CHEER
				show(HAPPY, still and 0 or math.abs(math.sin(part * math.pi * 2)) * 5)
				nextStep = now + 1 / 30
			elseif running then
				-- the slime hops along, the ghost floats
				local beat = self.kind == "Ghost" and math.sin(now * 3) + 1 or math.abs(math.sin(now * 5)) * 2
				local low = self.kind == "Ghost" and math.floor(now * 3) % 2 == 1 or beat < 0.5
				show(not still and low and BREATH or AWAKE, still and 0 or beat)
				nextStep = now + (still and 0.4 or 1 / 15)
			elseif now - awakeSince > TIRED then
				show(ASLEEP + (still and 0 or math.floor(now) % 2), 0)
				nextStep = now + 0.25
			else
				local blinking = now % 3.4 < 0.16
				show(
					blinking and BLINK or (not still and math.floor(now * 1.6) % 2 == 1) and BREATH or AWAKE,
					0
				)
				nextStep = now + 0.08
			end
		end)
		return self
	end
end
