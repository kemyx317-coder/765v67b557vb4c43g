-- Session recap and Discord webhook. The recap only watches; the webhook is off
-- until the user pastes an address and switches it on.
do
	local MAX_EVENTS, POLL, GAP, QUEUE = 60, 0.5, 3, 5

	function X.recap(library, window)
		local self = {}
		local started = os.clock()
		local events, gains, order, known, listeners = {}, {}, {}, {}, {}
		local runningFor, seenError, last = 0, nil, os.clock()

		function self:Note(kind, message)
			table.insert(events, { at = os.clock() - started, text = message })
			if #events > MAX_EVENTS then
				table.remove(events, 1)
			end
			for _, listener in ipairs(listeners) do
				X.call("session listener", listener, kind, message)
			end
		end
		function self:Listen(listener)
			table.insert(listeners, listener)
		end
		function self:Reset()
			started, runningFor = os.clock(), 0
			table.clear(events)
			table.clear(gains)
			table.clear(order)
		end

		local function watchErrors()
			local newest = library.Errors[#library.Errors]
			if newest and newest ~= seenError then
				seenError = newest
				self:Note("error", "Error in " .. tostring(newest.where))
			end
		end

		function self:Update()
			local now = os.clock()
			local current, count = {}, 0
			for _, option in ipairs(X.activeActions(library)) do
				current[option.Id] = option.Title
				count += 1
			end
			local before = next(known) ~= nil
			if before then
				runningFor += math.max(0, now - last)
			end
			last = now
			local changes = {}
			for id, title in pairs(current) do
				if not known[id] then
					table.insert(changes, title .. " started")
				end
			end
			for id, title in pairs(known) do
				if not current[id] then
					table.insert(changes, title .. " stopped")
				end
			end
			known = current
			table.sort(changes)
			for _, message in ipairs(changes) do
				self:Note("feature", message)
			end
			if not before and count > 0 then
				self:Note("start", "A session started")
			elseif before and count == 0 then
				self:Note("stop", "Everything is switched off")
			end
			local info = window.dashboard.snapshot
			for _, stat in ipairs(info and info.stats or {}) do
				local value = stat.track and X.dashboardData.number(stat.value)
				if value and stat.id then
					local entry = gains[stat.id]
					if not entry then
						entry = { first = value }
						gains[stat.id] = entry
						table.insert(order, stat.id)
					end
					entry.label, entry.last = stat.label, value
				end
			end
			watchErrors()
		end

		function self:Summary()
			local active = {}
			for _, option in ipairs(X.activeActions(library)) do
				table.insert(active, option.Title)
			end
			local changes = {}
			for _, id in ipairs(order) do
				local entry = gains[id]
				table.insert(
					changes,
					("%s: %s (%s)"):format(
						entry.label,
						X.dashboardData.amount(entry.last),
						X.dashboardData.signed(entry.last - entry.first)
					)
				)
			end
			local timeline = {}
			for index = #events, math.max(1, #events - 9), -1 do
				table.insert(timeline, X.duration(events[index].at) .. "  " .. events[index].text)
			end
			return {
				duration = os.clock() - started,
				running = runningFor,
				active = active,
				gains = changes,
				timeline = timeline,
				errors = #library.Errors,
			}
		end

		local nextPoll = 0
		window.scope:Connect(X.RunService.Heartbeat, function()
			local now = os.clock()
			if now >= nextPoll and window.ready then
				nextPoll = now + POLL
				local ok, problem = pcall(self.Update, self)
				if not ok then
					nextPoll = now + 5
					X.report("session recap", problem)
				end
			end
		end)
		return self
	end

	local function validAddress(address)
		local host, rest = address:match("^https://([%w%.]+)/api/webhooks/(.+)$")
		local allowed = host == "discord.com"
			or host == "ptb.discord.com"
			or host == "canary.discord.com"
			or host == "discordapp.com"
		return allowed and rest:match("^%d+/[%w_%-]+$") ~= nil
	end

	local function clip(value)
		if #value <= 900 then
			return value
		end
		local stop = 897
		while stop > 1 and (value:byte(stop + 1) or 0) >= 128 and value:byte(stop + 1) < 192 do
			stop -= 1
		end
		return value:sub(1, stop) .. "…"
	end

	function X.session(library, window)
		local recap = window.recap

		local function mine(control)
			control.Local, control.Interface, control.Shortcut = true, true, false
			return control
		end
		local function switch(section, id, title, default, description)
			return mine(
				section:AddToggle(id, { Title = title, Default = default, Description = description })
			)
		end

		-- ============ Session recap ============
		local sessionTab = window:AddTab({ Title = "Session", Icon = "clock", Group = "Other" })
		local overview = sessionTab:AddSection({ Title = "Session recap", Icon = "clock", Column = 1 })
		local totals = overview:AddParagraph({ Title = "Overview" })
		local earned = overview:AddParagraph({ Title = "Gains" })
		local history = sessionTab:AddSection({ Title = "Timeline", Icon = "list", Column = 2 })
		local timeline = history:AddParagraph({ Title = "Newest first" })
		local function describe()
			local summary = recap:Summary()
			return ("Open for %s\nFeatures ran for %s\nRunning now: %s\nUI errors: %d"):format(
				X.duration(summary.duration),
				X.duration(summary.running),
				#summary.active > 0 and table.concat(summary.active, ", ") or "nothing",
				summary.errors
			),
				#summary.gains > 0 and table.concat(summary.gains, "\n")
					or "Tracked dashboard numbers appear here.",
				#summary.timeline > 0 and table.concat(summary.timeline, "\n") or "Nothing has happened yet."
		end
		local function drawRecap()
			local a, b, c = describe()
			totals:SetValue(a)
			earned:SetValue(b)
			timeline:SetValue(c)
		end
		overview:AddButtonPair({
			Title = "Copy recap",
			Callback = function()
				local a, b, c = describe()
				local text = table.concat({ a, b, c }, "\n\n")
				window:Notify({ Content = X.copy(text) and "Recap copied." or "Clipboard unavailable." })
			end,
		}, {
			Title = "Start over",
			Callback = function()
				recap:Reset()
				drawRecap()
			end,
		})

		-- ============ Webhook ============
		local tab = window:AddTab({ Title = "Webhook", Icon = "send", Group = "Other" })
		local link = tab:AddSection({ Title = "Discord webhook", Icon = "link", Column = 1 })
		local address = mine(link:AddInput("ExorionWebhookUrl", {
			Title = "Webhook address",
			Placeholder = "https://discord.com/api/webhooks/…",
			MaxLength = 300,
		}))
		window.webhookInput = address
		local enabled = switch(link, "ExorionWebhookOn", "Send messages", false)
		local state = link:AddParagraph({ Title = "Status", Content = "Off. Nothing is sent." })

		local when = tab:AddSection({ Title = "When to send", Icon = "bell", Column = 1 })
		local triggers = {
			start = switch(when, "ExorionHookStart", "A session starts", true),
			stop = switch(when, "ExorionHookStop", "Everything stops", true),
			feature = switch(when, "ExorionHookFeature", "Any feature changes", false),
			error = switch(when, "ExorionHookError", "An error happens", true),
			timer = switch(when, "ExorionHookTimer", "The stop timer finishes", true),
		}
		local every = mine(when:AddSlider("ExorionHookEvery", {
			Title = "Progress report every (0 = off)",
			Min = 0,
			Max = 120,
			Default = 0,
			Suffix = " min",
		}))

		local what = tab:AddSection({ Title = "What to include", Icon = "clipboard", Column = 2 })
		local include = {
			active = switch(what, "ExorionHookActive", "Running features", true),
			time = switch(what, "ExorionHookTime", "Session time", true),
			stats = switch(what, "ExorionHookStats", "Dashboard stats", true),
			gains = switch(what, "ExorionHookGains", "Gains this session", true),
			timeline = switch(what, "ExorionHookTimeline", "Recent timeline", false),
			server = switch(what, "ExorionHookServer", "Server players", false),
			job = switch(what, "ExorionHookJob", "Server Job ID", false),
			name = switch(what, "ExorionHookName", "My username", false, "Never sent in streamer mode"),
		}
		local note = mine(what:AddInput("ExorionHookNote", {
			Title = "Your own note",
			Placeholder = "shown at the top of every message",
			MaxLength = 200,
		}))
		local sample = tab:AddSection({ Title = "Preview", Icon = "eye", Column = 2 })
		local preview = sample:AddParagraph({ Title = "Next message" })

		local function compose(heading, reason)
			local summary = recap:Summary()
			local fields = {}
			local function add(name, value)
				if value and value ~= "" then
					table.insert(fields, { name = name, value = clip(value), inline = false })
				end
			end
			add("Why you got this", reason)
			if include.active.Value then
				add("Running", #summary.active > 0 and table.concat(summary.active, "\n") or "Nothing")
			end
			if include.time.Value then
				add(
					"Time",
					("Open %s · running %s"):format(
						X.duration(summary.duration),
						X.duration(summary.running)
					)
				)
			end
			local info = window.dashboard.snapshot
			if include.stats.Value and info then
				local lines = {}
				for _, stat in ipairs(info.stats) do
					table.insert(lines, stat.label .. ": " .. X.dashboardData.amount(stat.value))
				end
				add("Stats" .. (info.mode and " · " .. info.mode or ""), table.concat(lines, "\n"))
			end
			if include.gains.Value then
				add("Gains", table.concat(summary.gains, "\n"))
			end
			if include.timeline.Value then
				add("Timeline", table.concat(summary.timeline, "\n"))
			end
			if include.server.Value then
				add("Server", ("%d / %d players"):format(#X.Players:GetPlayers(), X.Players.MaxPlayers))
			end
			if not library.Streamer then
				if include.job.Value then
					add("Job ID", game.JobId)
				end
				if include.name.Value then
					add("Player", X.player.Name)
				end
			end
			return {
				username = "Exorion",
				allowed_mentions = { parse = {} }, -- a message must never ping anyone
				embeds = {
					{
						title = clip(window.title .. " · " .. heading),
						description = note.Value ~= "" and note.Value or nil,
						color = tonumber(X.colors.Accent:ToHex(), 16),
						fields = fields,
						footer = { text = "Exorion " .. tostring(window.version) },
					},
				},
			}
		end

		local queue, sending = {}, false
		local function sender()
			if library.request then
				return library.request
			end
			if type(request) == "function" then
				return request
			end
			if type(http_request) == "function" then
				return http_request
			end
			return nil
		end
		local function post(payload)
			local send = sender()
			if not send then
				return false, "This executor cannot send web requests."
			end
			local ok, reply = pcall(send, {
				Url = address.Value,
				Method = "POST",
				Headers = { ["Content-Type"] = "application/json" },
				Body = X.HttpService:JSONEncode(payload),
			})
			-- the reply is never printed: it could repeat the private address
			if not ok or type(reply) ~= "table" then
				return false, "Could not reach Discord."
			end
			local code = tonumber(reply.StatusCode) or 0
			if code >= 200 and code < 300 then
				return true
			end
			if code == 429 then
				local fine, body = pcall(function()
					return X.HttpService:JSONDecode(reply.Body)
				end)
				return false, "Discord asked to slow down.", fine and tonumber(body.retry_after) or 10
			end
			return false, "Discord refused the message (code " .. code .. ")."
		end
		local function drain()
			if sending then
				return
			end
			sending = true
			task.spawn(function()
				while #queue > 0 and not window.scope.dead do
					local payload = table.remove(queue, 1)
					local done, problem, wait = post(payload)
					if window.scope.dead then
						break
					end
					state:SetValue(done and "Last message sent." or problem)
					if wait and #queue < QUEUE then
						table.insert(queue, 1, payload)
					end
					if #queue > 0 then
						task.wait(math.clamp(wait or GAP, 1, 60))
					end
				end
				sending = false
			end)
		end
		local function deliver(heading, reason)
			if not validAddress(address.Value) then
				state:SetValue("Paste a Discord webhook address first.")
				return false
			end
			if #queue >= QUEUE then
				table.remove(queue, 1)
			end
			table.insert(queue, compose(heading, reason))
			drain()
			return true
		end
		link:AddButton({
			Title = "Send a test message",
			Callback = function()
				if deliver("Test message", "You pressed Send a test message.") and sending then
					state:SetValue("Sending…")
				end
			end,
		})

		local HEADINGS = {
			start = "Session started",
			stop = "Session stopped",
			feature = "Feature changed",
			error = "Something went wrong",
			timer = "Stop timer finished",
		}
		local lastError = -math.huge
		recap:Listen(function(kind, message)
			local trigger = triggers[kind]
			if not (enabled.Value and trigger and trigger.Value) then
				return
			end
			if kind == "error" then
				-- a repeating error must not flood the channel
				if os.clock() - lastError < 60 then
					return
				end
				lastError = os.clock()
			end
			deliver(HEADINGS[kind], message)
		end)

		local reportAt, nextDraw = nil, 0
		window.scope:Connect(X.RunService.Heartbeat, function()
			local now = os.clock()
			if now < nextDraw then
				return
			end
			nextDraw = now + 1
			local minutes = every.Value
			if enabled.Value and minutes > 0 and #X.activeActions(library) > 0 then
				reportAt = reportAt or now + minutes * 60
				if now >= reportAt then
					reportAt = now + minutes * 60
					deliver("Progress report", ("Your report every %d minutes."):format(minutes))
				end
			else
				reportAt = nil
			end
			if window.visible and window.selected == sessionTab then
				drawRecap()
			elseif window.visible and window.selected == tab then
				local embed = compose("Preview", "Shows why the message was sent.").embeds[1]
				local lines = { embed.title, embed.description }
				for _, field in ipairs(embed.fields) do
					table.insert(lines, "\n" .. field.name .. "\n" .. field.value)
				end
				preview:SetValue(table.concat(lines, "\n"))
			end
		end)
		enabled:OnChanged(function(on)
			state:SetValue(on and "On. Messages follow your choices." or "Off. Nothing is sent.")
		end)
		window.RefreshSession = function()
			nextDraw = 0
			drawRecap()
		end
	end
end
