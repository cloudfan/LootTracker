local addonName, ns = ...
local API = ns.API

-- Loot Tracker's settings, in Blizzard's Options > AddOns (a canvas panel:
-- Settings.RegisterCanvasLayoutCategory, or the older Interface Options). /lt
-- opens it.
--
-- Laid out as Blizzard's own settings: a row per setting, its label on the
-- left and its control in the row's right half, the row lit while pointed at
-- (its tooltip then), sections under a title and a thin line. The controls
-- are Blizzard's settings controls where the client has them, as FlareUI
-- uses them on WoW Forever: the dropdown (WowStyle1DropdownTemplate), the
-- slider with its steppers (MinimalSliderWithSteppersTemplate) and the
-- checkbox's art (checkbox-minimal, checkmark-minimal); without them,
-- plainer controls of our own.
--
-- In the controller's Gamepad UI a Blizzard dropdown would open Blizzard's
-- menu from our code, which the game then blocks (see API.Menu): a catcher
-- over each dropdown opens our own list instead, as FlareUI's PadNav does.

local S = "lootTracker"

local function Get(key)
	return API.Get(S, key)
end
local function Set(key, value)
	API.Set(S, key, value)
end

local function Items(list)
	return function()
		return list
	end
end

local function MediaItems(kind, defaultLabel)
	return function()
		local items = { { value = "global", label = defaultLabel } }
		for _, name in ipairs(API.MediaList(kind)) do
			items[#items + 1] = { value = name, label = name }
		end
		return items
	end
end

local function HasAtlas(name)
	return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) and true or false
end

-- The panel, a scroll frame in it --------------------------------------------------

local panel = CreateFrame("Frame", "LootTrackerSettingsPanel")
panel.name = "Loot Tracker"
panel:Hide()

local scroll = CreateFrame("ScrollFrame", nil, panel)
scroll:SetPoint("TOPLEFT", 8, -8)
scroll:SetPoint("BOTTOMRIGHT", -26, 8)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(600, 1)
scroll:SetScrollChild(content)
local bar = API.NewScrollBar(panel, scroll, 10, 40)
bar:SetPoint("TOPRIGHT", -8, -8)
bar:SetPoint("BOTTOMRIGHT", -8, 8)

local refreshers = {}
local y = 0

-- Rows: the label from LABEL_X, the control from the row's middle.
local LABEL_X, ROW_H, CONTROL_W = 24, 30, 220
local WHITE, GRAY = { 1, 1, 1 }, { 0.5, 0.5, 0.5 }

local function Tooltip(owner, title, text)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(title, 1, 0.82, 0)
	if text then
		GameTooltip:AddLine(text, 1, 1, 1, true)
	end
	GameTooltip:Show()
end

-- A row: its label, its light while pointed at, its tooltip.
local function Row(label, tooltip)
	local row = CreateFrame("Frame", nil, content)
	row:SetPoint("TOPLEFT", 0, -y)
	row:SetPoint("RIGHT", content, "RIGHT", 0, 0)
	row:SetHeight(ROW_H)
	row:EnableMouse(true)
	row.light = row:CreateTexture(nil, "BACKGROUND")
	row.light:SetPoint("TOPLEFT", LABEL_X - 8, 0)
	row.light:SetPoint("BOTTOMRIGHT", -8, 0)
	row.light:SetColorTexture(1, 1, 1, 0.05)
	row.light:Hide()
	row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	row.label:SetPoint("LEFT", LABEL_X, 0)
	row.label:SetPoint("RIGHT", row, "CENTER", -12, 0)
	row.label:SetJustifyH("LEFT")
	row.label:SetWordWrap(false)
	row.label:SetText(label)
	row.title, row.tip = label, tooltip
	row:SetScript("OnEnter", function(self)
		self.light:Show()
		if self.tip then
			Tooltip(self, self.title, self.tip)
		end
	end)
	row:SetScript("OnLeave", function(self)
		self.light:Hide()
		GameTooltip:Hide()
	end)
	y = y + ROW_H
	return row
end

