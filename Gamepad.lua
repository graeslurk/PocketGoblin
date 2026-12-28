-- Gamepad navigation: the game's own, with gamepad mode on (not ConsolePort).
--
-- It lays the bags out as a grid: a column for each x position, from left
-- to right. Buttons in the bag's title bar sit between the item columns, so
-- each became a column of its own, and moving right into the last item
-- column landed on them. Our title-bar buttons stay out of the grid, as the
-- game's own sort button does in gamepad mode.
--
-- They can still be reached: up from any slot in the top row goes to the
-- nearest of them, left and right move between them, and down goes back to
-- the top-row slot below. The game's A button in the bags only works on
-- item slots and the bag menu, so while one of ours is selected, A clicks
-- it instead (an override binding, like the game's own). While a dialog of
-- ours is open (the destroy confirmation), A confirms it, B cancels it and
-- Y flips its switch (Don't ask again).
--
-- All of it goes through the game's navigation helpers, which addons may
-- use only out of combat. Nothing here runs with gamepad mode off.

local ADDON_NAME, ns = ...

local kinds = {}    -- [button] = "jump" (reachable by the jumps above) or "ignore"
local marked = {}   -- [button] = true once left out of the grid
local jumpSlots = {} -- item slots we gave an "up" jump, to clear when the layout changes
local lastLayout    -- what the jumps were last set up for
local pending = false

local function Ready()
    return InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled()
        and SmartNavigation_MarkFrameIgnored and SmartNavigation_MarkFrameNonCollapsingScrollBoxElement
        and SmartNavigation_AddJumpNavigationOverride and SmartNavigation_ClearJumpNavigationOverridesInDirection
        and SMART_NAV_INPUT_DIRECTION and not InCombatLockdown()
end

local function CenterX(frame)
    return (frame:GetCenter())
end

-- Of frames (sorted left to right), the one nearest to x.
local function Nearest(frames, x)
    local best, bestDistance
    for _, frame in ipairs(frames) do
        local distance = math.abs(CenterX(frame) - x)
        if not best or distance < bestDistance then best, bestDistance = frame, distance end
    end
    return best
end

-- The bag window our buttons are on, its top-row item slots and our
-- reachable buttons there, both left to right; nil when there's nothing to link.
local function Layout()
    local frame
    if ContainerFrameCombinedBags and ContainerFrameCombinedBags:IsShown() then
        frame = ContainerFrameCombinedBags
    elseif ContainerFrame1 and ContainerFrame1:IsShown() then
        frame = ContainerFrame1
    end
    if not frame or not frame.EnumerateValidItems then return nil end

    local buttons = {}
    for button, kind in pairs(kinds) do
        if kind == "jump" and button:IsVisible() and button:GetParent() == frame and button:GetCenter() then
            buttons[#buttons + 1] = button
        end
    end
    local slots, top = {}, nil
    for _, slot in frame:EnumerateValidItems() do
        local slotTop = slot:IsVisible() and slot:GetTop()
        if slotTop and slot:GetCenter() then
            if not top or slotTop > top + 1 then
                top = slotTop
                slots = { slot }
            elseif math.abs(slotTop - top) <= 1 then
                slots[#slots + 1] = slot
            end
        end
    end
    if #buttons == 0 or #slots == 0 then return nil end
    local byX = function(a, b) return CenterX(a) < CenterX(b) end
    table.sort(buttons, byX)
    table.sort(slots, byX)
    return buttons, slots
end

-- Text that changes when the jumps would, so they're only set again then.
local function LayoutKey(buttons, slots)
    if not buttons then return "" end
    local parts = {}
    for _, frame in ipairs(buttons) do parts[#parts + 1] = tostring(frame) end
    parts[#parts + 1] = "|"
    for _, frame in ipairs(slots) do parts[#parts + 1] = tostring(frame) end
    return table.concat(parts, ",")
end

-- Marks our buttons and links the reachable ones to the top row. Called
-- after the bags open, close or change, and when our buttons show or hide.
function ns.UpdateGamepadNavigation()
    if not next(kinds) then return end
    if not Ready() then
        pending = true
        return
    end
    pending = false

    for button, kind in pairs(kinds) do
        if not marked[button] then
            SmartNavigation_MarkFrameIgnored(button)
            if kind == "jump" then
                -- Lets a jump select the button although it's left out of the grid.
                SmartNavigation_MarkFrameNonCollapsingScrollBoxElement(button)
            end
            marked[button] = true
        end
    end

    local buttons, slots = Layout()
    local key = LayoutKey(buttons, slots)
    if key == lastLayout then return end
    lastLayout = key

    local DIR = SMART_NAV_INPUT_DIRECTION
    for slot in pairs(jumpSlots) do
        SmartNavigation_ClearJumpNavigationOverridesInDirection(slot, DIR.UP)
        jumpSlots[slot] = nil
    end
    if not buttons then return end

    for _, slot in ipairs(slots) do
        SmartNavigation_AddJumpNavigationOverride(slot, DIR.UP, Nearest(buttons, CenterX(slot)))
        jumpSlots[slot] = true
    end
    for i, button in ipairs(buttons) do
        -- true: the cursor stays put (there's nothing further that way).
        SmartNavigation_AddJumpNavigationOverride(button, DIR.LEFT, buttons[i - 1] or true)
        SmartNavigation_AddJumpNavigationOverride(button, DIR.RIGHT, buttons[i + 1] or true)
        SmartNavigation_AddJumpNavigationOverride(button, DIR.UP, true)
        SmartNavigation_AddJumpNavigationOverride(button, DIR.DOWN, Nearest(slots, CenterX(button)))
    end
end

------------------------------------------------------------------------
-- A clicks the selected button
------------------------------------------------------------------------

local CONFIRM = GAMEPAD_FACE_BOTTOM or "PAD1" -- the A button
local CANCEL = GAMEPAD_FACE_RIGHT or "PAD2"   -- the B button
local TOGGLE = GAMEPAD_FACE_TOP or "PAD4"     -- the Y button
local selected -- our button the gamepad cursor is on, or nil
local dialog   -- { confirm =, cancel =, toggle = (optional) functions } while one is open, or nil
local bindingOwner = CreateFrame("Frame")

-- Buttons for the bindings to click; a binding can only click a named button.
local function KeyButton(name, onClick)
    local button = CreateFrame("Button", name, UIParent)
    button:Hide()
    button:SetScript("OnClick", onClick)
end
KeyButton("PocketGoblinGamepadClick", function()
    if selected and selected:IsVisible() and selected:IsEnabled() then selected:Click() end
end)
KeyButton("PocketGoblinGamepadConfirm", function() if dialog then dialog.confirm() end end)
KeyButton("PocketGoblinGamepadCancel", function() if dialog then dialog.cancel() end end)
KeyButton("PocketGoblinGamepadToggle", function() if dialog and dialog.toggle then dialog.toggle() end end)

-- Binds A (and B and Y) to whatever needs them now. Bindings can't change in
-- combat; leaving combat binds again (see below). Of two priority bindings
-- for a key, the one set last wins, so they're set again after the game
-- rebinds A or B (below).
local function BindKeys()
    if InCombatLockdown() then return end
    ClearOverrideBindings(bindingOwner)
    if dialog then
        SetOverrideBindingClick(bindingOwner, true, CONFIRM, "PocketGoblinGamepadConfirm")
        SetOverrideBindingClick(bindingOwner, true, CANCEL, "PocketGoblinGamepadCancel")
        if dialog.toggle then
            SetOverrideBindingClick(bindingOwner, true, TOGGLE, "PocketGoblinGamepadToggle")
        end
    elseif selected then
        SetOverrideBindingClick(bindingOwner, true, CONFIRM, "PocketGoblinGamepadClick")
    end
end

-- The bags' gamepad prompts bind A, B and Y again each time the cursor
-- moves, right after it lands on our button: take them back then.
hooksecurefunc("SetOverrideBindingClick", function(owner, _, key)
    if (selected or dialog) and (key == CONFIRM or key == CANCEL or key == TOGGLE) and owner ~= bindingOwner then
        BindKeys()
    end
end)

-- Whether the game's gamepad mode is on.
function ns.IsGamepadMode()
    return InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled() or false
end

-- The A ("confirm"), B ("cancel") or Y ("toggle") button's icon for the
-- controller in use, as text to put before a label; "" if the game doesn't say.
function ns.GamepadIcon(which)
    local key = (which == "cancel" and CANCEL) or (which == "toggle" and TOGGLE) or CONFIRM
    local ok, atlas = pcall(function()
        return InputIconTextureSetUtility.GetNormalActiveInputIconButtonTexture(key)
    end)
    if ok and atlas and CreateAtlasMarkup then return CreateAtlasMarkup(atlas, 18, 18) .. " " end
    return ""
end

-- While a dialog is open in gamepad mode, A calls confirm, B cancel and Y
-- toggle (if it has one). nil when it closes.
function ns.SetGamepadDialog(newDialog)
    if newDialog and not ns.IsGamepadMode() then newDialog = nil end
    if newDialog == dialog then return end
    dialog = newDialog
    BindKeys()
end

-- The game calls these when its gamepad cursor lands on a button or leaves it.
local function OnSmartNavSelect(button)
    selected = button
    BindKeys()
end
local function OnSmartNavDeselect(button)
    if selected == button then
        selected = nil
        BindKeys()
    end
end

-- A line for /goblin debug.
function ns.DebugGamepad(add)
    local on = InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled()
    local current = SmartNavigation and SmartNavigation.GetCurrentButton and SmartNavigation:GetCurrentButton()
    local function Name(frame)
        if not frame then return "none" end
        if frame == selected then return "ours" end
        return frame.GetName and frame:GetName() or tostring(frame)
    end
    add("Gamepad: mode %s, cursor on %s, ours selected %s, dialog %s, %s bound to %s, %d top-row jumps, waiting %s",
        tostring(on), Name(current), tostring(selected ~= nil), tostring(dialog ~= nil), CONFIRM,
        tostring(GetBindingAction and GetBindingAction(CONFIRM, true) or "?"), (function()
            local n = 0
            for _ in pairs(jumpSlots) do n = n + 1 end
            return n
        end)(), tostring(pending))
end

------------------------------------------------------------------------

-- button: one of our buttons on the default bags' title bar. reachable:
-- reachable from the top row and clicked with A (see above); otherwise
-- left out entirely.
function ns.HideFromGamepadNavigation(button, reachable)
    kinds[button] = reachable and "jump" or "ignore"
    if reachable then
        button.OnSmartNavSelect = OnSmartNavSelect
        button.OnSmartNavDeselect = OnSmartNavDeselect
        button:HookScript("OnHide", OnSmartNavDeselect) -- the bags closed with it selected
    end
    ns.UpdateGamepadNavigation()
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED") -- the navigation addon may load after us
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        -- The last moment bindings can change: give A and B back to the game
        -- for the fight, so they still work on the bags if the cursor moves on.
        ClearOverrideBindings(bindingOwner)
        return
    end
    if event == "PLAYER_REGEN_ENABLED" and (selected or dialog) then BindKeys() end
    if pending then ns.UpdateGamepadNavigation() end
end)

------------------------------------------------------------------------
-- Panels beside the game's windows, as windows of their own
------------------------------------------------------------------------
-- In gamepad mode the triggers (LT and RT) move between the windows on
-- screen, left to right. Our panels beside the vendor and the auction house
-- join that list while they show (the game lets an addon add its frames to
-- it), so RT moves onto a panel, the D-pad between its buttons, and A clicks
-- them. B goes back to the game's window, and the game's LT and RT icons
-- show under the panel next in line, as under its own windows.
--
-- A panel is a child of the game's window, whose cursor would find the
-- panel's buttons too: right from the vendor's items would then land on the
-- panel instead of turning the page. Marked as a section of its own, the
-- panel is left out of the window's cursor.
--
-- The game's helpers run these out of combat only. Nothing here runs with
-- gamepad mode off.

do
    local panels = {} -- [panel] = { window =, default =, onFocus =, listed =, visited =, marked =, hints = }
    local retrying = false

    local function Manager()
        return GamepadMode and GamepadMode.FrameControlsManager
    end

    local function Usable()
        return ns.IsGamepadMode() and Manager() and SmartNavigation
            and SmartNavigation_MarkFrameSubSection and not InCombatLockdown()
    end

    local function InList(manager, frame)
        for _, shown in ipairs(manager.shownFrames or {}) do
            if shown == frame then return true end
        end
        return false
    end

    -- The visible buttons on frame and inside it.
    local function Buttons(frame, found)
        for _, child in ipairs({ frame:GetChildren() }) do
            if child:IsVisible() then
                if child:IsObjectType("Button") then found[#found + 1] = child end
                Buttons(child, found)
            end
        end
        return found
    end

    -- Of the panel's visible buttons, the one nearest to frame.
    local function Nearest(panel, frame)
        local x, y = frame:GetCenter()
        if not x then return nil end
        local best, bestDistance
        for _, button in ipairs(Buttons(panel, {})) do
            local bx, by = button:GetCenter()
            if bx then
                local distance = (bx - x) ^ 2 + (by - y) ^ 2
                if not best or distance < bestDistance then best, bestDistance = button, distance end
            end
        end
        return best
    end

    -- The game's LT or RT icon under the panel; made the first time it's needed.
    local TEMPLATES = { left = "FrameLeftJumpHintTemplate", right = "FrameRightJumpHintTemplate" }
    local function ShowHint(panel, which, show)
        local info = panels[panel]
        local hint = info.hints[which]
        if hint == nil and show then
            local ok, made = pcall(CreateFrame, "Frame", nil, panel, TEMPLATES[which])
            hint = ok and made or false
            info.hints[which] = hint
        end
        if hint then hint:SetShown(show) end
    end

    local function Mark(panel, info)
        if info.marked then return end
        info.marked = true
        SmartNavigation_MarkFrameSubSection(panel, panel:GetName() or tostring(panel))
        -- The window's cursor may have found the panel's buttons already.
        if SmartNavigation:GetActiveFrame() == info.window then
            SmartNavigation:RefreshButtonGroups(info.window)
        end
    end

    local Retry
    -- Puts the panel in the game's list of windows, after its window (so
    -- the game focuses that one first), without focusing it.
    local function Add(panel)
        local info = panels[panel]
        if info.listed or not panel:IsVisible() or not ns.IsGamepadMode() then return end
        local manager = Manager()
        if not Usable() or not manager.isUIFocused or not InList(manager, info.window) then
            Retry()
            return
        end
        Mark(panel, info)
        info.listed = true
        manager:FrameShown(panel, false, false)
    end

    Retry = function()
        if retrying then return end
        retrying = true
        C_Timer.After(0.5, function()
            retrying = false
            for panel in pairs(panels) do Add(panel) end
        end)
    end

    local function Remove(panel)
        local info = panels[panel]
        info.visited = nil
        if info.onFocus then info.onFocus(false) end
        ShowHint(panel, "left", false)
        ShowHint(panel, "right", false)
        -- In a fight the game skips it, hidden, until it's taken out after (below).
        if not info.listed or InCombatLockdown() then return end
        info.listed = nil
        local manager = Manager()
        if manager then manager:FrameHidden(panel) end
    end

    -- B: out of the list and straight back in, unfocused, so the game
    -- focuses its first window again.
    local function Back(panel)
        local manager = Manager()
        if not panels[panel].listed or not manager or InCombatLockdown() then return false end
        manager:FrameHidden(panel)
        manager:FrameShown(panel, false, false)
        return true
    end

    -- The first time the panel is focused while it shows, the cursor starts
    -- on its main button.
    local function OnFocus(panel)
        local info = panels[panel]
        if info.onFocus then info.onFocus(true) end
        if info.visited then return end
        info.visited = true
        local button = info.default and info.default()
        if button and button:IsVisible() then SmartNavigation:SetTargetButtonForFrame(panel, button) end
    end

    -- panel: a frame of ours beside window (the vendor's or the auction
    -- house's), and a child of it. default: returns the button the cursor
    -- starts on, or nil. onFocus(focused): shows whether the panel is
    -- focused, or nil.
    function ns.AddGamepadPanel(panel, window, default, onFocus)
        panels[panel] = { window = window, default = default, onFocus = onFocus, hints = {} }
        -- The game calls these on the windows in its list.
        panel.FocusGamepad = function() OnFocus(panel) end
        panel.UnfocusGamepad = function() if onFocus then onFocus(false) end end
        panel.SmartNavigationCloseHandler = function() return Back(panel) end
        panel.ShowLeftJumpHint = function() ShowHint(panel, "left", true) end
        panel.HideLeftJumpHint = function() ShowHint(panel, "left", false) end
        panel.ShowRightJumpHint = function() ShowHint(panel, "right", true) end
        panel.HideRightJumpHint = function() ShowHint(panel, "right", false) end

        local function Later() C_Timer.After(0, function() Add(panel) end) end
        panel:HookScript("OnShow", Later)
        panel:HookScript("OnHide", function() Remove(panel) end)
        if panel:IsVisible() then Later() end
    end

    -- After the panel changed: if the cursor was on a button that's gone
    -- now, it moves to the nearest one left.
    function ns.RefreshGamepadPanel(panel)
        local info = panels[panel]
        if not info or not info.listed or InCombatLockdown() or not SmartNavigation
            or SmartNavigation:GetActiveFrame() ~= panel then
            return
        end
        SmartNavigation:RefreshButtonGroups(panel)
        local current = SmartNavigation:GetCurrentButton()
        if current and not current:IsVisible() then
            local button = Nearest(panel, current) or (info.default and info.default())
            if button then SmartNavigation:SetTargetButtonForFrame(panel, button) end
        end
    end

    -- A line for the debug output.
    function ns.DebugGamepadPanels(add)
        local manager = Manager()
        local parts = {}
        for panel, info in pairs(panels) do
            parts[#parts + 1] = ("%s %s%s"):format(panel:GetName() or "?",
                info.listed and "listed" or (panel:IsVisible() and "waiting" or "hidden"),
                manager and manager.focusedFrame == panel and ", focused" or "")
        end
        table.sort(parts)
        add("Gamepad panels: %s", #parts > 0 and table.concat(parts, "; ") or "none yet")
    end

    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:SetScript("OnEvent", function()
        for panel, info in pairs(panels) do
            if info.listed and not panel:IsVisible() then
                Remove(panel)
            else
                Add(panel)
            end
        end
    end)
end
