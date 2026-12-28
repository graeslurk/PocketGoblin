-- Controller Forever's own bag window (CF Bags, its ControllerForever_Bags
-- part), made for the controller:
--   * Pocket Goblin's icons on its item tiles (its own grey-junk coin gives
--     way to ours, as the game's does in the default bags);
--   * in More (Y) on an item: its sell rule (A changes it) and, for junk,
--     Destroy (A asks, A again destroys, as CF's own Disenchant asks);
--   * in Start's options: Open Containers and Destroy Cheapest Junk (which
--     lights the junk and asks in More);
--   * the same two as chips in the header, for the mouse and the touch screen.
-- CF has no way for other addons to add to the window, so this goes through
-- its own tables (ControllerForever.Kit and .Inv, as of Controller Forever
-- 4.2.7). Each piece checks they're as expected and stays out if they aren't,
-- and our code runs in pcall: an error in a window's code makes CF switch
-- that window off until a reload.

local _, ns = ...
local L = ns.L

local LAST_BAG = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
local ICON = "Interface\\AddOns\\PocketGoblin\\Media\\icon"
local RULE, DESTROY = "pocketgoblin_rule", "pocketgoblin_destroy" -- More's rows
local OPEN_ROW, DESTROY_ROW = "pocketgoblin_open", "pocketgoblin_destroyjunk" -- Start's options

local CF, Kit, Inv -- ControllerForever and its parts, once the bag window is there
local hooked = {} -- [piece] = true once it's in
local lastError

