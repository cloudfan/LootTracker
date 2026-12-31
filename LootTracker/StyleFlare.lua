local addonName, ns = ...
local API = ns.API

-- Style "flare": built as FlareUI's quest tracker window is
-- (malkkav/FlareUI, Modules/ObjectiveTracker.lua), with its art (MIT, see
-- Media/FlareUI-LICENSE.txt): the dark dialog background at 75% in FlareUI's
-- frame border (Media/FlareUI-Frames.tga, a 16 px edge, tinted its bronze
-- #A67D45); a 30 px header as its tracker's ("Loot Tracker" in light bronze,
-- the number of sources after it in dim gray, as its "Quests  24/40"; on the
-- right, right to left 4 px apart: the minimize button (Blizzard's tracker
-- fold arrows, grayed and tinted, as FlareUI's), the filter (FlareUI's funnel,
-- lit while This Session or This Instance shows; a click goes on to the next)
-- and the menu (FlareUI's gear)) over the game's tooltip divider; the list 14 px
-- in from the sides and 10 px under the header; each source with its icon in
-- the bronze ring (Media/FlareUI-Ring.tga), its name in FlareUI's title bronze,
-- its value and its count in soft orange brackets at the right edge; its items in their quality's colors
-- with bronze-edged icons (or a grid of them, Icons view); the total in a
-- footer. A click on a source folds it; a right-click forgets it.

local Setting = ns.Setting
local MEDIA = [[Interface\AddOns\]] .. addonName .. [[\Media\]]

-- FlareUI's palette (Core.lua's ns.PALETTE) as its quest tracker uses it:
-- the frame border bronze3, buttons bronze2 (bronze3 while pointed at), the
-- scroll bar bronze1, the heading bronze5, quest titles bronze4; its
-- objective, dim and orange in its softer tones (ns.SoftColor).
local BACKGROUND = [[Interface\DialogFrame\UI-DialogBox-Background-Dark]]
local OPACITY = 0.75
local EDGE = { 0.65, 0.49, 0.27 }       -- bronze3: every border
local OUTER = { 0.50, 0.38, 0.21 }      -- bronze2: buttons, icon edges, dividers
local INNER = { 0.65, 0.49, 0.27 }      -- bronze3: the same, pointed at
local SCROLL = { 0.32, 0.24, 0.13 }     -- bronze1: the scroll bar
local GOLD = { 0.85, 0.68, 0.47 }       -- bronze5: the heading, values
local SECTION = { 0.80, 0.60, 0.34 }    -- bronze4: titles
local ACCENT = { 0.85, 0.57, 0.40 }     -- orange, softened
local TEXT = { 0.85, 0.81, 0.76 }       -- the objective gray, softened
local DIM = { 0.63, 0.59, 0.54 }        -- the dim gray, softened

-- FlareUI's header: 30 px, its contents 8 px in, the divider 2 px above its
-- foot; its text 14 px in from the frame's sides (PAD), the list 10 px under
-- the header; its buttons 14 px (BOX), its fold arrows a little larger.
local HEADER, HEADER_INSET, PAD, LIST_TOP, BOX = 30, 8, 14, 10, 14
local FOLD_SCALE = 16 / 15
local FOLD_COLLAPSE, FOLD_EXPAND = "ui-questtrackerbutton-secondary-collapse", "ui-questtrackerbutton-secondary-expand"
local TITLE_HEIGHT, FOOTER_HEIGHT, HEAD, ROW = HEADER - 3, 22, 26, 18

local heads, lines, icons

local function Color(fontString, color)
	fontString:SetTextColor(color[1], color[2], color[3])
end

local function Hex(color)
	return ("|cff%02x%02x%02x"):format(color[1] * 255, color[2] * 255, color[3] * 255)
end

-- The game's tooltip divider (the line under FlareUI's tracker header), along
-- a frame's top or bottom edge.
local function Rule(parent, edge, y)
	local line = parent:CreateTexture(nil, "ARTWORK")
	line:SetTexture([[Interface\Common\UI-TooltipDivider-Transparent]])
	line:SetHeight(8)
	line:SetPoint("LEFT", parent, edge .. "LEFT", 0, y or 0)
	line:SetPoint("RIGHT", parent, edge .. "RIGHT", 0, y or 0)
end