-- A control lights its row and shows its tooltip too.
local function Forward(control, row)
	control:HookScript("OnEnter", function()
		row:GetScript("OnEnter")(row)
	end)
	control:HookScript("OnLeave", function()
		row:GetScript("OnLeave")(row)
	end)
end

-- disabled(): the row grayed out and its control off while true.
local function Enable(row, control, disabled)
	if not disabled then
		return
	end
	refreshers[#refreshers + 1] = function()
		local off = disabled() and true or false
		if control.SetEnabled then
			control:SetEnabled(not off)
		end
		if control.catcher then
			control.catcher:SetShown(not off)
		end
		local c = off and GRAY or WHITE
		row.label:SetTextColor(c[1], c[2], c[3])
	end
end

-- Sections ----------------------------------------------------------------------------------

local notes = {}

local function Note(text, font, gap)
	local fs = content:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
	fs:SetPoint("TOPLEFT", LABEL_X - 8, -y)
	fs:SetJustifyH("LEFT")
	fs:SetText(text)
	notes[#notes + 1] = fs
	fs:SetWidth(560)
	y = y + fs:GetStringHeight() + (gap or 6)
	return fs
end

-- The page's title, its version beside it, what it is under them.
local function Title(text, about)
	local title = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightHuge")
	title:SetPoint("TOPLEFT", LABEL_X - 8, -(y + 6))
	title:SetText(text)
	local version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addonName, "Version")
		or GetAddOnMetadata and GetAddOnMetadata(addonName, "Version")
	if version then
		local v = content:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		v:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 8, 2)
		v:SetText("v" .. version)
	end
	y = y + 6 + title:GetStringHeight() + 8
	for _, line in ipairs(about) do
		Note(line, line == about[1] and "GameFontHighlight" or "GameFontDisableSmall", 4)
	end
	y = y + 4
end

-- A section: its title and a thin line under it.
local function Header(text)
	y = y + 18
	local fs = content:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	fs:SetPoint("TOPLEFT", LABEL_X - 8, -y)
	fs:SetText(text)
	y = y + fs:GetStringHeight() + 6
	local line = content:CreateTexture(nil, "ARTWORK")
	line:SetPoint("TOPLEFT", LABEL_X - 8, -y)
	line:SetPoint("RIGHT", content, "RIGHT", -8, 0)
	line:SetHeight(1)
	line:SetColorTexture(1, 1, 1, 0.15)
	y = y + 6
end

-- Controls --------------------------------------------------------------------------------

-- Blizzard's settings checkbox (its art; the template's mixin wants
-- Blizzard's setting data), else the classic checkbox.
local function NewCheckbox(parent)
	if HasAtlas("checkbox-minimal") and HasAtlas("checkmark-minimal") then
		local box = CreateFrame("CheckButton", nil, parent)
		box:SetSize(30, 29)
		box:SetNormalAtlas("checkbox-minimal")
		box:SetPushedAtlas("checkbox-minimal")
		local light = box:CreateTexture(nil, "HIGHLIGHT")
		light:SetAtlas("checkbox-minimal")
		light:SetAllPoints()
		light:SetBlendMode("ADD")
		light:SetAlpha(0.35)
		local tick = box:CreateTexture(nil, "ARTWORK")
		tick:SetAtlas("checkmark-minimal", true)
		tick:SetPoint("CENTER")
		box:SetCheckedTexture(tick)
		if HasAtlas("checkmark-minimal-disabled") then
			local gray = box:CreateTexture(nil, "ARTWORK")
			gray:SetAtlas("checkmark-minimal-disabled", true)
			gray:SetPoint("CENTER")
			box:SetDisabledCheckedTexture(gray)
		end
		box:SetMotionScriptsWhileDisabled(true)
		box:SetScript("OnDisable", function(self)
			self:SetAlpha(0.45)
		end)
		box:SetScript("OnEnable", function(self)
			self:SetAlpha(1)
		end)
		return box
	end
	local box = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	box:SetSize(26, 26)
	return box
end

