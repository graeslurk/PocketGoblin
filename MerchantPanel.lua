-- Pocket Goblin's panel next to the vendor window: a warning when another
-- addon also sells junk, a "Sell junk" button with what it would sell, the
-- vendor's goods worth reselling (Resale.lua), an auto-sell suggestion for
-- items you keep selling yourself, the items that wait for your OK before
-- they're sold, what you can buy back (a button each, or all at once), and
-- what this visit earned.

local ADDON_NAME, ns = ...
local L = ns.L

local WIDTH = 270
local HEADER_HEIGHT = 44
local WARNING_HEIGHT = 36  -- "also selling your junk" warning, when another addon does
local SELL_HEIGHT = 56     -- junk summary and the Sell junk button
local SUGGEST_HEIGHT = 104 -- "auto-sell this?" suggestion, when there is one
local SECTION_HEIGHT = 30  -- "BUY BACK" heading and the Buy back all button
local ROW_HEIGHT = 28
local ASK_ROW_HEIGHT = 42
local MAX_ASK_ROWS = 6
local MAX_RESALE_ROWS = 3
local MORE_HEIGHT = 20     -- "and 3 more" under the asked items
local FOOTER_HEIGHT = 36
local MAX_ROWS = 12 -- the vendor's buyback list holds 12 items

local panel
local rows = {}
local askRows = {}
local resaleRows = {}
local WARNING_COLOR = { 1, 0.6, 0.25, 1 }
local BORDER_COLOR = { 0.17, 0.17, 0.19, 1 }
local dismissed = false -- closed with the X for this vendor visit

local function QualityColor(quality)
    local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    return color and { color.r, color.g, color.b } or ns.UI.C.muted
end

local function CreateRow()
    local UI = ns.UI
    local row = CreateFrame("Frame", nil, panel)
    row:SetHeight(ROW_HEIGHT)
    row:EnableMouse(true)

    local hover = UI.Rounded(row, "BACKGROUND", { 1, 1, 1, 0.045 })
    hover:Hide()

    row.border = row:CreateTexture(nil, "ARTWORK", nil, 1)
    row.border:SetSize(22, 22)
    row.border:SetPoint("LEFT", 4, 0)
    row.icon = row:CreateTexture(nil, "ARTWORK", nil, 2)
    row.icon:SetSize(20, 20)
    row.icon:SetPoint("CENTER", row.border)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    row.buy = UI.CreateButton(row, L["Buy"], 48)
    row.buy:SetHeight(22)
    row.buy:SetPoint("RIGHT", -2, 0)
    row.buy:SetScript("OnClick", function() ns.BuyBack(row.sold) end)

    row.value = UI.Text(row, 11, UI.C.muted)
    row.value:SetPoint("RIGHT", row.buy, "LEFT", -6, 0)
    row.value:SetJustifyH("RIGHT")

    row.name = UI.Text(row, 12, UI.C.text)
    row.name:SetPoint("LEFT", row.border, "RIGHT", 6, 0)
    row.name:SetPoint("RIGHT", row.value, "LEFT", -6, 0)
    row.name:SetWordWrap(false)

    row:SetScript("OnEnter", function(self)
        hover:Show()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink(self.sold.link)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function()
        hover:Hide()
        GameTooltip_Hide()
    end)
    return row
end

local function UpdateRow(row, sold)
    row.sold = sold
    row.icon:SetTexture(select(5, C_Item.GetItemInfoInstant(sold.itemID)))
    local color = QualityColor(sold.quality)
    row.border:SetColorTexture(color[1], color[2], color[3], 0.9)
    local name = C_Item.GetItemInfo(sold.itemID) or (sold.link and sold.link:match("%[(.-)%]")) or "?"
    row.name:SetText(name .. (sold.count > 1 and ("  |cff8a8b93x" .. sold.count .. "|r") or ""))
    row.name:SetTextColor(color[1], color[2], color[3])
    row.value:SetText(GetMoneyString(sold.value, true))
end

