-- Dashboard window and the live feed the island reads. Read only: it draws whatever the host passes in.
--
-- dashboard:Set{ running, mode, status, elapsed,
--   target   = { title, name, model, health, maxHealth, distance },
--   preview  = { title, label, model, placeholder, live = false }, -- takes precedence over target
--   health   = { value, max },
--   progress = { { label, value, max, text, risky } },
--   materials = { { title, icon, bars = { { label, value, max, text, risky } } } },
--   segments = { title, current, total, note },
--   lists    = { { title, icon, headline, lines = { "plain text", { label, value, icon } }, footer } },
--   stats    = { { id, label, icon, value, delta, track = true } },
--   hudStats = { "statId1", "statId2", "statId3", "statId4" } }
--
-- Tracked numeric stats measure change and average /h since their first reading
-- in the run. HUD positions are explicit;
-- missing, unknown or duplicate IDs leave blank slots. An omitted id uses the
-- label. Legacy singular `list` and flat target/player-health fields still work.
do
	local D = X.dashboardData
	local WIDTH, INTERVAL, MAX_PARTS, MAX_DESCENDANTS = 320, 0.2, 600, 3000
	local KEEP = {
		"BasePart",
		"Model",
		"Folder",
		"Accoutrement",
		"Humanoid",
		"Bone",
		"JointInstance",
		"DataModelMesh",
		"SurfaceAppearance",
		"Decal",
		"Clothing",
		"ShirtGraphic",
		"CharacterMesh",
		"BodyColors",
	}

	function X.dashboard(window)
		local scope = window.scope
		local L = X.dashboardLayout
		local preferences, catalog, statChoices = L.clean(nil), {}, {}
		local catalogSignature = ""
		local self = {
			enabled = false,
			feed = false,
			snapshot = nil,
			collapsed = false,
			showIdle = false,
			data = nil,
			source = nil,
			State = "waiting",
		}
		local tracks = {}
		window.dashboard = self

		local holder = X.make("Frame", {
			Name = "Dashboard",
			Visible = false,
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(14, 60),
			Size = UDim2.fromOffset(WIDTH, 0),
		}, window.backLayer)
		holder.ZIndex = 4
		local boardPop = X.make("UIScale", { Name = "BoardPop" }, holder)
		local appeared = {}
		local folding -- set while the fold animation owns the height
		local panel = X.round(
			X.make("Frame", {
				Name = "DashboardPanel",
				Active = true,
				ClipsDescendants = true,
				Size = UDim2.fromScale(1, 1),
				Theme = { BackgroundColor3 = "Background" },
			}, holder),
			12
		)
		-- a still hairline; it brightens a step while data comes in
		local edge = X.stroke(panel, "Outline", 0.35)
		if window.effects then
			window.effects.addGlass(panel, 12, "float")
		end
		if window.borders then
			window.borders.Attach(panel, 12)
		end

		local function text(parent, properties)
			local base = {
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Theme = { TextColor3 = "Text" },
			}
			for key, value in pairs(properties) do
				base[key] = value
			end
			return X.make("TextLabel", base, parent)
		end
		local function dimmed(parent, properties)
			properties.Theme = { TextColor3 = "DimText" }
			properties.TextSize = properties.TextSize or 12
			return text(parent, properties)
		end
		local function bar(parent, position, slot)
			local track = X.round(
				X.make("Frame", {
					Position = position,
					Size = UDim2.new(1, -24, 0, 6),
					Theme = { BackgroundColor3 = "Element" },
				}, parent),
				3
			)
			local fill = X.round(
				X.make("Frame", { Size = UDim2.fromScale(0, 1), Theme = { BackgroundColor3 = slot } }, track),
				3
			)
			local previous
			local function set(ratio, colour)
				if colour and colour ~= slot then
					slot = colour
					X.bind(fill, "BackgroundColor3", colour)
				end
				ratio = ratio or 0
				if ratio ~= previous then
					previous = ratio
					X.tween(fill, 0.18, { Size = UDim2.fromScale(ratio, 1) })
				end
			end
			return set, track
		end

		local header = X.make("TextButton", {
			Name = "DashboardHeader",
			Size = UDim2.new(1, 0, 0, 52),
			BackgroundTransparency = 1, -- a fill here would square off the panel's corners
		}, panel)
		-- a hairline under the header, inset like the cards; hidden while collapsed, where it
		-- would sit on the panel's own bottom edge and cut across its rounded corners
		local divider = X.make("Frame", {
			Name = "HeaderDivider",
			Position = UDim2.new(0, 12, 1, -1),
			Size = UDim2.new(1, -24, 0, 1),
			BackgroundTransparency = 0.45,
			Theme = { BackgroundColor3 = "Outline" },
		}, header)
		-- the logo stands on its own, no tile behind it
		local tile = X.make("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(8, 4),
			Size = UDim2.fromOffset(44, 44),
		}, header)
		local logo = X.make("ImageLabel", {
			Name = "DashboardLogo",
			BackgroundTransparency = 1,
			ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromScale(1, 1),
		}, tile)
		local fallback = X.icon(tile, "gauge", 20, "Accent", { Position = UDim2.fromOffset(12, 12) })
		window:BindLogo(logo, fallback)
		local mode = text(header, {
			TextSize = 14,
			Weight = Enum.FontWeight.SemiBold,
			Position = UDim2.fromOffset(60, 9),
			Size = UDim2.new(1, -118, 0, 18),
		})
		local dot = X.round(
			X.make("Frame", {
				Position = UDim2.fromOffset(60, 34),
				Size = UDim2.fromOffset(6, 6),
				Theme = { BackgroundColor3 = "Accent" },
			}, header),
			3
		)
		local status =
			dimmed(header, { Position = UDim2.fromOffset(72, 28), Size = UDim2.new(1, -128, 0, 17) })
		-- a plain arrow; the 44 px hit area stays so it is easy to tap
		local fold = X.make("TextButton", {
			Name = "Collapse",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -7, 0, 4),
			Size = UDim2.fromOffset(44, 44),
		}, header)
		local foldIcon = X.icon(fold, "chevron-up", 16, "DimText", { Position = UDim2.fromOffset(14, 14) })

		local body = X.make("ScrollingFrame", {
			Name = "DashboardBody",
			Position = UDim2.fromOffset(0, 52),
			Size = UDim2.new(1, 0, 1, -52),
			CanvasSize = UDim2.fromOffset(0, 0),
			ScrollBarThickness = 3,
			Theme = { ScrollBarImageColor3 = "Outline" },
		}, panel)
		local layout = X.list(body, 8, { HorizontalAlignment = Enum.HorizontalAlignment.Center })
		X.pad(body, 0, 8, 0, 0)
		local grip = X.resizeGrip(panel, "DashboardResizeGrip")

		local function glassTile(frame, slot)
			if window.effects then
				window.effects.addGlassTile(frame, slot)
			end
		end

		local function card(order, height, title, name)
			local frame = X.round(
				X.make("Frame", {
					Name = name or "DashboardCard",
					ClipsDescendants = true,
					Visible = false,
					LayoutOrder = order,
					Size = UDim2.new(1, -18, 0, height),
					Theme = { BackgroundColor3 = "Panel" },
				}, body),
				10
			)
			X.make("UIScale", { Name = "CardPop" }, frame)
			if title then
				X.stroke(frame, "Outline", 0.58)
			end
			if name ~= "StatsCard" then -- only a holder for the stat tiles, never filled
				glassTile(frame)
			end
			local heading
			if title then
				heading = text(frame, {
					Text = title,
					Weight = Enum.FontWeight.SemiBold,
					TextSize = 14,
					Position = UDim2.fromOffset(12, 8),
					Size = UDim2.new(1, -24, 0, 16),
				})
			end
			return frame, heading
		end
		local idleCard, idleTitle = card(0, 90, "Waiting for a session", "DashboardIdle")
		local idleNote = dimmed(idleCard, {
			Position = UDim2.fromOffset(12, 31),
			Size = UDim2.new(1, -24, 0, 48),
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextTruncate = Enum.TextTruncate.None,
		})

		local function optionalIcon(parent, x, y, size)
			return X.make("ImageLabel", {
				Name = "Icon",
				Visible = false,
				Position = UDim2.fromOffset(x, y),
				Size = UDim2.fromOffset(size, size),
				Theme = { ImageColor3 = "DimText" },
			}, parent)
		end

		local function setIcon(image, asset)
			image.Visible = asset ~= nil
			image.Image = asset or ""
		end

		-- the tile in front of a card's title
		local TITLE_AT = 37
		local function badge(parent, name)
			local icon = X.iconTile(parent, name, 20, 13, UDim2.fromOffset(10, 6))
			icon.Name = "Icon"
			return icon
		end
		local function groupHeader(heading, title, icon, asset)
			setIcon(icon, asset)
			icon.Parent.Visible = asset ~= nil
			local offset = asset and TITLE_AT or 12
			heading.Position = UDim2.fromOffset(offset, 8)
			heading.Size = UDim2.new(1, -offset - 12, 0, 16)
			heading.Text = title
		end

		-- target and generic model preview share one viewport.
		local targetCard, targetTitle = card(1, 224, "Target", "PreviewCard")
		badge(targetCard, "target")
		targetTitle.Position = UDim2.fromOffset(TITLE_AT, 8)
		targetTitle.Size = UDim2.new(1, -TITLE_AT - 12, 0, 16)
		local view = X.round(
			X.make("Frame", {
				Name = "PreviewStage",
				Position = UDim2.fromOffset(10, 30),
				Size = UDim2.new(1, -20, 0, 130),
				Theme = { BackgroundColor3 = "Element" },
			}, targetCard),
			8
		)
		glassTile(view, "Element")
		local viewport = X.make("ViewportFrame", {
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Ambient = Color3.fromRGB(190, 190, 205),
			LightColor = Color3.new(1, 1, 1),
		}, view)
		local world = X.make("WorldModel", {}, viewport)
		local camera = X.make("Camera", { FieldOfView = 40 }, viewport)
		viewport.CurrentCamera = camera
		local emptyIcon = X.icon(view, "eye-off", 14, "DimText", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 10, 0.5, 0),
		})
		local placeholder = dimmed(view, {
			Position = UDim2.fromOffset(32, 0),
			Size = UDim2.new(1, -42, 1, 0),
		})
		local distance = dimmed(view, {
			TextXAlignment = Enum.TextXAlignment.Right,
			Position = UDim2.fromOffset(0, 6),
			Size = UDim2.new(1, -8, 0, 16),
		})
		local targetName = text(targetCard, {
			Weight = Enum.FontWeight.SemiBold,
			TextSize = 14,
			Position = UDim2.fromOffset(12, 167),
			Size = UDim2.new(1, -70, 0, 18),
		})
		-- target health as real numbers, on the name's line
		local targetHealth = dimmed(targetCard, {
			TextXAlignment = Enum.TextXAlignment.Right,
			Position = UDim2.fromOffset(12, 167),
			Size = UDim2.new(1, -24, 0, 18),
		})
		local targetBar, targetTrack = bar(targetCard, UDim2.fromOffset(12, 192), "Risky")

		-- segments
		local segmentCard, segmentTitle = card(2, 66, "Progress", "SegmentsCard")
		badge(segmentCard, "gauge")
		segmentTitle.Position = UDim2.fromOffset(TITLE_AT, 8)
		segmentTitle.Size = UDim2.new(1, -96 - TITLE_AT + 12, 0, 16)
		local segmentCount = text(segmentCard, {
			TextXAlignment = Enum.TextXAlignment.Right,
			TextSize = 12,
			Position = UDim2.new(1, -76, 0, 8),
			Size = UDim2.fromOffset(64, 16),
		})
		local segmentRow = X.make("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(12, 30),
			Size = UDim2.new(1, -24, 0, 6),
		}, segmentCard)
		local segmentNote = dimmed(
			segmentCard,
			{ TextSize = 11, Position = UDim2.fromOffset(12, 43), Size = UDim2.new(1, -24, 0, 15) }
		)
		local segments, lastCurrent, lastTotal = {}, nil, nil
		local function drawSegments(info)
			local current, total = info.current, info.total
			if current ~= lastCurrent or total ~= lastTotal then
				for index = #segments + 1, total do
					segments[index] = X.round(
						X.make("Frame", {
							Theme = { BackgroundColor3 = "Element" },
						}, segmentRow),
						3
					)
				end
				for index, segment in ipairs(segments) do
					segment.Visible = index <= total
					if segment.Visible then
						segment.Position = UDim2.new((index - 1) / total, 1, 0, 0)
						segment.Size = UDim2.new(1 / total, -2, 1, 0)
						X.bind(segment, "BackgroundColor3", index <= current and "Accent" or "Element")
					end
				end
				lastCurrent, lastTotal = current, total
			end
			segmentTitle.Text = info.title
			segmentCount.Text = ("%d / %d"):format(current, total)
			segmentNote.Text = info.note or ""
		end

		local function pooled(pool, entries, create, draw)
			for index, entry in ipairs(entries) do
				if not pool[index] then
					pool[index] = create(index)
				end
				pool[index].frame.Visible = true
				draw(pool[index], entry)
			end
			for index = #entries + 1, #pool do
				pool[index].frame.Visible = false
			end
		end

		-- Each list card and its rows live in bounded, reusable pools.
		local listCards = {}
		local function createList(index)
			local frame, heading = card(2 + index, 32, "", "ListCard")
			return {
				frame = frame,
				heading = heading,
				icon = badge(frame, "layers"),
				rows = {},
				headline = text(frame, {
					Weight = Enum.FontWeight.SemiBold,
					TextSize = 14,
					Position = UDim2.fromOffset(12, 28),
					Size = UDim2.new(1, -24, 0, 18),
				}),
				footer = dimmed(frame, { TextSize = 11, Size = UDim2.new(1, -24, 0, 16) }),
			}
		end
		local function drawList(slot, entry)
			groupHeader(slot.heading, entry.title, slot.icon, entry.icon)
			slot.headline.Visible = entry.headline ~= nil
			slot.headline.Text = entry.headline or ""
			local start = entry.headline and 49 or 30
			local index = 0
			pooled(slot.rows, entry.lines, function()
				local row =
					X.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18) }, slot.frame)
				local stripe = X.round(
					X.make("Frame", {
						Position = UDim2.fromOffset(7, 0),
						Size = UDim2.new(1, -14, 1, 0),
						BackgroundTransparency = 0.55,
						Theme = { BackgroundColor3 = "Element" },
					}, row),
					4
				)
				return {
					frame = row,
					stripe = stripe,
					label = dimmed(row, { Size = UDim2.new(1, -24, 1, 0) }),
					value = text(row, {
						TextSize = 12,
						TextXAlignment = Enum.TextXAlignment.Right,
						Position = UDim2.new(0.66, 0, 0, 0),
						Size = UDim2.new(0.34, -12, 1, 0),
					}),
					icon = optionalIcon(row, 12, 3, 12),
				}
			end, function(row, line)
				local offset = line.icon and 28 or 12
				row.frame.Position = UDim2.fromOffset(0, start + index * 18)
				row.stripe.Visible = index % 2 == 0
				row.label.Position = UDim2.fromOffset(offset, 0)
				row.label.Size = UDim2.new(line.value and 0.66 or 1, -offset - (line.value and 4 or 12), 1, 0)
				row.label.Text = line.label
				row.value.Visible = line.value ~= nil
				row.value.Text = line.value or ""
				setIcon(row.icon, line.icon)
				index += 1
			end)
			local finish = start + #entry.lines * 18
			slot.footer.Visible = entry.footer ~= nil
			slot.footer.Text = entry.footer or ""
			slot.footer.Position = UDim2.fromOffset(12, finish + 3)
			slot.frame.Size = UDim2.new(1, -18, 0, finish + (entry.footer and 26 or 6))
		end

		-- Material groups are separate from regular health/progress (and have independent caps).
		local function barRow(frame, title)
			title.Size = UDim2.new(0.58, -16, 0, 16)
			return {
				frame = frame,
				title = title,
				value = dimmed(frame, {
					TextXAlignment = Enum.TextXAlignment.Right,
					Position = UDim2.new(0.58, 0, 0, 8),
					Size = UDim2.new(0.42, -12, 0, 16),
				}),
				set = bar(frame, UDim2.fromOffset(12, 30), "Accent"),
			}
		end

		-- fill: the bar's colour when it is not flagged risky (amounts are neutral, progress accent)
		local function drawBar(slot, entry, showCount, fill)
			local ratio = D.ratio(entry.value, entry.max)
			slot.title.Text = entry.label
			local value = entry.text
			if not value and showCount and entry.value then
				value = D.amount(entry.value)
				if entry.max and entry.max > 0 then
					value ..= " / " .. D.amount(entry.max)
				end
			end
			slot.value.Text = value or (ratio and ("%d%%"):format(math.round(ratio * 100))) or "—"
			slot.set(ratio, entry.risky and "Risky" or fill or "Accent")
		end
		-- your own health: accent while fine, red once it drops to 30% or below
		local function healthFill(entry)
			local ratio = D.ratio(entry.value, entry.max)
			return ratio and ratio <= 0.3 and "Risky" or "Accent"
		end

		local healthRow = barRow(card(9, 46, "", "HealthCard"))
		badge(healthRow.frame, "heart")
		healthRow.title.Position = UDim2.fromOffset(TITLE_AT, 8)
		healthRow.title.Size = UDim2.new(0.58, -16 - TITLE_AT + 12, 0, 16)
		local progressRows, materialCards = {}, {}
		local function createProgress(index)
			return barRow(card(10 + index, 46, "", "ProgressCard"))
		end

		local function createMaterial(index)
			local frame, heading = card(20 + index, 44, "", "MaterialCard")
			return { frame = frame, heading = heading, icon = badge(frame, "layers"), rows = {} }
		end

		local function drawMaterial(slot, entry)
			groupHeader(slot.heading, entry.title, slot.icon, entry.icon)
			pooled(slot.rows, entry.bars, function(index)
				local frame = X.make("Frame", {
					BackgroundTransparency = 1,
					Position = UDim2.fromOffset(0, 23 + (index - 1) * 38),
					Size = UDim2.new(1, 0, 0, 38),
				}, slot.frame)
				local heading = text(frame, {
					Position = UDim2.fromOffset(12, 8),
					TextSize = 12,
				})
				return barRow(frame, heading)
			end, function(row, material)
				drawBar(row, material, true, "DimText")
			end)
			slot.frame.Size = UDim2.new(1, -18, 0, 31 + #entry.bars * 38)
		end

		-- stats
		local statCard = card(25, 40, nil, "StatsCard")
		statCard.BackgroundTransparency = 1
		local tiles = {}
		local function createStat()
			local frame = X.round(
				X.make("Frame", {
					Name = "StatTile",
					ClipsDescendants = true,
					Theme = { BackgroundColor3 = "Panel" },
				}, statCard),
				10
			)
			-- inside the tile: the holder clips, which would cut an outer line off the top row
			X.stroke(frame, "Outline", 0.58).BorderStrokePosition = Enum.BorderStrokePosition.Inner
			glassTile(frame)
			return {
				frame = frame,
				icon = optionalIcon(frame, 10, 7, 12),
				value = text(frame, {
					Weight = Enum.FontWeight.SemiBold,
					TextSize = 18,
					Position = UDim2.fromOffset(10, 20),
					Size = UDim2.new(1, -20, 0, 20),
				}),
				name = dimmed(frame, {
					TextSize = 11,
					Position = UDim2.fromOffset(10, 6),
					Size = UDim2.new(1, -20, 0, 14),
				}),
				delta = text(frame, {
					TextSize = 11,
					Position = UDim2.fromOffset(10, 42),
					Size = UDim2.new(1, -20, 0, 14),
				}),
			}
		end

		local function drawStats(stats)
			local y = 0
			for index = 1, #stats, 2 do
				local rowHeight = 0
				for column = 0, 1 do
					local at = index + column
					local stat = stats[at]
					if not stat then
						break
					end
					local slot = tiles[at] or createStat()
					tiles[at] = slot
					slot.frame.Visible = true
					-- the change line only appears when there is something to say
					local changed = stat.delta ~= nil and stat.delta ~= 0
					local noData = stat.track and stat.delta == nil
					local height = (changed or noData) and 62 or 48
					rowHeight = math.max(rowHeight, height)
					slot.frame.Size = UDim2.new(0.5, -4, 0, height)
					slot.frame.Position = UDim2.new(column * 0.5, column * 4, 0, y)
					setIcon(slot.icon, stat.icon)
					slot.name.Position = UDim2.fromOffset(stat.icon and 26 or 10, 6)
					slot.name.Size = UDim2.new(1, stat.icon and -36 or -20, 0, 14)
					slot.name.Text = stat.label
					local reading = D.amount(stat.value)
					if slot.statId == stat.id and slot.value.Text ~= reading then
						X.flash(slot.value)
					end
					slot.statId = stat.id
					slot.value.Text = reading
					slot.delta.Visible = changed or noData
					slot.delta.Text = noData and "No numeric data" or (changed and D.change(stat.delta)) or ""
					local moved = stat.track and stat.rate ~= nil and stat.delta ~= nil and stat.delta ~= 0
					slot.delta.Size = UDim2.new(moved and 0.45 or 1, moved and -10 or -20, 0, 14)
					local colour = stat.delta == 0 and "DimText"
						or (stat.delta and stat.delta < 0 and "Risky" or "Accent")
					if slot.deltaColor ~= colour then
						slot.deltaColor = colour
						X.bind(slot.delta, "TextColor3", colour)
					end
					if moved and not slot.rate then
						slot.rate = dimmed(slot.frame, {
							Position = UDim2.new(0.45, 0, 0, 42),
							Size = UDim2.new(0.55, -10, 0, 14),
							TextSize = 10,
							TextXAlignment = Enum.TextXAlignment.Right,
						})
					end
					if slot.rate then
						slot.rate.Visible = moved
						slot.rate.Text = moved and (D.change(stat.rate) .. "/h") or ""
					end
				end
				y += rowHeight + 8
			end
			for index = #stats + 1, #tiles do
				tiles[index].frame.Visible = false
			end
			statCard.Size = UDim2.new(1, -18, 0, math.max(0, y - 8))
		end

		-- ---- target preview: a script-free copy of the model ----
		local shown, copy, retryAt, shownLive = nil, nil, 0, nil
		local poseParts, poseBones, poseOrigin = {}, {}, nil
		local poseRoot, previewScope, rigDirty
		local function clearPreview()
			if previewScope then
				previewScope:Destroy()
				previewScope = nil
			end
			if copy then
				copy:Destroy()
			end
			shown, copy, shownLive = nil, nil, nil
			table.clear(poseParts)
			table.clear(poseBones)
			poseOrigin = nil
			poseRoot, rigDirty = nil, false
			placeholder.Visible = true
		end
		-- Pair once, then mirror the source's evaluated pose; no animation assets or
		-- scripts are played in the preview.
		local function pairPose(source, replica)
			if replica:IsA("BasePart") then
				table.insert(poseParts, { source = source, replica = replica })
			elseif replica:IsA("Bone") then
				table.insert(poseBones, { source = source, replica = replica })
			end
			local buckets = {}
			for _, child in ipairs(source:GetChildren()) do
				if child.Archivable ~= false then
					local key = child.ClassName .. "/" .. child.Name
					buckets[key] = buckets[key] or {}
					table.insert(buckets[key], child)
				end
			end
			local used = {}
			for _, child in ipairs(replica:GetChildren()) do
				local key = child.ClassName .. "/" .. child.Name
				used[key] = (used[key] or 0) + 1
				local original = buckets[key] and buckets[key][used[key]]
				if original then
					pairPose(original, child)
				end
			end
		end
		local function updatePose()
			if not (shown and shown.Parent and copy and poseOrigin) then
				return
			end
			-- Cancel world movement/turning so the live animation stays framed.
			local current = poseRoot and poseRoot.Parent and poseRoot.CFrame or shown:GetPivot()
			local transform = poseOrigin * current:Inverse()
			for _, entry in ipairs(poseParts) do
				if entry.source.Parent and entry.replica.Parent then
					entry.replica.CFrame = transform * entry.source.CFrame
					if entry.replica.Name ~= "HumanoidRootPart" then
						entry.replica.Transparency = entry.source.Transparency
					end
				end
			end
			for _, entry in ipairs(poseBones) do
				if entry.source.Parent and entry.replica.Parent then
					entry.replica.Transform = entry.source.Transform
				end
			end
		end
		local function sanitize(object)
			for _, child in ipairs(object:GetChildren()) do
				local keep = false
				for _, class in ipairs(KEEP) do
					if child:IsA(class) then
						keep = true
						break
					end
				end
				if keep then
					sanitize(child)
				else
					child:Destroy()
				end
			end
			if object:IsA("BasePart") then
				object.Anchored = true
				if object.Name == "HumanoidRootPart" then
					object.Transparency = 1
				end
			end
		end
		local function fitsPreview(model, live)
			if not (model:IsA("Model") or model:IsA("BasePart")) then
				return false
			end
			local objects, parts = 0, 0
			local partLimit = live and MAX_PARTS or 2 * MAX_PARTS
			local function visit(object, depth)
				objects += 1
				if depth > 48 or objects > MAX_DESCENDANTS then
					return false
				end
				if object:IsA("BasePart") then
					parts += 1
					if parts > partLimit then
						return false
					end
				end
				for _, child in ipairs(object:GetChildren()) do
					if child.Archivable ~= false and not visit(child, depth + 1) then
						return false
					end
				end
				return true
			end
			return visit(model, 1) and parts > 0
		end
		local function clone(model, live)
			if not fitsPreview(model, live) then
				return nil
			end
			local archivable = model.Archivable
			if archivable == false then
				model.Archivable = true
			end
			local ok, result = pcall(model.Clone, model)
			if archivable == false then
				model.Archivable = false
			end
			if not ok or not result then
				return nil
			end
			copy = result -- ensure even a partially initialized clone is cleaned up
			sanitize(result)
			if live then
				poseRoot = model:IsA("BasePart") and model
					or model.PrimaryPart
					or model:FindFirstChild("HumanoidRootPart")
				if poseRoot and not poseRoot:IsA("BasePart") then
					poseRoot = nil
				end
				poseOrigin = poseRoot and poseRoot.CFrame or model:GetPivot()
				pairPose(model, result)
			end
			previewScope = X.scope()
			local function invalidate(object)
				if object:IsA("BasePart") or object:IsA("Bone") then
					rigDirty = true
				end
			end
			previewScope:Connect(model.DescendantAdded, invalidate)
			previewScope:Connect(model.DescendantRemoving, invalidate)
			local centre, size
			if result:IsA("Model") then
				centre, size = result:GetBoundingBox()
				centre = centre.Position
			else
				centre, size = result.Position, result.Size
			end
			local span = math.max(size.X, size.Y, size.Z, 1)
			local direction = live and Vector3.new(0.3, 0.2, -1) or Vector3.new(0.55, 0.65, -1)
			local offset = direction.Unit * span * (live and 1.6 or 1.9)
			camera.CFrame = CFrame.lookAt(centre + offset, centre)
			result.Parent = world
			return result
		end
		local function mirror(model, live, now)
			if not model or not model.Parent then
				clearPreview()
				return
			end
			if model == shown and live == shownLive and not rigDirty and (copy or now < retryAt) then
				return
			end
			clearPreview()
			local ok, result = pcall(clone, model, live)
			if not ok or not result then
				clearPreview()
				retryAt = now + 2
			else
				placeholder.Visible = false
			end
			shown, shownLive = model, live
		end

		local preferred = {}
		local function compactLayout(screen)
			return screen.X < 620 or (window.TouchTarget and window:TouchTarget() ~= nil)
		end
		local function place(moving, size, screen, fallback, docked)
			local at = not docked and preferred[moving] or fallback
			moving.AnchorPoint = Vector2.zero
			moving.Position = UDim2.fromOffset(
				math.clamp(at.X, 0, math.max(0, screen.X - size.X)),
				math.clamp(at.Y, 0, math.max(0, screen.Y - size.Y))
			)
		end
		do
			local handle, moving = header, holder
			local origin
			X.drag(scope, handle, function(input)
				if
					compactLayout(window:Viewport()) or (handle == header and X.inside(fold, input.Position))
				then
					return false
				end
				origin = moving.AbsolutePosition - window.backLayer.AbsolutePosition
			end, function(delta)
				if delta.Magnitude < 1 then
					return
				end
				local screen = window:Viewport()
				preferred[moving] = origin + Vector2.new(delta.X, delta.Y)
				place(moving, moving.AbsoluteSize, screen, Vector2.zero)
			end)
		end

		local resizeFrom, resizeAt, resized
		local function fit(delta)
			local screen = window:Viewport()
			local compact = compactLayout(screen)
			local content = layout.AbsoluteContentSize.Y + 18
			body.CanvasSize = UDim2.fromOffset(0, content)
			local cap = math.max(52, screen.Y - 80)
			local boardY = compact and math.max(8, window.islandReserve or 0) or 60
			if compact then
				cap = math.min(cap, math.max(52, screen.Y - boardY - 8))
			end
			local maxWidth = math.max(1, screen.X - 16)
			if resizeAt and not compact then
				maxWidth = math.min(maxWidth, math.max(1, screen.X - resizeAt.X))
				cap = math.min(cap, math.max(52, screen.Y - resizeAt.Y))
			end
			local gripSize = compact and 44 or 22
			local minHeight = 52 + gripSize + 28
			grip.Visible = not self.collapsed and cap >= minHeight
			grip.Size = UDim2.fromOffset(gripSize, gripSize)
			local footer = grip.Visible and gripSize or 0
			body.Size = UDim2.new(1, 0, 1, -52 - footer)
			local customSize = preferences.size
			if delta and not self.collapsed then
				customSize = {
					width = math.clamp(resizeFrom.X + delta.X, math.min(240, maxWidth), maxWidth),
					height = math.clamp(resizeFrom.Y + delta.Y, math.min(minHeight, cap), cap),
				}
				preferences.size, resized = customSize, true
			end
			local width = math.min(customSize and customSize.width or WIDTH, maxWidth)
			-- a saved height is a limit: the board never leaves empty space under its cards
			local natural = 52 + content + footer
			local height = self.collapsed and 52
				or math.min(
					customSize
							and math.min(math.max(customSize.height, minHeight), math.max(natural, minHeight))
						or natural,
					cap
				)
			local boardSize = Vector2.new(width, height)
			if not folding then
				holder.Size = UDim2.fromOffset(boardSize.X, boardSize.Y)
			end
			place(
				holder,
				boardSize,
				screen,
				(not compact and resizeAt) or Vector2.new(8, boardY),
				compact or resizeAt ~= nil
			)
		end
		X.drag(scope, grip, function()
			if not grip.Visible or not holder.Visible then
				return false
			end
			X.stopMotion(holder)
			folding = nil
			resizeFrom = Vector2.new(holder.Size.X.Offset, holder.Size.Y.Offset)
			resizeAt = Vector2.new(holder.Position.X.Offset, holder.Position.Y.Offset)
		end, function(delta)
			if delta.Magnitude >= 1 then
				fit(delta)
			end
		end, function()
			if resized and not compactLayout(window:Viewport()) then
				preferred[holder] = Vector2.new(holder.Position.X.Offset, holder.Position.Y.Offset)
			end
			if resized and self.onLayoutChanged then
				self.onLayoutChanged()
			end
			resized = nil
			resizeFrom, resizeAt = nil, nil
		end)
		scope:Connect(layout:GetPropertyChangedSignal("AbsoluteContentSize"), function()
			fit()
		end)
		X.ripple(scope, fold)
		scope:Connect(fold.Activated, function()
			X.stopMotion(holder)
			local before = holder.Size
			folding = nil
			self.collapsed = not self.collapsed
			divider.Visible = not self.collapsed
			-- the cards stay while the box closes over them, and are filled in before it opens
			body.Visible = true
			foldIcon.Image = X.iconId(self.collapsed and "chevron-down" or "chevron-up")
			X.spin(foldIcon, 180)
			if not self.collapsed and self.Refresh then
				self.Refresh()
			end
			fit()
			if X.instant then
				body.Visible = not self.collapsed
				return
			end
			local goal = holder.Size
			holder.Size = before
			local token = {}
			folding = token
			X.tween(holder, 0.3, { Size = goal })
			task.delay(0.32, function()
				if folding == token then
					folding = nil
					body.Visible = not self.collapsed
					fit()
				end
			end)
		end)

		local reading, closed = false, false
		local reportSourceAt = 0
		local function cards(info, rendered)
			local entries = {}
			if info.target then
				L.add(entries, "preview", "main", info.target.title, targetCard)
			end
			if info.segments then
				L.add(entries, "stages", "main", info.segments.title, segmentCard)
			end
			for index, entry in ipairs(info.lists) do
				L.add(entries, "list", entry.id, entry.title, rendered and listCards[index].frame)
			end
			if info.health then
				L.add(entries, "health", "main", info.health.label, healthRow.frame)
			end
			for index, entry in ipairs(info.progress) do
				L.add(entries, "progress", entry.id, entry.label, rendered and progressRows[index].frame)
			end
			for index, entry in ipairs(info.materials) do
				L.add(entries, "materials", entry.id, entry.title, rendered and materialCards[index].frame)
			end
			if #info.stats > 0 then
				L.add(entries, "stats", "main", "Stat tiles", statCard)
			end
			return L.sort(preferences, entries)
		end
		local defaultHud = {}
		local function syncCatalog(entries, stats, panelHud)
			local available, readings, defaults, signature = {}, {}, {}, {}
			for _, entry in ipairs(entries) do
				table.insert(available, { id = entry.id, label = entry.label })
				table.insert(signature, entry.id .. "\t" .. entry.label)
			end
			table.insert(signature, "\0")
			local seen = {}
			for _, stat in ipairs(stats) do
				if stat.id and not seen[stat.id] then
					seen[stat.id] = true
					table.insert(readings, { id = stat.id, label = stat.label })
					table.insert(signature, stat.id .. "\t" .. stat.label)
				end
			end
			for index = 1, D.limits.hud do
				local stat = panelHud[index]
				if stat and stat.id and not table.find(defaults, stat.id) then
					defaults[index] = stat.id
					table.insert(signature, "\0" .. index .. ":" .. stat.id)
				end
			end
			local fingerprint = table.concat(signature, "\n")
			if fingerprint ~= catalogSignature then
				catalog, statChoices, defaultHud, catalogSignature =
					available, readings, defaults, fingerprint
				if self.onCatalogChanged then
					self.onCatalogChanged()
				end
			end
		end
		-- opens and closes as one piece: the contents travel with the box
		local wanted, leaving = false, nil
		local function setShown(show)
			if show == wanted then
				return
			end
			wanted, leaving = show, nil
			if show then
				holder.Visible = true
				X.pop(boardPop, 0.85, 1, 0.3)
			elseif X.instant or not holder.Visible then
				holder.Visible = false
			else
				local token = {}
				leaving = token
				X.stopMotion(boardPop)
				X.tween(boardPop, 0.2, { Scale = 0 })
				task.delay(0.22, function()
					if leaving == token then
						leaving = nil
						holder.Visible = false
						boardPop.Scale = 1
					end
				end)
			end
		end
		local function refresh()
			if reading or closed then
				return
			end
			local raw, sourceRead, source = self.data, true, self.source
			if source then
				reading = true
				local ok, value = pcall(source)
				reading = false
				if closed or source ~= self.source then
					return
				end
				sourceRead, raw = ok, ok and value or nil
				if not ok and os.clock() >= reportSourceAt then
					reportSourceAt = os.clock() + 10
					X.report("dashboard source", value)
				end
			end
			local now = os.clock()
			local info = D.normalize(raw)
			local running = info ~= nil and info.running == true
			local state = running and "live" or (sourceRead and "waiting" or "unavailable")
			edge.Transparency = running and 0.15 or 0.35
			if state ~= self.State then
				self.State = state
				if self.onStateChanged then
					self.onStateChanged(state)
				end
			end
			local showing = self.enabled
				and (running or self.showIdle)
				and not (window.Covered and window:Covered())
			setShown(showing)
			if not (showing and running) then
				table.clear(appeared)
			end
			if not running then
				self.snapshot = nil
				if sourceRead then
					table.clear(tracks)
				end
			end
			if not running and not (info and info.idle) then
				clearPreview()
				if showing then
					mode.Text = "Dashboard"
					status.Text = sourceRead and "Waiting for data" or "Data unavailable"
					dot.BackgroundTransparency = 0.6
					if not idleCard.Visible then
						for _, child in ipairs(body:GetChildren()) do
							if child:IsA("GuiObject") then
								child.Visible = child == idleCard
							end
						end
					end
					idleTitle.Text = sourceRead and "Waiting for a session" or "Dashboard feed unavailable"
					idleNote.Text = sourceRead and "Start a feature that sends dashboard data."
						or "Open Settings → Quick access → Error log for details."
					fit()
				end
				return
			end
			idleCard.Visible = false
			D.track(tracks, info.stats, now)
			local panelHud = info.hud
			if preferences.hud then
				local indexed = {}
				for _, stat in ipairs(info.stats) do
					if stat.id and not indexed[stat.id] then
						indexed[stat.id] = stat
					end
				end
				info.hud = {}
				for _, id in ipairs(preferences.hud) do
					if indexed[id] then
						table.insert(info.hud, indexed[id])
					end
				end
			end
			self.snapshot = running and info or nil
			local target, health = info.target, info.health
			local ratio = target and D.ratio(target.health, target.maxHealth)
			if not showing or self.collapsed then
				-- The settings editor still sees the host's available cards when
				-- the user has hidden/collapsed the dashboard.
				syncCatalog(cards(info, false), info.stats, panelHud)
				clearPreview()
				if showing then
					fit()
				end
				if not showing then
					return
				end
			end
			mode.Text = info.mode or "Dashboard"
			status.Text = info.status
			-- a still dot: lit while data comes in, faint while idle
			X.tween(dot, 0.2, { BackgroundTransparency = running and 0 or 0.6 })
			if self.collapsed then
				return
			end
			targetCard.Visible = target ~= nil
			if target then
				targetTitle.Text = target.title
				if preferences.hidden["preview:main"] or self.saver then
					clearPreview()
				else
					mirror(target.model, target.live, now)
				end
				local hasModel = copy ~= nil
				-- the stage shows a model, or says its preview is off; an empty stage is not drawn
				local saverNote = self.saver and target.model ~= nil
				local showStage = hasModel or saverNote or target.placeholder ~= nil
				local viewHeight = hasModel and 130 or 28
				local nameY = showStage and 37 + viewHeight or 30
				local hasName = target.label ~= nil
				local hasDetails = hasName or ratio ~= nil
				view.Visible = showStage
				view.Size = UDim2.new(1, -20, 0, viewHeight)
				viewport.Visible = hasModel
				emptyIcon.Visible = not hasModel
				placeholder.Text = saverNote and "Preview off (Performance saver)" or target.placeholder or ""
				targetName.Text = target.label or ""
				targetName.Position = UDim2.fromOffset(12, nameY)
				targetName.Visible = hasName
				targetName.Size = UDim2.new(1, ratio and -110 or -24, 0, 18)
				-- one number: the real health; the bar already shows the share
				targetHealth.Position = UDim2.fromOffset(12, nameY)
				targetHealth.Text = ratio
						and (D.amount(math.ceil(target.health)) .. " / " .. D.amount(
							math.ceil(target.maxHealth)
						))
					or ""
				targetTrack.Position = UDim2.fromOffset(12, nameY + 25)
				targetTrack.Visible = ratio ~= nil
				targetCard.Size = UDim2.new(1, -18, 0, nameY + (ratio and 41 or (hasDetails and 27 or 1)))
				targetBar(ratio)
				distance.Visible = hasModel
				distance.Text = target.distance and (D.amount(math.round(target.distance)) .. " studs") or ""
			else
				clearPreview()
			end
			segmentCard.Visible = info.segments ~= nil
			if segmentCard.Visible then
				drawSegments(info.segments)
			end
			pooled(listCards, info.lists, createList, drawList)
			healthRow.frame.Visible = health ~= nil
			if health then
				drawBar(healthRow, health, nil, healthFill(health))
			end
			pooled(progressRows, info.progress, createProgress, drawBar)
			pooled(materialCards, info.materials, createMaterial, drawMaterial)
			statCard.Visible = #info.stats > 0
			if statCard.Visible then
				drawStats(info.stats)
			end
			local entries = cards(info, true)
			local anyVisible = false
			for index, entry in ipairs(entries) do
				entry.frame.LayoutOrder = index
				entry.frame.Visible = not preferences.hidden[entry.id]
				anyVisible = anyVisible or entry.frame.Visible
			end
			if #entries > 0 and not anyVisible then
				idleTitle.Text = "All cards are hidden"
				idleNote.Text = "Go to Settings → Dashboard to show cards or reset the layout."
				idleCard.Visible = true
			end
			-- only cards that join an already open board animate on their own
			local first = next(appeared) == nil
			local arriving = 0
			for _, entry in ipairs(entries) do
				local frame = entry.frame
				local scaler = not first
					and frame.Visible
					and not appeared[frame]
					and frame:FindFirstChild("CardPop")
				if scaler and not X.instant then
					scaler.Scale = 0.75
					task.delay(arriving * 0.08, function()
						if not closed then
							X.tween(scaler, 0.42, { Scale = 1 }, Enum.EasingStyle.Quint)
						end
					end)
					arriving += 1
				end
				appeared[frame] = frame.Visible or nil
			end
			syncCatalog(entries, info.stats, panelHud)
			fit()
		end

		local dirtyAt = 0
		function self:GetLayout()
			return L.snapshot(preferences)
		end
		function self:SetLayout(value, silent)
			preferences = L.clean(value)
			dirtyAt = 0
			if not silent and self.onLayoutChanged then
				self.onLayoutChanged()
			end
		end
		function self:GetLayoutChoices()
			return L.sort(preferences, table.clone(catalog)), statChoices, table.clone(defaultHud)
		end
		function self:Set(data)
			self.data = data
			if not self.source then
				self.snapshot = nil
			end
			if not self.source and (type(data) ~= "table" or rawget(data, "running") ~= true) then
				table.clear(tracks)
			end
			dirtyAt = 0
		end
		function self:Bind(source)
			source = type(source) == "function" and source or nil
			if self.source ~= source then
				self.source = source
				self.snapshot = nil
				reportSourceAt = 0
				table.clear(tracks)
			end
			dirtyAt = 0
		end
		function self:SetEnabled(enabled)
			self.enabled = enabled == true
			dirtyAt = 0
		end
		-- the island reads the feed even while the dashboard itself is switched off
		function self:SetFeed(enabled)
			self.feed = enabled == true
			dirtyAt = 0
		end
		function self:SetShowIdle(enabled)
			self.showIdle = enabled == true
			dirtyAt = 0
		end
		function self:ResetPosition()
			table.clear(preferred)
			fit()
		end
		function self:ResetSize()
			preferences.size = nil
			fit()
			if self.onLayoutChanged then
				self.onLayoutChanged()
			end
		end
		self.Refresh = refresh
		scope:Add(function()
			closed = true
			clearPreview()
			table.clear(tracks)
		end)
		scope:Connect(X.RunService.Heartbeat, function()
			local now = os.clock()
			-- the preview camera holds still; only the target's own animation moves
			if copy and holder.Visible and not self.collapsed and not X.instant then
				updatePose()
			end
			if now < dirtyAt then
				return
			end
			local shownPanels = holder.Visible
			local configured = self.source or self.data
			if not (self.enabled or self.feed or shownPanels or configured or next(tracks)) then
				return
			end
			dirtyAt = now + ((self.enabled or self.feed) and (self.saver and 1 or INTERVAL) or 1)
			local ok, problem = pcall(refresh)
			if not ok then
				X.report("dashboard", problem)
				dirtyAt = now + 5
			end
		end)
		return self
	end
end
