local addonName, ns = ...
local API = ns.API

-- Where auction prices come from (Price Source): Loot Tracker's own scans
-- (Auction.lua, the default), or Auctionator's price database when Auctionator
-- is installed and enabled. Optional: without Auctionator, or with Loot
-- Tracker chosen, nothing here changes anything.
--
-- Auctionator's public API (Auctionator.API.v1): GetAuctionPriceByItemLink
-- (callerID, link) and GetAuctionPriceByItemID(callerID, id) answer the price
-- in copper, or nil (also before its database has loaded);
-- GetAuctionAgeByItemLink(callerID, link) how many days ago it was seen;
-- RegisterForDBUpdate(callerID, callback) calls back after its scans (in its
-- Retail build only). Every call is guarded: a missing or changed call, or an
-- error inside Auctionator, falls back to Loot Tracker's own prices.
--
-- With Auctionator chosen, Loot Tracker only relays Auctionator's prices:
-- it asks Auctionator each time and keeps no copy of them, an item Auctionator
-- has no price for has no auction price (its vendor price stands in, with
-- Vendor Price When Unlisted), and Loot Tracker's own scans, its learning
-- while browsing and its Scan button stand aside (Auction.lua); the prices it
-- already has stay for when Loot Tracker is chosen again. ns.AuctionPrice and
-- ns.AuctionTime are wrapped here (every caller reads them when it needs a
-- price); ns.PriceSource(link) says which one answered.

local S = "lootTracker"
local CALLER = "LootTracker"

local ownPrice, ownTime = ns.AuctionPrice, ns.AuctionTime

local function V1()
	local atr = _G.Auctionator
	local api = type(atr) == "table" and type(atr.API) == "table" and atr.API.v1
	if type(api) == "table" and type(api.GetAuctionPriceByItemLink) == "function" then
		return api
	end
end

-- Whether Auctionator is installed, enabled and offers its price API.
function ns.AuctionatorAvailable()
	return V1() ~= nil
end

local function UseAuctionator()
	return API.Get(S, "priceSource") == "auctionator" and V1() ~= nil
end
ns.UsingAuctionator = UseAuctionator

-- Auctionator's price for an item, or nil: asked of Auctionator each time
-- (no copy kept).
local function AuctionatorPrice(link)
	local api = V1()
	if not (api and type(link) == "string") then
		return nil
	end
	local ok, price = pcall(api.GetAuctionPriceByItemLink, CALLER, link)
	if (not ok or type(price) ~= "number") and type(api.GetAuctionPriceByItemID) == "function" then
		local id = ns.ItemID and ns.ItemID(link)
		if id then
			ok, price = pcall(api.GetAuctionPriceByItemID, CALLER, tonumber(id) or id)
		end
	end
	if ok and type(price) == "number" and price > 0 and not API.IsSecret(price) then
		return math.floor(price)
	end
	return nil
end

-- The price, and where it came from ("auctionator" or "own"). With
-- Auctionator chosen, its answer alone: no price of ours stands in.
function ns.AuctionPrice(link)
	if UseAuctionator() then
		local price = AuctionatorPrice(link)
		if price then
			return price, "auctionator"
		end
		return nil
	end
	local price = ownPrice(link)
	if price then
		return price, "own"
	end
	return nil
end

function ns.PriceSource(link)
	local _, source = ns.AuctionPrice(link)
	return source
end

-- How many days ago Auctionator saw an item's price, or nil.
function ns.AuctionatorAgeDays(link)
	local api = V1()
	if not (api and type(api.GetAuctionAgeByItemLink) == "function" and type(link) == "string") then
		return nil
	end
	local ok, days = pcall(api.GetAuctionAgeByItemLink, CALLER, link)
	if ok and type(days) == "number" and days >= 0 then
		return math.floor(days)
	end
	return nil
end

-- When the price in use was seen: Auctionator's age (in whole days: their
-- start), else Loot Tracker's own time.
function ns.AuctionTime(link)
	if UseAuctionator() then
		local days = ns.AuctionatorAgeDays(link)
		return days and (time() - days * 86400) or nil
	end
	return ownTime(link)
end

-- Auctionator's database changed (its scans): the values shown again.
local registered = false
local function Register()
	local api = V1()
	if registered or not (api and type(api.RegisterForDBUpdate) == "function") then
		return
	end
	-- (Its scans send many updates in a row: one redraw for them, 2 s on.)
	local waiting = false
	registered = pcall(api.RegisterForDBUpdate, CALLER, function()
		if UseAuctionator() and not waiting then
			waiting = true
			C_Timer.After(2, function()
				waiting = false
				API.Fire("LootTrackerScan")
			end)
		end
	end) and true or false
end

API.OnReady(Register)
API.On("ADDON_LOADED", function(_, name)
	if name == "Auctionator" then
		Register()
		API.Fire("LootTrackerScan")
	end
end)
-- (Auctionator's database may load after its prices were first asked for:
-- the window drawn again once it has had time.)
API.On("PLAYER_LOGIN", function()
	Register()
	C_Timer.After(5, function()
		if UseAuctionator() then
			API.Fire("LootTrackerScan")
		end
	end)
end)

API.RegisterProbe(function()
	local api = V1()
	return "Loot Tracker: Auctionator", api and ("API found (age " .. (api.GetAuctionAgeByItemLink and "yes" or "no")
		.. ", updates " .. (api.RegisterForDBUpdate and (registered and "registered" or "not registered") or "no")
		.. "), price source " .. tostring(API.Get(S, "priceSource"))) or "not loaded"
end)