-- A two-line row: the item's icon and name, and a line of details that
-- gets the row's full width, as the buttons (added by the caller) sit
-- level with the name.
local function CreateTallRow()
    local UI = ns.UI
    local row = CreateFrame("Frame", nil, panel)
    row:SetHeight(ASK_ROW_HEIGHT)
    row:EnableMouse(true)
    row.hover = UI.Rounded(row, "BACKGROUND", { 1, 1, 1, 0.045 })
    row.hover:Hide()

    row.border = row:CreateTexture(nil, "ARTWORK", nil, 1)
    row.border:SetSize(26, 26)
    row.border:SetPoint("LEFT", 4, 0)
    row.icon = row:CreateTexture(nil, "ARTWORK", nil, 2)
    row.icon:SetSize(24, 24)
    row.icon:SetPoint("CENTER", row.border)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.name = UI.Text(row, 12, UI.C.text)
    row.name:SetPoint("TOPLEFT", row.border, "TOPRIGHT", 6, 0)
    row.name:SetWordWrap(false)
    row.detail = UI.Text(row, 11, UI.C.muted)
    row.detail:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -6)
    row.detail:SetPoint("RIGHT", -2, 0)
    row.detail:SetWordWrap(false)

    row:SetScript("OnLeave", function()
        row.hover:Hide()
        GameTooltip_Hide()
    end)
    return row
end

-- A row for an item that waits for your OK: name, value and why it would
-- sell, with Keep and Sell buttons.
local function CreateAskRow()
    local UI = ns.UI
    local row = CreateTallRow()
    row.sell = UI.CreateButton(row, L["Sell"], 44, true)
    row.sell:SetHeight(22)
    row.sell:SetPoint("TOPRIGHT", -2, -3)
    row.sell:SetScript("OnClick", function() ns.SellJunk(true, true, { row.entry }) end)
    row.keep = UI.CreateButton(row, L["Keep"], 44)
    row.keep:SetHeight(22)
    row.keep:SetPoint("RIGHT", row.sell, "LEFT", -4, 0)
    row.keep:SetScript("OnClick", function() ns.SetFlag(row.entry.info.itemID, false) end)
    row.keep:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["Keep"], 1, 1, 1)
        GameTooltip:AddLine(L["Puts it on your keep list, so it's never sold or asked about again."], nil, nil, nil, true)
        GameTooltip:Show()
    end)
    row.keep:HookScript("OnLeave", GameTooltip_Hide)

    row.name:SetPoint("RIGHT", row.keep, "LEFT", -6, 0)
    row:SetScript("OnEnter", function(self)
        self.hover:Show()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetBagItem(self.entry.bag, self.entry.slot)
        GameTooltip:Show()
    end)
    return row
end

local function UpdateAskRow(row, entry, busy)
    row.entry = entry
    local info = entry.info
    row.icon:SetTexture(info.iconFileID)
    local color = QualityColor(info.quality)
    row.border:SetColorTexture(color[1], color[2], color[3], 0.9)
    local name = C_Item.GetItemInfo(info.itemID) or (info.hyperlink and info.hyperlink:match("%[(.-)%]")) or "?"
    row.name:SetText(name .. ((info.stackCount or 1) > 1 and ("  |cff8a8b93x" .. info.stackCount .. "|r") or ""))
    row.name:SetTextColor(color[1], color[2], color[3])
    row.detail:SetText(GetMoneyString(entry.value, true) .. "  |cff8a8b93" .. (ns.REASONS[entry.reason] or "") .. "|r")
    row.sell:SetEnabled(not busy)
    row.keep:SetEnabled(not busy)
end

-- A row for one of the vendor's goods that's worth reselling: what it
-- brings in, with a Buy button. The text keeps clear of the button and
-- wraps instead, so the row is as tall as it needs (UpdateResaleRow).
local RESALE_TEXT_LEFT, RESALE_BUTTON = 36, 46
local RESALE_TEXT_WIDTH = WIDTH - 16 - RESALE_TEXT_LEFT - RESALE_BUTTON - 8

local function CreateResaleRow()
    local row = CreateTallRow()
    row.buy = ns.UI.CreateButton(row, L["Buy"], RESALE_BUTTON - 2, true)
    row.buy:SetHeight(22)
    row.buy:SetPoint("RIGHT", -2, 0)
    row.buy:SetScript("OnClick", function() ns.BuyToResell(row.find) end)
    row.name:ClearAllPoints()
    row.name:SetPoint("TOPLEFT", RESALE_TEXT_LEFT, -5)
    row.detail:ClearAllPoints()
    row.detail:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -4)
    row.detail:SetSpacing(2)
    for _, text in ipairs({ row.name, row.detail }) do
        text:SetWidth(RESALE_TEXT_WIDTH)
        text:SetWordWrap(true)
    end
    row:SetScript("OnEnter", function(self)
        self.hover:Show()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetMerchantItem(self.find.index)
        ns.AddResaleTooltip(self.find)
        GameTooltip:Show()
    end)
    row:SetScript("OnMouseUp", function(self, button)
        if button == "RightButton" then ns.HideResale(self.find.itemID) end
    end)
    return row