-- An icon in FlareUI's bronze ring. The ring fills the middle of its
-- texture (pixels 62 to 193 of 256, a 16 px band): only that is drawn.
local RING_CROP = { 60 / 256, 196 / 256 }
local function Ring(parent, size)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetSize(size, size)
	holder.icon = holder:CreateTexture(nil, "ARTWORK")
	holder.icon:SetPoint("TOPLEFT", size * 0.11, -size * 0.11)
	holder.icon:SetPoint("BOTTOMRIGHT", -size * 0.11, size * 0.11)
	holder.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	pcall(function()
		local mask = holder:CreateMaskTexture()
		mask:SetTexture([[Interface\CharacterFrame\TempPortraitAlphaMask]], "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") -- RETEST
		mask:SetAllPoints(holder.icon)
		holder.icon:AddMaskTexture(mask)
	end)
	holder.ring = holder:CreateTexture(nil, "OVERLAY")
	holder.ring:SetAllPoints()
	holder.ring:SetTexture(MEDIA .. "FlareUI-Ring")
	holder.ring:SetTexCoord(RING_CROP[1], RING_CROP[2], RING_CROP[1], RING_CROP[2])
	return holder
end

-- A source's picture: its kind's icon; a creature's best item (or coins).
local function SourceIcon(entry)
	if entry.kind == "creature" then
		local first = entry.items[1]
		return first and first.icon or [[Interface\Icons\INV_Misc_Coin_02]]
	end
	return ns.PORTRAIT_ICONS[entry.kind] or ns.PORTRAIT_ICONS.creature
end

