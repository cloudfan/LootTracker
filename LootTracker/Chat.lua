local addonName, ns = ...
local API = ns.API

-- Condense Loot Messages (setting condenseChat): the game's own lines for
-- what you loot ("You receive loot: ...", "You loot 1 Silver ...") are held
-- back by a chat filter and shown, a moment after the last of them, as one
-- line: "You receive loot: [Linen Cloth]x2, [Wolf Meat], 1 Silver 4 Copper."
-- Each chat frame that would have shown them gets the line, in its colors.
-- Lines the game keeps secret, other players' loot and items given rather
-- than looted are left as they are.

local S = "lootTracker"
local WAIT = 0.6 -- seconds after the last loot line before the line is shown

local function Pattern(text)
	return "^" .. text:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", "(.+)"):gsub("%%%%d", "(%%d+)") .. "$"
end

local ITEM_LINES, MONEY_LINES = {}, {}
for _, key in ipairs({ "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_SELF" }) do
	if type(_G[key]) == "string" then
		ITEM_LINES[#ITEM_LINES + 1] = Pattern(_G[key])
	end
end
for _, key in ipairs({ "YOU_LOOT_MONEY", "LOOT_MONEY_SPLIT" }) do
	if type(_G[key]) == "string" then
		MONEY_LINES[#MONEY_LINES + 1] = Pattern(_G[key])
	end
end
local ITEM_FORMAT = type(LOOT_ITEM_SELF) == "string" and LOOT_ITEM_SELF or "You receive loot: %s."
local MONEY_FORMAT = type(YOU_LOOT_MONEY) == "string" and YOU_LOOT_MONEY or "You loot %s"

-- What is held: the items in order (link, count), the gold texts, the chat
-- frames that showed each kind, and the lines already taken (every frame
-- showing loot runs the filter for the same line). Kept and emptied, not
-- made again.
local links, counts, money = {}, {}, {}
local itemFrames, moneyFrames, seen = {}, {}, {}
local last, waiting = 0, false
local parts = {}

local function Color(kind)
	local info = ChatTypeInfo and ChatTypeInfo[kind]
	if info then
		return info.r, info.g, info.b
	end
	return 0, 2 / 3, 0
end

local function Show(frame, text, kind)
	local ok = pcall(frame.AddMessage, frame, text, Color(kind))
	if not ok and frame ~= DEFAULT_CHAT_FRAME then
		DEFAULT_CHAT_FRAME:AddMessage(text, Color(kind))
	end
end

local function Flush()
	if GetTime() - last < WAIT - 0.05 then
		C_Timer.After(WAIT, Flush)
		return
	end
	waiting = false
	wipe(parts)
	for i, link in ipairs(links) do
		local count = counts[i]
		parts[#parts + 1] = count > 1 and (link .. "x" .. count) or link
	end
	local items = table.concat(parts, ", ")
	local gold = table.concat(money, ", ")
	for frame in pairs(itemFrames) do
		if moneyFrames[frame] and gold ~= "" then
			Show(frame, ITEM_FORMAT:format(items .. ", " .. gold), "LOOT")
		elseif items ~= "" then
			Show(frame, ITEM_FORMAT:format(items), "LOOT")
		end
	end
	for frame in pairs(moneyFrames) do
		if (not itemFrames[frame] or items == "") and gold ~= "" then
			Show(frame, MONEY_FORMAT:format(gold), "MONEY")
		end
	end
	wipe(links)
	wipe(counts)
	wipe(money)
	wipe(itemFrames)
	wipe(moneyFrames)
	wipe(seen)
end

local function Hold()
	last = GetTime()
	if not waiting then
		waiting = true
		C_Timer.After(WAIT, Flush)
	end
end

local function On()
	return not ns.standingDown and API.Get(S, "condenseChat") and C_Timer ~= nil
end

local function ItemFilter(frame, _, text, ...)
	if API.IsSecret(text) or type(text) ~= "string" or not On() then
		return false
	end
	local line = select(10, ...)
	local key = (type(line) == "number" and not API.IsSecret(line)) and line or text
	if seen[key] == "item" then
		itemFrames[frame] = true
		return true
	end
	for _, pattern in ipairs(ITEM_LINES) do
		local link, count = text:match(pattern)
		if link then
			count = tonumber(count) or 1
			local found = false
			for i = 1, #links do
				if links[i] == link then
					counts[i] = counts[i] + count
					found = true
					break
				end
			end
			if not found then
				links[#links + 1] = link
				counts[#counts + 1] = count
			end
			seen[key] = "item"
			itemFrames[frame] = true
			Hold()
			return true
		end
	end
	return false
end

local function MoneyFilter(frame, _, text, ...)
	if API.IsSecret(text) or type(text) ~= "string" or not On() then
		return false
	end
	local line = select(10, ...)
	local key = (type(line) == "number" and not API.IsSecret(line)) and line or text
	if seen[key] == "money" then
		moneyFrames[frame] = true
		return true
	end
	for _, pattern in ipairs(MONEY_LINES) do
		local amount = text:match(pattern)
		if amount then
			money[#money + 1] = amount
			seen[key] = "money"
			moneyFrames[frame] = true
			Hold()
			return true
		end
	end
	return false
end

local AddFilter = ChatFrame_AddMessageEventFilter or (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter)
if AddFilter and #ITEM_LINES > 0 then
	AddFilter("CHAT_MSG_LOOT", ItemFilter)
	if #MONEY_LINES > 0 then
		AddFilter("CHAT_MSG_MONEY", MoneyFilter)
	end
end
