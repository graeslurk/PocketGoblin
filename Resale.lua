-- Goods worth reselling: what a vendor sells for less than it goes for at
-- the auction house. At a vendor, the vendor panel lists them with a Buy
-- button (MerchantPanel.lua). Out in the world, a list shows the
-- vendors in range that may have some, and a small card with an arrow the
-- nearest one, or the one you pick. The prices come from Auctionator or
-- TradeSkillMaster; without either, nothing shows.
--
-- Who sells what comes from VendorGoods.lua and from the vendors you open,
-- which are remembered for all your characters.

local _, ns = ...
local L = ns.L

local HOUR, DAY = 3600, 86400
local AUCTION_CUT = 0.05   -- the auction house keeps 5% of the sale
local LEAST_MARGIN = 0.25  -- a profit under this share of the cost isn't worth the wait
local AFTER_CLOSE = DAY      -- closing one of them keeps it closed for the vendors then in range this long
local BUY_AGAIN = 3 * DAY  -- the card doesn't send you for another one sooner
local KEEP_BOUGHT = 30 * DAY -- what you bought to resell is kept from the junk sale this long
local MOVED = 100          -- yards; a vendor found further from where it was wanders
local CHECK_EVERY = 2      -- seconds between looks for vendors nearby
local LOOKUPS = 40         -- new prices to look up at once, so it's never felt
local PRICES_LAST = 600    -- seconds until a price is looked up again
local LINEN_CLOTH = 2589   -- sells everywhere, so TradeSkillMaster knows how often if it knows at all
local RECIPE = Enum.ItemClass and Enum.ItemClass.Recipe or 9
local CAN_AUCTION = { [0] = true, [2] = true, [3] = true } -- binds: never, when equipped, when used
-- Vendors that players call up: Field Repair Bot 74A, and Forever's bots.
local SUMMONED = { [14337] = true, [242498] = true, [254695] = true }

