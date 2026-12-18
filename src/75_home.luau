-- Shared Home tab for every Exorion window.
do
	-- raise it whenever the cards' default places change, so saved places from before are dropped
	X.HOME_LAYOUT = 2
	-- rendered by assets/render_discord_banner.py; downloaded when Home is built
	X.DISCORD_BANNER =
		"https://raw.githubusercontent.com/kemyx317-coder/765v67b557vb4c43g/main/assets/discord-banner.png?v=2"
	function X.home(library, window, options)
		local tab = window:AddTab({ Title = "Home", Icon = "home", Group = "Main" })
		local welcome = tab:AddSection({ Title = "Welcome", Icon = "hand", Column = 1 })
		-- HomeName or window.HomeWelcome:SetName(...) shows a name from the host (e.g. Discord)
		window.HomeWelcome =
			welcome:AddWelcome({ Name = options.HomeName, Detail = options.HomeDetail or window.version })
		-- the game you are in: its thumbnail and name. HomeBanner = false leaves it out, a table
		-- replaces any of Title, Subtitle, Image and Style; window.HomeBanner changes it later
		if options.HomeBanner ~= false then
			local custom = type(options.HomeBanner) == "table" and options.HomeBanner or {}
			local compact = custom.Style == "Compact"
			local game_ = tab:AddSection({ Title = "Game", Icon = "gamepad", Column = 2 })
			local banner = game_:AddBanner({
				Style = custom.Style,
				Title = custom.Title or "",
				Subtitle = custom.Subtitle,
				Image = custom.Image or (compact and ("rbxthumb://type=GameIcon&id=%s&w=150&h=150"):format(
					tostring(game.GameId)
				) or ("rbxthumb://type=GameThumbnail&id=%s&w=768&h=432"):format(tostring(game.PlaceId))),
			})
			window.HomeBanner = banner
			if not (custom.Title and custom.Subtitle) then
				task.spawn(function()
					local ok, info = pcall(function()
						return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId)
					end)
					if not ok or type(info) ~= "table" or library.Unloaded then
						return
					end
					if not custom.Title then
						banner:SetTitle(info.Name or "")
					end
					local creator = type(info.Creator) == "table" and info.Creator.Name
					if not custom.Subtitle and creator then
						banner:SetSubtitle("by " .. creator)
					end
				end)
			end
		end
		local status = tab:AddSection({ Title = "Status", Icon = "activity", Column = 2 })
		local tiles = status:AddStats({ "session", "features on", "fps", "ping", "players" }, 3)
		local function say(message)
			window:Notify({ Title = window.title, Content = message })
		end
		-- community sits under the profile card
		local community = tab:AddSection({ Title = "Community", Icon = "users", Column = 1 })
		-- the Discord server: a grayscale picture of the Aperture mark that the theme's accent
		-- colours, with the server's name and live member counts read from the invite
		local discord = community:AddBanner({
			Title = "Discord",
			Subtitle = "Updates, support and new panels",
			Image = X.DISCORD_BANNER,
			Tint = "Accent",
		})
		task.spawn(function()
			local code = library:GetDiscordLink():match("discord%.gg/([%w%-]+)")
				or library:GetDiscordLink():match("invite/([%w%-]+)")
			local ok, invite = pcall(function()
				-- selene: allow(incorrect_standard_library_use)
				local body =
					game:HttpGet("https://discord.com/api/v10/invites/" .. code .. "?with_counts=true")
				return game:GetService("HttpService"):JSONDecode(body)
			end)
			local guild = ok and type(invite) == "table" and invite.guild
			if type(guild) ~= "table" or library.Unloaded then
				return
			end
			-- 1234 -> "1,234"
			local function count(value)
				local text = tostring(math.floor(tonumber(value) or 0))
				return (text:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
			end
			if type(guild.name) == "string" and guild.name ~= "" then
				discord:SetTitle(guild.name)
			end
			if invite.approximate_member_count then
				discord:SetSubtitle(
					("%s members · %s online"):format(
						count(invite.approximate_member_count),
						count(invite.approximate_presence_count)
					)
				)
			end
		end)
		community:AddButton({
			Title = "Copy Discord invite",
			Callback = function()
				say(X.copy(library:GetDiscordLink()) and "Discord invite copied." or "Clipboard unavailable.")
			end,
		})

		-- ---- server: see it, copy it, join another by Job ID ----
		local server = tab:AddSection({ Title = "Server", Icon = "server", Column = 1 })
		local serverNote = server:AddParagraph({ Title = "This server", Content = "" })
		local function copyOut(text, done)
			if library.Streamer then
				say("Hidden in streamer mode.")
			else
				say(X.copy(text) and done or "Clipboard unavailable.")
			end
		end
		server:AddButtonPair({
			Title = "Copy Job ID",
			Callback = function()
				copyOut(game.JobId, "Job ID copied.")
			end,
		}, {
			Title = "Copy join script",
			Callback = function()
				copyOut(
					('game:GetService("TeleportService"):TeleportToPlaceInstance(%d, %q, game.Players.LocalPlayer)'):format(
						game.PlaceId,
						game.JobId
					),
					"Join script copied. Run it in another account to join this server."
				)
			end,
		})
		local jobInput = server:AddInput("ExorionJoinJobId", {
			Title = "Join by Job ID",
			Placeholder = "paste a Job ID or a join script",
			MaxLength = 400,
			Save = false,
			Shortcut = false,
		})
		-- a bare id, a join script or a roblox:// link all work: take the first UUID in the text
		local function readJobId(text)
			return tostring(text or ""):match(
				"%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x"
			)
		end
		local function joinServer(job)
			if library.ReadOnly then
				say("Audit mode: teleports are switched off.")
				return
			end
			if job == game.JobId then
				say("You are already in that server.")
				return
			end
			window:Dialog({
				Title = "Join server",
				Content = "Leave this server and join " .. job:sub(1, 8) .. "…?",
				Buttons = {
					{ Title = "Cancel" },
					{
						Title = "Join",
						Callback = function()
							local ok, problem = pcall(function()
								game:GetService("TeleportService")
									:TeleportToPlaceInstance(game.PlaceId, job, X.player)
							end)
							if not ok then
								say("Teleport failed: " .. tostring(problem))
							end
						end,
					},
				},
			})
		end
		server:AddButtonPair({
			Title = "Join server",
			Callback = function()
				local job = readJobId(jobInput.Value)
				if job then
					joinServer(job)
				else
					say("Paste a Job ID first.")
				end
			end,
		}, {
			Title = "Clear",
			Callback = function()
				jobInput:SetValue("")
			end,
		})
		pcall(function()
			local service = game:GetService("TeleportService")
			window.scope:Connect(service.TeleportInitFailed, function(_, result, message)
				say("Teleport failed: " .. tostring(message ~= "" and message or result))
			end)
		end)

		local tip = tab:AddSection({ Title = "Tip", Icon = "lightbulb", Column = 2 })
		tip:AddParagraph({
			Content = "Search finds controls across every tab. Pin toggles to the island in Settings → Quick access.",
		})

		local started, nextUpdate = os.clock(), 0
		window.scope:Connect(X.RunService.Heartbeat, function()
			local now = os.clock()
			if not window.visible or window.selected ~= tab or now < nextUpdate then
				return
			end
			nextUpdate = now + 0.5
			local on = 0
			for _, option in pairs(library.Options) do
				if option.Type == "Toggle" and option.Action and option.Value then
					on += 1
				end
			end
			local effects = window.effects
			tiles:Set("session", X.duration(now - started))
			tiles:Set("features on", on)
			tiles:Set("fps", effects.fps)
			tiles:Set("ping", effects.ping and (effects.ping .. " ms") or "--")
			tiles:Set("players", ("%d / %d"):format(#X.Players:GetPlayers(), X.Players.MaxPlayers))
			local job = library.Streamer and "hidden in streamer mode"
				or (game.JobId ~= "" and game.JobId or "Studio")
			serverNote:SetValue(("Place %d\nJob ID %s"):format(game.PlaceId, job))
		end)
		return tab
	end
end
