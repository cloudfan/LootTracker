local addonName, ns = ...

-- Loot Tracker's core: the few things its tracking and view need, written
-- for this addon alone (no library, no other addon): settings, events and
-- messages, printing, secret-value guards, a draggable frame, a bordered
-- panel, the game's fonts and bar textures, colors, a scroll bar and a box
-- to copy text from. ns.API holds them, under the names the code uses.

local API = {}
ns.API = API
API.name = "Loot Tracker"
API.BRONZE = { 0.8, 0.5, 0.2, 1 }

-- Settings ---------------------------------------------------------------------------
-- By section; only changed values are kept (LootTrackerSettings, account-wide).

local defaults = {}
local db
local listeners = {}

local function Copy(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in pairs(value) do
		copy[k] = Copy(v)
	end
	return copy
end

function API.RegisterDefaults(section, values)
	defaults[section] = defaults[section] or {}
	for k, v in pairs(values) do
		defaults[section][k] = v
	end
end

-- Shared looks a setting can name as "global".
API.RegisterDefaults("global", { barTexture = "Blizzard", background = "Solid", font = "friz" })
API.RegisterDefaults("positions", {})

function API.GetDefault(section, key)
	return defaults[section] and defaults[section][key]
end

function API.Get(section, key)
	local values = db and db[section]
	local value = values and values[key]
	if value == nil then
		value = API.GetDefault(section, key)
	end
	return value
end

function API.Listen(message, fn)
	listeners[message] = listeners[message] or {}
	table.insert(listeners[message], fn)
end

function API.Fire(message, ...)
	for _, fn in ipairs(listeners[message] or {}) do
		fn(...)
	end
end

function API.Set(section, key, value)
	if not db then
		return
	end
	db[section] = db[section] or {}
	db[section][key] = Copy(value)
	API.Fire("SettingChanged", section, key, value)
end

function API.ClearSection(section)
	if db then
		db[section] = nil
		API.Fire("SettingChanged", section)
	end
end

-- Events -----------------------------------------------------------------------------

local events = CreateFrame("Frame")
local handlers = {}

-- With Pillars UI's or CRPGui's own Loot Tracker module on, this addon
-- stands down: both would track every loot and show a frame.
local function PillarsModuleOn()
	if ns.standingDown then
		return true
	end
	local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
	local other = loaded and (loaded("PillarsUI_LootTracker") and "Pillars UI" or loaded("CRPGui_LootTracker") and "CRPGui")
	if other then
		ns.standingDown = true
		API.Fire("StandDown")
		API.Print(other .. "'s Loot Tracker module is on, so this Loot Tracker stays off. Turn one of the two off.")
		return true
	end
	return false
end

function API.On(event, fn)
	if not handlers[event] then
		handlers[event] = {}
		-- An event this client does not have is skipped (registering it is
		-- an error that would stop the rest of the file).
		pcall(events.RegisterEvent, events, event)
	end
	table.insert(handlers[event], fn)
end
API.OnPlayer = API.On

local ready = {}
function API.OnReady(fn)
	if db then
		fn()
	else
		ready[#ready + 1] = fn
	end
end

events:SetScript("OnEvent", function(_, event, ...)
	if event == "ADDON_LOADED" and (...) == addonName then
		LootTrackerSettings = type(LootTrackerSettings) == "table" and LootTrackerSettings or {}
		db = LootTrackerSettings
	end
	if event ~= "ADDON_LOADED" and PillarsModuleOn() then
		return
	end
	-- One handler's error is reported and the rest still run.
	for _, fn in ipairs(handlers[event] or {}) do
		local ok, err = pcall(fn, event, ...)
		if not ok then
			geterrorhandler()(err)
		end
	end
	if event == "ADDON_LOADED" and (...) == addonName then
		local list = ready
		ready = {}
		for _, fn in ipairs(list) do
			fn()
		end
	end
end)
events:RegisterEvent("ADDON_LOADED")

function API.Print(...)
	local parts = {}
	for i = 1, select("#", ...) do
		parts[#parts + 1] = tostring((select(i, ...)))
	end
	DEFAULT_CHAT_FRAME:AddMessage("|cffcc8033Loot Tracker:|r " .. table.concat(parts, " "))
end

function API.IsSecret(value)
	return issecretvalue ~= nil and issecretvalue(value) or false
end

function API.Plain(value, fallback)
	if API.IsSecret(value) then
		return fallback
	end
	return value
end

-- What other code might ask of Pillars UI, answered for an addon on its own.
function API.IsModuleLoaded()
	return false
end
function API.RegisterAnchor() end
function API.RegisterBoxPanel() end
local probes = {}
function API.RegisterProbe(fn)
	probes[#probes + 1] = fn
end
function API.ProbeLines()
	local out = {}
	for _, fn in ipairs(probes) do
		local ok, label, text = pcall(fn)
		if ok and label then
			out[#out + 1] = label .. ": " .. tostring(text)
		end
	end
	return out
end

-- The controller (Gamepad UI) -----------------------------------------------------------
-- WoW Forever's Gamepad UI walks frames with the controller and hands menus
-- and panels its focus. Addon code there taints it, and the game then blocks
-- its actions ("tried to call the protected function") and offers to disable
-- the addon. So, as FlareUI does: our frames are kept off the controller's
-- navigation (through Blizzard's own call), our menus are plain lists of our
-- own instead of Blizzard's, and Blizzard's panels are not opened from here.

-- Switching the Gamepad UI reloads the interface, so the answer holds.
function API.IsGamepadUI()
	return C_InputInterfaceStyle ~= nil and C_InputInterfaceStyle.GetCurrentStyle ~= nil
		and Enum and Enum.InputDeviceInterfaceType ~= nil
		and C_InputInterfaceStyle.GetCurrentStyle() == Enum.InputDeviceInterfaceType.Gamepad
		or false
end

-- Keeps the controller's navigation off a frame and its children, through
-- Blizzard's call (it sets the frame's field securely; written from here it
-- would taint every walk over the frame). Refused in a fight, and Blizzard's
-- controller code can load after ours: frames not yet marked are tried again
-- after a fight, as other addons load and on entering the world.
do
	local pending = {}
	local retry

	local function MarkAll()
		local mark = _G.SmartNavigation_MarkFrameIgnored
		if not mark or InCombatLockdown() then
			return
		end
		for frame in pairs(pending) do
			if pcall(mark, frame) then
				pending[frame] = nil
			end
		end
		if not next(pending) and retry then
			retry:UnregisterAllEvents()
		end
	end

	function API.IgnorePadNav(frame)
		if not frame then
			return
		end
		pending[frame] = true
		MarkAll()
		if next(pending) then
			if not retry then
				retry = CreateFrame("Frame")
				retry:SetScript("OnEvent", MarkAll)
			end
			for _, event in ipairs({ "PLAYER_REGEN_ENABLED", "ADDON_LOADED", "PLAYER_ENTERING_WORLD" }) do
				pcall(retry.RegisterEvent, retry, event)
			end
		end
	end
end

-- A menu: build(owner, root) adds its entries as MenuUtil's do (root:CreateTitle,
-- CreateButton (a submenu when entries are added to what it returns),
-- CreateCheckbox and CreateRadio (label, isSelected, setSelected),
-- CreateDivider). Blizzard's menu with a mouse and keyboard; in the Gamepad
-- UI, or without MenuUtil, our own list drawn as Blizzard's (below).

local function Node(kind, label, a, b)
	local node = { kind = kind, label = label, a = a, b = b, children = {} }
	function node:Add(child)
		self.children[#self.children + 1] = child
		return child
	end
	function node:CreateTitle(text)
		return self:Add(Node("title", text))
	end
	function node:CreateButton(text, onClick)
		return self:Add(Node("button", text, onClick))
	end
	function node:CreateCheckbox(text, isSelected, setSelected)
		return self:Add(Node("check", text, isSelected, setSelected))
	end
	function node:CreateRadio(text, isSelected, setSelected)
		return self:Add(Node("radio", text, isSelected, setSelected))
	end
	function node:CreateDivider()
		return self:Add(Node("divider"))
	end
	return node
end

-- Our list for the Gamepad UI, drawn as Blizzard's menu is: its menu art,
-- its checkbox and radio ticks, submenus flying out beside their row. Only
-- art: nothing of Blizzard's menu code runs, so the controller is not handed
-- anything. Each atlas is checked first; without it, a plainer stand-in.
local function HasAtlas(name)
	return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) and true or false
end

local function SetArt(texture, atlases, file)
	for _, name in ipairs(atlases) do
		if HasAtlas(name) and pcall(texture.SetAtlas, texture, name) then -- RETEST
			return true
		end
	end
	if file then
		texture:SetTexture(file)
	end
	return false
end

local MENU_ROW, MENU_PAD, MENU_TICK = 20, 10, 16
local lists = {}          -- by level: 1 the menu, 2 a submenu flying out of it, ...
local menuOwner
local CloseMenus

local function MenuBackground(list)
	-- Blizzard's dropdown menu background (a sliced atlas, reaching past the
	-- frame for its shadow); else a tooltip-style backdrop.
	local back = list:CreateTexture(nil, "BACKGROUND")
	if HasAtlas("common-dropdown-bg") and back.SetTextureSliceMargins and pcall(back.SetAtlas, back, "common-dropdown-bg") then -- RETEST
		pcall(back.SetTextureSliceMargins, back, 50, 50, 50, 50)
		if Enum and Enum.UITextureSliceMode then
			pcall(back.SetTextureSliceMode, back, Enum.UITextureSliceMode.Stretched)
		end
		back:SetPoint("TOPLEFT", -11, 11)
		back:SetPoint("BOTTOMRIGHT", 11, -11)
		return
	end
	back:Hide()
	if list.SetBackdrop then
		list:SetBackdrop({
			bgFile = "Interface\\Buttons\\WHITE8X8",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 12,
			insets = { left = 3, right = 3, top = 3, bottom = 3 },
		})
		list:SetBackdropColor(0.06, 0.06, 0.07, 0.97)
		list:SetBackdropBorderColor(0.55, 0.55, 0.55, 1)
	end
end

local function MenuRow(list)
	local row = CreateFrame("Button", nil, list)
	row:SetHeight(MENU_ROW)
	row.hover = row:CreateTexture(nil, "BACKGROUND")
	row.hover:SetAllPoints()
	row.hover:SetColorTexture(1, 1, 1, 0.1)
	row.hover:Hide()
	row.box = row:CreateTexture(nil, "ARTWORK")
	row.box:SetSize(MENU_TICK, MENU_TICK)
	row.box:SetPoint("LEFT", 0, 0)
	row.tick = row:CreateTexture(nil, "OVERLAY")
	row.tick:SetSize(MENU_TICK, MENU_TICK)
	row.tick:SetPoint("CENTER", row.box)
	row.text = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	row.text:SetJustifyH("LEFT")
	row.text:SetWordWrap(false)
	row.arrow = row:CreateTexture(nil, "ARTWORK")
	row.arrow:SetSize(12, 12)
	row.arrow:SetPoint("RIGHT", 0, 0)
	SetArt(row.arrow, { "common-dropdown-icon-next" }, [[Interface\ChatFrame\ChatFrameExpandArrow]])
	row.line = row:CreateTexture(nil, "ARTWORK")
	row.line:SetPoint("LEFT", 0, 0)
	row.line:SetPoint("RIGHT", 0, 0)
	if not SetArt(row.line, { "common-dropdown-divider" }) then
		row.line:SetTexture([[Interface\Common\UI-TooltipDivider-Transparent]])
	end
	row.line:SetHeight(8)
	return row
end

local function MenuList(level)
	local list = lists[level]
	if list then
		return list
	end
	list = CreateFrame("Frame", "LootTrackerMenuList" .. level, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	list:SetFrameStrata("FULLSCREEN_DIALOG")
	list:SetFrameLevel(10 + level * 10)
	list:SetClampedToScreen(true)
	list:EnableMouse(true)
	list:Hide()
	list.level, list.rows = level, {}
	MenuBackground(list)
	API.IgnorePadNav(list)
	if level == 1 then
		-- A click outside every open list closes them (as Blizzard's menu does).
		list:SetScript("OnShow", function(self)
			pcall(self.RegisterEvent, self, "GLOBAL_MOUSE_DOWN")
		end)
		list:SetScript("OnHide", function(self)
			self:UnregisterAllEvents()
			for i = 2, #lists do
				lists[i]:Hide()
			end
		end)
		list:SetScript("OnEvent", function()
			for i = 1, #lists do
				if lists[i]:IsShown() and lists[i]:IsMouseOver() then
					return
				end
			end
			if menuOwner and menuOwner.IsMouseOver and menuOwner:IsMouseOver() then
				return
			end
			CloseMenus()
		end)
	end
	lists[level] = list
	return list
end

CloseMenus = function()
	for i = #lists, 1, -1 do
		lists[i]:Hide()
	end
	menuOwner = nil
end

local ShowList

-- A row's tick: Blizzard's menu square (checkbox) or circle (radio).
local function PaintTick(row, entry)
	local radio = entry.kind == "radio"
	SetArt(row.box, radio and { "common-dropdown-tickradial", "checkbox-minimal" } or { "common-dropdown-ticksquare", "checkbox-minimal" },
		[[Interface\Buttons\UI-CheckBox-Up]])
	SetArt(row.tick, radio and { "common-dropdown-icon-radialtick-yellow", "checkmark-minimal" } or { "common-dropdown-icon-checkmark-yellow", "checkmark-minimal" },
		[[Interface\Buttons\UI-CheckBox-Check]])
	row.tick:SetShown(entry.a and entry.a() and true or false)
end

ShowList = function(level, node, anchor)
	for i = #lists, level + 1, -1 do
		lists[i]:Hide()
	end
	local list = MenuList(level)
	list.node = node
	local entries = node.children
	local width, y = 120, MENU_PAD
	for i, entry in ipairs(entries) do
		local row = list.rows[i] or MenuRow(list)
		list.rows[i] = row
		local kind = entry.kind
		local submenu = kind == "button" and #entry.children > 0
		local clickable = kind == "button" or kind == "check" or kind == "radio"
		local ticked = kind == "check" or kind == "radio"
		local height = kind == "divider" and 10 or MENU_ROW
		row:SetHeight(height)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", MENU_PAD, -y)
		row:SetPoint("RIGHT", list, "RIGHT", -MENU_PAD, 0)
		row.line:SetShown(kind == "divider")
		row.text:SetShown(kind ~= "divider")
		row.box:SetShown(ticked)
		row.tick:SetShown(false)
		row.arrow:SetShown(submenu)
		row.text:ClearAllPoints()
		row.text:SetPoint("LEFT", ticked and (MENU_TICK + 4) or 0, 0)
		row.text:SetPoint("RIGHT", submenu and -16 or 0, 0)
		row.text:SetText(entry.label or "")
		if kind == "title" then
			row.text:SetFontObject("GameFontNormalSmall")
		else
			row.text:SetFontObject("GameFontHighlight")
		end
		if ticked then
			PaintTick(row, entry)
		end
		row:EnableMouse(clickable)
		row:SetScript("OnEnter", clickable and function(self)
			self.hover:Show()
			if submenu then
				ShowList(level + 1, entry, self)
			else
				for j = #lists, level + 1, -1 do
					lists[j]:Hide()
				end
			end
		end or nil)
		row:SetScript("OnLeave", function(self)
			self.hover:Hide()
		end)
		row:SetScript("OnClick", clickable and function(self)
			if submenu then
				-- (a tap, with no hover first: open it)
				ShowList(level + 1, entry, self)
			elseif kind == "button" then
				CloseMenus()
				if entry.a then
					entry.a()
				end
			elseif kind == "check" then
				-- A checkbox keeps the menu open, as Blizzard's does.
				if entry.b then
					entry.b()
				end
				PaintTick(self, entry)
			else
				CloseMenus()
				if entry.b then
					entry.b()
				end
			end
		end or nil)
		row:Show()
		width = math.max(width, row.text:GetStringWidth() + (ticked and MENU_TICK + 4 or 0) + (submenu and 20 or 0) + 2 * MENU_PAD + 8)
		y = y + height
	end
	for i = #entries + 1, #list.rows do
		list.rows[i]:Hide()
	end
	list:SetSize(width, y + MENU_PAD)
	list:ClearAllPoints()
	if level > 1 and anchor then
		list:SetPoint("TOPLEFT", anchor, "TOPRIGHT", MENU_PAD + 2, MENU_PAD)
	elseif anchor and anchor.GetCenter and anchor:GetCenter() then
		list:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
	else
		list:SetPoint("CENTER")
	end
	list:Show()
end

local function PlainMenu(owner, root)
	-- The same owner again closes it, as Blizzard's menu does.
	if lists[1] and lists[1]:IsShown() then
		local same = menuOwner == owner
		CloseMenus()
		if same then
			return
		end
	end
	menuOwner = owner
	ShowList(1, root, owner)
end

function API.Menu(owner, build)
	if MenuUtil and MenuUtil.CreateContextMenu and not API.IsGamepadUI() then
		MenuUtil.CreateContextMenu(owner, function(menuOwner, root) -- RETEST
			build(menuOwner, root)
		end)
		return
	end
	local root = Node("root")
	build(owner, root)
	PlainMenu(owner, root)
end

-- Colors -----------------------------------------------------------------------------
-- Color settings are { preset = "<key>" } or { preset = "custom", r, g, b, a }.

local PRESETS = {
	bronze = API.BRONZE, gold = { 1, 0.82, 0, 1 }, silver = { 0.75, 0.75, 0.8, 1 },
	white = { 1, 1, 1, 1 }, black = { 0, 0, 0, 1 }, red = { 0.8, 0.1, 0.1, 1 },
	green = { 0.2, 0.8, 0.2, 1 }, blue = { 0.2, 0.4, 1, 1 }, purple = { 0.6, 0.3, 0.9, 1 },
}

function API.ResolveColor(setting)
	if type(setting) ~= "table" then
		return 1, 1, 1, 1
	end
	if setting.preset == "custom" or setting.preset == nil then
		return setting.r or 1, setting.g or 1, setting.b or 1, setting.a or 1
	end
	if setting.preset == "class" then
		local _, class = UnitClass("player")
		local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
		if c then
			return c.r, c.g, c.b, 1
		end
	end
	local color = PRESETS[setting.preset]
	if color then
		return unpack(color)
	end
	return 1, 1, 1, 1
end

-- Media: the game's own fonts, bar textures and backgrounds ------------------------

API.MEDIA = { FONT = "font", STATUSBAR = "statusbar", BACKGROUND = "background" }

local MEDIA = {
	font = {
		{ "Friz Quadrata", "Fonts\\FRIZQT__.TTF" },
		{ "Arial Narrow", "Fonts\\ARIALN.TTF" },
		{ "Morpheus", "Fonts\\MORPHEUS.TTF" },
		{ "Skurri", "Fonts\\SKURRI.TTF" },
	},
	statusbar = {
		{ "Blizzard", "Interface\\TargetingFrame\\UI-StatusBar" },
		{ "Flat", "Interface\\Buttons\\WHITE8X8" },
		{ "Raid", "Interface\\RaidFrame\\Raid-Bar-Hp-Fill" },
		{ "Character Skills", "Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar" },
	},
	background = {
		{ "Solid", "Interface\\Buttons\\WHITE8X8" },
		{ "Dialog", "Interface\\DialogFrame\\UI-DialogBox-Background" },
		{ "Dialog Dark", "Interface\\DialogFrame\\UI-DialogBox-Background-Dark" },
		{ "Tooltip", "Interface\\Tooltips\\UI-Tooltip-Background" },
	},
}

-- LibSharedMedia-3.0 (bundled in Libs, and shared with every other addon that
-- has it): the game's own media above are registered into it, so their names
-- always work, and fonts, bar textures and backgrounds other addons register
-- (SharedMedia packs, UI suites) show up in the lists too.
local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
API.LSM = LSM
if LSM then
	-- Only what SharedMedia lacks: it already knows most of the game's own
	-- (under its own names); ours still resolve by name (Fetch, below).
	for kind, entries in pairs(MEDIA) do
		local known = {}
		for _, path in pairs(LSM:HashTable(kind) or {}) do
			known[tostring(path):lower()] = true
		end
		for _, entry in ipairs(entries) do
			if not known[entry[2]:lower()] then
				LSM:Register(kind, entry[1], entry[2])
			end
		end
	end
	-- A list that grows while the game runs (other addons registering late).
	LSM.RegisterCallback(API, "LibSharedMedia_Registered", function(_, kind)
		API.Fire("MediaRegistered", kind)
	end)
end

function API.MediaList(kind)
	if LSM and LSM.List then
		local names = {}
		for _, name in ipairs(LSM:List(kind)) do
			names[#names + 1] = name
		end
		return names
	end
	local names = {}
	for _, entry in ipairs(MEDIA[kind] or {}) do
		names[#names + 1] = entry[1]
	end
	return names
end

function API.Fetch(kind, name)
	if LSM and name and LSM:IsValid(kind, name) then
		return LSM:Fetch(kind, name)
	end
	for _, entry in ipairs(MEDIA[kind] or {}) do
		if entry[1] == name then
			return entry[2]
		end
	end
	local first = MEDIA[kind] and MEDIA[kind][1]
	return first and first[2]
end

-- options: font (a name, nil: Friz Quadrata), size, shadow ("none", "soft",
-- "outline", "thick"; nil: soft), color (a color setting, false: leave it).
function API.ApplyFont(fontString, options)
	local file = API.Fetch("font", options.font or "Friz Quadrata")
	local shadow = options.shadow or "soft"
	local flags = shadow == "outline" and "OUTLINE" or shadow == "thick" and "THICKOUTLINE" or ""
	if not fontString:SetFont(file, options.size or 12, flags) then
		fontString:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", options.size or 12, flags)
	end
	if shadow == "soft" then
		fontString:SetShadowColor(0, 0, 0, 1)
		fontString:SetShadowOffset(1, -1)
	else
		fontString:SetShadowOffset(0, 0)
	end
	if options.color then
		fontString:SetTextColor(API.ResolveColor(options.color))
	end
end

-- A bordered panel ---------------------------------------------------------------------
-- A tooltip-style border over a background, behind the frame's content.

function API.InsetBorderReach()
	return 4
end

function API.CreateInsetBorder(parent)
	local border = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	border:SetPoint("TOPLEFT", -4, 4)
	border:SetPoint("BOTTOMRIGHT", 4, -4)
	border:SetFrameLevel(math.max(0, parent:GetFrameLevel() - 1))
	local edgeShown = true
	local bgFile, bgAlpha = API.Fetch("background", "Solid"), 0.8
	local function Dress()
		if not border.SetBackdrop then
			return
		end
		border:SetBackdrop({
			bgFile = bgFile,
			edgeFile = edgeShown and "Interface\\Tooltips\\UI-Tooltip-Border" or nil,
			tile = true, tileSize = 16, edgeSize = 14,
			insets = { left = 3, right = 3, top = 3, bottom = 3 },
		})
		local solid = bgFile == API.Fetch("background", "Solid")
		border:SetBackdropColor(solid and 0 or 1, solid and 0 or 1, solid and 0 or 1, bgAlpha)
		border:SetBackdropBorderColor(API.BRONZE[1], API.BRONZE[2], API.BRONZE[3], 1)
	end
	-- Shown: the border line (the background stays).
	function border:SetShown(shown)
		edgeShown = shown and true or false
		Dress()
	end
	function border:SetBackground(key, alpha)
		if key == "global" then
			key = API.Get("global", "background")
		end
		bgFile = API.Fetch("background", key)
		bgAlpha = alpha or 1
		Dress()
	end
	Dress()
	return border
end

-- Moving the frame: while unlocked (/lt unlock), a handle over it drags it;
-- its place is kept in the positions section.

local movers = {}

function API.RegisterMover(frame, key, label, default, active)
	local mover = CreateFrame("Frame", nil, UIParent)
	mover:SetFrameStrata("DIALOG")
	mover:SetAllPoints(frame)
	mover:EnableMouse(true)
	mover:RegisterForDrag("LeftButton")
	mover:Hide()
	local fill = mover:CreateTexture(nil, "BACKGROUND")
	fill:SetAllPoints()
	fill:SetColorTexture(API.BRONZE[1], API.BRONZE[2], API.BRONZE[3], 0.25)
	local text = mover:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	text:SetPoint("CENTER")
	text:SetText(label .. "\n|cffaaaaaadrag, then /lt lock|r")
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	mover:SetScript("OnDragStart", function()
		frame:StartMoving()
	end)
	mover:SetScript("OnDragStop", function()
		frame:StopMovingOrSizing()
		local point, _, relativePoint, x, y = frame:GetPoint(1)
		API.Set("positions", key, { point, relativePoint, math.floor((x or 0) + 0.5), math.floor((y or 0) + 0.5) })
	end)
	mover.frame, mover.key, mover.default, mover.active = frame, key, default, active
	movers[#movers + 1] = mover
	return mover
end

function API.RefreshMover(mover)
	if not mover then
		return
	end
	local saved = API.Get("positions", mover.key)
	local frame = mover.frame
	frame:ClearAllPoints()
	if type(saved) == "table" then
		frame:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
	else
		local d = mover.default
		frame:SetPoint(d[1], d[2] or UIParent, d[3], d[4], d[5])
	end
	local unlocked = not API.Get("loot", "locked")
	mover:SetShown(unlocked and (not mover.active or mover.active()) and frame:IsShown() or false)
end

API.RegisterDefaults("loot", { locked = true })

function API.SetUnlocked(unlocked)
	API.Set("loot", "locked", not unlocked)
	API.Fire("MoversShown", unlocked)
	for _, mover in ipairs(movers) do
		API.RefreshMover(mover)
	end
end

function API.ResetPositions()
	if db then
		db.positions = nil
	end
	for _, mover in ipairs(movers) do
		API.RefreshMover(mover)
	end
end

-- The scroll bar (the thumb's length is the view's share of the content) ---------

local function NewScrollBar(parent, scroll, width, step, onScroll)
	local bar = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	bar:SetWidth(width)
	bar:SetBackdrop({ bgFile = [[Interface\Buttons\WHITE8X8]] })
	bar:SetBackdropColor(0, 0, 0, 0.4)
	bar:EnableMouse(true)
	local thumb = CreateFrame("Button", nil, bar)
	thumb:SetWidth(width)
	thumb:SetHeight(16)
	local fill = thumb:CreateTexture(nil, "OVERLAY")
	fill:SetAllPoints()
	fill:SetColorTexture(API.BRONZE[1], API.BRONZE[2], API.BRONZE[3], 0.9)
	bar.thumb = thumb
	bar.value, bar.range = 0, 0

	-- How far the thumb can travel, and where it sits for the value.
	local function Travel()
		return math.max(1, bar:GetHeight() - thumb:GetHeight())
	end
	local function Place()
		local offset = bar.range > 0 and (bar.value / bar.range) * Travel() or 0
		thumb:ClearAllPoints()
		thumb:SetPoint("TOP", bar, "TOP", 0, -offset)
	end

	function bar:SetValue(value)
		self.value = math.max(0, math.min(self.range, value or 0))
		scroll:SetVerticalScroll(self.value)
		Place()
		if onScroll then
			onScroll(self.value)
		end
	end
	function bar:GetValue()
		return self.value
	end
	function bar:GetMinMaxValues()
		return 0, self.range
	end

	-- The cursor's height in the bar's own scale.
	local function CursorY()
		local _, y = GetCursorPosition()
		return y / bar:GetEffectiveScale()
	end
	thumb:SetScript("OnMouseDown", function(self, button)
		if button ~= "LeftButton" then
			return
		end
		local startY, startValue = CursorY(), bar.value
		self:SetScript("OnUpdate", function()
			local moved = startY - CursorY() -- down is positive
			bar:SetValue(startValue + moved * bar.range / Travel())
		end)
	end)
	thumb:SetScript("OnMouseUp", function(self)
		self:SetScript("OnUpdate", nil)
	end)
	thumb:SetScript("OnHide", function(self)
		self:SetScript("OnUpdate", nil)
	end)
	bar:SetScript("OnMouseDown", function(self, button)
		local top = self:GetTop()
		if button ~= "LeftButton" or not top then
			return
		end
		local offset = top - CursorY() - thumb:GetHeight() / 2
		self:SetValue(offset / Travel() * self.range)
	end)

	local function Wheel(_, delta)
		bar:SetValue(bar.value - delta * step)
	end
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", Wheel)
	bar:EnableMouseWheel(true)
	bar:SetScript("OnMouseWheel", Wheel)

	function bar:Update(contentHeight)
		self.content = contentHeight
		local view = scroll:GetHeight()
		self.range = math.max(0, (contentHeight or 0) - view)
		self:SetShown(self.range > 0)
		local track = self:GetHeight()
		if track and track > 0 then
			thumb:SetHeight(math.max(16, math.min(track, track * view / math.max(view + self.range, 1))))
		end
		self:SetValue(self.value)
	end
	-- Sizes are only known once the window is laid out: measure again then.
	bar:SetScript("OnSizeChanged", function(self)
		self:Update(self.content)
	end)
	return bar
end
-- For modules: the same scroll bar (bar:Update(contentHeight) after each
-- layout, bar:SetValue(offset)); it takes the scroll frame's mouse wheel.
API.NewScrollBar = NewScrollBar

-- A box to copy text from: Ctrl+A, Ctrl+C. Read only. -----------------------------

local copyBox

function API.ShowCopyBox(title, text)
	if not copyBox then
		copyBox = CreateFrame("Frame", "LootTrackerCopyBox", UIParent)
		copyBox:SetSize(620, 380)
		copyBox:SetPoint("CENTER")
		copyBox:SetFrameStrata("DIALOG")
		copyBox:SetToplevel(true)
		copyBox:EnableMouse(true)
		copyBox:SetMovable(true)
		copyBox:RegisterForDrag("LeftButton")
		copyBox:SetScript("OnDragStart", copyBox.StartMoving)
		copyBox:SetScript("OnDragStop", copyBox.StopMovingOrSizing)
		copyBox:SetClampedToScreen(true)
		copyBox.border = API.CreateInsetBorder(copyBox)
		copyBox.border:SetBackground("Solid", 0.92)
		copyBox.title = copyBox:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		copyBox.title:SetPoint("TOPLEFT", 10, -8)
		copyBox.hint = copyBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		copyBox.hint:SetPoint("TOPRIGHT", -10, -12)
		copyBox.hint:SetText("Ctrl+A, Ctrl+C to copy")
		local scroll = CreateFrame("ScrollFrame", nil, copyBox)
		scroll:SetPoint("TOPLEFT", 10, -32)
		scroll:SetPoint("BOTTOMRIGHT", -26, 40)
		local edit = CreateFrame("EditBox", nil, scroll)
		edit:SetMultiLine(true)
		edit:SetAutoFocus(false)
		edit:SetFontObject("ChatFontNormal")
		edit:SetWidth(584)
		edit:SetScript("OnEscapePressed", function()
			copyBox:Hide()
		end)
		edit:SetScript("OnTextChanged", function(self, userInput)
			if userInput then
				self:SetText(copyBox.text or "")
				self:HighlightText()
			end
		end)
		scroll:SetScrollChild(edit)
		local bar = NewScrollBar(copyBox, scroll, 10, 40)
		bar:SetPoint("TOPRIGHT", -10, -32)
		bar:SetPoint("BOTTOMRIGHT", -10, 40)
		copyBox.bar = bar
		edit:SetScript("OnSizeChanged", function(self)
			bar:Update(self:GetHeight())
		end)
		scroll:SetScript("OnSizeChanged", function(self)
			edit:SetWidth(math.max(1, self:GetWidth()))
			bar:Update(edit:GetHeight())
		end)
		copyBox.edit = edit
		local close = CreateFrame("Button", nil, copyBox, "UIPanelButtonTemplate")
		close:SetSize(100, 24)
		close:SetPoint("BOTTOMRIGHT", -10, 10)
		close:SetText(CLOSE or "Close")
		close:SetScript("OnClick", function()
			copyBox:Hide()
		end)
		-- (Escape closes it: Blizzard's list of such frames. Not in the Gamepad
		-- UI, where an addon's entry there taints the controller's closing.)
		if not API.IsGamepadUI() then
			tinsert(UISpecialFrames, "LootTrackerCopyBox")
		end
		API.IgnorePadNav(copyBox)
	end
	text = tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	copyBox.text = text
	copyBox.title:SetText(title or API.name)
	copyBox:Show()
	copyBox.edit:SetText(text)
	copyBox.edit:SetFocus()
	copyBox.edit:HighlightText()
	copyBox.bar:SetValue(0)
	copyBox.bar:Update(copyBox.edit:GetHeight())
	C_Timer.After(0, function()
		copyBox.bar:Update(copyBox.edit:GetHeight())
		copyBox.bar:SetValue(0)
	end)
end
