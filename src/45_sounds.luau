-- UI sounds: one small family of glassy taps. Rendered by tools/render_sounds.py, downloaded once into
-- <assets>/sounds (ExorionHub/assets unless the panel names its own Hub). Needs writefile and getcustomasset; without them the panel stays silent.
do
	local BASE = "https://raw.githubusercontent.com/kemyx317-coder/765v67b557vb4c43g/main/assets/sounds/"
	-- raise it when the sound files change, so panels download the new ones
	local VERSION = 4
	-- how loud each one is, and the shortest time between two of the same
	local SOUNDS = {
		click = { 0.5, 0.03 },
		tick = { 0.35, 0.045 },
		tab = { 0.4, 0.05 },
		on = { 0.5, 0.03 },
		off = { 0.45, 0.03 },
		open = { 0.45, 0.2 },
		close = { 0.4, 0.2 },
		notice = { 0.35, 0.6 },
	}

	local function fetch(name)
		if type(getcustomasset or getsynasset) ~= "function" or type(writefile) ~= "function" then
			return nil
		end
		local ok, asset = pcall(function()
			local folder = X.assetDir() .. "/sounds"
			local file = ("%s/%s-v%d.wav"):format(folder, name, VERSION)
			if not (isfile and isfile(file)) then
				X.makeFolders(folder)
				-- selene: allow(incorrect_standard_library_use)
				local bytes = game:HttpGet(BASE .. name .. ".wav")
				assert(type(bytes) == "string" and bytes:sub(1, 4) == "RIFF", "not a sound file")
				writefile(file, bytes)
			end
			return X.registerAsset(file)
		end)
		return ok and asset or nil
	end

	function X.sounds(window)
		local state = { enabled = true, volume = 0.5, objects = {}, last = {} }
		window.sounds = state
		task.spawn(function()
			for name in pairs(SOUNDS) do
				local asset = fetch(name)
				if asset and window.gui and window.gui.Parent then
					state.objects[name] =
						X.make("Sound", { Name = "Exorion_" .. name, SoundId = asset }, window.gui)
				end
			end
		end)
		window.scope:Add(function()
			for _, sound in pairs(state.objects) do
				sound:Destroy()
			end
		end)
	end

	-- name: one of SOUNDS. Quietly does nothing when sounds are off or missing.
	function X.playSound(window, name)
		local state = window and window.sounds
		local sound = state and state.enabled and state.objects[name]
		if not sound or state.volume <= 0 then
			return
		end
		local now = os.clock()
		if now - (state.last[name] or 0) < SOUNDS[name][2] then
			return
		end
		state.last[name] = now
		sound.Volume = SOUNDS[name][1] * state.volume
		sound.TimePosition = 0
		sound:Play()
	end
end
