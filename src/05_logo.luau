-- The Aperture logo, one picture per theme. The default theme's picture travels inside the script
-- (build.ps1 puts it in X.defaultLogo); any other is downloaded once, the first time its theme is used,
-- and kept with the other downloaded pictures. Until it has arrived, and offline, the default one is shown.
do
	local BASE = "https://raw.githubusercontent.com/kemyx317-coder/765v67b557vb4c43g/main/assets/aperture/"
	local Logo = { cached = {} }
	X.logo = Logo

	function Logo.decode(text)
		local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
		local values = {}
		for index = 1, 64 do
			values[string.byte(alphabet, index)] = index - 1
		end
		local bytes, buffer, bits = {}, 0, 0
		for index = 1, #text do
			local value = values[string.byte(text, index)]
			if value then
				buffer = buffer * 64 + value
				bits += 6
				if bits >= 8 then
					bits -= 8
					local byte = math.floor(buffer / 2 ^ bits)
					buffer -= byte * 2 ^ bits
					bytes[#bytes + 1] = string.char(byte)
				end
			end
		end
		return table.concat(bytes)
	end

	-- Logo.changed(), set by the window, runs when a downloaded picture is ready
	local asked = {}
	local function publish(path)
		if X.registerAsset then
			return assert(X.registerAsset(path), "could not publish logo")
		end
		return (getcustomasset or getsynasset)(path)
	end
	-- nil when the executor cannot load local files; callers keep the letter.
	function Logo.asset(theme)
		local name = X.PRESETS[theme] and theme or X.DEFAULT_THEME
		if Logo.cached[name] ~= nil then
			return Logo.cached[name] or nil
		end
		local folder = X.assetDir()
		local path = folder .. "/aperture-" .. name .. ".png"
		if name == X.DEFAULT_THEME then
			local ok, result = pcall(function()
				assert((getcustomasset or getsynasset) and writefile, "no local asset support")
				local bytes = Logo.decode(X.defaultLogo)
				-- written once; again only when a new version brings another picture
				local kept, saved = pcall(function()
					return isfile(path) and readfile(path)
				end)
				if not kept or saved ~= bytes then
					X.makeFolders(folder)
					writefile(path, bytes)
				end
				return publish(path)
			end)
			Logo.cached[name] = ok and type(result) == "string" and result or false
			if not ok then
				Logo.error = tostring(result)
			end
			return Logo.cached[name] or nil
		end
		local fallback = Logo.asset(X.DEFAULT_THEME)
		if not fallback or asked[name] then
			return fallback
		end
		asked[name] = true
		if type(isfile) == "function" then
			local ok, result = pcall(function()
				return isfile(path) and publish(path)
			end)
			if ok and type(result) == "string" then
				Logo.cached[name] = result
				return result
			end
		end
		task.spawn(function()
			local ok, result = pcall(function()
				-- selene: allow(incorrect_standard_library_use)
				local bytes = game:HttpGet(BASE .. name .. ".png")
				assert(type(bytes) == "string" and bytes:sub(1, 4) == "\137PNG", "not a picture")
				X.makeFolders(folder)
				writefile(path, bytes)
				return publish(path)
			end)
			if ok and type(result) == "string" then
				Logo.cached[name] = result
				if Logo.changed then
					Logo.changed()
				end
			end
		end)
		return Logo.cached[name] or fallback
	end
end
