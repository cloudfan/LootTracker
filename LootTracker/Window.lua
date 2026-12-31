local addonName, ns = ...
local API = ns.API

-- The Loot Tracker's window (the owner's design): Blizzard's group loot
-- history window as the model: the same flat panel (DefaultPanelFlatTemplate),
-- a scrolling list, a close button, a resize grip. In its title bar, beside
-- the close button: a lock button like Move UI's (locked: the window cannot
-- be dragged or resized) and an arrow that opens a menu of the settings
-- used most (scope, grouping, values, sorting, export, reset).
--
-- Dragged by its title bar while unlocked; its place is kept in the
-- positions section (lootTracker). The list: a
-- row for each source (its portrait or icon, name, count, value; a click
-- folds its loot, the X deletes it) and a row for each item under it.

local S = "lootTracker"
local Setting = ns.Setting

local ROW, HEAD = 18, 26
local frame, scroll, content
local heads, lines, icons = {}, {}, {}

-- Text in the chosen font, size and shadow (Text: Font, Text Shadow, Text
-- Size). Sizes are given at the lines' size of 12; Text Size moves them all.
local function Font(fontString, size)
	local font, shadow, lineSize = Setting("font"), Setting("fontShadow"), tonumber(Setting("fontSize")) or 0
	font = font ~= "global" and font or nil
	size = lineSize > 0 and math.max(6, size + lineSize - 12) or size
	shadow = shadow ~= "global" and shadow or nil
	-- (Already so: nothing to do. Rows are drawn again as the list scrolls.)
	if fontString.ltFont == font and fontString.ltSize == size and fontString.ltShadow == shadow and fontString.ltFontSet then
		return
	end
	fontString.ltFont, fontString.ltSize, fontString.ltShadow, fontString.ltFontSet = font, size, shadow, true
	API.ApplyFont(fontString, { font = font, size = size, shadow = shadow, color = false })
end

local function Render() end -- below

-- Rows ------------------------------------------------------------------------------