local function Checkbox(label, key, tooltip, disabled)
	local row = Row(label, tooltip)
	local box = NewCheckbox(row)
	box:SetPoint("LEFT", row, "CENTER", -4, 0)
	box:SetScript("OnClick", function(self)
		Set(key, self:GetChecked() and true or false)
	end)
	Forward(box, row)
	-- A click on the row's label ticks it too.
	row:SetScript("OnMouseUp", function(_, button)
		if button == "LeftButton" and box:IsEnabled() then
			box:Click()
		end
	end)
	refreshers[#refreshers + 1] = function()
		box:SetChecked(Get(key) and true or false)
	end
	Enable(row, box, disabled)
	return row
end

-- Blizzard's settings dropdown, its choices radio buttons; in the Gamepad UI
-- a catcher over it opens our own list (API.Menu). Without the template, a
-- button showing the choice, a click opening the list.
local function NewDropdown(parent, title, key, items)
	local function Build(_, root)
		for _, item in ipairs(items()) do
			root:CreateRadio(item.label, function()
				return Get(key) == item.value
			end, function()
				Set(key, item.value)
			end)
		end
	end
	local ok, dropdown = pcall(CreateFrame, "DropdownButton", nil, parent, "WowStyle1DropdownTemplate") -- RETEST
	if ok and dropdown and dropdown.SetupMenu then
		dropdown:SetWidth(CONTROL_W)
		dropdown:SetupMenu(Build)
		if API.IsGamepadUI() then
			local catcher = CreateFrame("Button", nil, dropdown)
			catcher:SetAllPoints()
			catcher:SetFrameLevel(dropdown:GetFrameLevel() + 5)
			catcher:SetScript("OnClick", function()
				API.Menu(dropdown, Build)
			end)
			dropdown.catcher = catcher
		end
		function dropdown:Refresh()
			-- (the shown choice, as Blizzard's menu updates it)
			if self.GenerateMenu then
				self:GenerateMenu()
			end
		end
		return dropdown
	end
	local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	button:SetSize(CONTROL_W, 22)
	button:SetScript("OnClick", function(self)
		API.Menu(self, Build)
	end)
	function button:Refresh()
		for _, item in ipairs(items()) do
			if item.value == Get(key) then
				self:SetText(item.label)
				return
			end
		end
		self:SetText(tostring(Get(key)))
	end
	return button
end

local function Dropdown(label, key, items, tooltip, disabled)
	local row = Row(label, tooltip)
	local dropdown = NewDropdown(row, label, key, items)
	dropdown:SetPoint("LEFT", row, "CENTER", 0, 0)
	Forward(dropdown.catcher or dropdown, row)
	refreshers[#refreshers + 1] = function()
		dropdown:Refresh()
	end
	Enable(row, dropdown, disabled)
	return row
end

-- Blizzard's settings slider with its steppers (its value beside it, ours),
-- else a plain bar with a thumb.
local function Slider(label, key, min, max, step, format, tooltip, disabled)
	local row = Row(label, tooltip)
	local holder, slider
	local ok, made = pcall(CreateFrame, "Frame", nil, row, "MinimalSliderWithSteppersTemplate") -- RETEST
	if ok and made and type(made.Slider) == "table" and made.Slider.SetMinMaxValues then
		holder, slider = made, made.Slider
		holder:SetSize(CONTROL_W - 40, 20)
		-- (the steppers dim at the ends)
		function slider:PaintFill()
			if holder.UpdateStepperStates then
				pcall(holder.UpdateStepperStates, holder)
			end
		end
	else
		slider = CreateFrame("Slider", nil, row)
		slider:SetOrientation("HORIZONTAL")
		slider:SetSize(CONTROL_W - 40, 16)
		local back = slider:CreateTexture(nil, "BACKGROUND")
		back:SetPoint("LEFT")
		back:SetPoint("RIGHT")
		back:SetHeight(6)
		back:SetColorTexture(0, 0, 0, 0.6)
		slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
		function slider:PaintFill() end
		holder = slider
	end
	holder:SetPoint("LEFT", row, "CENTER", 0, 0)
	slider:SetMinMaxValues(min, max)
	slider:SetValueStep(step)
	if slider.SetObeyStepOnDrag then
		slider:SetObeyStepOnDrag(true)
	end
	local value = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	value:SetPoint("LEFT", holder, "RIGHT", 8, 0)
	local function Show(v)
		value:SetText(format and format(v) or tostring(v))
	end
	local updating = false
	slider:SetScript("OnValueChanged", function(self, v)
		self:PaintFill()
		v = math.floor(v / step + 0.5) * step
		Show(v)
		if not updating and v ~= Get(key) then
			Set(key, v)
		end
	end)
	slider:EnableMouseWheel(true)
	slider:SetScript("OnMouseWheel", function(self, delta)
		if self:IsEnabled() then
			self:SetValue(self:GetValue() + delta * step)
		end
	end)
	Forward(slider, row)
	for _, stepper in ipairs({ holder.Back, holder.Forward }) do
		if type(stepper) == "table" and stepper.HookScript then
			Forward(stepper, row)
		end
	end
	refreshers[#refreshers + 1] = function()
		updating = true
		slider:SetValue(Get(key))
		slider:PaintFill()
		updating = false
		Show(Get(key))
	end
	Enable(row, holder, disabled)
	refreshers[#refreshers + 1] = function()
		local off = disabled and disabled()
		value:SetTextColor(off and 0.5 or 1, off and 0.5 or 1, off and 0.5 or 1)
	end
	return row
end

-- A row of buttons: { text, onClick, tooltip } each.
local function Buttons(list)
	local row = CreateFrame("Frame", nil, content)
	row:SetPoint("TOPLEFT", 0, -(y + 4))
	row:SetPoint("RIGHT", content, "RIGHT", 0, 0)
	row:SetHeight(26)
	local x = LABEL_X - 4
	for _, def in ipairs(list) do
		local button = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
		button:SetSize(170, 24)
		button:SetPoint("LEFT", x, 0)
		button:SetText(def[1])
		button:SetScript("OnClick", def[2])
		if def[3] then
			button:SetScript("OnEnter", function(self)
				Tooltip(self, def[1], def[3])
			end)
			button:SetScript("OnLeave", GameTooltip_Hide)
		end
		x = x + 178
	end
	y = y + 34
end

if StaticPopupDialogs then
	StaticPopupDialogs.LOOTTRACKER_RESET_SETTINGS = {
		text = "Put every Loot Tracker setting back to its default? What you looted stays.",
		button1 = YES or "Yes",
		button2 = NO or "No",
		OnAccept = function()
			API.ClearSection(S)
		end,
		timeout = 0,
		whileDead = true,
		hideOnEscape = true,
	}
end

-- The page ----------------------------------------------------------------------------------

local function Off(key)
	return function()
		return not Get(key)
	end
end
local function StyleIsNot(...)
	local styles = { ... }
	return function()
		for _, style in ipairs(styles) do
			if Get("style") == style then
				return false
			end
		end
		return true
	end
end

Title("Loot Tracker", {
	"Tracks what you loot and from what, with its gold and item value.",
	"Type /lt to open this page. The arrow in the window's title bar holds the settings used most.",
})

Header("Window")
Dropdown("Style", "style", Items(ns.STYLES), "How the window looks. Loot History: the game's own loot history window. Quest Tracker: titles and objectives, with no panel. RuneLite: RuneLite's loot tracker. FlareUI: FlareUI's quest tracker.")
Dropdown("Show", "scope", Items({
	{ value = "all", label = "All Time" },
	{ value = "session", label = "This Session" },
	{ value = "instance", label = "This Instance" },
}), "What the window counts: everything on this character, this login (a reload keeps it going), or the current instance run.")
Checkbox("Session Timer", "sessionTimer", "While the window shows This Session: how long the session has run and its value per hour. The title bar menu pauses it. Not in the RuneLite style.", StyleIsNot("blizzard", "quest", "flare"))
Checkbox("Lock Window", "locked", "Stops the window from being moved or resized. The lock in its title bar does the same.")
Checkbox("Creature Portraits", "portraits", "A small 3D model of each creature beside its name. Loot History style only.", StyleIsNot("blizzard"))
Dropdown("Minimize Toward", "minimizeTo", Items({
	{ value = "top", label = "Top" },
	{ value = "bottom", label = "Bottom" },
}), "Where a minimized window keeps its header: at the top of the window, or at its bottom. Quest Tracker and FlareUI styles only.", StyleIsNot("quest", "flare"))
Buttons({
	{ "Show / Hide Window", function()
		ns.ToggleWindow()
	end, "Shows or hides the window. Its close button hides it; this, or /lt show, brings it back." },
	{ "Reset Position", function()
		API.Set("positions", "lootTracker", nil)
	end, "Moves the window back to its starting place on the right of the screen." },
})

Header("Loot List")
Dropdown("Group Loot", "grouping", Items({
	{ value = "grouped", label = "By Source" },
	{ value = "individual", label = "Each Loot" },
}), "One row per source with everything it gave, or one row per loot (the last 300).")
Dropdown("Sort Sources", "entrySort", Items({
	{ value = "newest", label = "Newest First" },
	{ value = "value", label = "By Value" },
}), "The order of the sources.")
Dropdown("Sort Items", "itemSort", Items({
	{ value = "quality", label = "By Quality" },
	{ value = "newest", label = "Newest First" },
	{ value = "value", label = "By Value" },
}), "The order of each source's items.")
Dropdown("Show Items As", "view", Items({
	{ value = "list", label = "List" },
	{ value = "icons", label = "Icons" },
}), "A line per item, its name in its quality's color, or a grid of item icons with their counts.")
Checkbox("Item Icons in List", "listIcons", "Each item's icon before its name, in the list.", function()
	return Get("view") == "icons"
end)
Slider("Icon Size", "iconSize", 16, 48, 1, nil, "How large the item icons are.", function()
	return Get("view") ~= "icons"
end)
Checkbox("Stack Value on Icons", "iconValue", "Each icon's stack value in its top corner. Gray: a vendor price, where there is no auction price.", function()
	return Get("view") ~= "icons"
end)

Header("Text")
Dropdown("Font", "font", MediaItems(API.MEDIA.FONT, "Default (Friz Quadrata)"), "Any font the game has, or one that SharedMedia and other addons add.")
Dropdown("Text Shadow", "fontShadow", Items({
	{ value = "global", label = "Default (Soft)" },
	{ value = "none", label = "None" },
	{ value = "soft", label = "Soft" },
	{ value = "outline", label = "Outline" },
	{ value = "thick", label = "Thick Outline" },
}), "The edge around the window's text.")
Slider("Text Size", "fontSize", 0, 24, 1, function(value)
	return value == 0 and "Auto" or tostring(value)
end, "The size of the item lines; names, values and totals follow. Auto: each style's own sizes.")

Header("Gold and Value")
Dropdown("Item Value", "itemValue", Items({
	{ value = "auction", label = "Auction" },
	{ value = "vendor", label = "Vendor" },
	{ value = "none", label = "None" },
}), "What an item is worth: its lowest buyout in the last auction scan, what a vendor pays for it, or nothing.")
Checkbox("Vendor Price When Unlisted", "valueFallback", "Items with no auction price count at their vendor price.", function()
	return Get("itemValue") ~= "auction"
end)
Dropdown("Gold Display", "moneyFormat", Items({
	{ value = "style", label = "Style Default" },
	{ value = "coins", label = "Coin Icons" },
	{ value = "decimal", label = "G.S.C" },
}), "Style Default: each style's own, such as 12g on rows and coins on totals. Coin Icons: gold, silver and copper icons everywhere. G.S.C: 12.34.56, each part in its coin's color.")
Checkbox("Short Values on Icons", "valueShort", "Stack values on icons in their largest coin only, such as 12g.", function()
	return Get("view") ~= "icons" or not Get("iconValue") or Get("moneyFormat") ~= "style"
end)

Header("Auction House")
Dropdown("Price Source", "priceSource", function()
	return {
		{ value = "own", label = "Loot Tracker" },
		{ value = "auctionator", label = ns.AuctionatorAvailable and ns.AuctionatorAvailable() and "Auctionator" or "Auctionator (not loaded)" },
	}
end, "Where auction prices come from: Loot Tracker's own scans, or Auctionator's price database (Auctionator must be installed and enabled). With Auctionator, Loot Tracker only shows Auctionator's prices and keeps none of its own: its scanning and price learning pause until Loot Tracker is chosen again.")
local function Relaying()
	return ns.UsingAuctionator and ns.UsingAuctionator() or false
end
Checkbox("Scan Button", "auctionButton", "A Scan button on the auction house's Buy page, counting down the game's 15 minutes between scans. Not while Auctionator is the price source.", Relaying)
Checkbox("Scan When It Opens", "auctionAutoScan", "A full scan each time the auction house opens. It can freeze the game for a moment. Not while Auctionator is the price source.", Relaying)
Checkbox("Learn Prices While Browsing", "auctionBrowse", "Every item the Buy page shows, and every listing you open, updates its price. Not while Auctionator is the price source.", Relaying)
Buttons({
	{ "Scan Now", function()
		ns.Scan()
	end, "At the auction house: reads the lowest price of everything listed. The game allows one scan every 15 minutes." },
})

Header("Tooltips")
Checkbox("Auction Price on Tracked Items", "tooltipAuction", "The auction price under Sell Price, in the tooltip of an item in the window.")
Checkbox("Auction Price on All Items", "tooltipEverywhere", "The same lines in bags, links and every other item tooltip.")
Checkbox("Stack Price", "tooltipAuctionStack", "The looted stack's price as well, such as Auction Price (x4).", Off("tooltipAuction"))
Checkbox("Price Age", "tooltipScanAge", "How long ago the price was seen.", Off("tooltipAuction"))

Header("Tracking")
Checkbox("Only What You Receive", "confirmLoot", "Items count once the game says you received them, and gold once it reaches your bags, so lost rolls and other players' shares never count.")
Checkbox("Creatures", "trackCreatures", "Loot from corpses.")
Checkbox("Skinning in One Row", "mergeSkinning", "Every creature's skinning loot in one Skinning row, loot skinned before included.", Off("trackCreatures"))
Checkbox("Skinning Under the Creature", "skinningMerge", "Skinning loot goes into the creature's row instead of a row of its own. Not with Skinning in One Row.", function()
	return not Get("trackCreatures") or Get("mergeSkinning")
end)
Checkbox("Pickpocketing Under the Creature", "pickpocketMerge", "Pickpocketing loot goes into the creature's row instead of a row of its own.", Off("trackCreatures"))
Checkbox("Chests", "trackChests", "Chests and other containers in the world.")
Checkbox("Lockboxes", "trackLockboxes", "Lockboxes and other containers opened from your bags.")
Checkbox("Disenchanting", "trackDisenchant", "What disenchanting gives, in one Disenchanted row.")
Checkbox("Resource Nodes", "trackNodes", "Mining and herbalism nodes. Every gathering counts, so an ore vein gives several loots.")
Checkbox("Mining in One Row", "mergeMining", "Every mining node's loot in one Mining row, loot gathered before included.", Off("trackNodes"))
Checkbox("Herbalism in One Row", "mergeHerbs", "Every herb's loot in one Herbalism row, loot gathered before included.", Off("trackNodes"))
Checkbox("Fishing", "trackFishing", "What you fish up.")
Dropdown("Fishing Rows", "fishingGrouping", Items({
	{ value = "zone", label = "By Zone" },
	{ value = "separated", label = "By School" },
}), "One row per zone, or one per kind of fishing school.", Off("trackFishing"))

Header("Chat")
Checkbox("Condense Loot Messages", "condenseChat", "One chat line for what you loot at once, items and gold together, instead of a line for each. Lines the game hides in some instances still show one by one.")

Header("Data")
Buttons({
	{ "New Session...", function()
		StaticPopup_Show("LOOTTRACKER_NEW_SESSION")
	end, "Starts This Session over, its timer too. What you looted stays in the all-time totals. It asks first." },
	{ "Pause Timer", function()
		ns.ToggleTimer()
	end, "Pauses the session timer, or starts it again." },
})
Buttons({
	{ "Export", function()
		ns.Export()
	end, "The rows the window shows, as plain text to copy." },
	{ "Export Names", function()
		ns.ExportNames()
	end, "The creature and object names learned, as text to send in for the built-in list." },
})
Buttons({
	{ "Reset Loot...", function()
		StaticPopup_Show("LOOTTRACKER_RESET")
	end, "Forgets everything tracked on this character. It asks first." },
	{ "Reset Settings...", function()
		StaticPopup_Show("LOOTTRACKER_RESET_SETTINGS")
	end, "Puts every setting back to its default. What you looted stays. It asks first." },
})

content:SetHeight(y + 24)

local function RefreshAll()
	for _, fn in ipairs(refreshers) do
		fn()
	end
	bar:Update(content:GetHeight())
end

panel:SetScript("OnShow", RefreshAll)
scroll:SetScript("OnSizeChanged", function()
	content:SetWidth(math.max(1, scroll:GetWidth()))
	if panel:IsVisible() then
		RefreshAll()
	end
end)
API.Listen("SettingChanged", function()
	if panel:IsVisible() then
		RefreshAll()
	end
end)

-- Into Blizzard's options ----------------------------------------------------------

-- Off the controller's navigation (Gamepad UI: see API.IgnorePadNav): use the
-- touch screen or a mouse on it there.
API.IgnorePadNav(panel)

local category
if Settings and Settings.RegisterCanvasLayoutCategory then
	category = Settings.RegisterCanvasLayoutCategory(panel, "Loot Tracker")
	Settings.RegisterAddOnCategory(category)
elseif InterfaceOptions_AddCategory then
	InterfaceOptions_AddCategory(panel)
end

function ns.OpenSettings()
	-- In the controller's Gamepad UI, Blizzard's options opened from an
	-- addon's code take the controller's focus tainted (blocked actions): the
	-- player opens them with the controller instead.
	if API.IsGamepadUI() then
		API.Print("with a controller, open Options > AddOns > Loot Tracker yourself: opened from here, it would break the controller's navigation.")
		return
	end
	if category and Settings.OpenToCategory then
		Settings.OpenToCategory(category.GetID and category:GetID() or category.ID)
	elseif InterfaceOptionsFrame_OpenToCategory then
		InterfaceOptionsFrame_OpenToCategory(panel)
		InterfaceOptionsFrame_OpenToCategory(panel)
	end
end

-- Slash command ----------------------------------------------------------------------

SLASH_LOOTTRACKER1 = "/lt"
SLASH_LOOTTRACKER2 = "/loottracker"
SlashCmdList.LOOTTRACKER = function(msg)
	local command = strlower(strtrim(msg or ""))
	if command == "unlock" or command == "lock" then
		Set("locked", command == "lock")
		API.Print(command == "lock" and "locked." or "unlocked: drag the window by its title, resize it by its corner.")
	elseif command == "show" or command == "hide" or command == "toggle" then
		local collapsed = command == "hide" or (command == "toggle" and not Get("collapsed"))
		Set("collapsed", collapsed)
	elseif command:match("^style") then
		local wanted = command:match("^style%s+(%S+)")
		for _, choice in ipairs(ns.STYLES) do
			if wanted == choice.value or wanted == choice.label:lower():gsub(" ", "") then
				Set("style", choice.value)
				return
			end
		end
		API.Print("/lt style blizzard, quest, runelite or flare.")
	elseif command == "memory" or command == "mem" then
		-- What Loot Tracker holds now (garbage included, until the game's
		-- collector clears it), and its list's rebuilds since login.
		local update = C_AddOns and C_AddOns.UpdateAddOnMemoryUsage or UpdateAddOnMemoryUsage
		local get = C_AddOns and C_AddOns.GetAddOnMemoryUsage or GetAddOnMemoryUsage
		if update and get then
			update()
			API.Print(("memory %.1f MB, list rebuilt %d times since login."):format((get(addonName) or 0) / 1024, ns.rebuilds or 0))
		end
	elseif command == "new" or command == "newsession" then
		StaticPopup_Show("LOOTTRACKER_NEW_SESSION")
	elseif command == "pause" then
		ns.ToggleTimer()
	elseif command == "export" then
		ns.Export()
	elseif command == "scan" then
		ns.Scan()
	elseif command == "probe" then
		API.ShowCopyBox("Loot Tracker probe", table.concat(API.ProbeLines(), "\n"))
	else
		ns.OpenSettings()
	end
end
