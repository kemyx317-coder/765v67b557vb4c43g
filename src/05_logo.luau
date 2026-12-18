-- ======================================================================
--   EXORION HUB  |  LOGO  (embedded PNG data - do not edit by hand)
--   The PNG travels inside the script, is written to the executor's
--   workspace and loaded as a local asset. Nothing is uploaded.
-- ======================================================================
do
	local parts = {
		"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",
	}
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

	-- nil when the executor cannot load local files; callers keep the letter.
	function Logo.asset(theme)
		local assets = X.apertureAssets
		local name = assets and assets[theme] and theme or X.DEFAULT_THEME
		if Logo.cached[name] ~= nil then
			return Logo.cached[name] or nil
		end
		local ok, result = pcall(function()
			local register = getcustomasset or getsynasset
			assert(register and writefile, "no local asset support")
			local folder = X.assetFolder or "ExorionPanel"
			if makefolder then
				local built = ""
				for part in folder:gmatch("[^/]+") do
					built = built == "" and part or (built .. "/" .. part)
					if not (isfolder and isfolder(built)) then
						makefolder(built)
					end
				end
			end
			local path = folder .. "/aperture-" .. name .. ".png"
			writefile(path, Logo.decode(assets and assets[name] or table.concat(parts)))
			if X.registerAsset then
				return assert(X.registerAsset(path), "could not publish logo")
			end
			return register(path)
		end)
		Logo.cached[name] = ok and type(result) == "string" and result or false
		if not ok then
			Logo.error = tostring(result)
		end
		return Logo.cached[name] or nil
	end
end
