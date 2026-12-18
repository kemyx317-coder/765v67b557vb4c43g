-- UI sounds: a soft click for buttons and toggles, a lighter tick for tabs, slider steps and
-- list choices. Rendered by assets/render_sounds.py, downloaded once and kept with the other
-- downloaded assets. Needs writefile and getcustomasset; without them the panel stays silent.
do
	local BASE = "https://raw.githubusercontent.com/kemyx317-coder/765v67b557vb4c43g/main/assets/sounds/"
	-- raise it when the sound files change, so panels download the new ones
	local VERSION = 1
	local GAP = { click = 0.03, tick = 0.045 } -- the shortest time between two of the same

	local function fetch(name)
		local register = getcustomasset or getsynasset
		if type(register) ~= "function" or type(writefile) ~= "function" then
			return nil
		end
		local ok, asset = pcall(function()
			local file = ("exorion-%s-v%d.wav"):format(name, VERSION)
			local folder = X.assetFolder
			if folder and makefolder then
				local built = ""
				for part in folder:gmatch("[^/]+") do
					built = built == "" and part or (built .. "/" .. part)
					if not (isfolder and isfolder(built)) then
						makefolder(built)
					end
				end
				file = folder .. "/" .. file
			end
			if not (isfile and isfile(file)) then
				-- selene: allow(incorrect_standard_library_use)
				local bytes = game:HttpGet(BASE .. name .. ".wav")
				assert(type(bytes) == "string" and bytes:sub(1, 4) == "RIFF", "not a sound file")
				writefile(file, bytes)
			end
			return register(file)
		end)
		return ok and asset or nil
	end

	function X.sounds(window)
		local state = { enabled = true, volume = 0.5, objects = {}, last = {} }
		window.sounds = state
		task.spawn(function()
			for name in pairs(GAP) do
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

	-- name: "click" or "tick". Quietly does nothing when sounds are off or missing.
	function X.playSound(window, name)
		local state = window and window.sounds
		local sound = state and state.enabled and state.objects[name]
		if not sound or state.volume <= 0 then
			return
		end
		local now = os.clock()
		if now - (state.last[name] or 0) < GAP[name] then
			return
		end
		state.last[name] = now
		sound.Volume = (name == "tick" and 0.35 or 0.5) * state.volume
		sound.TimePosition = 0
		sound:Play()
	end
end
