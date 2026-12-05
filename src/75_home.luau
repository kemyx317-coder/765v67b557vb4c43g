-- Shared Home tab for every Exorion window.
do
	function X.home(library, window, options)
		local tab = window:AddTab({ Title = "Home", Icon = "home", Group = "Main" })
		local welcome = tab:AddSection({ Title = "Welcome", Icon = "hand", Column = 1 })
		welcome:AddWelcome({ Detail = options.HomeDetail or window.version })
		local status = tab:AddSection({ Title = "Status", Icon = "activity", Column = 2 })
		local tiles = status:AddStats({ "session", "features on", "fps", "ping", "players" }, 3)
		local quick = tab:AddSection({ Title = "Quick actions", Icon = "target", Column = 1 })
		quick:AddButtonPair({
			Title = "Dashboard settings",
			Callback = function()
				local section = window.DashboardSection
				if section then
					window:Reveal({ section = section, row = section.Root })
				else
					window:Notify({ Title = window.title, Content = "This panel does not include Settings." })
				end
			end,
		}, {
			Title = "Pause all",
			Callback = function()
				library:PauseAll()
			end,
		})
		local tip = tab:AddSection({ Title = "Tip", Icon = "lightbulb", Column = 2 })
		tip:AddParagraph({
			Content = "Search finds controls across every tab. Your pinned and favorite controls are in Settings → Quick access.",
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
		end)
		return tab
	end
end
