local addonName, ns = ...
local API = ns.API

-- New Session and the session timer. A new session empties This Session's
-- totals and starts its clock again; the loot stays in the all-time totals
-- (its events keep the old session's mark, so This Session no longer shows
-- them). A new login still starts a session of its own (Tracking.lua's
-- UpdateScopes). The timer (setting sessionTimer) shows, while the window
-- shows This Session, how long the session has run and its value per hour;
-- it can be paused (db.timer: its session, seconds paused, when paused).

local S = "lootTracker"

local function Timer(db)
	local timer = db.timer
	if type(timer) ~= "table" or timer.session ~= db.session then
		timer = { session = db.session, paused = 0 }
		db.timer = timer
	end
	return timer
end

local strings = {} -- style -> its timer's font string

function ns.TimerString(style, fontString)
	strings[style] = fontString
end

function ns.SessionTime()
	local db = ns.db
	if not db or not db.session then
		return 0
	end
	local timer = Timer(db)
	return math.max(0, (timer.pausedAt or time()) - db.session - timer.paused)
end

function ns.TimerPaused()
	local db = ns.db
	return db and db.session and Timer(db).pausedAt ~= nil or false
end

local function Clock(seconds)
	local hours = math.floor(seconds / 3600)
	local minutes = math.floor(seconds % 3600 / 60)
	if hours > 0 then
		return ("%d:%02d:%02d"):format(hours, minutes, seconds % 60)
	end
	return ("%d:%02d"):format(minutes, seconds % 60)
end

-- The timer's text, or "" where it is not shown.
function ns.TimerText()
	if not ns.db or not API.Get(S, "sessionTimer") or API.Get(S, "scope") ~= "session" then
		return ""
	end
	local seconds = ns.SessionTime()
	local text = Clock(seconds)
	if ns.TimerPaused() then
		text = text .. " (paused)"
	end
	if seconds >= 60 and ns.Totals then
		local value = ns.Totals().value or 0
		if value > 0 then
			text = text .. "  " .. ns.ShortValue(math.floor(value * 3600 / seconds)) .. "/h"
		end
	end
	return text
end

function ns.PaintTimer()
	local fontString = ns.CurrentStyle and strings[ns.CurrentStyle()]
	if fontString and fontString:IsVisible() then
		local text = ns.TimerText()
		if fontString.ltTimer ~= text then
			fontString.ltTimer = text
			fontString:SetText(text)
		end
	end
end

function ns.NewSession()
	local db = ns.db
	if not db then
		return
	end
	db.session = math.max(time(), (db.session or 0) + 1)
	db.sessionTotals = db.sessionTotals and wipe(db.sessionTotals) or {}
	db.timer = nil
	API.Fire("LootTrackerChanged")
	ns.PaintTimer()
	API.Print("a new session has begun. Everything looted before is still in the all-time totals.")
end

function ns.ToggleTimer()
	local db = ns.db
	if not db or not db.session then
		return
	end
	local timer = Timer(db)
	if timer.pausedAt then
		timer.paused = timer.paused + math.max(0, time() - timer.pausedAt)
		timer.pausedAt = nil
	else
		timer.pausedAt = time()
	end
	ns.PaintTimer()
end

API.OnReady(function()
	if C_Timer and C_Timer.NewTicker then
		C_Timer.NewTicker(1, ns.PaintTimer)
	end
end)
API.Listen("SettingChanged", function()
	if C_Timer then
		C_Timer.After(0, ns.PaintTimer)
	end
end)

if StaticPopupDialogs then
	StaticPopupDialogs.LOOTTRACKER_NEW_SESSION = {
		text = "Start a new session? This session's loot stays in the all-time totals.",
		button1 = YES or "Yes",
		button2 = NO or "No",
		OnAccept = function()
			ns.NewSession()
		end,
		timeout = 0,
		whileDead = true,
		hideOnEscape = true,
	}
end