-- Saved for all characters. vendors: [npcID] = { name, side, continent,
-- north, west, goods = { [itemID] = copper }, seen = time() of your last
-- visit, wanders }; bought: [itemID] = { time, paid }; hidden: [itemID] =
-- true, ignored; ignored: [npcID] = name, vendors you ignore; closed: { card
-- = { [npcID] = time() until which it doesn't open for that vendor }, list =
-- the same }; locked: the npcID you picked for the card; spot: where you
-- dragged the card; list = { open = you opened it yourself, left, top }.
local saved
local function Saved()
    if not saved then
        saved = ns.account.resale or {}
        ns.account.resale = saved
        for _, key in ipairs({ "vendors", "bought", "hidden", "ignored", "list" }) do saved[key] = saved[key] or {} end
        saved.closed = saved.closed or { card = {}, list = {} }
    end
    return saved
end

local function IsNumber(value)
    if issecretvalue and issecretvalue(value) then return false end
    return type(value) == "number"
end

------------------------------------------------------------------------
-- What's worth it
------------------------------------------------------------------------

local prices = {} -- [itemID] = { at = GetTime(), price =, odds =, sold = }
local lookups = math.huge -- how many more new prices the current look may ask for
local cutShort = false -- true: it would have needed more

-- What an item goes for at the auction house, how many of its auctions sell
-- (0 to 1) and how many sell a day; nil for what isn't known.
local function Price(itemID)
    local known = prices[itemID]
    if not known or GetTime() - known.at > PRICES_LAST then
        if lookups <= 0 then
            cutShort = true
            return nil
        end
        lookups = lookups - 1
        known = { at = GetTime() }
        known.price, known.odds, known.sold = ns.ResalePrice(itemID)
        prices[itemID] = known
    end
    return known.price, known.odds, known.sold
end

-- Whether TradeSkillMaster knows how often things sell. Its app has to have
-- fetched the prices for that.
function ns.KnowsSaleOdds()
    lookups = math.max(lookups, 1) -- this one always gets its answer
    return select(2, Price(LINEN_CLOTH)) ~= nil
end

-- The kinds of goods you can leave out, by item class; what's none of them
-- counts as OTHER.
local WEAPON, ARMOR, MATERIALS, OTHER = 2, 4, 7, 15
local KINDS = { RECIPE, 0, MATERIALS, OTHER, WEAPON, ARMOR } -- 0: consumables
local KIND_OF = { [3] = MATERIALS, [5] = MATERIALS } -- gems and reagents
for _, kind in ipairs(KINDS) do KIND_OF[kind] = kind end

local function KindName(kind)
    local getInfo = C_Item.GetItemClassInfo or GetItemClassInfo
    return getInfo and getInfo(kind) or tostring(kind)
end

-- Below green. The game only knows the quality of items it has loaded, so
-- one it's still loading counts as white until the next look.
local function IsWhite(itemID)
    if ns.VENDOR_COSTS[itemID] then return not ns.VENDOR_GREENS[itemID] end
    return (select(3, C_Item.GetItemInfo(itemID)) or 1) < 2
end

-- Whether you want to hear about an item: not hidden, nor of a kind you've
-- turned off, nor white gear.
local function Allowed(itemID)
    if Saved().hidden[itemID] then return false end
    local class = select(6, C_Item.GetItemInfoInstant(itemID))
    local kind = KIND_OF[class] or OTHER
    if ns.db.resaleSkip[kind] then return false end
    return ns.db.resaleWhite or kind ~= WEAPON and kind ~= ARMOR or not IsWhite(itemID)
end

-- What's pointed out, for the button of the menu below.
function ns.ResaleKindsText()
    local names = {}
    for _, kind in ipairs(KINDS) do
        if not ns.db.resaleSkip[kind] then names[#names + 1] = KindName(kind) end
    end
    if #names == #KINDS then return ns.db.resaleWhite and L["Everything"] or L["Everything but white gear"] end
    return #names > 0 and table.concat(names, ", ") or L["Nothing"]
end

-- How far away the vendors may be, in yards; the last one is anywhere on
-- the continent.
local ANYWHERE = 100000
local RANGES = { 100, 150, 250, 500, 1000, 2000, ANYWHERE }

function ns.ResaleRangeText(range)
    range = range or ns.db.resaleRange
    return range >= ANYWHERE and L["The whole continent"] or (L["%d yards"]):format(range)
end

function ns.ResaleRangeMenu(root)
    for _, range in ipairs(RANGES) do
        root:CreateRadio(ns.ResaleRangeText(range), function() return ns.db.resaleRange == range end, function()
            ns.db.resaleRange = range
            ns.ResaleChanged()
        end)
    end
end

-- Fills a menu with a checkbox for each kind of goods, white gear last,
-- under weapons and armor.
function ns.ResaleKindsMenu(root)
    root:CreateTitle(L["Point out"])
    for _, kind in ipairs(KINDS) do
        root:CreateCheckbox(KindName(kind), function() return not ns.db.resaleSkip[kind] end, function()
            ns.db.resaleSkip[kind] = not ns.db.resaleSkip[kind] or nil
            ns.ResaleChanged()
        end)
    end
    root:CreateCheckbox(L["White weapons and armor"], function() return ns.db.resaleWhite end, function()
        ns.db.resaleWhite = not ns.db.resaleWhite
        ns.ResaleChanged()
    end)
end

-- After how many hours a vendor you've opened shows on the card and the
-- list again.
local HOURS = { 1, 2, 4, 8, 12, 24, 48, 72 }

function ns.ResaleAfterText(hours)
    hours = hours or ns.db.resaleAfter
    return hours == 1 and L["1 hour"] or (L["%d hours"]):format(hours)
end

function ns.ResaleAfterMenu(root)
    for _, hours in ipairs(HOURS) do
        root:CreateRadio(ns.ResaleAfterText(hours), function() return ns.db.resaleAfter == hours end, function()
            ns.db.resaleAfter = hours
            ns.ResaleChanged()
        end)
    end
end

-- How many have to sell a day, at an average auction house.
local SOLD = { 0, 0.2, 0.5, 1, 2, 5 }

function ns.ResaleSoldText(sold)
    sold = sold or ns.db.resaleSold
    return sold == 0 and L["Any"] or ("%g"):format(sold)
end

function ns.ResaleSoldMenu(root)
    for _, sold in ipairs(SOLD) do
        root:CreateRadio(ns.ResaleSoldText(sold), function() return ns.db.resaleSold == sold end, function()
            ns.db.resaleSold = sold
            ns.ResaleChanged()
        end)
    end
end

-- The menu of the list's filter button: how near, and what.
function ns.ResaleFilterMenu(root)
    ns.ResaleRangeMenu(root:CreateButton((L["How near: %s"]):format(ns.ResaleRangeText())))
    root:CreateDivider()
    ns.ResaleKindsMenu(root)
end

-- What buying count of an item for cost copper would bring in, or nil if
-- it's not worth it by the settings.
local function Worth(itemID, cost, count)
    if not Allowed(itemID) then return nil end
    local price, odds, sold = Price(itemID)
    if not price then return nil end
    local profit = price * count * (1 - AUCTION_CUT) - cost
    if profit < ns.db.resaleProfit or profit < cost * LEAST_MARGIN then return nil end
    local tooSlow = (odds or 0) * 100 < ns.db.resaleOdds or (sold or 0) < ns.db.resaleSold
    if tooSlow and ns.KnowsSaleOdds() then return nil end
    return { itemID = itemID, cost = cost, price = price * count, profit = profit, odds = odds, sold = sold }
end

-- Best first: the profit, weighed by how likely it is to sell.
local function Better(a, b)
    local first, second = a.profit * (a.odds or 0.2), b.profit * (b.odds or 0.2)
    if first ~= second then return first > second end
    return a.itemID < b.itemID
end

-- True if you bought it to resell, not long ago. The junk rules keep it.
function ns.BoughtToResell(itemID)
    local bought = ns.account and Saved().bought[itemID]
    return bought ~= nil and time() - bought.time < KEEP_BOUGHT
end

-- Ignores an item, or a vendor, or nothing any more.
function ns.HideResale(itemID)
    Saved().hidden[itemID] = true
    ns.ResaleChanged()
end
local function IgnoreVendor(npcID, name)
    Saved().ignored[npcID] = name
    if Saved().locked == npcID then Saved().locked = nil end
    ns.ResaleChanged()
end
function ns.ShowHiddenResale()
    wipe(Saved().hidden)
    wipe(Saved().ignored)
    ns.ResaleChanged()
end

-- For the button with what's ignored and its menu, which brings it back.
function ns.IgnoredResaleText()
    local count = 0
    for itemID in pairs(Saved().hidden) do
        count = count + 1
        ns.ResaleName(itemID) -- loads it for the menu
    end
    for _ in pairs(Saved().ignored) do count = count + 1 end
    return count > 0 and (L["%d ignored"]):format(count) or L["None ignored"]
end

function ns.IgnoredResaleMenu(root)
    local function Section(title, ignored, getName)
        local entries = {}
        for id, name in pairs(ignored) do entries[#entries + 1] = { id, getName and getName(id) or name } end
        if #entries == 0 then return end
        table.sort(entries, function(a, b) return a[2] < b[2] end)
        root:CreateTitle(title)
        for _, entry in ipairs(entries) do
            root:CreateButton(entry[2], function()
                ignored[entry[1]] = nil
                ns.ResaleChanged()
            end)
        end
        root:CreateDivider()
    end
    if not next(Saved().hidden) and not next(Saved().ignored) then
        root:CreateTitle(L["None ignored"])
        return
    end
    if root.SetScrollMode then root:SetScrollMode(400) end
    Section(L["Point out again"], Saved().hidden, function(itemID)
        return ns.ResaleName(itemID) or (L["Item %d"]):format(itemID)
    end)
    Section(L["Show these vendors again"], Saved().ignored)
    root:CreateButton(L["All of them"], ns.ShowHiddenResale)
end

------------------------------------------------------------------------
-- Texts
------------------------------------------------------------------------

-- Money without the small change, which only takes room in larger amounts.
local function Money(copper)
    local step = copper >= 1000000 and 10000 or copper >= 10000 and 100 or 1
    return GetMoneyString(math.max(0, math.floor(copper / step + 0.5) * step), true)
end

-- An item's name, without the "Formula: " a recipe's starts with; nil while
-- the game loads it.
function ns.ResaleName(itemID)
    local name = C_Item.GetItemInfo(itemID)
    if not name then
        C_Item.RequestLoadItemDataByID(itemID)
        return nil
    end
    if select(6, C_Item.GetItemInfoInstant(itemID)) == RECIPE then name = name:gsub("^[^:]+:%s*", "") end
    return name
end

local function OddsText(odds)
    if odds >= 0.75 then return L["most sell"] end
    if odds < 0.01 then return L["hardly ever sells"] end
    return (L["1 in %d sells"]):format(math.max(2, math.floor(1 / odds + 0.5)))
end

local function SoldText(sold)
    if sold >= 1.5 then return (L["About %d sell a day."]):format(sold + 0.5) end
    if sold >= 0.7 then return L["About one sells a day."] end
    if sold < 0.02 then return L["Hardly any sell."] end
    return (L["About one sells every %d days."]):format(math.max(2, math.floor(1 / sold + 0.5)))
end

-- The line under a find's name: its profit, cost and odds. split: the odds
-- get a line of their own.
function ns.ResaleDetail(find, split)
    local text = "|cff73d966+" .. Money(find.profit) .. "|r |cff8a8b93" .. (L["for %s"]):format("|r" .. Money(find.cost) .. "|cff8a8b93")
    if find.odds then text = text .. (split and "\n" or ", ") .. OddsText(find.odds) end
    return text .. "|r"
end

-- Adds what a find costs and brings in to the open tooltip. hint: what a
-- click does, if not ignoring the item.
function ns.AddResaleTooltip(find, hint)
    local function Line(label, copper, sign)
        GameTooltip:AddDoubleLine(label, (sign or "") .. Money(copper), 0.7, 0.7, 0.7, 1, 1, 1)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L["Worth reselling"], 0.83, 0.65, 0.18)
    Line(L["Costs"], find.cost)
    Line(L["Goes for about"], find.price)
    Line(L["Profit after the 5% cut"], find.profit, "+")
    if find.odds then
        GameTooltip:AddLine((L["%d%% of the auctions for it sell, by TradeSkillMaster."]):format(find.odds * 100 + 0.5),
            0.7, 0.7, 0.7, true)
        if find.sold then GameTooltip:AddLine(SoldText(find.sold), 0.7, 0.7, 0.7) end
    else
        GameTooltip:AddLine(L["How often it sells isn't known: only TradeSkillMaster can tell."], 0.7, 0.7, 0.7, true)
    end
    if find.left then GameTooltip:AddLine((L["The vendor has %d."]):format(find.left), 0.7, 0.7, 0.7) end
    GameTooltip:AddLine(hint or L["|cff00ff00Right-click|r to ignore this item from now on"], 0.8, 0.8, 0.8, true)
end

------------------------------------------------------------------------
-- Where you are, and the vendors
------------------------------------------------------------------------

-- Your continent and the yards north and west of its middle; nil in
-- dungeons and battlegrounds, where the game doesn't say.
local function Here()
    if IsInInstance() then return nil end
    local north, west, _, continent = UnitPosition("player")
    if IsNumber(north) and IsNumber(west) and IsNumber(continent) then return continent, north, west end
end

-- "A" or "H".
local function MySide()
    return (UnitFactionGroup("player") or ""):sub(1, 1)
end

-- Every vendor known: [npcID] = like saved.vendors, or with list (item IDs
-- as text) for one from VendorGoods.lua that wasn't needed yet.
local places
local function Places()
    if not places then
        places = {}
        for npcID, vendor in pairs(ns.VENDORS) do
            places[npcID] = { name = vendor[1], side = vendor[2], continent = vendor[3], north = vendor[4],
                west = vendor[5], list = vendor[6] }
        end
        for npcID, vendor in pairs(Saved().vendors) do places[npcID] = vendor end
    end
    return places
end

-- What a vendor sells: [itemID] = what one costs.
local function Goods(place)
    if not place.goods then
        place.goods = {}
        for itemID in place.list:gmatch("%d+") do
            itemID = tonumber(itemID)
            place.goods[itemID] = ns.VENDOR_COSTS[itemID]
        end
    end
    return place.goods
end

------------------------------------------------------------------------
-- At a vendor
------------------------------------------------------------------------

-- Goods the game hasn't loaded yet have no name and don't say how they
-- bind; look at the vendor again once they have.
local waiting = {} -- [itemID] = true
local LookAgain -- below

local function LoadGood(itemID)
    if waiting[itemID] then return end
    waiting[itemID] = true
    Item:CreateFromItemID(itemID):ContinueOnItemLoad(function()
        waiting[itemID] = nil
        LookAgain()
    end)
end

-- Calls handle(index, itemID, info) for everything the open vendor sells
-- for plain gold that can be auctioned, also what's sold out (numAvailable
-- 0; -1 is no limit). Returns true if some are loading.
local function ForEachGood(handle)
    local loading = false
    for index = 1, GetMerchantNumItems() do
        local info, itemID = C_MerchantFrame.GetItemInfo(index), GetMerchantItemID(index)
        if info and itemID and info.price > 0 and not info.hasExtendedCost and not info.currencyID
            and (info.isPurchasable or info.numAvailable == 0) then
            local name, _, _, _, _, _, _, _, _, _, _, _, _, binds = C_Item.GetItemInfo(itemID)
            if not name then
                loading = true
                LoadGood(itemID)
            elseif CAN_AUCTION[binds] then
                handle(index, itemID, info)
            end
        end
    end
    return loading
end

-- What the open vendor has in stock that's worth reselling, best first.
local function VendorFinds()
    local finds = {}
    if not ns.IsMerchantOpen() or not ns.HasAuctionAddon() then return finds end
    lookups = math.huge
    ForEachGood(function(index, itemID, info)
        if info.numAvailable == 0 then return end
        local find = Worth(itemID, info.price, math.max(1, info.stackCount))
        if find then
            find.index = index
            find.left = info.numAvailable > 0 and info.numAvailable or nil
            finds[#finds + 1] = find
        end
    end)
    table.sort(finds, Better)
    return finds
end

function ns.ResaleFinds()
    return ns.db.resale and VendorFinds() or {}
end

-- Buys one of a find, or one bundle if the vendor sells it in bundles.
function ns.BuyToResell(find)
    local info = C_MerchantFrame.GetItemInfo(find.index)
    -- The goods moved or the price changed since the panel was drawn: look
    -- again rather than buy something else.
    if not info or GetMerchantItemID(find.index) ~= find.itemID or info.price ~= find.cost then
        ns.UpdateMerchantPanel()
        return
    end
    BuyMerchantItem(find.index)
end

-- Something was bought, with our button or the game's own: a find is kept
-- from the junk sale from now on, unless it never arrives (full bags).
local function OnBuy(index)
    local itemID = GetMerchantItemID(index)
    for _, find in ipairs(itemID and VendorFinds() or {}) do
        if find.itemID == itemID then
            local bought = Saved().bought
            local before, carried = bought[itemID], C_Item.GetItemCount(itemID)
            bought[itemID] = { time = time(), paid = find.cost }
            C_Timer.After(3, function()
                if C_Item.GetItemCount(itemID) <= carried then bought[itemID] = before end
            end)
            return
        end
    end
end

-- The open vendor's NPC ID; nil for one that players call up.
local function VendorID()
    local guid = UnitGUID("npc")
    if not guid or issecretvalue and issecretvalue(guid) then return nil end
    local kind, _, _, _, _, npcID = strsplit("-", guid)
    npcID = tonumber(npcID)
    if kind == "Creature" and npcID and not SUMMONED[npcID] then return npcID end
end

-- Remembers what the open vendor sells, for what and where, so the card
-- knows it next time.
local function Remember()
    if not (ns.db.resale or ns.db.resaleNearby or ns.db.resaleList or Saved().list.open) or GetMerchantNumItems() == 0 then return end
    local npcID = VendorID()
    local continent, north, west = Here()
    if not npcID or not continent then return end

    local goods = {}
    local loading = ForEachGood(function(_, itemID, info)
        goods[itemID] = math.floor(info.price / math.max(1, info.stackCount) + 0.5)
    end)
    if loading then return end -- LookAgain comes back here
    -- A vendor may not list what's sold out, so what it had before, or
    -- should have, stays on its list.
    local vendors, known, now = Saved().vendors, Places()[npcID], time()
    local old = vendors[npcID]
    for itemID, cost in pairs(known and Goods(known) or {}) do goods[itemID] = goods[itemID] or cost end

    local side = MySide()
    if known and known.side ~= side then side = "AH" end -- both sides can use it
    local vendor = {
        name = UnitName("npc") or known and known.name, side = side,
        continent = continent, north = math.floor(north + 0.5), west = math.floor(west + 0.5),
        goods = goods, seen = now,
    }
    if old then
        vendor.wanders = old.wanders or old.continent ~= continent
            or math.sqrt((old.north - north) ^ 2 + (old.west - west) ^ 2) > MOVED or nil
    end
    vendors[npcID], Places()[npcID] = vendor, vendor
end

-- The first find of a visit: a coin's clink, and a line in chat when the
-- vendor panel isn't there to show it.
local announced = false
local function Announce()
    if announced then return end
    local find = ns.ResaleFinds()[1]
    if not find then return end
    announced = true
    PlaySound(SOUNDKIT and SOUNDKIT.LOOT_WINDOW_COIN_SOUND or 120)
    local panel = PocketGoblinMerchantPanel
    if ns.db.messages == "summaries" or ns.db.messages == "none" or panel and panel:IsShown() then return end
    local _, link = C_Item.GetItemInfo(find.itemID)
    ns.Print(ns.Say("resaleHere", L["Worth reselling: %s costs %s here and goes for about %s at the auction house."],
        link or "?", Money(find.cost), Money(find.price)))
end

-- When goods have loaded; many load at once.
local lookingAgain = false
LookAgain = function()
    if lookingAgain then return end
    lookingAgain = true
    C_Timer.After(0.1, function()
        lookingAgain = false
        if not ns.IsMerchantOpen() then return end
        Remember()
        ns.UpdateMerchantPanel()
        Announce()
    end)
end

------------------------------------------------------------------------
-- Vendors nearby
------------------------------------------------------------------------

-- What a vendor may have that's worth reselling, best first. everything:
-- also what you can't afford or already have.
local function FindsAt(place, everything)
    local finds, now, money = {}, time(), GetMoney()
    local bought = Saved().bought
    for itemID, cost in pairs(Goods(place)) do
        local wanted = everything or cost <= money
            and not (bought[itemID] and now - bought[itemID].time < BUY_AGAIN)
        local find = wanted and Worth(itemID, cost, 1)
        if find and not everything and C_Item.GetItemCount(itemID, true) > 0 then find = nil end -- also in the bank
        if find then finds[#finds + 1] = find end
    end
    table.sort(finds, Better)
    return finds
end

-- The vendors within range yards that may have something, nearest first:
-- { npcID, place, finds, distance }. listed: [npcID] = true for those that
-- may be a bit further away. everything: as for FindsAt, and also vendors
-- you've just been to.
local function VendorsNearby(range, listed, everything)
    local vendors = {}
    local continent, north, west = Here()
    if not continent then return vendors end
    local side, now, ignored = MySide(), time(), Saved().ignored
    for npcID, place in pairs(Places()) do
        if place.continent == continent and not place.wanders and not ignored[npcID] and place.side:find(side, 1, true)
            and (everything or not place.seen or now - place.seen >= ns.db.resaleAfter * HOUR) then
            local toNorth, toWest = place.north - north, place.west - west
            local distance = math.sqrt(toNorth * toNorth + toWest * toWest)
            if distance <= range + (listed and listed[npcID] and math.min(75, range / 4) or 0) then
                local finds = FindsAt(place, everything)
                if finds[1] then
                    vendors[#vendors + 1] = { npcID = npcID, place = place, finds = finds, distance = distance }
                end
            end
        end
    end
    table.sort(vendors, function(a, b) return a.distance < b.distance end)
    return vendors
end

------------------------------------------------------------------------
-- The card
------------------------------------------------------------------------

local CARD_WIDTH, HEADER_HEIGHT, GOOD_HEIGHT = 300, 54, 36
local MAX_GOODS = 3
local NEARER = 10 -- yards another vendor has to be nearer for the card to switch to it
local TEST_TIME = 60 -- seconds the card stays when shown from the settings

local card
local goodRows = {}
local list -- the list of vendors nearby, below
local inRange = {} -- [npcID] = true: the vendors found at the last look
local clinked = {} -- [npcID] = GetTime() of the clink for it
local Look -- below

-- Keeps the "card" or the "list" closed for the vendors in range.
local function StayClosed(which)
    for npcID in pairs(inRange) do Saved().closed[which][npcID] = time() + AFTER_CLOSE end
end
local function IsClosedFor(which, npcID)
    return (Saved().closed[which][npcID] or 0) > time()
end

local function PlaceCard()
    local spot = Saved().spot
    card:ClearAllPoints()
    if spot then
        card:SetPoint(spot.point, UIParent, spot.relative, spot.x, spot.y)
    else
        card:SetPoint("TOP", UIParent, "TOP", 0, -150)
    end
end

local function StartDrag() card:StartMoving() end
local function StopDrag()
    card:StopMovingOrSizing()
    card:SetUserPlaced(false) -- we remember the spot ourselves
    local point, _, relative, x, y = card:GetPoint()
    Saved().spot = { point = point, relative = relative, x = x, y = y }
end

-- Muted while the game loads the item.
local function QualityColor(itemID)
    local quality = select(3, C_Item.GetItemInfo(itemID))
    local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if color then return color.r, color.g, color.b end
    return 0.53, 0.54, 0.58
end

-- Turns an arrow towards somewhere these yards north and west of you.
local function Aim(arrow, toNorth, toWest)
    -- Both angles count from north, to the left, as the game's rotations do.
    local facing = GetPlayerFacing()
    arrow:SetShown(IsNumber(facing))
    if IsNumber(facing) then arrow:SetRotation(math.atan2(toWest, toNorth) - facing) end
end

-- Turns the arrow towards the vendor and updates the distance.
local function UpdateCard(self, elapsed)
    self.wait = self.wait - elapsed
    if self.wait > 0 then return end
    self.wait = 0.03
    local continent, north, west = Here()
    if continent ~= self.place.continent then return end -- Look puts it away
    local toNorth, toWest = self.place.north - north, self.place.west - west
    Aim(self.arrow, toNorth, toWest)
    local yards = math.floor(math.sqrt(toNorth * toNorth + toWest * toWest) + 0.5)
    if yards ~= self.yards then
        self.yards = yards
        self.distance:SetText((L["%d yards"]):format(yards))
    end
end

-- With the card's X: also lets go of the vendor you picked.
local function CloseCard()
    if card.mode ~= "test" then
        Saved().locked = nil
        StayClosed("card")
    end
    card:Hide()
end

-- Puts the game's own map pin on a vendor, with its marker in the world.
-- Returns false where the game doesn't allow one.
local function PinVendor(place)
    if not (C_Map and C_Map.SetUserWaypoint and C_Map.GetMapPosFromWorldPos and UiMapPoint and CreateVector2D) then
        return false
    end
    local spot = CreateVector2D(place.north, place.west)
    -- The map the game picks, or the one you're on.
    for _, wanted in ipairs({ 0, C_Map.GetBestMapForUnit("player") }) do
        local mapID, at = C_Map.GetMapPosFromWorldPos(place.continent, spot, wanted > 0 and wanted or nil)
        if mapID and at and at.x >= 0 and at.x <= 1 and at.y >= 0 and at.y <= 1 and C_Map.CanSetUserWaypointOnMap(mapID)
            and C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(mapID, at.x, at.y)) then
            if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
            return true
        end
    end
    return false
end

-- Right-clicking a vendor, in the list or on the card.
local MAX_LISTED = 12
local function VendorMenu(root, vendor)
    root:CreateTitle(vendor.place.name or L["A vendor"])
    for i = 1, math.min(#vendor.finds, MAX_LISTED) do
        local itemID = vendor.finds[i].itemID
        root:CreateButton((L["Ignore %s"]):format(ns.ResaleName(itemID) or (L["Item %d"]):format(itemID)),
            function() ns.HideResale(itemID) end)
    end
    if vendor.npcID then
        root:CreateButton(L["Ignore this vendor"], function()
            IgnoreVendor(vendor.npcID, vendor.place.name or L["A vendor"])
        end)
    end
    root:CreateDivider()
    root:CreateButton(L["Mark it on the map"], function()
        if not PinVendor(vendor.place) then
            ns.Print(L["The game doesn't allow a map pin there. Follow the arrow instead."])
        end
    end)
end

local function OpenVendorMenu(owner, vendor)
    GameTooltip_Hide()
    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(owner, function(_, root) VendorMenu(root, vendor) end)
    end
end

local function OpenCardMenu(self, button)
    if button == "RightButton" then
        OpenVendorMenu(self, { npcID = card.npcID, place = card.place, finds = card.finds })
    end
end

local function CreateGoodRow()
    local UI = ns.UI
    local row = CreateFrame("Frame", nil, card)
    row:SetHeight(GOOD_HEIGHT)
    row:EnableMouse(true)
    row:RegisterForDrag("LeftButton")
    row:SetScript("OnDragStart", StartDrag)
    row:SetScript("OnDragStop", StopDrag)
    local hover = UI.Rounded(row, "BACKGROUND", { 1, 1, 1, 0.045 })
    hover:Hide()

    row.border = row:CreateTexture(nil, "ARTWORK", nil, 1)
    row.border:SetSize(26, 26)
    row.border:SetPoint("LEFT", 6, 0)
    row.icon = row:CreateTexture(nil, "ARTWORK", nil, 2)
    row.icon:SetSize(24, 24)
    row.icon:SetPoint("CENTER", row.border)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.name = UI.Text(row, 12, UI.C.text)
    row.name:SetPoint("TOPLEFT", row.border, "TOPRIGHT", 8, 0)
    row.name:SetPoint("TOPRIGHT", row, "RIGHT", -6, 13)
    row.name:SetWordWrap(false)
    row.detail = UI.Text(row, 11, UI.C.muted)
    row.detail:SetPoint("BOTTOMLEFT", row.border, "BOTTOMRIGHT", 8, 0)
    row.detail:SetPoint("BOTTOMRIGHT", row, "RIGHT", -6, -13)
    row.detail:SetWordWrap(false)

    row:SetScript("OnEnter", function(self)
        hover:Show()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(self.find.itemID)
        ns.AddResaleTooltip(self.find, L["|cff00ff00Right-click|r to ignore an item or this vendor, or mark it on the map"])
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function()
        hover:Hide()
        GameTooltip_Hide()
    end)
    row:SetScript("OnMouseUp", OpenCardMenu)
    return row
end

local function CreateCard()
    local UI = ns.UI
    local C = UI.C
    card = CreateFrame("Frame", "PocketGoblinResaleCard", UIParent)
    card:SetFrameStrata("HIGH")
    card:SetClampedToScreen(true)
    card:SetWidth(CARD_WIDTH)
    card:EnableMouse(true)
    card:SetMovable(true)
    card:RegisterForDrag("LeftButton")
    card:SetScript("OnDragStart", StartDrag)
    card:SetScript("OnDragStop", StopDrag)
    card:SetScript("OnMouseUp", OpenCardMenu)
    card:SetScript("OnUpdate", UpdateCard)
    card:Hide()
    UI.Rounded(card, "BACKGROUND", C.bg)
    UI.Rounded(card, "BORDER", C.gold, "rounded-border")

    local compass = UI.Icon(card, "circle", 34, C.control, "BORDER")
    compass:SetPoint("TOPLEFT", 12, -10)
    card.arrow = UI.Icon(card, "icon-arrow", 24, C.gold)
    card.arrow:SetPoint("CENTER", compass)

    card.say = UI.Text(card, 11, C.muted)
    card.say:SetPoint("TOPLEFT", compass, "TOPRIGHT", 10, -2)
    card.say:SetPoint("TOPRIGHT", -34, -12)
    card.say:SetWordWrap(false)
    card.distance = UI.Text(card, 12, C.gold)
    card.distance:SetPoint("BOTTOMRIGHT", card, "TOPRIGHT", -14, -43)
    card.distance:SetJustifyH("RIGHT")
    card.name = UI.Text(card, 14, C.text)
    card.name:SetPoint("BOTTOMLEFT", compass, "BOTTOMRIGHT", 10, 1)
    card.name:SetPoint("BOTTOMRIGHT", card.distance, "BOTTOMLEFT", -8, 0)
    card.name:SetWordWrap(false)
    card.more = UI.Text(card, 11, C.muted)
    card.more:SetPoint("BOTTOMLEFT", 16, 11)

    local close = CreateFrame("Button", nil, card)
    close:SetSize(22, 22)
    close:SetPoint("TOPRIGHT", -6, -5)
    local icon = UI.Icon(close, "icon-close", 11, C.muted)
    icon:SetPoint("CENTER")
    close:SetScript("OnEnter", function() UI.SetColor(icon, C.text) end)
    close:SetScript("OnLeave", function() UI.SetColor(icon, C.muted) end)
    close:SetScript("OnClick", CloseCard)
end

-- Fills in the goods; again when their names have loaded.
local function UpdateGoods()
    if not card or not card.finds then return end
    local y, shown = HEADER_HEIGHT, math.min(#card.finds, MAX_GOODS)
    for i = 1, shown do
        local find = card.finds[i]
        local row = goodRows[i] or CreateGoodRow()
        goodRows[i] = row
        row.find = find
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 8, -y)
        row:SetPoint("TOPRIGHT", -8, -y)
        row.icon:SetTexture(select(5, C_Item.GetItemInfoInstant(find.itemID)))
        local name = ns.ResaleName(find.itemID)
        if not name then Item:CreateFromItemID(find.itemID):ContinueOnItemLoad(UpdateGoods) end
        local r, g, b = QualityColor(find.itemID)
        row.border:SetColorTexture(r, g, b, 0.9)
        row.name:SetTextColor(r, g, b)
        row.name:SetText(name or "...")
        row.detail:SetText(ns.ResaleDetail(find))
        row:Show()
        y = y + GOOD_HEIGHT
    end
    for i = shown + 1, #goodRows do goodRows[i]:Hide() end
    card.more:SetShown(#card.finds > shown)
    if #card.finds > shown then
        card.more:SetText((L["and %d more"]):format(#card.finds - shown))
        y = y + 18
    end
    card:SetHeight(y + 8)
end

-- vendor: an entry from VendorsNearby. mode: "near" for the nearest one,
-- "locked" for the one you picked, "test" from the settings, to place the
-- card. Also refreshes the card while it shows.
local function ShowCard(vendor, mode)
    if not card then CreateCard() end
    local opens = not card:IsShown()
    if opens or card.npcID ~= vendor.npcID or card.mode ~= mode then
        card.npcID, card.mode, card.since = vendor.npcID, mode, GetTime()
        card.wait, card.yards = 0, nil
        card.say:SetText(mode == "locked" and L["Until you've been there:"]
            or ns.Say("resaleNear", L["May have something to resell"]))
        card.name:SetText(vendor.place.name or L["A vendor"])
    end
    card.place, card.finds = vendor.place, vendor.finds
    UpdateGoods()
    if not opens then return end
    PlaceCard()
    card:Show()
    local last = clinked[vendor.npcID]
    if mode == "near" and not (last and GetTime() - last < HOUR) then
        clinked[vendor.npcID] = GetTime()
        PlaySound(SOUNDKIT and SOUNDKIT.LOOT_WINDOW_COIN_SOUND or 120)
    end
end

-- The vendor you picked, like an entry from VendorsNearby; nil if there's
-- none, or not on this continent.
local function LockedVendor()
    local npcID = Saved().locked
    local place = npcID and Places()[npcID]
    if not place or place.continent ~= Here() then return nil end
    local finds = FindsAt(place, true)
    return finds[1] and { npcID = npcID, place = place, finds = finds }
end

-- Which vendor the card should show, if any: the one you picked, or the
-- nearest. It doesn't change back and forth between two that are as far.
local function PickForCard(vendors)
    local nearest, current
    for _, vendor in ipairs(vendors) do
        if not IsClosedFor("card", vendor.npcID) then
            nearest = nearest or vendor
            if card and card:IsShown() and card.npcID == vendor.npcID then current = vendor end
        end
    end
    return current and current.distance - nearest.distance < NEARER and current or nearest
end

-- Shows the card so you can drag it into place: with the nearest vendor
-- that may have something, or an example.
function ns.TestResaleCard()
    if card and card:IsShown() then
        CloseCard()
        return
    end
    lookups = math.huge
    local vendor = VendorsNearby(math.huge, nil, true)[1]
    if not vendor then
        local continent, north, west = Here()
        if not continent then
            ns.Print(L["The card doesn't show in dungeons and battlegrounds. Try again outside."])
            return
        end
        vendor = {
            place = { name = L["An example"], continent = continent, north = north + 100, west = west },
            finds = { { itemID = 16221, cost = 16000, price = 140000, profit = 117000, odds = 0.34, sold = 3.8 } },
            distance = 100,
        }
    end
    ShowCard(vendor, "test")
end

-- Once a setting or an ignored item changes what's worth it.
function ns.ResaleChanged()
    ns.UpdateMerchantPanel()
    ns.RefreshWindow()
    if card and card.mode == "test" then card:Hide() end
    inRange = {}
    Look()
end

------------------------------------------------------------------------
-- The list of vendors nearby
------------------------------------------------------------------------

local LIST_WIDTH, LIST_HEADER, LIST_ROW = 300, 36, 40
local listRows = {}

-- Whether the card shows a vendor from the list.
local function IsOnCard(vendor)
    return card ~= nil and card:IsShown() and card.npcID == vendor.npcID
end

local function ShowVendorTooltip(row)
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetText(row.vendor.place.name or L["A vendor"], 1, 1, 1)
    GameTooltip:AddLine(L["May have:"], 0.7, 0.7, 0.7)
    for i = 1, math.min(#row.vendor.finds, MAX_LISTED) do
        local find = row.vendor.finds[i]
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(ns.ResaleName(find.itemID) or "...", QualityColor(find.itemID))
        GameTooltip:AddLine(ns.ResaleDetail(find))
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(Saved().locked == row.vendor.npcID and L["|cff00ff00Click|r to let the card show the nearest again"]
        or L["|cff00ff00Click|r to keep it on the card until you've been there"], 0.8, 0.8, 0.8)
    GameTooltip:AddLine(L["|cff00ff00Right-click|r to ignore an item or this vendor, or mark it on the map"], 0.8, 0.8, 0.8)
    GameTooltip:Show()
end

local function StartListDrag() list:StartMoving() end
-- Kept by its top left corner, so it grows downwards.
local function PlaceList()
    local spot = Saved().list
    list:ClearAllPoints()
    if spot.left then
        list:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", spot.left, spot.top)
    else
        list:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -220)
    end
end
local function StopListDrag()
    list:StopMovingOrSizing()
    list:SetUserPlaced(false) -- we remember the spot ourselves
    local spot = Saved().list
    spot.left, spot.top = list:GetLeft(), list:GetTop()
    PlaceList()
end

local function CreateListRow()
    local UI = ns.UI
    local row = CreateFrame("Button", nil, list)
    row:SetHeight(LIST_ROW)
    row:RegisterForDrag("LeftButton")
    row:SetScript("OnDragStart", StartListDrag)
    row:SetScript("OnDragStop", StopListDrag)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local hover = UI.Rounded(row, "BACKGROUND", { 1, 1, 1, 0.045 })
    hover:Hide()
    row.onCard = UI.Rounded(row, "BACKGROUND", UI.C.goldDim)
    row.onCard:Hide()

    row.arrow = UI.Icon(row, "icon-arrow", 18, UI.C.gold)
    row.arrow:SetPoint("LEFT", 7, 0)
    row.distance = UI.Text(row, 11, UI.C.gold)
    row.distance:SetPoint("TOPRIGHT", -8, -6)
    row.distance:SetJustifyH("RIGHT")
    row.name = UI.Text(row, 12, UI.C.text)
    row.name:SetPoint("TOPLEFT", 33, -5)
    row.name:SetWidth(LIST_WIDTH - 16 - 33 - 70)
    row.name:SetWordWrap(false)
    row.profit = UI.Text(row, 11, UI.C.muted)
    row.profit:SetPoint("BOTTOMRIGHT", -8, 6)
    row.profit:SetJustifyH("RIGHT")
    row.good = UI.Text(row, 11, UI.C.muted)
    row.good:SetPoint("BOTTOMLEFT", 33, 6)
    row.good:SetWidth(LIST_WIDTH - 16 - 33 - 82)
    row.good:SetWordWrap(false)

    row:SetScript("OnEnter", function(self)
        hover:Show()
        ShowVendorTooltip(self)
    end)
    row:SetScript("OnLeave", function()
        hover:Hide()
        GameTooltip_Hide()
    end)
    row:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            OpenVendorMenu(self, self.vendor)
            return
        end
        local npcID = self.vendor.npcID
        if card and card.mode == "test" then card:Hide() end
        if Saved().locked == npcID then
            Saved().locked = nil
        else
            Saved().locked = npcID
            ShowCard(self.vendor, "locked")
        end
        Look()
        ShowVendorTooltip(self)
    end)
    return row
end

-- The arrows and distances, as you move.
local function UpdateListRows()
    local continent, north, west = Here()
    for _, row in ipairs(listRows) do
        if row:IsShown() then
            local place = row.vendor.place
            row.onCard:SetShown(IsOnCard(row.vendor))
            if continent == place.continent then
                local toNorth, toWest = place.north - north, place.west - west
                Aim(row.arrow, toNorth, toWest)
                local yards = math.floor(math.sqrt(toNorth * toNorth + toWest * toWest) + 0.5)
                if yards ~= row.yards then
                    row.yards = yards
                    row.distance:SetText((L["%d yards"]):format(yards))
                end
            else
                row.arrow:Hide()
            end
        end
    end
end

-- Fills in the vendors, or says why there are none.
local function ShowListed(vendors, note)
    local shown, y = math.min(#vendors, MAX_LISTED), LIST_HEADER
    for i = 1, shown do
        local row, vendor = listRows[i] or CreateListRow(), vendors[i]
        listRows[i] = row
        row.vendor, row.yards = vendor, nil
        row:SetPoint("TOPLEFT", 8, -y)
        row:SetPoint("TOPRIGHT", -8, -y)
        row.name:SetText((vendor.place.name or L["A vendor"])
            .. (#vendor.finds > 1 and "  |cff8a8b93" .. (L["%d goods"]):format(#vendor.finds) .. "|r" or ""))
        local best = vendor.finds[1]
        local name = ns.ResaleName(best.itemID)
        row.good:SetText(name or "...")
        row.good:SetTextColor(QualityColor(best.itemID))
        row.profit:SetText("|cff73d966+" .. Money(best.profit) .. "|r")
        row:Show()
        if GameTooltip:IsOwned(row) then ShowVendorTooltip(row) end -- another vendor may be here now
        y = y + LIST_ROW
    end
    for i = shown + 1, #listRows do listRows[i]:Hide() end
    if #vendors > shown then note = (L["and %d more"]):format(#vendors - shown) end
    list.note:SetShown(note ~= nil)
    if note then
        list.note:SetPoint("TOPLEFT", 14, -y - 2)
        list.note:SetText(note)
        y = y + math.ceil(list.note:GetStringHeight()) + 8
    end
    list.title:SetText(ns.db.resaleRange >= ANYWHERE and L["Worth reselling on this continent"]
        or (L["Worth reselling within %s"]):format(ns.ResaleRangeText()))
    list:SetHeight(y + 8)
    UpdateListRows()
end

local function CreateList()
    local UI = ns.UI
    local C = UI.C
    list = CreateFrame("Frame", "PocketGoblinResaleList", UIParent)
    list:SetFrameStrata("MEDIUM")
    list:SetClampedToScreen(true)
    list:SetWidth(LIST_WIDTH)
    list:EnableMouse(true)
    list:SetMovable(true)
    list:RegisterForDrag("LeftButton")
    list:SetScript("OnDragStart", StartListDrag)
    list:SetScript("OnDragStop", StopListDrag)
    list:Hide()
    UI.Rounded(list, "BACKGROUND", C.bg)
    UI.Rounded(list, "BORDER", C.windowBorder, "rounded-border")

    list.title = UI.Text(list, 12, C.gold)
    list.title:SetPoint("TOPLEFT", 14, -12)
    list.title:SetWidth(LIST_WIDTH - 14 - 60)
    list.title:SetWordWrap(false)
    list.note = UI.Text(list, 12, C.muted)
    list.note:SetWidth(LIST_WIDTH - 28)

    local function HeaderButton(iconName, size, right, tooltip, onClick)
        local button = CreateFrame("Button", nil, list)
        button:SetSize(24, 24)
        button:SetPoint("TOPRIGHT", right, -6)
        local icon = UI.Icon(button, iconName, size, C.muted)
        icon:SetPoint("CENTER")
        button:SetScript("OnEnter", function(self)
            UI.SetColor(icon, C.text)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(tooltip, 1, 1, 1)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", function()
            UI.SetColor(icon, C.muted)
            GameTooltip_Hide()
        end)
        button:SetScript("OnClick", onClick)
        return button
    end
    HeaderButton("icon-close", 11, -6, CLOSE or "Close", function() ns.ToggleResaleList(false) end)
    list.filter = HeaderButton("icon-filter", 14, -32, L["How near, and what to point out"], function(self)
        if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(self, function(_, root) ns.ResaleFilterMenu(root) end)
        end
    end)

    list.wait = 0
    list:SetScript("OnUpdate", function(self, elapsed)
        self.wait = self.wait - elapsed
        if self.wait > 0 then return end
        self.wait = 0.05
        UpdateListRows()
    end)
end

-- Opens or closes the list yourself; without open, whichever it isn't. One
-- you opened stays open, also after you log in again; otherwise it comes
-- and goes with the vendors in range (Look).
function ns.ToggleResaleList(open)
    if open == nil then open = not (list and list:IsShown()) end
    Saved().list.open = open or nil
    if open then
        wipe(Saved().closed.list)
        Look()
    else
        StayClosed("list")
        if list then list:Hide() end
    end
end

local function OpenList()
    if not list then CreateList() end
    if list:IsShown() then return end
    PlaceList()
    list:Show()
end

------------------------------------------------------------------------
-- Looking around
------------------------------------------------------------------------

-- The vendors in range; or none, and why. The second look for the nearest
-- one is only for the list you opened yourself.
local function FindVendors(say)
    if not ns.HasAuctionAddon() then return {}, L["This needs prices from Auctionator or TradeSkillMaster."] end
    if not Here() then return {}, L["This doesn't work in dungeons and battlegrounds."] end
    local vendors = VendorsNearby(ns.db.resaleRange, inRange)
    if vendors[1] or not say then return vendors end
    local nearest = ns.db.resaleRange < ANYWHERE and VendorsNearby(math.huge)[1]
    if nearest then
        return vendors, (L["No vendor in range has something worth reselling. The nearest that may is %s, %d yards away."])
            :format(nearest.place.name or L["A vendor"], nearest.distance + 0.5)
    end
    return vendors, L["No vendor on this continent is known to have something worth reselling that you can afford and "
        .. "don't have yet. The settings are on the Vendor page."]
end

-- Brings the card and the list up to date: runs every other second, and
-- when something changes.
local lookingOn = false
Look = function()
    local mine = Saved().list.open -- you opened the list yourself
    lookups, cutShort = LOOKUPS, false
    local vendors, note = {}, nil
    if mine or ns.db.resaleNearby or ns.db.resaleList then vendors, note = FindVendors(mine) end
    local locked = LockedVendor()
    if cutShort then -- more new prices than it looks up at once: the rest in a moment
        if mine and not (list and list:IsShown()) then
            OpenList()
            ShowListed({}, L["Looking up prices..."])
        end
        if not lookingOn then
            lookingOn = true
            C_Timer.After(0.1, function()
                lookingOn = false
                Look()
            end)
        end
        return
    end
    inRange = {}
    for _, vendor in ipairs(vendors) do inRange[vendor.npcID] = true end

    -- Nothing opens on its own in a fight or at a vendor, and what did is
    -- put away on a flight or as a ghost.
    local away = UnitOnTaxi("player") or UnitIsDeadOrGhost("player")
    local calm = not away and not InCombatLockdown() and not ns.IsMerchantOpen()

    if card and card:IsShown() and card.mode == "test" then
        if GetTime() - card.since > TEST_TIME then card:Hide() end
    elseif locked then
        ShowCard(locked, "locked")
    else
        local pick = ns.db.resaleNearby and not away and PickForCard(vendors)
        if pick and (calm or card and card:IsShown()) then
            ShowCard(pick, "near")
        elseif card then
            card:Hide()
        end
    end

    local open = mine
    if not mine and ns.db.resaleList and not away and vendors[1] then
        open = list and list:IsShown()
        for _, vendor in ipairs(calm and vendors or {}) do
            open = open or not IsClosedFor("list", vendor.npcID)
        end
    end
    if open then
        OpenList()
        ShowListed(vendors, note)
    elseif list then
        list:Hide()
    end
end

-- For /goblin debug.
function ns.DebugResale(add)
    local known, seen = 0, 0
    for _ in pairs(Places()) do known = known + 1 end
    for _ in pairs(Saved().vendors) do seen = seen + 1 end
    local continent, north, west = Here()
    lookups = math.huge
    add("Resale: at vendors %s, nearby %s within %d yards, from %d copper, %d%% and %s a day. Vendors known: %d, opened: %d.",
        ns.db.resale and "on" or "off", ns.db.resaleNearby and "on" or "off", ns.db.resaleRange, ns.db.resaleProfit,
        ns.db.resaleOdds, tostring(ns.db.resaleSold), known, seen)
    add("You're at %s, %s on continent %s. Sale odds %s. Vendors in range with something: %d.",
        north and ("%d"):format(north) or "?", west and ("%d"):format(west) or "?", tostring(continent),
        ns.KnowsSaleOdds() and "known" or "not known", #VendorsNearby(ns.db.resaleRange, nil, true))
end

------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("MERCHANT_SHOW")
frame:RegisterEvent("MERCHANT_UPDATE")
frame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        local now = time()
        for itemID, bought in pairs(Saved().bought) do
            if now - bought.time > KEEP_BOUGHT then saved.bought[itemID] = nil end
        end
        saved.quiet = nil -- from before the first release
        for _, closed in pairs(saved.closed) do
            for npcID, till in pairs(closed) do
                if till < now then closed[npcID] = nil end
            end
        end
        hooksecurefunc("BuyMerchantItem", OnBuy)
        C_Timer.After(10, function() C_Timer.NewTicker(CHECK_EVERY, Look) end) -- once the login has settled
    elseif event == "MERCHANT_SHOW" then
        announced = false
        if saved.locked and saved.locked == VendorID() then saved.locked = nil end
        if card and not (card.mode == "locked" and saved.locked) then card:Hide() end
        Remember()
        Announce()
    else -- MERCHANT_UPDATE: something may have sold out
        Remember()
    end
end)