end

local function UpdateResaleRow(row, find, busy)
    row.find = find
    local _, _, quality = C_Item.GetItemInfo(find.itemID)
    row.icon:SetTexture(select(5, C_Item.GetItemInfoInstant(find.itemID)))
    local color = QualityColor(quality)
    row.border:SetColorTexture(color[1], color[2], color[3], 0.9)
    row.name:SetText(ns.ResaleName(find.itemID) or "?")
    row.name:SetTextColor(color[1], color[2], color[3])
    row.detail:SetText(ns.ResaleDetail(find, true))
    row:SetHeight(math.max(ASK_ROW_HEIGHT, math.ceil(5 + row.name:GetStringHeight() + 4 + row.detail:GetStringHeight() + 5)))
    row.buy:SetEnabled(not busy and find.cost <= GetMoney())
end

local function CreatePanel()
    local UI = ns.UI
    local C = UI.C

    panel = CreateFrame("Frame", "PocketGoblinMerchantPanel", MerchantFrame, "BackdropTemplate")
    panel:SetWidth(WIDTH)
    panel:SetPoint("TOPLEFT", MerchantFrame, "TOPRIGHT", 6, 0)
    panel:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    panel:SetBackdropColor(0.047, 0.05, 0.058, 0.97)
    panel:SetBackdropBorderColor(BORDER_COLOR[1], BORDER_COLOR[2], BORDER_COLOR[3], 1)
    panel:EnableMouse(true)
    panel:Hide()
    panel:SetScript("OnShow", function() if ns.OnVendorPanelShown then ns.OnVendorPanelShown() end end)

    local logo = UI.Icon(panel, "emblem-mono", 22, C.gold)
    logo:SetPoint("TOPLEFT", 12, -11)
    local title = UI.Text(panel, 14, C.text)
    title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
    title:SetText("|cffd4a72cPocket|r Goblin")

    local close = CreateFrame("Button", nil, panel)
    close:SetSize(24, 24)
    close:SetPoint("TOPRIGHT", -8, -10)
    local closeIcon = UI.Icon(close, "icon-close", 12, C.muted)
    closeIcon:SetPoint("CENTER")
    close:SetScript("OnEnter", function() UI.SetColor(closeIcon, C.text) end)
    close:SetScript("OnLeave", function() UI.SetColor(closeIcon, C.muted) end)
    close:SetScript("OnClick", function()
        dismissed = true
        panel:Hide()
    end)

    local line = panel:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(C.gold[1], C.gold[2], C.gold[3], 0.45)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", 1, -HEADER_HEIGHT + 6)
    line:SetPoint("TOPRIGHT", -1, -HEADER_HEIGHT + 6)

    -- Warning: another addon sells junk here too. Hovering it explains.
    local warning = CreateFrame("Frame", nil, panel)
    warning:SetPoint("TOPLEFT", 8, -HEADER_HEIGHT - 2)
    warning:SetPoint("TOPRIGHT", -8, -HEADER_HEIGHT - 2)
    warning:SetHeight(WARNING_HEIGHT - 8)
    warning:EnableMouse(true)
    local tint = UI.Rounded(warning, "BACKGROUND", { WARNING_COLOR[1], WARNING_COLOR[2], WARNING_COLOR[3], 0.12 })
    local warningIcon = UI.Icon(warning, "icon-info", 14, WARNING_COLOR)
    warningIcon:SetPoint("LEFT", 8, 0)
    warning.text = UI.Text(warning, 12, WARNING_COLOR)
    warning.text:SetPoint("LEFT", warningIcon, "RIGHT", 6, 0)
    warning.text:SetPoint("RIGHT", -8, 0)
    warning.text:SetWordWrap(false)
    warning:SetScript("OnEnter", function(self)
        UI.SetColor(tint, { WARNING_COLOR[1], WARNING_COLOR[2], WARNING_COLOR[3], 0.2 })
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["Another addon sells your junk"], 1, 1, 1)
        GameTooltip:AddLine(ns.OTHER_SELLERS_PROBLEM, nil, nil, nil, true)
        GameTooltip:AddLine(" ")
        for _, seller in ipairs(self.sellers) do
            if seller.option then
                GameTooltip:AddDoubleLine(seller.name, ("\"%s\""):format(seller.option),
                    WARNING_COLOR[1], WARNING_COLOR[2], WARNING_COLOR[3], 1, 1, 1)
            else
                GameTooltip:AddLine(seller.name, WARNING_COLOR[1], WARNING_COLOR[2], WARNING_COLOR[3])
            end
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(ns.OtherSellersAdvice(#self.sellers), 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    warning:SetScript("OnLeave", function()
        UI.SetColor(tint, { WARNING_COLOR[1], WARNING_COLOR[2], WARNING_COLOR[3], 0.12 })
        GameTooltip_Hide()
    end)
    panel.warning = warning

    -- Sell: what would be sold, and a button to sell it now.
    local sellArea = CreateFrame("Frame", nil, panel)
    sellArea:SetHeight(SELL_HEIGHT)
    panel.sellArea = sellArea
    local junkLabel = UI.Text(sellArea, 11, C.muted)
    junkLabel:SetPoint("TOPLEFT", 14, -8)
    junkLabel:SetText(L["JUNK IN YOUR BAGS"])
    panel.junkText = UI.Text(sellArea, 13, C.text)
    panel.junkText:SetPoint("TOPLEFT", junkLabel, "BOTTOMLEFT", 0, -4)
    panel.junkText:SetWidth(WIDTH - 14 - 110)
    panel.junkText:SetWordWrap(false)

    panel.sell = UI.CreateButton(sellArea, L["Sell junk"], 96, true)
    panel.sell:SetHeight(28)
    panel.sell:SetPoint("TOPRIGHT", -12, -10)
    panel.sell:SetScript("OnClick", function() ns.SellJunk(true) end)

    -- Worth reselling: a heading over the vendor's goods that are.
    local resale = CreateFrame("Frame", nil, panel)
    resale:SetHeight(SECTION_HEIGHT)
    local resaleLine = resale:CreateTexture(nil, "ARTWORK")
    resaleLine:SetColorTexture(1, 1, 1, 0.06)
    resaleLine:SetHeight(1)
    resaleLine:SetPoint("TOPLEFT", 1, 0)
    resaleLine:SetPoint("TOPRIGHT", -1, 0)
    local resaleLabel = UI.Text(resale, 11, C.gold)
    resaleLabel:SetPoint("LEFT", 14, -1)
    resaleLabel:SetText(L["WORTH RESELLING"])
    resale.more = UI.Text(panel, 11, C.muted)
    panel.resale = resale

    -- Suggestion: an item you keep selling yourself (auto-sell it?) or keep
    -- buying back (keep it?), with yes and no buttons.
    local suggest = CreateFrame("Frame", nil, panel)
    suggest:SetHeight(SUGGEST_HEIGHT)
    local suggestLine = suggest:CreateTexture(nil, "ARTWORK")
    suggestLine:SetColorTexture(1, 1, 1, 0.06)
    suggestLine:SetHeight(1)
    suggestLine:SetPoint("TOPLEFT", 1, 0)
    suggestLine:SetPoint("TOPRIGHT", -1, 0)

    suggest.icon = suggest:CreateTexture(nil, "ARTWORK")
    suggest.icon:SetSize(20, 20)
    suggest.icon:SetPoint("TOPLEFT", 14, -10)
    suggest.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    suggest.name = UI.Text(suggest, 12, C.text)
    suggest.name:SetPoint("LEFT", suggest.icon, "RIGHT", 8, 0)
    suggest.name:SetPoint("RIGHT", -14, 0)
    suggest.name:SetWordWrap(false)
    suggest.text = UI.Text(suggest, 11, C.muted)
    suggest.text:SetPoint("TOPLEFT", suggest.icon, "BOTTOMLEFT", 0, -6)
    suggest.text:SetWidth(WIDTH - 28)

    suggest.yes = UI.CreateButton(suggest, L["Auto-sell"], 86, true)
    suggest.yes:SetHeight(24)
    suggest.yes:SetPoint("BOTTOMRIGHT", -12, 10)
    suggest.yes:SetScript("OnClick", function() ns.AnswerSuggestion(suggest.itemID, true, suggest.kind) end)
    suggest.no = UI.CreateButton(suggest, L["No thanks"], 86)
    suggest.no:SetHeight(24)
    suggest.no:SetPoint("RIGHT", suggest.yes, "LEFT", -6, 0)
    suggest.no:SetScript("OnClick", function() ns.AnswerSuggestion(suggest.itemID, false, suggest.kind) end)

    -- Hovering the item shows its tooltip.
    local itemHover = CreateFrame("Frame", nil, suggest)
    itemHover:SetPoint("TOPLEFT", suggest.icon)
    itemHover:SetPoint("BOTTOMRIGHT", suggest.name)
    itemHover:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(suggest.itemID)
        GameTooltip:Show()
    end)
    itemHover:SetScript("OnLeave", GameTooltip_Hide)
    panel.suggest = suggest

    -- Ask first: heading and Sell all button over the items that wait for your OK.
    local ask = CreateFrame("Frame", nil, panel)
    ask:SetHeight(SECTION_HEIGHT)
    local askLine = ask:CreateTexture(nil, "ARTWORK")
    askLine:SetColorTexture(1, 1, 1, 0.06)
    askLine:SetHeight(1)
    askLine:SetPoint("TOPLEFT", 1, 0)
    askLine:SetPoint("TOPRIGHT", -1, 0)
    local askLabel = UI.Text(ask, 11, C.muted)
    askLabel:SetPoint("LEFT", 14, -1)
    askLabel:SetText(L["WAITING FOR YOUR OK"])
    ask.sellAll = UI.CreateButton(ask, L["Sell all"], 70)
    ask.sellAll:SetHeight(20)
    ask.sellAll.label:SetFont(ask.sellAll.label:GetFont(), 11, "")
    ask.sellAll:SetPoint("RIGHT", -10, -1)
    -- The whole list as it stands, also the rows under "and 3 more".
    ask.sellAll:SetScript("OnClick", function() ns.SellJunk(true, true, ask.items) end)
    ask.sellAll:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["Sell all"], 1, 1, 1)
        GameTooltip:AddLine(L["Sells every item waiting for your OK, also those not listed here."], nil, nil, nil, true)
        GameTooltip:Show()
    end)
    ask.sellAll:HookScript("OnLeave", GameTooltip_Hide)
    ask.more = UI.Text(panel, 11, C.muted)
    panel.ask = ask

    -- Buy back: heading and Buy back all button over the list of sold items.
    panel.buyback = CreateFrame("Frame", nil, panel)
    panel.buyback:SetHeight(SECTION_HEIGHT)
    local divider = panel.buyback:CreateTexture(nil, "ARTWORK")
    divider:SetColorTexture(1, 1, 1, 0.06)
    divider:SetHeight(1)
    divider:SetPoint("TOPLEFT", 1, 0)
    divider:SetPoint("TOPRIGHT", -1, 0)
    panel.buybackLabel = UI.Text(panel.buyback, 11, C.muted)
    panel.buybackLabel:SetPoint("LEFT", 14, -1)
    panel.buybackLabel:SetText(L["BUY BACK"])

    panel.buyAll = UI.CreateButton(panel.buyback, L["Buy back all"], 96)
    panel.buyAll:SetHeight(20)
    panel.buyAll.label:SetFont(panel.buyAll.label:GetFont(), 11, "")
    panel.buyAll:SetPoint("RIGHT", -10, -1)
    panel.buyAll:SetScript("OnClick", function() ns.BuyBackAll(panel.items) end)
    panel.buyAll:HookScript("OnEnter", function(self)
        local total = 0
        for _, sold in ipairs(panel.items or {}) do total = total + sold.value end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["Buy back all"], 1, 1, 1)
        GameTooltip:AddLine(L["Buys back everything listed below."], nil, nil, nil, true)
        GameTooltip:AddDoubleLine(L["Total"], GetMoneyString(total, true), 0.7, 0.7, 0.7, 1, 1, 1)
        GameTooltip:Show()
    end)
    panel.buyAll:HookScript("OnLeave", GameTooltip_Hide)

    panel.visitLabel = UI.Text(panel, 11, C.muted)
    panel.visitLabel:SetPoint("BOTTOMLEFT", 14, 13)
    panel.visitLabel:SetText(L["SOLD THIS VISIT"])
    panel.visitTotal = UI.Text(panel, 13, C.text)
    panel.visitTotal:SetPoint("BOTTOMRIGHT", -14, 12)
    panel.visitTotal:SetJustifyH("RIGHT")

    -- In gamepad mode, a window of its own (Gamepad.lua). The cursor starts
    -- on the first thing there is to do; the border turns gold while it's on.
    ns.AddGamepadPanel(panel, MerchantFrame, function()
        if panel.sell:IsEnabled() then return panel.sell end
        for _, row in ipairs(askRows) do
            if row:IsVisible() then return row.sell end
        end
        if panel.suggest:IsVisible() then return panel.suggest.yes end
        if resaleRows[1] and resaleRows[1]:IsVisible() then return resaleRows[1].buy end
        if rows[1] and rows[1]:IsVisible() then return rows[1].buy end
    end, function(focused)
        local color = focused and C.gold or BORDER_COLOR
        panel:SetBackdropBorderColor(color[1], color[2], color[3], 1)
    end)
