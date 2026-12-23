-- UI sounds in three sets, picked under Settings > Menu > Sound style. Downloaded once into
-- <assets>/sounds (ExorionHub/assets unless the panel names its own Hub). Needs writefile and
-- getcustomasset; without them the panel stays silent.
do
	local BASE = "https://raw.githubusercontent.com/kemyx317-coder/765v67b557vb4c43g/main/assets/sounds/"
	-- raise it when the sound files change, so panels download the new ones
	local VERSION = 5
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
	-- what the pet says; only the chosen pet's three files are downloaded
	local VOICES = {
		petHello = { 0.5, 0.45, "hello" },
		petHappy = { 0.45, 1.5, "happy" },
		petSleep = { 0.35, 5, "sleep" },
	}
	X.SOUND_SETS = { "Soft", "Crisp", "Glass" }

	local function fetch(set, name)
		if type(getcustomasset or getsynasset) ~= "function" or type(writefile) ~= "function" then
			return nil
		end
		local ok, asset = pcall(function()
			local folder = X.assetDir() .. "/sounds"
			local file = ("%s/%s-%s-v%d.wav"):format(folder, set, name, VERSION)
			if not (isfile and isfile(file)) then
				X.makeFolders(folder)
				-- selene: allow(incorrect_standard_library_use)
				local bytes = game:HttpGet(BASE .. set .. "/" .. name .. ".wav")
				assert(type(bytes) == "string" and bytes:sub(1, 4) == "RIFF", "not a sound file")
				writefile(file, bytes)
			end
			return X.registerAsset(file)
		end)
		return ok and asset or nil
	end

	function X.sounds(window)
		local state = { enabled = true, pets = true, volume = 0.5, set = "Soft", objects = {}, last = {} }
		window.sounds = state
		local turn = 0
		-- loads one set; a newer call takes over from one that is still downloading
		function state.use(set)
			set = table.find(X.SOUND_SETS, set) and set or "Soft"
			state.set = set
			turn += 1
			local mine = turn
			task.spawn(function()
				for name in pairs(SOUNDS) do
					local asset = fetch(set:lower(), name)
					if mine ~= turn or not (window.gui and window.gui.Parent) then
						return
					end
					if asset then
						local sound = state.objects[name]
						if sound then
							sound.SoundId = asset
						else
							state.objects[name] =
								X.make("Sound", { Name = "Exorion_" .. name, SoundId = asset }, window.gui)
						end
					end
				end
			end)
		end
		-- loads the voice of one pet, or drops it with nil. Yields while it downloads
		local voiceOf
		function state.usePet(kind)
			voiceOf = kind
			for key in pairs(VOICES) do
				if state.objects[key] then
					state.objects[key]:Destroy()
					state.objects[key] = nil
				end
			end
			for key, spec in pairs(kind and VOICES or {}) do
				local asset = fetch("pets", kind:lower() .. "-" .. spec[3])
				if voiceOf ~= kind or not (window.gui and window.gui.Parent) then
					return
				end
				if asset then
					state.objects[key] =
						X.make("Sound", { Name = "Exorion_" .. key, SoundId = asset }, window.gui)
				end
			end
		end
		-- the saved choice arrives at Start; only load the default when nothing asked for a set
		task.defer(function()
			if turn == 0 then
				state.use("Soft")
			end
		end)
		window.scope:Add(function()
			turn += 1
			voiceOf = nil
			for _, sound in pairs(state.objects) do
				sound:Destroy()
			end
		end)
	end

	-- name: one of SOUNDS or VOICES. Quietly does nothing when sounds are off or missing.
	function X.playSound(window, name)
		local state = window and window.sounds
		local sound = state and state.enabled and state.objects[name]
		if not sound or state.volume <= 0 then
			return
		end
		local spec = SOUNDS[name] or VOICES[name]
		if VOICES[name] and not state.pets then
			return
		end
		local now = os.clock()
		if now - (state.last[name] or -math.huge) < spec[2] then
			return
		end
		state.last[name] = now
		sound.Volume = spec[1] * state.volume
		sound.TimePosition = 0
		sound:Play()
	end
end
