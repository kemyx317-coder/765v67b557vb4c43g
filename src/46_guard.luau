-- Closes the panel when a script explorer or remote spy is opened next to it. Panels check for
-- these tools once, when they start; this keeps watching afterwards. It looks at how the tools'
-- windows are built, so a renamed file is found as well. Nothing polls: it only runs when a new
-- window appears. Off with CreateWindow({ Guard = false }).
do
	local GLOBALS = { "SimpleSpy", "SimpleSpyExecuted", "Cobalt", "CobaltInitialized", "dex_ui" }
	local NAMES = { Dex = true, DexGui = true, SimpleSpy3 = true }

	local function has(parent, ...)
		for _, name in ipairs({ ... }) do
			if not parent:FindFirstChild(name) then
				return false
			end
		end
		return true
	end

	local function isTool(gui)
		if not gui:IsA("ScreenGui") then
			return false
		end
		if NAMES[gui.Name] or gui.Name:sub(1, 5) == "_DPP_" then
			return true
		end
		-- every Dex window
		local main = gui:FindFirstChild("Main")
		local bar = main and main:FindFirstChild("TopBar")
		if
			bar
			and has(main, "Content", "Outlines", "ResizeControls")
			and has(bar, "Title", "Close", "Minimize")
		then
			return true
		end
		-- the Dex menu button
		local button = gui:FindFirstChild("OpenButton")
		if button and button:IsA("TextButton") and button.Text == "Dex" and has(button, "MainFrame") then
			return true
		end
		-- SimpleSpy leaves its parts unnamed: its title sits three levels down
		for _, background in ipairs(gui:GetChildren()) do
			for _, panel in ipairs(background:GetChildren()) do
				for _, object in ipairs(panel:GetChildren()) do
					if object:IsA("TextButton") and object.Text == "SimpleSpy" then
						return true
					end
				end
			end
		end
		return false
	end

	local function spyRunning()
		local env = type(getgenv) == "function" and getgenv() or nil
		for _, key in ipairs(env and GLOBALS or {}) do
			if rawget(env, key) then
				return true
			end
		end
		return false
	end

	function X.guard(library, window, options)
		if options.Guard == false then
			return
		end
		local function close()
			if library.Unloaded then
				return
			end
			library:Destroy()
			pcall(function()
				game:GetService("StarterGui"):SetCore("SendNotification", {
					Title = "Exorion",
					Text = "Closed: a script explorer or spy was opened. Close it and run Exorion again.",
					Duration = 12,
				})
			end)
		end
		local function check(gui)
			local ok, found = pcall(function()
				return isTool(gui) or spyRunning()
			end)
			if ok and found then
				close()
			end
		end
		local holders = {}
		pcall(function()
			holders[1] = game:GetService("CoreGui")
			local hidden = type(gethui) == "function" and gethui()
			if hidden and hidden ~= holders[1] then
				table.insert(holders, hidden)
			end
		end)
		for _, holder in ipairs(holders) do
			pcall(function()
				window.scope:Connect(holder.ChildAdded, function(gui)
					-- some tools fill their window after showing it
					for _, wait in ipairs({ 0, 0.5, 2 }) do
						task.delay(wait, function()
							if not library.Unloaded then
								check(gui)
							end
						end)
					end
				end)
				for _, gui in ipairs(holder:GetChildren()) do
					task.defer(check, gui)
				end
			end)
		end
	end
end