local function Head(i)
	local row = heads[i]
	if row then
		return row
	end
	row = CreateFrame("Button", nil, content)
	row:SetHeight(HEAD)
	row.bar = row:CreateTexture(nil, "BACKGROUND")
	row.bar:SetAllPoints()
	row.bar:SetColorTexture(1, 0.82, 0, 0.12)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(HEAD - 4, HEAD - 4)
	row.icon:SetPoint("LEFT", 2, 0)
	row.model = CreateFrame("PlayerModel", nil, row)
	row.model:SetAllPoints(row.icon)
	row.model:Hide()
	row.name = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	-- Its count at the right edge (left of its X), its value left of that.
	row.count = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	row.count:SetPoint("RIGHT", -22, 0)
	row.value = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	row.value:SetPoint("RIGHT", row.count, "LEFT", -6, 0)
	row.name:SetPoint("RIGHT", row.value, "LEFT", -6, 0)
	row.delete = CreateFrame("Button", nil, row, "UIPanelCloseButton")
	row.delete:SetSize(18, 18)
	row.delete:SetPoint("RIGHT", 0, 0)
	row.delete:SetScript("OnClick", function()
		if row.entry then
			ns.DeleteEntry(row.entry)
		end
	end)
	row.delete:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Forget this")
		GameTooltip:AddLine(Setting("grouping") == "individual" and "Takes this one loot out of the tracker." or "Takes everything tracked from this source out of the tracker.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	row.delete:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	-- A click on the source folds its loot away.
	row:SetScript("OnClick", function()
		local db = ns.db
		if db and row.entry then
			db.folded = db.folded or {}
			db.folded[row.entry.key] = not db.folded[row.entry.key] or nil
			Render()
		end
	end)
	row:SetScript("OnEnter", function(self)
		local entry = self.entry
		if not entry then
			return
		end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(entry.name or "?")
		if entry.id and type(entry.id) == "number" then
			GameTooltip:AddLine("ID " .. entry.id, 0.7, 0.7, 0.7)
		end
		if (entry.money or 0) > 0 then
			GameTooltip:AddLine("Money: " .. ns.Money(entry.money), 1, 1, 1)
		end
		GameTooltip:AddLine("Click to fold or unfold its loot.", 0.6, 0.6, 0.6)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	heads[i] = row
	return row
end

local function Line(i)
	local row = lines[i]
	if row then
		return row
	end
	row = CreateFrame("Button", nil, content)
	row:SetHeight(ROW)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(ROW - 2, ROW - 2)
	row.icon:SetPoint("LEFT", 14, 0)
	row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	row.value = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	row.value:SetPoint("RIGHT", -4, 0)
	row.name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 5, 0)
	row.name:SetPoint("RIGHT", row.value, "LEFT", -6, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row:SetScript("OnEnter", ns.ShowItemTooltip)
	row:SetScript("OnLeave", function(self)
		self.lootTrackerItem = nil
		GameTooltip:Hide()
	end)
	row:SetScript("OnClick", function(self)
		if self.link and IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
			ChatEdit_InsertLink(self.link)
		end
	end)
	lines[i] = row
	return row
end

-- Icons view: a grid of item icons, each with its count (and its stack's
-- value, Stack value on item icons) and its tooltip.
local function Icon(i)
	local button = icons[i]
	if button then
		return button
	end
	button = CreateFrame("Button", nil, content)
	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetAllPoints()
	button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	button.edge = button:CreateTexture(nil, "OVERLAY")
	button.edge:SetTexture([[Interface\Common\WhiteIconFrame]])
	button.edge:SetAllPoints()
	button.count = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	button.count:SetPoint("BOTTOMRIGHT", -1, 2)
	button.count:SetJustifyH("RIGHT")
	button.value = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	button.value:SetPoint("TOPLEFT", 1, -2)
	button.value:SetJustifyH("LEFT")
	button.highlight = button:CreateTexture(nil, "HIGHLIGHT")
	button.highlight:SetAllPoints()
	button.highlight:SetColorTexture(1, 1, 1, 0.15)
	button:SetScript("OnEnter", ns.ShowItemTooltip)
	button:SetScript("OnLeave", function(self)
		self.lootTrackerItem = nil
		GameTooltip:Hide()
	end)
	button:SetScript("OnClick", function(self)
		if self.link and IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
			ChatEdit_InsertLink(self.link)
		end
	end)
	icons[i] = button
	return button
end

-- A creature's portrait: its model, held on its first frame. Models are
-- not cut off by the list's edge, so one shows only while its row is
-- wholly inside it.
local function Portrait(row, entry)
	local creature = Setting("portraits") and type(entry.id) == "number"
		and (entry.kind == "creature" or entry.kind == "skinning" or entry.kind == "pickpocket")
	row.wantsModel = false
	if creature then
		local ok = pcall(function()
			if row.model.creature ~= entry.id then
				row.model.creature = entry.id
				row.model:ClearModel()
				row.model:SetCreature(entry.id) -- RETEST
				row.model:SetPortraitZoom(1)
				ns.Freeze(row.model)
			end
		end)
		row.wantsModel = ok
	end
	row.icon:SetTexture(ns.PORTRAIT_ICONS[entry.kind] or ns.PORTRAIT_ICONS.creature)
end

local function ClipModels()
	if not scroll then
		return
	end
	local top, bottom = scroll:GetTop(), scroll:GetBottom()
	for _, row in ipairs(heads) do
		local inside = row:IsShown() and row.wantsModel and top and row:GetTop() and row:GetTop() <= top + 1 and row:GetBottom() >= bottom - 1
		row.model:SetShown(inside and true or false)
		row.icon:SetShown(not inside)
	end
end

-- Totals --------------------------------------------------------------------------------

local totals = { money = 0, value = 0, items = 0, dirty = true }

-- (Added up again when the entries are new, ns.Entries keeping them until
-- something changes: drawing again as the list scrolls reuses them.)
function ns.Totals()
	local entries = ns.Entries()
	local version = ns.ValuesVersion and ns.ValuesVersion()
	if totals.dirty or totals.of ~= entries or totals.version ~= version then
		totals.dirty, totals.of, totals.version = false, entries, version
		totals.money, totals.value, totals.items = 0, 0, 0
		for _, entry in ipairs(ns.Entries()) do
			totals.money = totals.money + (entry.money or 0)
			totals.value = totals.value + ns.Value(entry)
			for _, item in ipairs(entry.items) do
				totals.items = totals.items + (item.count or 0)
			end
		end
	end
	return totals
end

-- Drawing ------------------------------------------------------------------------------

-- Only the rows in view are made (and filled): a long list would otherwise
-- make every row at once and stall the game as the window opens. Every row
-- still takes its room, so the list's height and its scroll bar are right;
-- one filled is within a screen of what shows, and scrolling half that far
-- draws again (the scroll frame's OnVerticalScroll, below).
local drawTop, drawBottom, drawnAt, drawMargin = 0, 0, nil, 0
local drawing = false

local function InView(y, height)
	return y + height >= drawTop and y <= drawBottom
end

Render = function()
	if not (frame and frame:IsShown()) then
		return
	end
	local width = scroll:GetWidth()
	content:SetWidth(width)
	local view = math.max(1, scroll:GetHeight() or 1)
	local offset = scroll:GetVerticalScroll() or 0
	drawMargin, drawTop, drawBottom = view, offset - view, offset + 2 * view
	drawing = true
	local entries = ns.Entries()
	local y, headCount, lineCount, iconCount = 0, 0, 0, 0
	local grouped = Setting("grouping") ~= "individual"
	local iconsView = Setting("view") == "icons"
	local withIcons = Setting("listIcons") and true or false
	local size = tonumber(Setting("iconSize")) or 28
	for _, entry in ipairs(entries) do
		if InView(y, HEAD) then
			headCount = headCount + 1
			local row = Head(headCount)
			row.entry = entry
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
			row:SetPoint("RIGHT", content, "RIGHT", 0, 0)
			row.name:SetText(entry.name or "?")
			row.count:SetText((grouped and (entry.count or 0) > 1) and ("x" .. entry.count) or "")
			row.value:SetText(ns.ShortValue(ns.Value(entry)))
			Portrait(row, entry)
			row:Show()
			Font(row.name, 12)
			Font(row.value, 11)
			Font(row.count, 11)
			row.count:SetTextColor(0.7, 0.7, 0.7)
		end
		y = y + HEAD + 2
		if not ns.Folded(entry.key) then
			if not iconsView and not InView(y, #entry.items * ROW) then
				-- (all its lines out of view: only their room)
				y = y + #entry.items * ROW
			elseif not iconsView then
				for _, item in ipairs(entry.items) do
					if InView(y, ROW) then
						lineCount = lineCount + 1
						local line = Line(lineCount)
						line.link = item.link
						line.itemCount = item.count
						line:ClearAllPoints()
						line:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
						line:SetPoint("RIGHT", content, "RIGHT", 0, 0)
						line.icon:SetTexture(item.icon or [[Interface\Icons\INV_Misc_QuestionMark]])
						line.icon:SetShown(withIcons)
						line.name:SetPoint("LEFT", line, "LEFT", withIcons and ROW + 17 or 14, 0)
						Font(line.name, 11)
						Font(line.value, 10)
						local r, g, b = ns.QualityColor(item.quality)
						line.name:SetText((item.name or (item.link and item.link:match("%[(.-)%]")) or "?") .. ((item.count or 0) > 1 and ("  x" .. item.count) or ""))
						line.name:SetTextColor(r or 1, g or 1, b or 1)
						local value = ns.ItemValue(item)
						line.value:SetText(Setting("itemValue") ~= "none" and value > 0 and ns.ShortValue(value) or "")
						line:Show()
					end
					y = y + ROW
				end
			else
				local perRow = math.max(1, math.floor((width - 8) / (size + 3)))
				for index, item in ipairs(entry.items) do
					local col, line = (index - 1) % perRow, math.floor((index - 1) / perRow)
					if InView(y + line * (size + 3), size) then
						iconCount = iconCount + 1
						local button = Icon(iconCount)
						button.link, button.itemCount = item.link, item.count
						button:ClearAllPoints()
						button:SetPoint("TOPLEFT", content, "TOPLEFT", 8 + col * (size + 3), -(y + line * (size + 3)))
						button:SetSize(size, size)
						button.icon:SetTexture(item.icon or [[Interface\Icons\INV_Misc_QuestionMark]])
						button.edge:SetVertexColor(ns.QualityColor(item.quality))
						Font(button.count, math.max(9, math.floor(size * 0.4)))
						button.count:SetTextColor(1, 1, 1)
						button.count:SetText((item.count or 0) > 1 and item.count or "")
						local text, auction
						if Setting("iconValue") and Setting("itemValue") ~= "none" then
							text, auction = ns.ValueText(item.link, item.count, false)
						end
						if text then
							Font(button.value, math.max(8, math.floor(size * 0.32)))
							button.value:SetText(text)
							button.value:SetTextColor(auction and 1 or 0.6, auction and 0.82 or 0.6, auction and 0 or 0.6)
						end
						button.value:SetShown(text and true or false)
						button:Show()
					end
				end
				if #entry.items > 0 then
					y = y + math.ceil(#entry.items / perRow) * (size + 3)
				end
			end
			y = y + 4
		end
	end
	for i = headCount + 1, #heads do
		heads[i]:Hide()
	end
	for i = lineCount + 1, #lines do
		lines[i]:Hide()
	end
	for i = iconCount + 1, #icons do
		icons[i]:Hide()
	end
	Font(frame.total, 11)
	Font(frame.timer, 11)
	content:SetHeight(math.max(1, y))
	local sum = ns.Totals()
	frame.total:SetText(#entries == 0 and "Nothing tracked yet." or ("Total: " .. ns.FullValue(sum.value)))
	local scope = Setting("scope")
	local title = "Loot Tracker" .. (scope == "session" and ": Session" or scope == "instance" and ": Instance" or "")
	if frame.SetTitle then
		frame:SetTitle(title)
	elseif frame.TitleText then
		frame.TitleText:SetText(title)
	end
	drawing = false
	drawnAt = offset
	ClipModels()
	-- (The list got shorter and the scroll moved up past what was drawn: again.)
	local now = scroll:GetVerticalScroll() or 0
	if math.abs(now - offset) >= view / 2 then
		Render()
	end
end

-- Scrolled half its margin past what was drawn: drawn again.
local function Scrolled()
	if not drawing and drawnAt and math.abs((scroll:GetVerticalScroll() or 0) - drawnAt) >= drawMargin / 2 then
		Render()
	end
end

-- The window ---------------------------------------------------------------------------

local function Locked()
	return Setting("locked") and true or false
end

local function PaintLock()
	local locked = Locked()
	frame.lock:SetNormalTexture(locked and [[Interface\Buttons\LockButton-Locked-Up]] or [[Interface\Buttons\LockButton-Unlocked-Up]])
	frame.lock:SetPushedTexture(locked and [[Interface\Buttons\LockButton-Unlocked-Down]] or [[Interface\Buttons\LockButton-Locked-Down]])
	-- The art is small in the middle of its texture: only that middle is shown.
	for _, texture in ipairs({ frame.lock:GetNormalTexture(), frame.lock:GetPushedTexture() }) do
		texture:SetTexCoord(0.2, 0.8, 0.2, 0.8) -- RETEST
	end
	frame.grip:SetShown(not locked)
end

local function Radio(root, label, key, value)
	root:CreateRadio(label, function() -- RETEST
		return Setting(key) == value
	end, function()
		API.Set(S, key, value)
	end)
end

local function Menu(owner)
	-- Blizzard's menu; in the controller's Gamepad UI a plain list (API.Menu).
	API.Menu(owner, function(_, root)
		root:CreateTitle("Loot Tracker")
		root:CreateCheckbox("This Session Only", function()
			return Setting("scope") == "session"
		end, function()
			ns.SetScope("session")
		end)
		root:CreateCheckbox("This Instance Only", function()
			return Setting("scope") == "instance"
		end, function()
			ns.SetScope("instance")
		end)
		root:CreateButton("New Session...", function()
			StaticPopup_Show("LOOTTRACKER_NEW_SESSION")
		end)
		root:CreateCheckbox("Pause Session Timer", function()
			return ns.TimerPaused()
		end, function()
			ns.ToggleTimer()
		end)
		root:CreateDivider()
		local style = root:CreateButton("Style")
		for _, choice in ipairs(ns.STYLES or {}) do
			Radio(style, choice.label, "style", choice.value)
		end
		local view = root:CreateButton("Show Items As")
		Radio(view, "List", "view", "list")
		Radio(view, "Icons", "view", "icons")
		local grouping = root:CreateButton("Group Loot")
		Radio(grouping, "By Source", "grouping", "grouped")
		Radio(grouping, "Each Loot", "grouping", "individual")
		local value = root:CreateButton("Item Value")
		Radio(value, "Auction", "itemValue", "auction")
		Radio(value, "Vendor", "itemValue", "vendor")
		Radio(value, "None", "itemValue", "none")
		local source = root:CreateButton("Price Source")
		Radio(source, "Loot Tracker", "priceSource", "own")
		Radio(source, ns.AuctionatorAvailable and ns.AuctionatorAvailable() and "Auctionator" or "Auctionator (not loaded)", "priceSource", "auctionator")
		local gold = root:CreateButton("Gold Display")
		Radio(gold, "Style Default", "moneyFormat", "style")
		Radio(gold, "Coin Icons", "moneyFormat", "coins")
		Radio(gold, "G.S.C", "moneyFormat", "decimal")
		local sort = root:CreateButton("Sort Sources")
		Radio(sort, "Newest First", "entrySort", "newest")
		Radio(sort, "By Value", "entrySort", "value")
		local items = root:CreateButton("Sort Items")
		Radio(items, "By Quality", "itemSort", "quality")
		Radio(items, "Newest First", "itemSort", "newest")
		Radio(items, "By Value", "itemSort", "value")
		root:CreateCheckbox("Creature Portraits", function()
			return Setting("portraits") and true or false
		end, function()
			API.Set(S, "portraits", not Setting("portraits"))
		end)
		root:CreateCheckbox("Lock Window", function()
			return Locked()
		end, function()
			API.Set(S, "locked", not Locked())
		end)
		root:CreateButton("Hide Window", function()
			API.Set(S, "collapsed", true)
		end)
		root:CreateDivider()
		root:CreateButton("Scan the Auction House", function()
			ns.Scan()
		end)
		root:CreateButton("Export...", function()
			ns.Export()
		end)
		root:CreateButton("Export Names...", function()
			ns.ExportNames()
		end)
		root:CreateButton("All Settings...", function()
			ns.OpenSettings()
		end)
		root:CreateButton("|cffff5040Reset All...|r", function()
			StaticPopup_Show("LOOTTRACKER_RESET")
		end)
	end)
end

-- The other styles open the same menu.
ns.ShowMenu = Menu

-- Its place: the top left corner from the screen's bottom left.
local function SavePlace()
	API.Set("positions", "lootTracker", { "TOPLEFT", "BOTTOMLEFT", math.floor(frame:GetLeft() + 0.5), math.floor(frame:GetTop() + 0.5) })
end

local function Place()
	local saved = API.Get("positions", "lootTracker")
	frame:ClearAllPoints()
	if type(saved) == "table" then
		frame:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
	else
		frame:SetPoint("RIGHT", UIParent, "RIGHT", -60, 0)
	end
end

local function Build()
	for _, template in ipairs({ "DefaultPanelFlatTemplate", "BasicFrameTemplateWithInset", "BackdropTemplate" }) do -- RETEST
		local ok, made = pcall(CreateFrame, "Frame", "LootTracker", UIParent, template)
		if ok and made then
			frame = made
			break
		end
	end
	frame = frame or CreateFrame("Frame", "LootTracker", UIParent)
	-- Off the controller's navigation (Gamepad UI: see API.IgnorePadNav).
	API.IgnorePadNav(frame)
	frame:SetFrameStrata("MEDIUM")
	frame:SetSize(tonumber(Setting("width")) or 300, tonumber(Setting("height")) or 420)
	frame:EnableMouse(true)
	frame:SetClampedToScreen(true)
	frame:SetResizable(true)
	if frame.SetResizeBounds then
		frame:SetResizeBounds(220, 160, 700, 1000) -- RETEST
	end

	-- The title bar's buttons, right to left: close, lock, settings arrow.
	local close = frame.CloseButton or frame.ClosePanelButton
	if not close then
		for _, template in ipairs({ "UIPanelCloseButtonDefaultAnchors", "UIPanelCloseButton" }) do
			local ok, made = pcall(CreateFrame, "Button", nil, frame, template)
			if ok and made then
				close = made
				break
			end
		end
		if close and close:GetNumPoints() == 0 then
			close:SetPoint("TOPRIGHT", 0, 0)
		end
	end
	if close then
		close:SetScript("OnClick", function()
			API.Set(S, "collapsed", true)
		end)
	end
	-- The panel's own title bar art is drawn on frames above the panel:
	-- our buttons go above those, or they sit behind the title bar.
	-- (Blizzard's panel templates give those frames fixed, high levels: 500
	-- and up. So: above the highest child the panel has.)
	local above = frame:GetFrameLevel()
	for _, child in ipairs({ frame:GetChildren() }) do
		above = math.max(above, child:GetFrameLevel())
	end
	above = above + 10
	if close then
		close:SetFrameLevel(above)
	end
	local size = close and math.max(18, close:GetWidth()) or 22
	local lock = CreateFrame("Button", nil, frame)
	lock:SetSize(size, size)
	if close then
		lock:SetPoint("RIGHT", close, "LEFT", 0, 0)
	else
		lock:SetPoint("TOPRIGHT", -4, -2)
	end
	lock:SetFrameLevel(above)
	lock:SetHighlightTexture([[Interface\Buttons\UI-Common-MouseHilight]], "ADD")
	lock:SetScript("OnClick", function()
		API.Set(S, "locked", not Locked())
	end)
	lock:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(Locked() and "Locked" or "Unlocked")
		GameTooltip:AddLine(Locked() and "Click to let the window be dragged by its title and resized." or "Click to keep the window where it is.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	lock:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	frame.lock = lock
	local arrow = CreateFrame("Button", "LootTrackerMenu", frame)
	arrow:SetSize(size, size)
	arrow:SetPoint("RIGHT", lock, "LEFT", -2, 0)
	arrow:SetFrameLevel(above)
	-- The owner's choice of art: Blizzard's red arrow button, as atlases.
	local hasArt = pcall(function()
		arrow:SetNormalAtlas("128-RedButton-ArrowDown") -- RETEST
		arrow:SetPushedAtlas("128-RedButton-ArrowDown-Pressed")
	end) and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("128-RedButton-ArrowDown")
	if not hasArt then
		-- Not on this client: the yellow triangle, pointing down.
		arrow:SetNormalTexture([[Interface\ChatFrame\ChatFrameExpandArrow]])
		local art = arrow:GetNormalTexture()
		if art and art.SetRotation then
			art:SetRotation(-math.pi / 2)
		end
	end
	arrow:SetHighlightTexture([[Interface\Buttons\UI-Common-MouseHilight]], "ADD")
	arrow:SetScript("OnClick", Menu)
	arrow:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Loot Tracker Settings")
		GameTooltip:AddLine("This session or this instance only, grouping, values, sorting, export, reset.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	arrow:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)

	-- Dragged by its title bar while unlocked: kept as the mover's place.
	local title = CreateFrame("Frame", nil, frame)
	title:SetPoint("TOPLEFT", 0, 0)
	title:SetPoint("RIGHT", arrow, "LEFT", -2, 0)
	title:SetHeight(24)
	title:SetFrameLevel(above - 1)
	title:EnableMouse(true)
	title:RegisterForDrag("LeftButton")
	frame:SetMovable(true)
	title:SetScript("OnDragStart", function()
		if not Locked() and not InCombatLockdown() then
			frame:StartMoving()
		end
	end)
	title:SetScript("OnDragStop", function()
		frame:StopMovingOrSizing()
		if frame:GetLeft() then
			SavePlace()
		end
	end)

	scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 8, -28)
	scroll:SetPoint("BOTTOMRIGHT", -28, 26)
	content = CreateFrame("Frame", nil, scroll)
	content:SetSize(10, 10)
	scroll:SetScrollChild(content)
	scroll:HookScript("OnVerticalScroll", Scrolled)
	scroll:HookScript("OnVerticalScroll", ClipModels)
	scroll:HookScript("OnSizeChanged", function()
		Render()
	end)

	frame.total = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	frame.total:SetPoint("BOTTOMLEFT", 10, 9)
	-- The session timer (Session.lua), right of the total.
	frame.timer = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	frame.timer:SetPoint("BOTTOMRIGHT", -22, 9)
	ns.TimerString("blizzard", frame.timer)

	local grip = CreateFrame("Button", nil, frame)
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", -2, 2)
	grip:SetNormalTexture([[Interface\ChatFrame\UI-ChatIM-SizeGrabber-Up]])
	grip:SetHighlightTexture([[Interface\ChatFrame\UI-ChatIM-SizeGrabber-Highlight]])
	grip:SetPushedTexture([[Interface\ChatFrame\UI-ChatIM-SizeGrabber-Down]])
	grip:SetScript("OnMouseDown", function()
		if not Locked() then
			frame:StartSizing("BOTTOMRIGHT")
		end
	end)
	grip:SetScript("OnMouseUp", function()
		frame:StopMovingOrSizing()
		local width, height = frame:GetSize()
		API.Set(S, "width", math.floor(width + 0.5))
		API.Set(S, "height", math.floor(height + 0.5))
		if frame:GetLeft() then
			SavePlace()
		end
	end)
	frame.grip = grip
end

local function Apply()
	if not frame then
		Build()
	end
	if ns.standingDown then
		frame:Hide()
		return
	end
	frame:SetSize(tonumber(Setting("width")) or 300, tonumber(Setting("height")) or 420)
	Place()
	-- Another style (Styles.lua) shows its own frame instead.
	local style = ns.CurrentStyle and ns.CurrentStyle() or "blizzard"
	frame:SetShown(not Setting("collapsed") and style == "blizzard")
	PaintLock()
	Render()
end

function ns.ToggleWindow()
	API.Set(S, "collapsed", not Setting("collapsed"))
end

API.OnReady(Apply)

local soon = false
local function RenderSoon()
	totals.dirty = true
	if not soon then
		soon = true
		C_Timer.After(0.1, function()
			soon = false
			Render()
		end)
	end
end

API.Listen("SettingChanged", function(section)
	if section == S or section == "positions" then
		Apply()
	end
end)
API.Listen("LootTrackerChanged", RenderSoon)
API.Listen("LootTrackerScan", RenderSoon)
API.Listen("LootTrackerValues", RenderSoon)
API.Listen("StandDown", function()
	if frame then
		frame:Hide()
	end
end)
