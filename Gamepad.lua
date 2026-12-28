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