local function Try(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then lastError = tostring(err) end
    return ok, err
end

-- The bag window while it's open.
local function Live()
    local inst = Kit and Kit.live and Inv and Kit.live[Inv.ID]
    if inst and inst.open and inst.mode == "live" then return inst end
end

-- The game's own info for an item CF shows, if it's in your bags (not the
-- bank, and not the menu's sample items, which have made-up slots).
local function OwnItem(item)
    if type(item) ~= "table" then return nil end
    local bag, slot = item.bag, item.slot
    if type(bag) ~= "number" or type(slot) ~= "number" or bag < 0 or bag > LAST_BAG or slot < 1 then return nil end
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if info and info.itemID == item.itemID then return info end
end

local function Message(inst, text)
    if Kit.message then Kit.message(inst, text, Kit.COLOR and Kit.COLOR.light) end
end

------------------------------------------------------------------------
-- Icons on the item tiles
------------------------------------------------------------------------

local serial = 0 -- goes up when what the icons show may have changed
local painted = setmetatable({}, { __mode = "k" }) -- [tile button] = what it was painted for

-- After each draw of a grid of tiles (CF Bags, and its other windows that
-- show your bags' items): the same icons as on the default bags' slots. The
-- tile buttons are CF's own plain buttons, with the item's picture as .icon.
local function PaintGrid(grid)
    if not ns.db or type(grid) ~= "table" or type(grid.buttons) ~= "table" then return end
    for _, button in ipairs(grid.buttons) do
        local tile = button:IsShown() and button.tile
        local item = type(tile) == "table" and not tile.wide and tile.item
        local info = item and OwnItem(item)
        local key = info and table.concat({ serial, item.bag, item.slot, info.itemID, info.stackCount or 1,
            tostring(info.isLocked) }, ":") or "none"
        if painted[button] ~= key then
            painted[button] = key
            if info then
                ns.PaintItemOverlay(button, item.bag, item.slot)
            else
                ns.PaintItemOverlay(button, nil)
            end
        end
    end
end

local function HookGrid(grid)
    local class = type(grid) == "table" and getmetatable(grid)
    if hooked.grid or type(class) ~= "table" or type(class.draw) ~= "function" then return end
    hooked.grid = true
    hooksecurefunc(class, "draw", function(self) Try(PaintGrid, self) end)
    Try(PaintGrid, grid) -- it's drawn already
end

-- Repaints the open window's tiles next frame (once however often it's asked).
local repaintPending = false
local function Invalidate()
    serial = serial + 1
    if repaintPending then return end
    repaintPending = true
    C_Timer.After(0, function()
        repaintPending = false
        local inst = Live()
        if inst and inst.grid then Try(PaintGrid, inst.grid) end
    end)
end

-- CF puts a coin on grey items; with Pocket Goblin's icons on, ours say what
-- gets sold instead (a grey that's kept, like an upgrade, shows none).
local function HookTiles()
    local tileOf = Inv.tileOf
    if hooked.tiles or type(tileOf) ~= "function" then return end
    hooked.tiles = true
    Inv.tileOf = function(src, item, ...)
        local tile = tileOf(src, item, ...)
        Try(function()
            if ns.db and ns.db.showIcons and type(tile) == "table" and type(tile.marks) == "table"
                and tile.marks.junk and OwnItem(item) then
                tile.marks.junk = false
            end
        end)
        return tile
    end
end

------------------------------------------------------------------------
-- More (Y): the sell rule and Destroy
------------------------------------------------------------------------

-- What a press of A on the destroy row is about: the same item, same stack.
local function JobOf(target)
    return ("pocketgoblin:%d:%d:%d:%d"):format(target.bag, target.slot, target.itemID, target.count)
end

local function Armed(inst, job)
    local armed = Kit.armed and Kit.armed(inst)
    return type(armed) == "table" and armed.job == job
end

local function RuleRow(item, info)
    local db = ns.db
    local flag = db.items[info.itemID]
    local text, sub
    if flag == true then
        text, sub = L["Pocket Goblin: Auto-Sell List"], L["sold at every vendor - A takes it off"]
    elseif flag == false then
        text, sub = L["Pocket Goblin: Keep List"], L["never sold - A takes it off"]
    else
        local reason = ns.JunkReason(info, item.bag, item.slot)
        if reason and ns.AsksFirst(info, reason) then
            text, sub = L["Pocket Goblin: Asks First"], L["sold once you say yes at the vendor - A keeps it"]
        elseif reason then
            text, sub = L["Pocket Goblin: Sells It"], L["a junk rule sells it - A keeps it"]
        else
            text, sub = L["Pocket Goblin: Keeps It"], L["A puts it on your auto-sell list"]
        end
    end
    return { id = RULE, text = text, sub = sub, icon = ICON }
end

local function DestroyRow(inst, item)
    local target = ns.JunkTarget(item.bag, item.slot)
    -- (CF's favorites are never destroyed: it says so on them)
    if not target or (Inv.isFavorite and Inv.isFavorite(item)) then return nil end
    local armed = ns.db.destroyConfirm and Armed(inst, JobOf(target))
    local worth = target.value > 0 and L["junk worth %s"]:format(GetMoneyString(target.value, true))
        or L["junk worth nothing"]
    return { id = DESTROY, text = armed and L["Yes, Destroy It"] or L["Pocket Goblin: Destroy"],
        sub = ns.db.destroyConfirm and (worth .. " - " .. L["asks first"]) or worth,
        icon = "Interface\\Buttons\\UI-GroupLoot-Pass-Up", armed = armed }
end

-- Our rows go in after CF's row of the same kind: the sell rule after its
-- My Sell List, Destroy after its own Destroy.
local function InsertAfter(list, afterID, row)
    for i, choice in ipairs(list) do
        if choice.id == afterID then
            table.insert(list, i + 1, row)
            return
        end
    end
    list[#list + 1] = row
end

local function AddChoices(inst, list)
    if not ns.db or inst.mode ~= "live" or (inst.state and inst.state.bankRead) then return end
    local item = Inv.litItem(inst)
    local info = OwnItem(item)
    if not info or info.hasNoValue then return end
    InsertAfter(list, "selllist", RuleRow(item, info))
    if ns.db.destroyButton then
        local row = DestroyRow(inst, item)
        if row then InsertAfter(list, "destroy", row) end
    end
end

local function LitChoice(inst, more)
    local at = inst.state and inst.state.moreAt
    return at and more.choices(inst)[at]
end

-- A on the sell rule: it's sold or kept the other way from now on, or goes
-- back to the junk rules if it was on one of your lists.
local function ChangeRule(inst)
    local item = Inv.litItem(inst)
    local info = OwnItem(item)
    if not info then return end
    local flag = ns.db.items[info.itemID]
    if flag == true then
        ns.Unflag(info.itemID)
    elseif flag == false then
        ns.Unkeep(info.itemID)
    elseif ns.JunkReason(info, item.bag, item.slot) then
        ns.SetFlag(info.itemID, false)
    else
        ns.SetFlag(info.itemID, true)
    end
end

-- A on Destroy: asks first (unless that's turned off), then destroys it and
-- goes back to the bags, as CF's own Destroy does. Runs in the key press
-- (CF's key buttons are clicked by the key), which deleting needs.
local function DestroyLit(inst)
    local item = Inv.litItem(inst)
    local target = OwnItem(item) and ns.JunkTarget(item.bag, item.slot)
    if not target then return end
    local job = JobOf(target)
    if ns.db.destroyConfirm and not Kit.confirm(inst, job) then
        Kit.arm(inst, job)
        Message(inst, L["A again destroys it, B keeps it."])
        return
    end
    if Kit.disarm then Kit.disarm(inst) end
    Message(inst, nil)
    Kit.pop(inst)
    ns.DestroyItem(target)
end

local function HookMore(more)
    if hooked.more or type(more.choices) ~= "function" or type(more.onKey) ~= "function" then return end
    hooked.more = true

    local choices = more.choices
    more.choices = function(inst, ...)
        local list = choices(inst, ...)
        if type(list) == "table" then Try(AddChoices, inst, list) end
        return list
    end

    local onKey = more.onKey
    more.onKey = function(inst, key, ...)
        if key == "A" then
            local ok, done = Try(function()
                local choice = LitChoice(inst, more)
                if choice and choice.id == RULE then ChangeRule(inst) return true end
                if choice and choice.id == DESTROY then DestroyLit(inst) return true end
            end)
            if ok and done then return true end
        end
        return onKey(inst, key, ...)
    end

    local legend = more.legend
    if type(legend) == "function" then
        more.legend = function(inst, ...)
            local out = legend(inst, ...)
            Try(function()
                local choice = type(out) == "table" and LitChoice(inst, more)
                if not (choice and (choice.id == RULE or choice.id == DESTROY)) then return end
                for _, entry in ipairs(out) do
                    if entry.key == "A" then
                        entry.label = choice.id == RULE and L["Change"]
                            or choice.armed and L["Yes, Destroy"] or L["Destroy"]
                    elseif entry.key == "B" and choice.armed then
                        entry.label = L["No"]
                    end
                end
            end)
            return out
        end
    end

    -- (what Y has, in the X box's "Y has the rest" line)
    local main = Inv.views.main
    if main and type(main.MORE_WORDS) == "table" then
        main.MORE_WORDS[RULE] = L["Sell Rule"]
    end
end

------------------------------------------------------------------------
-- Start's options and the header's chips
------------------------------------------------------------------------

-- How many containers there are to open and junk to destroy, counted again
-- at most every quarter second (the header is drawn on every key press).
local counts = { at = -1 }
local function Counts()
    local now = GetTime()
    if counts.serial ~= serial or now - counts.at > 0.25 then
        counts.at, counts.serial = now, serial
        counts.open = #ns.FindContainers()
        local _, _, destroyable = ns.FindCheapestJunk()
        counts.junk = destroyable or 0
    end
    return counts
end

local function OpenContainer(inst)
    if Counts().open == 0 then
        Message(inst, L["Nothing to open."])
        return
    end
    ns.OpenNextContainer()
end

-- Lights the tile of the item in bag, slot; false if it isn't showing (a
-- search hides it).
local function LightSlot(inst, bag, slot)
    local grid = inst.grid
    for i, cell in ipairs(grid and grid.cells or {}) do
        local item = type(cell) == "table" and type(cell.tile) == "table" and cell.tile.item
        if type(item) == "table" and item.bag == bag and item.slot == slot then
            grid:focus(i)
            return true
        end
    end
    return false
end

-- Destroy Cheapest Junk: straight away if you turned the question off;
-- otherwise the junk is lit and More opens on its Destroy row, asking.
local function DestroyCheapest(inst)
    local target = ns.FindCheapestJunk()
    if not target then
        Message(inst, L["No junk to destroy."])
        return
    end
    if not ns.db.destroyConfirm then
        ns.DestroyItem(target)
        return
    end
    Kit.pop(inst) -- the options
    if not LightSlot(inst, target.bag, target.slot) then
        Message(inst, L["Your cheapest junk isn't showing: clear the search first."])
        return
    end
    Kit.push(inst, "more")
    local more = Inv.views.more
    for i, choice in ipairs(more.choices(inst)) do
        if choice.id == DESTROY then
            inst.state.moreAt = i
            Kit.arm(inst, JobOf(target))
            Message(inst, L["A again destroys it, B keeps it."])
            Kit.refresh(inst)
            return
        end
    end
    Kit.pop(inst)
    Message(inst, L["Pocket Goblin can't destroy that one here."])
end

local openRow = {
    id = OPEN_ROW,
    act = function(inst) Try(OpenContainer, inst) end,
    desc = L["Opens the next clam, sack, lockbox you've unlocked or other container in your bags, as Pocket "
        .. "Goblin's open button does. Press A again for the next one."],
}
local destroyRow = {
    id = DESTROY_ROW,
    act = function(inst) Try(DestroyCheapest, inst) end,
    desc = L["Destroys the junk worth the least, as Pocket Goblin's destroy button does: it lights the item "
        .. "and asks first, unless you turned that off. Junk worth more than your destroy limit is left alone."],
}

local function AddOptionRows(rows)
    if not ns.db then return end
    local c = Counts()
    local mine = {}
    if ns.db.openButton then
        openRow.name = L["Pocket Goblin: Open Containers"] .. " (" .. c.open .. ")"
        mine[#mine + 1] = { id = OPEN_ROW, name = openRow.name, spec = openRow, window = true }
    end
    if ns.db.destroyButton then
        destroyRow.name = L["Pocket Goblin: Destroy Cheapest Junk"] .. " (" .. c.junk .. ")"
        mine[#mine + 1] = { id = DESTROY_ROW, name = destroyRow.name, spec = destroyRow, window = true }
    end
    -- After the window's own jobs (Sort Bags, Bag Slots...), before its settings.
    local at = #rows + 1
    for i, row in ipairs(rows) do
        if row.header then at = i break end
    end
    for k, row in ipairs(mine) do table.insert(rows, at + k - 1, row) end
end

local function HookOptions(options)
    local rowsOf = options.rows
    if hooked.options or type(rowsOf) ~= "function" then return end
    hooked.options = true
    options.rows = function(...)
        local rows = rowsOf(...)
        if type(rows) == "table" then Try(AddOptionRows, rows) end
        return rows
    end
end

-- Chips are clicked with the mouse (or a tap on the Deck's screen); the
-- controller has the same two in Start's options.
local function AddChips(inst, info)
    if not ns.db or inst.mode ~= "live" or (inst.state and inst.state.bankRead) then return end
    -- (the Simple layout's small header has no chips)
    if type(info) ~= "table" or type(info.chips) ~= "table" or #info.chips == 0 then return end
    local c = Counts()
    if ns.db.openButton then
        info.chips[#info.chips + 1] = {
            text = L["Open Containers"] .. " (" .. c.open .. ")", dim = c.open == 0,
            onClick = function()
                if not Live() then return end
                ns.OpenNextContainer()
                Kit.refresh(inst)
            end,
        }
    end
    if ns.db.destroyButton then
        info.chips[#info.chips + 1] = {
            text = L["Destroy Junk"] .. " (" .. c.junk .. ")", dim = c.junk == 0,
            onClick = function()
                if not Live() then return end
                ns.DestroyCheapestJunk() -- asks in Pocket Goblin's own box, unless that's off
                Kit.refresh(inst)
            end,
        }
    end
end

local function HookHeader(main)
    local header = main.header
    if hooked.header or type(header) ~= "function" then return end
    hooked.header = true
    main.header = function(inst, ...)
        local info = header(inst, ...)
        Try(function()
            if not hooked.grid and inst.mode == "live" and inst.grid then HookGrid(inst.grid) end
            AddChips(inst, info)
        end)
        return info
    end
end

------------------------------------------------------------------------
-- Setup
------------------------------------------------------------------------

local function Setup()
    if hooked.all then return end
    CF = rawget(_G, "ControllerForever")
    Kit, Inv = type(CF) == "table" and CF.Kit, type(CF) == "table" and CF.Inv
    local views = type(Inv) == "table" and Inv.views
    if not (type(Kit) == "table" and type(views) == "table" and views.main and views.more and views.options
        and type(Inv.litItem) == "function" and type(Kit.arm) == "function" and type(Kit.confirm) == "function"
        and type(Kit.push) == "function" and type(Kit.pop) == "function" and type(Kit.refresh) == "function") then
        CF, Kit, Inv = nil, nil, nil
        return
    end
    hooked.all = true
    Try(HookTiles)
    Try(HookMore, views.more)
    Try(HookOptions, views.options)
    Try(HookHeader, views.main)
    local inst = Live()
    if inst and inst.grid then Try(HookGrid, inst.grid) end
end

-- Pocket Goblin's rules changed (OnRulesChanged): new icons, and the open
-- window's rows and chips say so.
function ns.RefreshControllerForever()
    if not hooked.all then return end
    Invalidate()
    local inst = Live()
    if inst then Try(Kit.refresh, inst) end
end

function ns.DebugControllerForever(add)
    if not rawget(_G, "ControllerForever") then return end
    local pieces = {}
    for _, piece in ipairs({ "tiles", "grid", "more", "options", "header" }) do
        if hooked[piece] then pieces[#pieces + 1] = piece end
    end
    add(("Controller Forever: bags window %s, hooked: %s%s"):format(hooked.all and "found" or "not found",
        #pieces > 0 and table.concat(pieces, ", ") or "nothing",
        lastError and (", last error: " .. lastError) or ""))
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
-- What the icons show can change without the window drawing again.
events:RegisterEvent("BAG_UPDATE_DELAYED")
events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
events:RegisterEvent("EQUIPMENT_SETS_CHANGED")
events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then
        if type(name) == "string" and name:find("^ControllerForever") then Setup() end
    elseif event == "PLAYER_LOGIN" then
        Setup()
    elseif hooked.all then
        Invalidate()
    end
end)
Setup()
