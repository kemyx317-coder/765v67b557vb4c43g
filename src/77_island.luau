-- Exorion Island: a pill at the top of the screen that shows what is running.
-- Press it to open the running actions; it reads the same feed as the dashboard.
do
	local PILL, MIN_WIDTH, MAX_WIDTH, OPEN_WIDTH, MAX_ROWS = 38, 120, 280, 300, 5

	local function say(window, message)
		window:Notify({ Title = window.title, Content = message })
	end

	local function teleport(window, job)
		local ok, problem = pcall(function()
			game:GetService("TeleportService"):TeleportToPlaceInstance(game.PlaceId, job, X.player)
		end)
		if not ok then
			say(window, "Teleport failed: " .. tostring(problem))
		end
	end

	-- used when the panel brings no server hop of its own
	local function hop(window)
		say(window, "Looking for another server…")
		task.spawn(function()
			local ok, found = pcall(function()
				local address =
					"https://games.roblox.com/v1/games/%d/servers/Public?excludeFullGames=true&limit=100"
				-- selene: allow(incorrect_standard_library_use)
				local reply = X.HttpService:JSONDecode(game:HttpGet(address:format(game.PlaceId)))
				local open = {}
				for _, server in ipairs(reply.data) do
					if server.id ~= game.JobId and (server.playing or 0) < (server.maxPlayers or 0) then
						table.insert(open, server.id)
					end
				end
				return #open > 0 and open[math.random(#open)] or nil
			end)
			if window.scope.dead then
				return
			end
			if ok and found then
				teleport(window, found)
			else
				say(window, ok and "No other server with room." or "Could not read the server list.")
			end
		end)
	end

	function X.island(library, window)
		local scope = window.scope
		local dashboard = window.dashboard
		local D = X.dashboardData
		local self = { enabled = false, open = false }
		window.island = self

		local holder = X.round(
			X.make("Frame", {
				Name = "Island",
				Visible = false,
				Active = true,
				ClipsDescendants = true,
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 8),
				Size = UDim2.fromOffset(MIN_WIDTH, PILL),
				Theme = { BackgroundColor3 = "Background" },
			}, window.noticeLayer),
			19
		)
		local edge = X.stroke(holder, "Accent", 0.7, 1.2)
		local scaler = X.make("UIScale", {}, holder)

		local function text(parent, properties)
			local base = {
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextSize = 12,
				Theme = { TextColor3 = "Text" },
			}
			for key, value in pairs(properties) do
				base[key] = value
			end
			return X.make("TextLabel", base, parent)
		end

		-- measures text outside the scaled pill, so the pill is only as wide as its words
		local function ruler(size, weight)
			local object = text(window.noticeLayer, {
				Name = "IslandRuler",
				TextSize = size,
				Weight = weight,
				TextTransparency = 1,
				TextTruncate = Enum.TextTruncate.None,
				Position = UDim2.fromOffset(0, -200),
				Size = UDim2.fromOffset(1000, 20),
			})
			return function(value)
				object.Text = value
				local bounds = object.TextBounds
				if bounds and bounds.X > 0 then
					return math.ceil(bounds.X)
				end
				return math.ceil((utf8.len(value) or #value) * size * 0.55)
			end
		end
		local titleWidth = ruler(13, Enum.FontWeight.Bold)
		local sideWidth = ruler(12)

		local head = X.make("TextButton", {
			Name = "IslandHeader",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, PILL),
		}, holder)
		local bars = {}
		for index = 1, 3 do
			bars[index] = X.round(
				X.make("Frame", {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 9 + index * 5, 0.5, 0),
					Size = UDim2.fromOffset(3, 4),
					Theme = { BackgroundColor3 = "Accent" },
				}, head),
				2
			)
		end
		local title = text(head, {
			Name = "IslandTitle",
			Weight = Enum.FontWeight.Bold,
			TextSize = 13,
			Position = UDim2.fromOffset(38, 0),
			Size = UDim2.new(1, -140, 1, 0),
		})
		local side = text(head, {
			Name = "IslandSide",
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -32, 0, 0),
			Size = UDim2.new(0, 68, 1, 0),
			Theme = { TextColor3 = "DimText" },
		})
		local chevron = X.icon(head, "chevron-down", 14, "DimText", { Position = UDim2.new(1, -25, 0.5, -7) })

		local body = X.make("ScrollingFrame", {
			Name = "IslandBody",
			Visible = false,
			Position = UDim2.fromOffset(0, PILL),
			Size = UDim2.new(1, 0, 1, -PILL),
			CanvasSize = UDim2.fromOffset(0, 0),
			ScrollBarThickness = 2,
			Theme = { ScrollBarImageColor3 = "Outline" },
		}, holder)
		X.list(body, 6, { HorizontalAlignment = Enum.HorizontalAlignment.Center })
		local function block(name, order, height)
			return X.make("Frame", {
				Name = name,
				BackgroundTransparency = 1,
				LayoutOrder = order,
				Size = UDim2.new(1, -24, 0, height),
			}, body)
		end
		local statusRow = block("IslandStatusRow", 1, 16)
		local status = text(statusRow, {
			Name = "IslandStatus",
			Size = UDim2.fromScale(1, 1),
			Theme = { TextColor3 = "DimText" },
		})
		local subjectRow = block("IslandSubjectRow", 2, 16)
		local subject = text(subjectRow, {
			Name = "IslandSubject",
			Weight = Enum.FontWeight.Medium,
			Size = UDim2.fromScale(1, 1),
		})
		local progress = block("IslandProgress", 3, 6)
		X.round(progress, 3)
		progress.BackgroundTransparency = 0
		X.bind(progress, "BackgroundColor3", "Element")
		local fill = X.round(
			X.make(
				"Frame",
				{ Size = UDim2.fromScale(0, 1), Theme = { BackgroundColor3 = "Accent" } },
				progress
			),
			3
		)
		local stats = block("IslandStats", 4, 40)
		local slots = {}
		for index = 1, D.limits.hud do
			local tile = X.round(
				X.make("Frame", { Visible = false, Theme = { BackgroundColor3 = "Panel" } }, stats),
				8
			)
			slots[index] = {
				tile = tile,
				value = text(tile, {
					Weight = Enum.FontWeight.Bold,
					TextXAlignment = Enum.TextXAlignment.Center,
					Position = UDim2.fromOffset(4, 5),
					Size = UDim2.new(1, -8, 0, 16),
				}),
				name = text(tile, {
					TextSize = 10,
					TextXAlignment = Enum.TextXAlignment.Center,
					Position = UDim2.fromOffset(4, 22),
					Size = UDim2.new(1, -8, 0, 13),
					Theme = { TextColor3 = "DimText" },
				}),
			}
		end

		local function pill(parent, name, caption, slot)
			local button = X.round(
				X.make("TextButton", {
					Name = name,
					Text = caption,
					Weight = Enum.FontWeight.Medium,
					TextSize = 12,
					Theme = { BackgroundColor3 = "Element", TextColor3 = slot or "Text" },
				}, parent),
				8
			)
			X.ripple(scope, button)
			return button
		end

		local rows = {}
		for index = 1, MAX_ROWS do
			local row = block("IslandRow" .. index, 4 + index, 30)
			row.Visible = false
			X.round(row, 8)
			row.BackgroundTransparency = 0
			X.bind(row, "BackgroundColor3", "Panel")
			local dot = X.round(
				X.make("Frame", {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 10, 0.5, 0),
					Size = UDim2.fromOffset(6, 6),
					Theme = { BackgroundColor3 = "Accent" },
				}, row),
				3
			)
			local name = text(row, { Position = UDim2.fromOffset(24, 0), Size = UDim2.new(1, -90, 1, 0) })
			local stop = pill(row, "IslandStop" .. index, "Stop")
			stop.AnchorPoint = Vector2.new(1, 0.5)
			stop.Position = UDim2.new(1, -3, 0.5, 0)
			local entry = { row = row, dot = dot, name = name, stop = stop }
			rows[index] = entry
			scope:Connect(stop.Activated, function()
				local option = entry.id and library.Options[entry.id]
				if option and not window.modal then
					option:SetValue(false)
					self.Refresh()
				end
			end)
		end
		local noteRow = block("IslandNoteRow", 20, 16)
		local note = text(noteRow, {
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			Theme = { TextColor3 = "DimText" },
		})
		local serverRow = block("IslandServerRow", 25, 14)
		local server = text(serverRow, {
			Name = "IslandServer",
			TextSize = 11,
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			Theme = { TextColor3 = "DimText" },
		})
		local footer = block("IslandFooter", 30, 96)
		local pause = pill(footer, "IslandPause", "Stop all", "Risky")
		local boardButton = pill(footer, "IslandDashboard", "Dashboard")
		local menu = pill(footer, "IslandMenu", "Hide menu")
		local rejoin = pill(footer, "IslandRejoin", "Rejoin")
		local hopButton = pill(footer, "IslandHop", "Server hop")
		local copy = pill(footer, "IslandCopy", "Copy Job ID")
		local timer = pill(footer, "IslandTimer", "Stop timer: off")
		local grid = {
			{ pause, boardButton, menu },
			{ rejoin, hopButton, copy },
			{ timer },
		}
		local function arrange(height)
			for line, buttons in ipairs(grid) do
				local share = 1 / #buttons
				for column, button in ipairs(buttons) do
					button.Position =
						UDim2.new((column - 1) * share, column > 1 and 3 or 0, 0, (line - 1) * (height + 6))
					button.Size = UDim2.new(share, #buttons > 1 and -3 or 0, 0, height)
				end
			end
			footer.Size = UDim2.new(1, -24, 0, #grid * height + (#grid - 1) * 6)
		end

		-- what Stop all switched off, so one more press brings exactly that back
		local stopped, resumable = nil, false
		local function stopAll()
			local ids = {}
			for _, option in ipairs(X.activeActions(library)) do
				table.insert(ids, option.Id)
			end
			library:PauseAll()
			if #ids > 0 then
				stopped = ids
			end
		end
		local function resume()
			for _, id in ipairs(stopped or {}) do
				local option = library.Options[id]
				if option and option.Value ~= true then
					option:SetValue(true)
				end
			end
			stopped = nil
		end

		local MINUTES = { 0, 15, 30, 60, 120 }
		local choice, deadline = 1, nil
		local function checkTimer(now)
			if deadline and now >= deadline then
				choice, deadline = 1, nil
				stopAll()
				say(window, "Stop timer finished: features are off.")
				if window.recap then
					window.recap:Note("timer", "Your stop timer reached zero.")
				end
			end
		end

		local known, activeSince, flashText, flashUntil = nil, nil, nil, 0
		local lastWidth, lastHeight, live = 0, 0, false
		local lastX, lastY

		-- a short message and a flash of the border whenever a feature changes
		local function announce(actions, now)
			local current = {}
			for _, option in ipairs(actions) do
				current[option.Id] = option.Title
			end
			if known then
				local message
				for id, name in pairs(current) do
					if not known[id] then
						message = name .. " on"
					end
				end
				for id, name in pairs(known) do
					if not current[id] then
						message = name .. " off"
					end
				end
				if message then
					flashText, flashUntil = message, now + 1.8
					edge.Transparency = 0
					edge.Thickness = 2.4
					X.tween(edge, 0.8, { Transparency = 0.7, Thickness = 1.2 })
				end
			end
			known = current
		end

		-- Level with Roblox's own top bar buttons, centred on the screen but kept in
		-- the part of the bar Roblox leaves free; just below it when there is no room.
		local function topBar(width, height)
			local ok, x, y = pcall(function()
				local service = game:GetService("GuiService")
				local free = service.TopbarInset
				local inset = service:GetGuiInset()
				assert(free.Height >= height and free.Width >= width + 16, "no room")
				local layer = window.noticeLayer.AbsolutePosition
				local middle = layer.X + inset.X + window:Viewport().X / 2
				local centre = math.clamp(middle, free.Min.X + width / 2 + 8, free.Max.X - width / 2 - 8)
				local top = math.max(free.Min.Y, free.Max.Y - height - 4)
				return centre - middle, top - inset.Y - layer.Y
			end)
			if ok then
				return x, y
			end
			return 0, 8
		end

		local function render()
			checkTimer(os.clock())
			local shown = self.enabled and not window.modal and not window:Covered()
			if not shown then
				if self.open and window:Covered() then
					self.open = false
					body.Visible = false
					chevron.Image = X.iconId("chevron-down")
				end
				holder.Visible = false
				window.islandReserve = 0
				return
			end
			local now = os.clock()
			local actions = X.activeActions(library)
			local info = dashboard.snapshot
			announce(actions, now)
			live = info ~= nil or #actions > 0
			activeSince = live and (activeSince or now) or nil

			local heading = window.title
			if now < flashUntil then
				heading = flashText
			elseif info and info.mode then
				heading = info.mode
			elseif #actions == 1 then
				heading = actions[1].Title
			elseif #actions > 1 then
				heading = #actions .. " features running"
			elseif info then
				heading = "Running"
			end
			title.Text = heading
			if live then
				local elapsed = info and info.elapsed or now - activeSince
				side.Text = X.duration(math.clamp(elapsed, 0, 1e10))
			else
				local ping = window.effects and window.effects.ping
				side.Text = ping and (ping .. " ms") or "Idle"
			end

			local view = window:Viewport()
			local scale = window.scale or 1
			local touch = window:TouchTarget()
			local pillHeight = math.max(PILL, touch or 0)
			local rowHeight = touch or 30
			scaler.Scale = scale
			head.Size = UDim2.new(1, 0, 0, pillHeight)
			body.Position = UDim2.fromOffset(0, pillHeight)
			body.Size = UDim2.new(1, 0, 1, -pillHeight)

			local reading = sideWidth(side.Text) + 4
			side.Size = UDim2.new(0, reading, 1, 0)
			side.Position = UDim2.new(1, -28, 0, 0)
			title.Size = UDim2.new(1, -(36 + reading + 38), 1, 0)
			-- rounded up in steps so a ticking timer does not make the pill twitch
			local fitted = math.ceil((36 + titleWidth(heading) + 14 + reading + 28) / 8) * 8
			local width = math.clamp(fitted, MIN_WIDTH, MAX_WIDTH)
			local height = pillHeight
			if self.open then
				width = OPEN_WIDTH
				status.Text = info and info.status ~= "" and info.status
					or (live and "Running now" or "Nothing running")
				local about
				local stage = info and info.segments
				if stage and (not info.target or info.genericPreview) then
					about = ("%s %d of %d%s"):format(
						stage.title,
						stage.current,
						stage.total,
						stage.note and "  " .. stage.note or ""
					)
				elseif info and info.target then
					about = info.target.label or info.target.title
				elseif info and info.lists[1] then
					about = info.lists[1].headline or info.lists[1].title
				end
				subjectRow.Visible = about ~= nil
				subject.Text = about or ""
				local ratio
				if info and info.target then
					ratio = D.ratio(info.target.health, info.target.maxHealth)
				end
				if not ratio and info and info.segments then
					ratio = info.segments.current / info.segments.total
				end
				progress.Visible = ratio ~= nil
				if ratio then
					X.tween(fill, 0.25, { Size = UDim2.fromScale(ratio, 1) })
				end
				local readings = {}
				for index = 1, D.limits.hud do
					local stat = info and info.hud[index]
					if stat then
						table.insert(readings, stat)
					end
				end
				stats.Visible = #readings > 0
				for index, slot in ipairs(slots) do
					local stat = readings[index]
					slot.tile.Visible = stat ~= nil
					if stat then
						local share = 1 / #readings
						slot.tile.Position = UDim2.new((index - 1) * share, index > 1 and 3 or 0, 0, 0)
						slot.tile.Size = UDim2.new(share, #readings > 1 and -3 or 0, 1, 0)
						local reading = D.amount(stat.value)
						if slot.statId == stat.id and slot.value.Text ~= reading then
							X.flash(slot.value)
						end
						slot.statId = stat.id
						slot.value.Text = reading
						slot.name.Text = stat.label
					end
				end
				local count = math.min(#actions, MAX_ROWS)
				for index, entry in ipairs(rows) do
					local option = index <= count and actions[index] or nil
					entry.id = option and option.Id
					entry.row.Visible = option ~= nil
					entry.row.Size = UDim2.new(1, -24, 0, rowHeight + (touch and 0 or 2))
					entry.stop.Size = UDim2.fromOffset(math.max(56, touch or 0), touch or 26)
					if option then
						entry.name.Text = option.Title
					end
				end
				noteRow.Visible = count == 0 or #actions > count
				note.Text = count == 0 and "Switch a feature on and it appears here."
					or ("+ %d more in the menu"):format(#actions - count)
				arrange(touch or 28)
				menu.Text = window.visible and "Hide menu" or "Open menu"
				boardButton.Text = dashboard.enabled and "Hide board" or "Show board"
				if #actions > 0 then
					stopped = nil
				end
				local canResume = #actions == 0 and stopped ~= nil
				pause.Text = canResume and ("Resume (" .. #stopped .. ")") or "Stop all"
				if canResume ~= resumable then
					resumable = canResume
					X.bind(pause, "TextColor3", canResume and "Accent" or "Risky")
				end
				timer.Text = deadline and ("Stops all in " .. X.duration(math.ceil(deadline - now)))
					or "Stop timer: off"
				local effects = window.effects
				server.Text = ("%s fps  ·  %s ms  ·  %d / %d players"):format(
					tostring(effects and effects.fps or "--"),
					tostring(effects and effects.ping or "--"),
					#X.Players:GetPlayers(),
					X.Players.MaxPlayers
				)

				local content, blocks = 0, 0
				for _, child in ipairs({ statusRow, subjectRow, progress, stats, noteRow, serverRow, footer }) do
					if child.Visible then
						content += child.Size.Y.Offset
						blocks += 1
					end
				end
				for _, entry in ipairs(rows) do
					if entry.row.Visible then
						content += entry.row.Size.Y.Offset
						blocks += 1
					end
				end
				content += math.max(0, blocks - 1) * 6 + 12
				body.CanvasSize = UDim2.fromOffset(0, content)
				height = math.min(pillHeight + content, math.max(pillHeight, view.Y / scale - 16))
			end
			width = math.min(width, math.max(1, view.X / scale - 16))

			local entering = not holder.Visible
			holder.Visible = true
			local x, y = topBar(width * scale, pillHeight * scale)
			window.islandReserve = math.max(0, y + pillHeight * scale + 8)
			if entering then
				holder.Position = UDim2.new(0.5, x, 0, y - pillHeight * scale - 8)
			end
			if entering or width ~= lastWidth or height ~= lastHeight or x ~= lastX or y ~= lastY then
				lastWidth, lastHeight, lastX, lastY = width, height, x, y
				-- one tween for both: a second tween on the same frame would cancel the drop-in
				X.tween(holder, 0.34, {
					Position = UDim2.new(0.5, x, 0, y),
					Size = UDim2.fromOffset(width, height),
				}, Enum.EasingStyle.Back)
			end
		end
		self.Refresh = render

		function self:SetOpen(open)
			self.open = open == true
			body.Visible = self.open
			chevron.Image = X.iconId(self.open and "chevron-up" or "chevron-down")
			render()
		end
		function self:SetEnabled(enabled)
			self.enabled = enabled == true
			dashboard:SetFeed(self.enabled)
			if not self.enabled then
				choice, deadline = 1, nil -- a hidden timer must not surprise anyone
				self:SetOpen(false)
			else
				render()
			end
		end

		X.ripple(scope, head)
		scope:Connect(head.Activated, function()
			self:SetOpen(not self.open)
		end)
		scope:Connect(menu.Activated, function()
			window:Toggle()
			render()
		end)
		local function press(button, action)
			scope:Connect(button.Activated, function()
				if not window.modal then
					action()
					render()
				end
			end)
		end
		press(pause, function()
			if resumable and stopped then
				resume()
			else
				stopAll()
			end
		end)
		press(boardButton, function()
			local option = library.Options.FarmDashboard
			if option then
				option:SetValue(not option.Value)
			else
				dashboard:SetEnabled(not dashboard.enabled)
			end
			dashboard.Refresh()
		end)
		-- leaving the server always asks first
		local function leave(title, question, run)
			if library.ReadOnly then
				say(window, "Audit mode: teleports are switched off.")
				return
			end
			window:Dialog({
				Title = title,
				Content = question,
				Buttons = { { Title = "Cancel" }, { Title = title, Callback = run } },
			})
		end
		press(rejoin, function()
			leave("Rejoin", "Leave and rejoin this server?", function()
				if library.onRejoin then
					X.call("rejoin", library.onRejoin)
				else
					teleport(window, game.JobId)
				end
			end)
		end)
		press(hopButton, function()
			leave("Server hop", "Leave this server and join another one?", function()
				if library.onServerHop then
					X.call("server hop", library.onServerHop)
				else
					hop(window)
				end
			end)
		end)
		press(copy, function()
			if library.Streamer then
				say(window, "The Job ID is hidden in streamer mode.")
				return
			end
			say(window, X.copy(game.JobId) and "Job ID copied." or "Clipboard unavailable.")
		end)
		press(timer, function()
			choice = choice % #MINUTES + 1
			deadline = MINUTES[choice] > 0 and os.clock() + MINUTES[choice] * 60 or nil
		end)
		scope:Connect(X.Input.InputBegan, function(input)
			if self.open and X.isPress(input) and not X.inside(holder, input.Position) then
				self:SetOpen(false)
			end
		end)

		local nextRender = 0
		scope:Connect(X.RunService.Heartbeat, function()
			local now = os.clock()
			if now >= nextRender then
				nextRender = now + (window.saver and 1 or 0.25)
				local ok, problem = pcall(render)
				if not ok then
					nextRender = now + 5
					X.report("island", problem)
				end
			end
			if not holder.Visible then
				return
			end
			-- equaliser while something runs, a calm resting shape otherwise
			local moving = live and not X.instant
			for index, bar in ipairs(bars) do
				local size = moving and 6 + 9 * math.abs(math.sin(now * (3.1 + index * 0.9) + index)) or 4
				bar.Size = UDim2.fromOffset(3, size)
			end
			if self.open then
				for index, entry in ipairs(rows) do
					entry.dot.BackgroundTransparency = X.instant and 0
						or 0.35 + 0.35 * math.sin(now * 4 + index)
				end
			end
		end)
		return self
	end
end