local function NewHead()
	local row = CreateFrame("Button", nil, heads.content)
	row:SetHeight(HEAD)
	row.hover = ns.Fill(row, "BACKGROUND", OUTER[1], OUTER[2], OUTER[3], 0.25)
	row.hover:SetAllPoints()
	row.hover:Hide()
	row.portrait = Ring(row, HEAD - 2)
	row.portrait:SetPoint("LEFT", 2, 0)
	row.name = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	row.name:SetPoint("LEFT", row.portrait, "RIGHT", 6, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	-- Its count at the right edge, its value left of it.
	row.count = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	row.count:SetPoint("RIGHT", -4, 0)
	row.value = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	row.value:SetPoint("RIGHT", row.count, "LEFT", -6, 0)
	row.name:SetPoint("RIGHT", row.value, "LEFT", -6, 0)
	ns.SourceScripts(row, function(self, inside)
		self.hover:SetShown(inside)
	end)
	return row
end

-- An item's icon with a bronze edge.
local function EdgedIcon(parent)
	local edge = ns.Fill(parent, "BORDER", OUTER[1], OUTER[2], OUTER[3], 1)
	local icon = parent:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("TOPLEFT", edge, "TOPLEFT", 1, -1)
	icon:SetPoint("BOTTOMRIGHT", edge, "BOTTOMRIGHT", -1, 1)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	return icon, edge
end

local function NewLine()
	local row = CreateFrame("Button", nil, lines.content)
	row:SetHeight(ROW)
	row.hover = ns.Fill(row, "BACKGROUND", OUTER[1], OUTER[2], OUTER[3], 0.18)
	row.hover:SetAllPoints()
	row.hover:Hide()
	row.icon, row.edge = EdgedIcon(row)
	row.edge:SetSize(ROW - 3, ROW - 3)
	row.edge:SetPoint("LEFT", 16, 0)
	row.value = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	row.value:SetPoint("RIGHT", -4, 0)
	row.name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	row.name:SetPoint("RIGHT", row.value, "LEFT", -6, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	ns.ItemScripts(row, function(self, inside)
		self.hover:SetShown(inside)
	end)
	return row
end

local function NewIcon()
	local button = CreateFrame("Button", nil, icons.content)
	button.icon, button.edge = EdgedIcon(button)
	button.edge:SetAllPoints()
	button.count = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	button.count:SetPoint("BOTTOMRIGHT", -2, 2)
	button.value = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	button.value:SetPoint("TOPLEFT", 2, -2)
	button.highlight = button:CreateTexture(nil, "HIGHLIGHT")
	button.highlight:SetAllPoints()
	button.highlight:SetColorTexture(INNER[1], INNER[2], INNER[3], 0.2)
	ns.ItemScripts(button, function(self, inside)
		self.edge:SetColorTexture(inside and INNER[1] or OUTER[1], inside and INNER[2] or OUTER[2], inside and INNER[3] or OUTER[3], 1)
	end)
	return button
end

-- Title bar buttons --------------------------------------------------------------------

-- FlareUI's header icons in struck bronze (its ns.BronzeIcon): a metal
-- gradient over a dark copy 1 px down-right and a faint light copy 1 px up;
-- pointed at, the gradient lightens. Without gradients, a plain tint.
local BRONZE = { TOP = 1.12, BOTTOM = 0.68, HOVER = 0.15, SHADOW = { 0, 0, 0, 0.85 }, LIGHT = { 1, 0.93, 0.75, 0.16 } }

-- (White first, then the gradient over it, as FlareUI paints: a vertex
-- color set after the gradient would replace it.)
local function Gradient(texture, top, bottom)
	texture:SetVertexColor(1, 1, 1, 1)
	if CreateColor and texture.SetGradient and pcall(texture.SetGradient, texture, "VERTICAL",
		CreateColor(bottom[1], bottom[2], bottom[3], 1), CreateColor(top[1], top[2], top[3], 1)) then -- RETEST
		return
	end
	texture:SetVertexColor((top[1] + bottom[1]) / 2, (top[2] + bottom[2]) / 2, (top[3] + bottom[3]) / 2, 1)
end

local function PaintBronze(icon, color, lit)
	local lift = lit and BRONZE.HOVER or 0
	local function Step(k)
		return { math.min(1, color[1] * k + lift), math.min(1, color[2] * k + lift), math.min(1, color[3] * k + lift) }
	end
	Gradient(icon, Step(BRONZE.TOP), Step(BRONZE.BOTTOM))
end

-- A 14 px header button: a FlareUI icon (glyph: a file in Media) in struck
-- bronze, or, with no glyph, Blizzard's tracker fold arrow, grayed and tinted
-- the heading's bronze, as FlareUI's minimize button. active: lit solid.
-- y: the glyph moved down (the gear sits high in its texture, 3 of 24 px;
-- FlareUI's meter moves it 2.5 at 16 px).
local function IconButton(parent, glyph, y)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(BOX, BOX)
	b.icon = b:CreateTexture(nil, "ARTWORK", nil, 2)
	if glyph then
		b.icon:SetPoint("TOPLEFT", 0, y or 0)
		b.icon:SetPoint("BOTTOMRIGHT", 0, y or 0)
		b.shadow = b:CreateTexture(nil, "ARTWORK", nil, 0)
		b.shadow:SetPoint("TOPLEFT", b.icon, "TOPLEFT", 1, -1)
		b.shadow:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", 1, -1)
		b.light = b:CreateTexture(nil, "ARTWORK", nil, 1)
		b.light:SetPoint("TOPLEFT", b.icon, "TOPLEFT", 0, 1)
		b.light:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", 0, 1)
		for _, texture in ipairs({ b.icon, b.shadow, b.light }) do
			texture:SetTexture(MEDIA .. glyph)
		end
		b.shadow:SetVertexColor(unpack(BRONZE.SHADOW))
		b.light:SetVertexColor(unpack(BRONZE.LIGHT))
	else
		b.icon:SetPoint("CENTER")
		b.icon:SetSize(BOX * FOLD_SCALE, BOX * FOLD_SCALE)
	end
	function b:SetPlus(plus)
		self.plus = plus
		if glyph then
			return
		end
		-- Blizzard's fold arrows; without them, a bronze box with a dash or a plus.
		if not self.fallback and ns.TrySetAtlas(self.icon, plus and FOLD_EXPAND or FOLD_COLLAPSE) then
			if self.icon.SetDesaturated then
				self.icon:SetDesaturated(true)
			end
		else
			self.fallback = true
			self.icon:Hide()
			if not self.box then
				self.box = ns.Outline(self, OUTER[1], OUTER[2], OUTER[3], 1, 0, "ARTWORK")
				self.dash = ns.Fill(self, "ARTWORK", OUTER[1], OUTER[2], OUTER[3], 1)
				self.dash:SetSize(8, 2)
				self.dash:SetPoint("CENTER")
				self.stem = ns.Fill(self, "ARTWORK", OUTER[1], OUTER[2], OUTER[3], 1)
				self.stem:SetSize(2, 8)
				self.stem:SetPoint("CENTER")
			end
			self.stem:SetShown(plus and true or false)
		end
		self:Paint(self.lit)
	end
	function b:Paint(lit)
		self.lit = lit
		if not glyph then
			if self.fallback then
				local c = lit and INNER or OUTER
				self.box:SetColor(c[1], c[2], c[3], 1)
				self.dash:SetColorTexture(c[1], c[2], c[3], 1)
				self.stem:SetColorTexture(c[1], c[2], c[3], 1)
			else
				local k = lit and 1.15 or 1
				self.icon:SetVertexColor(math.min(1, GOLD[1] * k), math.min(1, GOLD[2] * k), math.min(1, GOLD[3] * k), 1)
			end
			return
		end
		self.light:SetShown(not self.active)
		if self.active then
			Gradient(self.icon, GOLD, GOLD)
		else
			PaintBronze(self.icon, OUTER, lit)
		end
	end
	b:HookScript("OnEnter", function(self)
		self:Paint(true)
	end)
	b:HookScript("OnLeave", function(self)
		self:Paint(false)
	end)
	b:SetPlus(false)
	b:Paint(false)
	return b
end

-- title and text: strings, or functions answering them.
local function Tip(button, title, text)
	button:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText(type(title) == "function" and title() or title)
		local line = type(text) == "function" and text() or text
		if line then
			GameTooltip:AddLine(line, 1, 1, 1, true)
		end
		GameTooltip:Show()
	end)
	button:HookScript("OnLeave", function()
		GameTooltip:Hide()
	end)
end

local SCOPES = { all = "All Time", session = "This Session", instance = "This Instance" }
local NEXT_SCOPE = { all = "session", session = "instance", instance = "all" }

local function Build()
	local frame = ns.NewStyleFrame("flare", 3)
	ns.PaintScrollBar(frame.bar, 0, 0, 0, 0, SCROLL[1], SCROLL[2], SCROLL[3], 1)
	frame:EnableMouse(true)

	-- The panel: FlareUI's tracker backdrop (the dark dialog background at
	-- 75%, FlareUI's frame border in its bronze); without backdrops, a dark
	-- fill in a square bronze line.
	local panel = CreateFrame("Frame", nil, frame, BackdropTemplateMixin and "BackdropTemplate" or nil)
	panel:SetAllPoints()
	panel:SetFrameLevel(frame:GetFrameLevel())
	if panel.SetBackdrop then
		panel:SetBackdrop({
			bgFile = BACKGROUND,
			edgeFile = MEDIA .. "FlareUI-Frames",
			tile = false, tileSize = 0,
			edgeSize = 16,
			insets = { left = 3, right = 3, top = 3, bottom = 3 },
		})
		panel:SetBackdropColor(1, 1, 1, OPACITY)
		panel:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], 1)
	else
		local back = ns.Fill(panel, "BACKGROUND", 0.05, 0.04, 0.03, OPACITY)
		back:SetAllPoints()
		ns.Outline(panel, EDGE[1], EDGE[2], EDGE[3], 1, 1, "BORDER")
	end

	-- The header: "Loot Tracker" and the count in one line, as FlareUI's
	-- "Quests  24/40"; its buttons on the right.
	local title = CreateFrame("Frame", nil, frame)
	title:SetPoint("TOPLEFT", HEADER_INSET, -3)
	title:SetPoint("TOPRIGHT", -HEADER_INSET, -3)
	title:SetHeight(TITLE_HEIGHT)
	Rule(title, "BOTTOM", -2)
	title.text = title:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	title.text:SetPoint("LEFT", PAD - HEADER_INSET, 0)
	title.text:SetJustifyH("LEFT")
	title.text:SetWordWrap(false)
	ns.DragHandle(frame, title)
	frame.title = title

	-- Right to left, 4 px apart: minimize, the filter, the menu.
	local minimize = IconButton(title)
	minimize:SetPoint("RIGHT", 0, 0)
	minimize:SetScript("OnClick", ns.ToggleMinimized)
	Tip(minimize, function()
		return ns.Minimized() and "Expand" or "Minimize"
	end)
	frame.minimize = minimize

	local filter = IconButton(title, "FlareUI-Filter")
	filter:SetPoint("RIGHT", minimize, "LEFT", -4, 0)
	filter:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	filter:SetScript("OnClick", function(_, button)
		local scope = Setting("scope")
		local order = { "all", "session", "instance" }
		local nextScope = NEXT_SCOPE[scope] or "all"
		if button == "RightButton" then
			-- (backwards)
			for i, key in ipairs(order) do
				if key == scope then
					nextScope = order[(i + 1) % 3 + 1]
				end
			end
		end
		API.Set("lootTracker", "scope", nextScope)
	end)
	Tip(filter, function()
		return "Shows: " .. (SCOPES[Setting("scope")] or SCOPES.all)
	end, "Click for the next: All Time, This Session, This Instance. Right-click goes back.")
	frame.filter = filter

	local menu = IconButton(title, "FlareUI-Settings", -2)
	menu:SetPoint("RIGHT", filter, "LEFT", -4, 0)
	menu:SetScript("OnClick", function(self)
		if ns.ShowMenu then
			ns.ShowMenu(self)
		end
	end)
	Tip(menu, "Loot Tracker Settings", "Scope, style, view, grouping, values, sorting, export, reset.")
	title.text:SetPoint("RIGHT", menu, "LEFT", -6, 0)

	-- The footer: a rule, the total.
	local footer = CreateFrame("Frame", nil, frame)
	footer:SetPoint("BOTTOMLEFT", HEADER_INSET, 4)
	footer:SetPoint("BOTTOMRIGHT", -HEADER_INSET, 4)
	footer:SetHeight(FOOTER_HEIGHT)
	Rule(footer, "TOP")
	footer.label = footer:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	footer.label:SetPoint("LEFT", PAD - HEADER_INSET, 0)
	footer.label:SetText("Total")
	footer.value = footer:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	footer.value:SetPoint("RIGHT", -(PAD - HEADER_INSET), 0)
	footer.timer = footer:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	footer.timer:SetPoint("LEFT", footer.label, "RIGHT", 8, 0)
	ns.TimerString("flare", footer.timer)
	frame.footer = footer

	-- The list 14 px in from both sides, 10 px under the header; the scroll
	-- bar in its right margin, 6 px in from the frame's edge.
	frame.scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -(HEADER + LIST_TOP))
	frame.scroll:SetPoint("BOTTOMRIGHT", footer, "TOPRIGHT", -(PAD - HEADER_INSET), 4)
	frame.bar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -6, -(HEADER + LIST_TOP))
	frame.bar:SetPoint("BOTTOMRIGHT", footer, "TOPRIGHT", HEADER_INSET - 6, 4)

	frame.empty = frame.content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	frame.empty:SetPoint("TOP", 0, -14)
	frame.empty:SetText("Nothing looted yet.")

	local grip = ns.ResizeGrip(frame, 14)
	grip:ClearAllPoints()
	grip:SetPoint("BOTTOMRIGHT", -5, 5)
	ns.ChatGripArt(grip)
	for _, texture in ipairs({ grip:GetNormalTexture(), grip:GetPushedTexture() }) do
		texture:SetVertexColor(INNER[1], INNER[2], INNER[3])
	end

	heads = ns.Pool(NewHead)
	heads.content = frame.content
	lines = ns.Pool(NewLine)
	lines.content = frame.content
	icons = ns.Pool(NewIcon)
	icons.content = frame.content
	return frame