end

-- Shows the panel while a vendor is open (unless it's turned off or was
-- closed for this visit).
function ns.UpdateMerchantPanel()
    if not MerchantFrame then return end
    if not ns.IsMerchantOpen() then
        dismissed = false -- show again on the next visit
        if panel then panel:Hide() end
        return
    end
    if not ns.db.merchantPanel or dismissed then
        if panel then panel:Hide() end
        return
    end

    -- Newest sales first, as many as the buyback list can hold.
    local matches = ns.MatchBuybacks()
    local items = {}
    for _, visit in ipairs(ns.GetHistory()) do
        for i = #visit.items, 1, -1 do
            local sold = visit.items[i]
            if matches[sold] and #items < MAX_ROWS then items[#items + 1] = sold end
        end
    end
    if not panel then CreatePanel() end
    panel.items = items

    local busy = ns.IsSelling() or ns.IsBuyingBack()
    local count, money = ns.GetJunkSummary()
    if ns.IsSelling() then
        panel.sell.label:SetText(L["Selling..."])
        panel.sell:Disable()
    else
        panel.sell.label:SetText(L["Sell junk"])
        panel.sell:SetEnabled(count > 0 and not busy)
    end
    panel.junkText:SetText(count > 0
        and ("%d %s  |cff8a8b93-|r  %s"):format(count, count == 1 and "item" or "items", GetMoneyString(money, true))
        or L["Nothing to sell"])

    -- The warning, if another addon sells junk too, sits above selling.
    local y = HEADER_HEIGHT
    local sellers = ns.ConflictingSellers()
    local warning = panel.warning
    warning:SetShown(#sellers > 0)
    if #sellers > 0 then
        warning.sellers = sellers
        warning.text:SetText(#sellers == 1
            and (L["%s is also selling your junk"]):format(sellers[1].name)
            or (L["%d other addons are also selling your junk"]):format(#sellers))
        y = y + WARNING_HEIGHT
    end
    panel.sellArea:SetPoint("TOPLEFT", 0, -y)
    panel.sellArea:SetPoint("TOPRIGHT", 0, -y)
    y = y + SELL_HEIGHT

    -- The vendor's goods worth reselling, right under selling.
    local finds = ns.ResaleFinds()
    local resale = panel.resale
    local shownFinds = math.min(#finds, MAX_RESALE_ROWS)
    resale:SetShown(shownFinds > 0)
    resale.more:SetShown(#finds > shownFinds)
    if shownFinds > 0 then
        resale:SetPoint("TOPLEFT", 0, -y)
        resale:SetPoint("TOPRIGHT", 0, -y)
        y = y + SECTION_HEIGHT
        for i = 1, shownFinds do
            local row = resaleRows[i] or CreateResaleRow()
            resaleRows[i] = row
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 8, -y)
            row:SetPoint("TOPRIGHT", -8, -y)
            UpdateResaleRow(row, finds[i], busy)
            row:Show()
            y = y + row:GetHeight()
        end
        if #finds > shownFinds then
            resale.more:SetText((L["and %d more"]):format(#finds - shownFinds))
            resale.more:ClearAllPoints()
            resale.more:SetPoint("TOPLEFT", 14, -y - 3)
            y = y + MORE_HEIGHT
        end
        y = y + 6
    end
    for i = shownFinds + 1, #resaleRows do
        resaleRows[i]:Hide()
    end

    -- The suggestion, if there is one, sits between selling and buying back.
    local suggestID, suggestCount, suggestKind = ns.GetSuggestion()
    local suggest = panel.suggest
    suggest:SetShown(suggestID ~= nil)
    suggest:SetPoint("TOPLEFT", 0, -y)
    suggest:SetPoint("TOPRIGHT", 0, -y)
    if suggestID then
        local name, _, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(suggestID)
        local color = QualityColor(quality)
        suggest.itemID, suggest.kind = suggestID, suggestKind
        suggest.icon:SetTexture(icon)
        suggest.name:SetText(name)
        suggest.name:SetTextColor(color[1], color[2], color[3])
        local keep = suggestKind == "keep"
        suggest.yes.label:SetText(keep and L["Keep it"] or L["Auto-sell"])
        if keep then
            suggest.text:SetText(ns.GoblinVoice()
                and (L["Oi, you've bought this back from me %d times. Shall I keep my hands off it?"]):format(suggestCount)
                or (L["You've bought this back %d times after Pocket Goblin sold it. Keep it from now on?"]):format(suggestCount))
        else
            suggest.text:SetText(ns.GoblinVoice()
                and (L["Psst! You've hawked this %d times yourself. Shall I handle it from now on?"]):format(suggestCount)
                or (L["You've sold this yourself %d times. Auto-sell it from now on?"]):format(suggestCount))
        end
        y = y + SUGGEST_HEIGHT
    end

    -- Items that wait for your OK, between the suggestion and buying back.
    local asked = ns.GetAskedItems()
    local ask = panel.ask
    ask.items = asked -- what Sell all sells
    ask:SetShown(#asked > 0)
    ask.more:Hide()
    local shownAsked = math.min(#asked, MAX_ASK_ROWS)
    if #asked > 0 then
        ask:SetPoint("TOPLEFT", 0, -y)
        ask:SetPoint("TOPRIGHT", 0, -y)
        ask.sellAll:SetEnabled(not busy)
        y = y + SECTION_HEIGHT
        for i = 1, shownAsked do
            local row = askRows[i] or CreateAskRow()
            askRows[i] = row
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 8, -y)
            row:SetPoint("TOPRIGHT", -8, -y)
            UpdateAskRow(row, asked[i], busy)
            row:Show()
            y = y + ASK_ROW_HEIGHT
        end
        if #asked > shownAsked then
            ask.more:SetText((L["and %d more"]):format(#asked - shownAsked))
            ask.more:ClearAllPoints()
            ask.more:SetPoint("TOPLEFT", 14, -y - 3)
            ask.more:Show()
            y = y + MORE_HEIGHT
        end
        y = y + 6
    end
    for i = shownAsked + 1, #askRows do
        askRows[i]:Hide()
    end

    panel.buyback:SetShown(#items > 0)
    panel.buyback:SetPoint("TOPLEFT", 0, -y)
    panel.buyback:SetPoint("TOPRIGHT", 0, -y)
    if ns.IsBuyingBack() then
        panel.buyAll.label:SetText(L["Buying..."])
        panel.buyAll:Disable()
    else
        panel.buyAll.label:SetText(L["Buy back all"])
        panel.buyAll:SetEnabled(#items > 1 and not busy)
    end
    y = y + SECTION_HEIGHT

    for i, sold in ipairs(items) do
        local row = rows[i] or CreateRow()
        rows[i] = row
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 8, -y - (i - 1) * ROW_HEIGHT)
        row:SetPoint("TOPRIGHT", -8, -y - (i - 1) * ROW_HEIGHT)
        UpdateRow(row, sold)
        row.buy:SetEnabled(not busy)
        row:Show()
    end
    for i = #items + 1, #rows do
        rows[i]:Hide()
    end

    local visitTotal = 0
    local visit = ns.GetCurrentVisit()
    for _, sold in ipairs(visit and visit.items or {}) do
        if not sold.boughtBack then visitTotal = visitTotal + sold.value end
    end
    panel.visitTotal:SetText(visitTotal > 0 and GetMoneyString(visitTotal, true) or "0")
    local listHeight = #items > 0 and (SECTION_HEIGHT + #items * ROW_HEIGHT) or 0
    panel:SetHeight(y - SECTION_HEIGHT + listHeight + FOOTER_HEIGHT + 4)
    panel:Show()
    ns.RefreshGamepadPanel(panel)
end
