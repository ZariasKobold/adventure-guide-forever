-- Adventure Guide: Forever
-- LootValue: roughly what one run of a dungeon is worth from its boss drops: each item's
-- drop chance times what it sells for, added up per boss.
--   Soulbound items (bind on pickup) can only go to a vendor, so they count at the vendor
--   price. Everything else counts at its auction house value when Auctionator Profit
--   Guide is installed (its public API, AuctionatorProfitGuideAPI), otherwise at the
--   vendor price. Items whose data hasn't loaded yet are requested and counted once they
--   arrive. Trash drops aren't in the guide's data, so this is boss loot only.

local _, AG = ...

local BIND_ON_PICKUP = 1 -- C_Item.GetItemInfo's bindType

-- Auctionator Profit Guide's price API, or nil.
function AG:PriceAPI()
	local api = AuctionatorProfitGuideAPI
	if type(api) == "table" and type(api.ItemValue) == "function" then return api end
	return nil
end

-- What one of an item sells for: copper, where ("ah" or "vendor"), soulbound (bool).
-- Returns nil while the item's data is still loading.
function AG:ItemSaleValue(itemID, onLoad)
	local ok, name, _, _, _, _, _, _, _, _, _, sellPrice, _, _, bindType = pcall(C_Item.GetItemInfo, itemID)
	if not ok or not self:Readable(name) then
		if AG.UI and AG.UI.ItemInfo then AG.UI.ItemInfo(itemID, onLoad) end
		return nil
	end
	local vendor = tonumber(self:Readable(sellPrice)) or 0
	local bound = self:Readable(bindType) == BIND_ON_PICKUP
	if bound then return vendor, "vendor", true end
	local api = self:PriceAPI()
	if api then
		local okV, value, where = pcall(api.ItemValue, itemID)
		if okV and type(value) == "number" then return value, where or "ah", false end
	end
	return vendor, "vendor", false
end

-- An instance's expected loot value per run:
--   { total, pending, unknownChance, priced (Profit Guide used),
--     bosses = { { key, name, value, items = { { itemID, chance, each, value, where, bound } } } } }
-- Bosses and items are sorted most valuable first.
function AG:LootValue(instKey, onLoad)
	local guide = self.Guides[instKey]
	local out = { total = 0, pending = 0, unknownChance = 0, priced = self:PriceAPI() ~= nil, bosses = {} }
	for _, boss in ipairs(guide and guide.bosses or {}) do
		local b = { key = boss.key, name = boss.name, value = 0, items = {} }
		for _, item in ipairs(boss.loot or {}) do
			local chance = tonumber(item.dropChance)
			if not chance or chance <= 0 then
				out.unknownChance = out.unknownChance + 1
			else
				local each, where, bound = self:ItemSaleValue(item.itemID, onLoad)
				if not each then
					out.pending = out.pending + 1
				else
					local value = each * chance / 100
					b.value = b.value + value
					b.items[#b.items + 1] = { itemID = item.itemID, chance = chance, each = each,
						value = value, where = where, bound = bound }
				end
			end
		end
		table.sort(b.items, function(x, y) return x.value > y.value end)
		out.total = out.total + b.value
		out.bosses[#out.bosses + 1] = b
	end
	table.sort(out.bosses, function(x, y) return x.value > y.value end)
	return out
end

-- "12g 34s" style money text (copper dropped above a gold).
function AG:MoneyText(copper)
	copper = math.floor((copper or 0) + 0.5)
	local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
	if g > 0 then return string.format("%dg %ds", g, s) end
	if s > 0 then return string.format("%ds %dc", s, c) end
	return c .. "c"
end

-- Public API for other addons (Auctionator Profit Guide ranks dungeons with it). One global
-- table, AdventureGuideForeverAPI. Read-only.
--   .version                1
--   .Instances()            list of { key, name, minLevel, maxLevel, isRaid }, level order
--   .LootValue(key)         { total, pending, priced, bosses = {...} } (see AG:LootValue)
--   .Open(key)              opens the guide on that instance
AdventureGuideForeverAPI = {
	version = 1,
	Instances = function()
		local out = {}
		for _, inst in ipairs(AG.Instances) do
			out[#out + 1] = { key = inst.key, name = inst.name, minLevel = inst.minLevel,
				maxLevel = inst.maxLevel, isRaid = inst.isRaid }
		end
		return out
	end,
	LootValue = function(key)
		if type(key) ~= "string" or not AG.Guides[key] then return nil end
		return AG:LootValue(key)
	end,
	Open = function(key)
		if type(key) ~= "string" or not AG.Guides[key] then return false end
		return (pcall(AG.Open, AG, key))
	end,
}