end

local function Refresh(frame)
	local minimized = ns.Minimized()
	-- Minimized: the header alone, at the top or the bottom (Minimize Toward).
	if minimized then
		ns.MinimizedPlace(frame, HEADER + 3)
	end
	frame.footer:SetShown(not minimized)
	frame.grip:SetShown(not minimized and not ns.Locked())
	frame.minimize:SetPlus(minimized)
	frame.filter.active = Setting("scope") ~= "all" or nil
	frame.filter:Paint(frame.filter.lit)
end

local function RenderHeader(frame)
	local title = frame.title
	ns.StyleFont(title.text, 12)
	Color(title.text, GOLD)
	title.text:SetText("Loot Tracker  " .. Hex(DIM) .. #ns.Entries() .. "|r")
	local footer = frame.footer
	ns.StyleFont(footer.label, 11)
	ns.StyleFont(footer.value, 11)
	Color(footer.label, SECTION)
	ns.StyleFont(footer.timer, 11)
	Color(footer.timer, DIM)
	footer.value:SetText(ns.FullValue(ns.Totals and ns.Totals().value or 0))
	Color(footer.value, TEXT)
	Refresh(frame)
end

local function Render(frame, entries, width)
	local y, headCount, lineCount, iconCount = 0, 0, 0, 0
	local grouped = Setting("grouping") ~= "individual"
	local iconsView = Setting("view") == "icons"
	local withIcons = Setting("listIcons") and true or false
	local size = tonumber(Setting("iconSize")) or 24
	local showValue = Setting("itemValue") ~= "none"
	-- Only rows in view are made (ns.InView); the others only take their room.
	for _, entry in ipairs(entries) do
		if ns.InView(frame, y, HEAD) then
			headCount = headCount + 1
			local row = heads:Get(headCount)
			row.entry = entry
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", 0, -y)
			row:SetPoint("RIGHT")
			row.portrait.icon:SetTexture(SourceIcon(entry))
			ns.StyleFont(row.name, 12)
			ns.StyleFont(row.value, 11)
			ns.StyleFont(row.count, 12)
			row.count:SetText(grouped and (entry.count or 0) > 1 and ("[" .. entry.count .. "]") or "")
			Color(row.count, ACCENT)
			row.name:SetText(entry.name or "?")
			Color(row.name, SECTION)
			local value = ns.Value(entry)
			row.value:SetText(value > 0 and ns.ShortValue(value) or "")
			Color(row.value, GOLD)
			row:Show()
		end
		y = y + HEAD + 2
		if not ns.Folded(entry.key) then
			if iconsView then
				local perRow = math.max(1, math.floor((width - 16) / (size + 4)))
				for index, item in ipairs(entry.items) do
					local col, line = (index - 1) % perRow, math.floor((index - 1) / perRow)
					if ns.InView(frame, y + line * (size + 4), size) then
						iconCount = iconCount + 1
						local button = icons:Get(iconCount)
						button.link, button.itemCount, button.money = item.link, item.count, nil
						button:ClearAllPoints()
						button:SetPoint("TOPLEFT", 12 + col * (size + 4), -(y + line * (size + 4)))
						button:SetSize(size, size)
						button.icon:SetTexture(item.icon or [[Interface\Icons\INV_Misc_QuestionMark]])
						ns.StyleFont(button.count, math.max(9, math.floor(size * 0.4)), nil, "outline")
						button.count:SetText((item.count or 0) > 1 and item.count or "")
						local text, auction
						if Setting("iconValue") and showValue then
							text, auction = ns.ValueText(item.link, item.count, false)
						end
						if text then
							ns.StyleFont(button.value, math.max(8, math.floor(size * 0.32)), nil, "outline")
							button.value:SetText(text)
							Color(button.value, auction and GOLD or DIM)
						end
						button.value:SetShown(text and true or false)
						button:Show()
					end
				end
				if #entry.items > 0 then
					y = y + math.ceil(#entry.items / perRow) * (size + 4)
				end
			elseif not ns.InView(frame, y, #entry.items * ROW) then
				-- (all its lines out of view: only their room)
				y = y + #entry.items * ROW
			else
				for _, item in ipairs(entry.items) do
					if ns.InView(frame, y, ROW) then
						lineCount = lineCount + 1
						local line = lines:Get(lineCount)
						line.link, line.itemCount, line.money = item.link, item.count, nil
						line:ClearAllPoints()
						line:SetPoint("TOPLEFT", 0, -y)
						line:SetPoint("RIGHT")
						line.icon:SetTexture(item.icon or [[Interface\Icons\INV_Misc_QuestionMark]])
						line.edge:SetShown(withIcons)
						line.icon:SetShown(withIcons)
						line.name:SetPoint("LEFT", line, "LEFT", withIcons and ROW + 17 or 16, 0)
						ns.StyleFont(line.name, 11)
						ns.StyleFont(line.value, 10)
						local r, g, b = ns.QualityColor(item.quality)
						line.name:SetText(ns.ItemName(item) .. ((item.count or 0) > 1 and (Hex(DIM) .. "  x" .. item.count .. "|r") or ""))
						line.name:SetTextColor(r or 1, g or 1, b or 1)
						local itemValue = showValue and ns.ItemValue(item) or 0
						line.value:SetText(itemValue > 0 and ns.ShortValue(itemValue) or "")
						Color(line.value, DIM)
						line:Show()
					end
					y = y + ROW
				end
			end
			y = y + 6
		end
	end
	heads:HideFrom(headCount + 1)
	lines:HideFrom(lineCount + 1)
	icons:HideFrom(iconCount + 1)
	ns.StyleFont(frame.empty, 12)
	Color(frame.empty, DIM)
	frame.empty:SetShown(#entries == 0)
	return y
end

ns.RegisterStyle("flare", {
	Build = Build,
	Refresh = Refresh,
	RenderHeader = RenderHeader,
	Render = Render,
	minimizable = true,
})
