-- Saving: named configs (same version-one JSON as before), autoload, preferences,
-- card layout and your own themes.
do
	local VERSION, MAX_BYTES = 1, 65536
	local KINDS = {
		Toggle = "boolean",
		Slider = "number",
		Range = "table",
		Dropdown = true,
		Input = "string",
		Keybind = "string",
		Colorpicker = "string",
	}

	local function fileStorage()
		if
			type(readfile) == "function"
			and type(writefile) == "function"
			and type(isfile) == "function"
			and type(makefolder) == "function"
			and type(isfolder) == "function"
			and type(listfiles) == "function"
		then
			return {
				persistent = true,
				exists = isfile,
				read = readfile,
				write = writefile,
				delete = delfile,
				list = listfiles,
				folder = function(path)
					if not isfolder(path) then
						makefolder(path)
					end
				end,
			}
		end
		-- nothing survives the session, but every control keeps working
		local files = {}
		return {
			persistent = false,
			exists = function(path)
				return files[path] ~= nil
			end,
			read = function(path)
				return files[path]
			end,
			write = function(path, text)
				files[path] = text
			end,
			delete = function(path)
				files[path] = nil
			end,
			list = function(folder)
				local result = {}
				for path in pairs(files) do
					if path:sub(1, #folder + 1) == folder .. "/" then
						table.insert(result, path)
					end
				end
				return result
			end,
			folder = function() end,
		}
	end

	-- ---- config codes: EXO1.<check>.<base64 of the settings> ----
	local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	local PREFIX = "EXO1."
	local function pack64(text)
		local out = {}
		for index = 1, #text, 3 do
			local a, b, c = text:byte(index, index + 2)
			local bits = a * 65536 + (b or 0) * 256 + (c or 0)
			for place = 3, (c and 0) or (b and 1) or 2, -1 do
				local at = bits // 64 ^ place % 64 + 1
				table.insert(out, ALPHABET:sub(at, at))
			end
		end
		return table.concat(out)
	end
	local function unpack64(code)
		local out, bits, held = {}, 0, 0
		for index = 1, #code do
			local value = ALPHABET:find(code:sub(index, index), 1, true)
			assert(value, "that code has characters that do not belong in it")
			bits, held = bits * 64 + value - 1, held + 6
			if held >= 8 then
				held -= 8
				table.insert(out, string.char(bits // 2 ^ held))
				bits %= 2 ^ held
			end
		end
		return table.concat(out)
	end
	-- tells a code that was cut off or changed on the way
	local function checksum(text)
		local sum = 7
		for index = 1, #text do
			sum = (sum * 31 + text:byte(index)) % 1679616
		end
		return ("%06x"):format(sum)
	end

	function X.configs(library, window, options)
		local storage = options.Storage or fileStorage()
		local base = options.Folder or "ExorionPanel"
		local universeId = game.GameId
		-- With a Hub, every panel saves under one folder named after it: <Hub>/<Folder>/configs.
		-- Without one, the folder is <Folder>/universe-<GameId>, as before.
		local hub = type(options.Hub) == "string" and options.Hub:match("^[%w _%-]+$") and options.Hub or nil
		local root = hub and (hub .. "/" .. base) or (base .. "/universe-" .. tostring(universeId))
		local directory = root .. "/configs"
		local startupFile, libraryFile = root .. "/startup.json", root .. "/library.json"
		local identity = options.ConfigId or base
		local self =
			{ loaded = nil, persistent = storage.persistent, themes = {}, layout = {}, applying = false }

		local function ensure()
			storage.folder(hub or base)
			storage.folder(root)
			storage.folder(directory)
		end
		local function clean(name)
			name = tostring(name or ""):match("^%s*(.-)%s*$")
			assert(#name >= 1 and #name <= 48, "use 1 to 48 characters for the name")
			assert(name:match("^[%w _-]+$"), "use letters, numbers, spaces, - or _ in the name")
			return name
		end
		local function path(name)
			local valid = clean(name)
			return directory .. "/" .. valid .. ".json", valid
		end
		local function decode(text)
			assert(type(text) == "string" and #text <= MAX_BYTES, "that text is empty or too large")
			local ok, result = pcall(function()
				return X.HttpService:JSONDecode(text)
			end)
			assert(ok and type(result) == "table", "that is not valid JSON")
			return result
		end
		local function readJson(file)
			local problem = "missing"
			for _, candidate in ipairs({ file, file .. ".bak" }) do
				if storage.exists(candidate) then
					local ok, result = pcall(function()
						return decode(storage.read(candidate))
					end)
					if ok then
						return result
					end
					problem = result
				end
			end
			error("file could not be read: " .. tostring(problem), 0)
		end
		local function verified(file, text)
			storage.write(file, text)
			assert(storage.read(file) == text, "write check failed: " .. file)
		end
		local function replace(file, text)
			if storage.exists(file) then
				local old = storage.read(file)
				if old == text then
					return
				end
				verified(file .. ".bak", old)
			end
			verified(file, text)
		end
		local function encode(value)
			return X.HttpService:JSONEncode(value)
		end

		-- ---- values ----
		local function pack(option)
			if option.Type == "Colorpicker" then
				return "#" .. option.Value:ToHex()
			end
			return option.Value
		end
		-- a host that persists its own controls leaves only the interface ones to us
		local function preference(option)
			return not option.Action and (option.Interface or not options.HostSavesSettings)
		end
		local function collect(preferences)
			local values = {}
			for _, id in ipairs(library.order) do
				local option = library.Options[id]
				if option.Save and KINDS[option.Type] and option.Value ~= nil then
					if preferences then
						if preference(option) then
							values[id] = pack(option)
						end
					elseif not option.Local then
						values[id] = pack(option)
					end
				end
			end
			return values
		end
		-- settings first, then actions; `passive` never touches an action
		local function apply(values, passive, preferences)
			local skipped = 0
			for id in pairs(values) do
				local option = library.Options[id]
				if not option or not option.Save or (option.Local and not preferences) then
					skipped += 1
				end
			end
			for _, actions in ipairs({ false, true }) do
				if actions and (passive or library.ReadOnly) then
					break
				end
				for _, id in ipairs(table.clone(library.order)) do
					local option, value = library.Options[id], values[id]
					if
						value ~= nil
						and option
						and option.Save
						and option.Action == actions
						and (not preferences or preference(option))
					then
						if option.Upgrade then -- a value saved by an older version
							value = option.Upgrade(value)
						end
						local kind = KINDS[option.Type]
						local usable = kind and (kind == true or type(value) == kind)
						if option.Local and not preferences then
							usable = false
						end
						if option.Type == "Dropdown" and option.Multi and type(value) ~= "table" then
							usable = false
						end
						if
							usable
							and option.Type == "Dropdown"
							and option.Retain
							and type(value) == "table"
						then
							local expanded = table.clone(option.Values)
							for key, item in pairs(value) do
								local name = type(key) == "number" and item or key
								if
									type(name) == "string"
									and #name <= 128
									and not table.find(expanded, name)
								then
									table.insert(expanded, name)
								end
							end
							option:SetValues(expanded)
						end
						if not usable or not option:SetValue(value) then
							skipped += 1
						end
					end
				end
			end
			return skipped
		end
		local function guarded(callback)
			assert(not self.applying, "a config is already loading")
			self.applying = true
			X.call("before config apply", options.OnConfigApply, true)
			local ok, result = pcall(callback)
			self.applying = false
			X.call("after config apply", options.OnConfigApply, false)
			if not ok then
				error(result, 0)
			end
			return result
		end

		-- ---- startup choice ----
		function self.startup()
			local raw = {}
			if storage.exists(startupFile) then
				local ok, result = pcall(readJson, startupFile)
				raw = ok and result or {}
			end
			local function name(value)
				return type(value) == "string" and #value <= 48 and value:match("^[%w _-]+$") and value
					or false
			end
			local account = tostring(X.player.UserId)
			local accounts = type(raw.Accounts) == "table" and raw.Accounts or {}
			local lasts = type(raw.LastByAccount) == "table" and raw.LastByAccount or {}
			local mode = raw.Mode == "Per account" and "Per account" or "Global"
			local chosen, last = name(raw.Config), name(raw.Last)
			if mode == "Per account" then
				chosen = name(accounts[account])
				-- each account remembers its own last used config; the shared one only starts an
				-- account that has not loaded anything yet
				if lasts[account] ~= nil then
					last = name(lasts[account])
				end
			end
			return {
				Config = chosen,
				Last = last,
				Start = raw.Start == true,
				LoadLast = raw.LoadLast == true,
				Mode = mode,
				Accounts = accounts,
				Lasts = lasts,
				Global = name(raw.Config),
				GlobalLast = name(raw.Last),
			}
		end
		-- changes: Config (this account's in Per account mode), Last (always recorded for this
		-- account too), Start, LoadLast, Mode, Forget (a config name to drop from every account)
		function self.writeStartup(changes)
			ensure()
			local choice = self.startup()
			local mode = changes.Mode or choice.Mode
			local account = tostring(X.player.UserId)
			if changes.Config ~= nil then
				if mode == "Per account" then
					choice.Accounts[account] = changes.Config
				else
					choice.Global = changes.Config
				end
			end
			local globalLast = choice.GlobalLast
			if changes.Last ~= nil then
				choice.Lasts[account] = changes.Last
				globalLast = changes.Last
			end
			local forget = changes.Forget
			if forget then
				for _, map in ipairs({ choice.Accounts, choice.Lasts }) do
					for key, value in pairs(map) do
						if value == forget then
							map[key] = nil
						end
					end
				end
				choice.Global = choice.Global ~= forget and choice.Global or false
				globalLast = globalLast ~= forget and globalLast or false
			end
			local document = {
				Config = choice.Global,
				Last = globalLast,
				Start = choice.Start,
				LoadLast = choice.LoadLast,
				Mode = mode,
				Accounts = next(choice.Accounts) and choice.Accounts or nil,
				LastByAccount = next(choice.Lasts) and choice.Lasts or nil,
			}
			for _, key in ipairs({ "Start", "LoadLast" }) do
				if changes[key] ~= nil then
					document[key] = changes[key]
				end
			end
			replace(startupFile, encode(document))
		end

		-- ---- named configs ----
		function self.names()
			ensure()
			local result = {}
			for _, file in ipairs(storage.list(directory)) do
				local name = file:match("([^/\\]+)%.json$")
				if name then
					table.insert(result, name)
				end
			end
			table.sort(result)
			return result
		end
		function self.exists(name)
			return storage.exists((path(name)))
		end
		function self.export()
			return encode({
				Hub = identity,
				UniverseId = universeId,
				Version = VERSION,
				Settings = collect(false),
			})
		end
		function self.save(name)
			ensure()
			local file, valid = path(name)
			replace(file, self.export())
			self.loaded = valid
			self.writeStartup({ Last = valid })
			return valid
		end
		-- A short code to share: only what differs from the defaults. It never holds a running feature, the
		-- interface's look, or a web address (a webhook link would let strangers post with it).
		function self.code()
			local settings, count = {}, 0
			for _, id in ipairs(library.order) do
				local option = library.Options[id]
				if
					option.Save
					and KINDS[option.Type]
					and option.Value ~= nil
					and not (option.Action or option.Local or option.Interface or option.Personal)
					and not (type(option.Value) == "string" and option.Value:lower():find("://", 1, true))
					and (window.hostSaves or not option.HasDefault or option:IsChanged())
				then
					settings[id] = pack(option)
					count += 1
				end
			end
			local body = encode({ h = identity, u = universeId, n = window.title, s = settings })
			return PREFIX .. checksum(body) .. "." .. pack64(body), count
		end
		-- what a pasted code holds, before anything changes: { settings, count, short }
		function self.readCode(text)
			text = tostring(text or ""):match("^[%s`]*(.-)[%s`]*$")
			assert(text ~= "", "paste a code first")
			if text:sub(1, #PREFIX) ~= PREFIX then
				assert(text:sub(1, 1) == "{", "that is not a config code")
				return { text = text }
			end
			assert(#text <= MAX_BYTES, "that code is too large")
			local check, packed = text:sub(#PREFIX + 1):gsub("%s", ""):match("^(%x+)%.(.+)$")
			assert(check, "that code is not complete; copy all of it")
			local body = unpack64(packed)
			assert(checksum(body) == check, "that code is not complete; copy all of it")
			local document = decode(body)
			assert(type(document.s) == "table", "that is not a config code")
			assert(document.h == identity, "that code is for another panel")
			assert(document.u == universeId, "that code is for another game")
			local count = 0
			for _ in pairs(document.s) do
				count += 1
			end
			return { settings = document.s, count = count, short = true }
		end

		-- ---- a way back after a load, an import or a reset ----
		function self.snapshot()
			local values = collect(false)
			local loaded, partial = self.loaded, self.partial
			return function()
				local moved = {}
				for id, option in pairs(library.Options) do
					if option.Save and KINDS[option.Type] and not option.Local then
						local now = option.Value ~= nil and pack(option) or nil
						if not X.same(now, values[id]) then
							moved[id] = values[id]
							if values[id] == nil or (option.Action and values[id] == false) then
								-- a feature may stop here, never start
								option:SetValue(values[id])
							end
						end
					end
				end
				guarded(function()
					return apply(moved, true, false)
				end)
				self.loaded, self.partial = loaded, partial
				library:_changed()
			end
		end

		local function settingsOf(document)
			assert(
				document.Hub == identity
					and document.Version == VERSION
					and type(document.Settings) == "table",
				"that is not a config of this hub"
			)
			assert(document.UniverseId == universeId, "that config is not from this universe")
			return document.Settings
		end
		function self.load(name, passive)
			ensure()
			local file, valid = path(name)
			assert(storage.exists(file), "that config does not exist")
			local settings = settingsOf(readJson(file))
			self.loaded = nil -- nothing is autosaved while values are moving
			local skipped = guarded(function()
				return apply(settings, passive, false)
			end)
			-- a passive load must not autosave switched-off actions back into the file
			self.loaded = valid
			self.partial = passive == true
			self.writeStartup({ Last = valid })
			return skipped, valid
		end
		-- shared text only changes settings; it never switches actions on
		function self.import(text)
			local shared = self.readCode(text)
			if shared.short then
				self.loaded = nil
				return guarded(function()
					-- settings the code does not name were at their default for whoever made it
					for _, id in ipairs(table.clone(library.order)) do
						local option = library.Options[id]
						if
							option
							and shared.settings[id] == nil
							and not option.Personal
							and X.isChanged(option)
						then
							local value = option.Value
							if not (type(value) == "string" and value:lower():find("://", 1, true)) then
								option:Reset()
							end
						end
					end
					return apply(shared.settings, true, false)
				end)
			end
			local document = decode(shared.text)
			local legacy = options.LegacyConfigs
			if type(legacy) == "table" and document.Hub == legacy.Hub and document.UniverseId == nil then
				document.Hub, document.UniverseId = identity, universeId
			end
			local settings = settingsOf(document)
			self.loaded = nil
			return guarded(function()
				return apply(settings, true, false)
			end)
		end
		function self.delete(name)
			ensure()
			local file, valid = path(name)
			assert(storage.exists(file), "that config does not exist")
			assert(storage.delete, "this environment cannot delete files")
			storage.delete(file)
			if storage.exists(file .. ".bak") then
				storage.delete(file .. ".bak")
			end
			-- every account that autoloads or last used it forgets it; "starts features" is one
			-- switch for all accounts, so only a Global autoload clears it
			local choice = self.startup()
			local changes = { Forget = valid }
			if choice.Mode == "Global" and choice.Config == valid then
				changes.Start = false
			end
			self.writeStartup(changes)
			if self.loaded == valid then
				self.loaded = nil
			end
		end
		function self.setAutoload(name, start)
			if name then
				local file, valid = path(name)
				assert(storage.exists(file), "save the config before making it the default")
				self.writeStartup({ Config = valid, Start = start == true })
			else
				self.writeStartup({ Config = false, Start = false })
			end
		end
		function self.applyStartup()
			if library.ReadOnly or options.SkipAutoload then
				return nil
			end
			local choice = self.startup()
			local name, passive = choice.Config, choice.Start ~= true
			if not name then
				if not (choice.LoadLast and choice.Last) then
					return nil
				end
				name, passive = choice.Last, true
			end
			self.load(name, passive)
			return name
		end

		-- ---- a panel that moved into a Hub folder ----
		-- options.MigrateFrom = the panel's old Folder. Its configs, autoload choice and interface
		-- preferences are copied once from <old>/universe-<GameId>; the originals are never changed.
		-- Pass ConfigId = the old Folder as well, or the copied configs are taken for another hub's.
		function self.migrate()
			local from = options.MigrateFrom
			if
				not hub
				or type(from) ~= "string"
				or from == ""
				or library.ReadOnly
				or not storage.persistent
			then
				return 0
			end
			local markFile = root .. "/migrated.json"
			if storage.exists(markFile) then
				return 0
			end
			local old = from .. "/universe-" .. tostring(universeId)
			local count = 0
			local function copy(source, target)
				if storage.exists(source) and not storage.exists(target) then
					local ok, problem = pcall(function()
						ensure()
						verified(target, storage.read(source))
					end)
					if ok then
						count += 1
					else
						X.report("move " .. source, problem)
					end
				end
			end
			local listed, found = pcall(storage.list, old .. "/configs")
			for _, file in ipairs(listed and found or {}) do
				local name = file:match("([^/\\]+%.json)$")
				if name then
					copy(old .. "/configs/" .. name, directory .. "/" .. name)
				end
			end
			copy(old .. "/startup.json", startupFile)
			copy(old .. "/library.json", libraryFile)
			ensure()
			verified(markFile, encode({ From = from, Files = count }))
			return count
		end

		-- ---- configs saved by a panel's earlier interface ----
		-- options.LegacyConfigs = { Folder, Hub, Startup }. Each file is copied once;
		-- the originals are never changed.
		function self.importLegacy()
			local legacy = options.LegacyConfigs
			if type(legacy) ~= "table" or library.ReadOnly then
				return 0
			end
			local markFile = root .. "/imported.json"
			local mark = {}
			if storage.exists(markFile) then
				local ok, result = pcall(readJson, markFile)
				mark = ok and result or {}
			end
			local done = type(mark.Configs) == "table" and mark.Configs or {}
			local count, changed = 0, false
			local listed, found = pcall(storage.list, legacy.Folder)
			for _, file in ipairs(listed and found or {}) do
				local name = file:match("([^/\\]+)%.json$")
				if name and not done[name] then
					local ok, problem = pcall(function()
						local target = (path(name))
						local old = readJson(legacy.Folder .. "/" .. name .. ".json")
						-- files of other hubs are left alone without complaint
						local ours = old.Hub == legacy.Hub
							and old.Version == VERSION
							and type(old.Settings) == "table"
						if ours and not storage.exists(target) then
							ensure()
							verified(
								target,
								encode({
									Hub = identity,
									UniverseId = universeId,
									Version = VERSION,
									Settings = old.Settings,
								})
							)
							count += 1
						end
					end)
					if ok then
						done[name], changed = true, true
					else
						X.report("import " .. name, problem)
					end
				end
			end
			if legacy.Startup and not mark.Startup and storage.exists(legacy.Startup) then
				local ok, problem = pcall(function()
					if not storage.exists(startupFile) then
						local old = readJson(legacy.Startup)
						self.writeStartup({
							Config = old.Config,
							Last = old.Last,
							Start = old.Start,
							LoadLast = old.LoadLast,
						})
					end
				end)
				if ok then
					mark.Startup, changed = true, true
				else
					X.report("import startup choice", problem)
				end
			end
			if changed then
				ensure()
				mark.Configs = next(done) and done or nil
				verified(markFile, encode(mark))
			end
			return count
		end

		-- ---- preferences, layout and themes ----
		local function saveLibrary()
			ensure()
			local layout = {}
			for _, section in ipairs(window.sections) do
				layout[section.key] = {
					column = section.column,
					order = section.Root.LayoutOrder,
					collapsed = section.collapsed,
					out = window.pullouts.Saved(section),
				}
			end
			replace(
				libraryFile,
				encode({
					prefs = collect(true),
					layout = layout,
					themes = self.themes,
					seenVersion = self.seenVersion,
					homeLayout = X.HOME_LAYOUT,
					keyList = window.keyList and window.keyList:GetPosition(),
					quickBar = window.quickBar and window.quickBar.GetPosition(),
					dashboardLayout = window.dashboard:GetLayout(),
					taskPriority = window.GetTaskPriority and window:GetTaskPriority(),
				})
			)
		end
		self.saveLibrary = saveLibrary

		function self.restore()
			local document
			if storage.exists(libraryFile) then
				local ok, result = pcall(readJson, libraryFile)
				if ok then
					document = result
					self.seenVersion = type(document.seenVersion) == "string" and document.seenVersion
						or "2.1.0"
				else
					-- keep the unreadable file instead of writing over it
					self.broken = true
					error(result, 0)
				end
			else
				-- first run: carry the look over from the previous panel's panel.json
				local old = root .. "/panel.json"
				if storage.exists(old) then
					local ok, result = pcall(readJson, old)
					local extra = ok and type(result.extra) == "table" and result.extra or {}
					local look = type(extra.appearance) == "table" and extra.appearance or {}
					document = {
						prefs = {
							ThemeColor = extra.theme,
							WindowGlow = look.windowGlow,
							CardGlow = look.cardGlow,
							CardOpacity = look.cardOpacity,
							WindowOpacity = look.windowOpacity,
							ExorionReduceMotion = look.reduceMotion,
							WatermarkPosition = extra.watermarkAt,
						},
					}
				end
			end
			-- first run: the host may carry its own earlier interface choices over
			if not storage.exists(libraryFile) and type(options.InitialPreferences) == "table" then
				document = document or {}
				local prefs = table.clone(options.InitialPreferences)
				for key, value in pairs(type(document.prefs) == "table" and document.prefs or {}) do
					prefs[key] = value
				end
				document.prefs = prefs
			end
			if not document then
				return
			end
			-- only the size: order, hidden cards and island stats could be changed in Settings before 2.25
			local layout = document.dashboardLayout
			window.dashboard:SetLayout({ size = type(layout) == "table" and layout.size or nil }, true)
			if window.keyList then
				window.keyList:SetPosition(document.keyList)
			end
			if window.quickBar then
				window.quickBar.SetPosition(document.quickBar)
			end
			if window.RestoreTaskPriority then
				local legacy = type(document.prefs) == "table" and document.prefs.ExorionTaskPriority
				window:RestoreTaskPriority(document.taskPriority or legacy)
			end
			if type(document.themes) == "table" then
				self.themes = document.themes
				if self.onThemes then
					self.onThemes()
				end
			end
			if type(document.prefs) == "table" then
				guarded(function()
					return apply(document.prefs, true, true)
				end)
			end
			if type(document.layout) == "table" then
				-- every card's place is saved, moved or not, so a new Home arrangement would never
				-- show: places saved for an older Home are dropped once (folded cards stay folded)
				local homeStale = document.homeLayout ~= X.HOME_LAYOUT
				for _, tab in ipairs(window.tabs) do
					local sections = table.clone(tab.sections)
					for _, section in ipairs(sections) do
						local saved = document.layout[section.key]
						if type(saved) == "table" and homeStale and tab == window.HomeTab then
							section:SetCollapsed(saved.collapsed == true)
						elseif type(saved) == "table" then
							section.column = saved.column == 2 and 2 or 1
							section.savedOrder = tonumber(saved.order)
							section.Root.Parent = tab.columns[section.column]
							section:SetCollapsed(saved.collapsed == true)
						end
					end
					table.sort(tab.sections, function(a, b)
						local x, y = a.savedOrder or a.created * 10, b.savedOrder or b.created * 10
						if x == y then
							return a.created < b.created
						end
						return x < y
					end)
					tab:_renumber()
					tab:_arrange()
					for _, section in ipairs(sections) do
						local saved = document.layout[section.key]
						if type(saved) == "table" then
							window.pullouts.Restore(section, saved.out)
						end
					end
				end
			end
		end

		local ticket = 0
		function self.flush()
			ticket += 1
			if not self.ready then
				return
			end
			if not self.broken then
				local ok, problem = pcall(saveLibrary)
				if not ok then
					X.report("save", problem)
				end
			end
			if self.autosave and self.loaded and not self.partial then
				local ok, problem = pcall(function()
					replace((path(self.loaded)), self.export())
				end)
				if not ok then
					X.report("autosave", problem)
				end
			end
		end
		function self.dirty()
			if not self.ready or self.applying then
				return
			end
			ticket += 1
			local mine = ticket
			task.delay(1, function()
				if mine == ticket and not library.Unloaded then
					self.flush()
				end
			end)
		end
		return self
	end
end
