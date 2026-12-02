-- Raid Markers: marker wheels.
-- A ring of the eight icons that opens under the mouse. Two wheels:
--   unit wheel   double-click a mob, player or nameplate (out of combat) to mark your target
--   ground wheel Ctrl + double-click the world to pick a ground marker (needs a group)
-- Both also open from key bindings (Options > Key Bindings > Raid Markers), which is the
-- only way to open them in combat. Every marker button is a secure action button, and the
-- wheels are opened and closed by secure code, so nothing here is blocked in combat.
-- Cursor placement only happens out of combat; in combat the wheel opens where it was last.

local HAS_WORLD_MARKERS = type(ClearRaidMarker) == "function"

-- { world marker index, target icon index, name }, clockwise from the top
local MARKERS = {
    {8, 8, "Skull"}, {7, 5, "Moon"}, {6, 2, "Circle"}, {5, 1, "Star"},
    {4, 7, "Cross"}, {3, 3, "Diamond"}, {2, 4, "Triangle"}, {1, 6, "Square"},
}

local ICON_ART     = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_%d"
local DISC_ART     = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local WHEEL_SIZE   = 230
local RADIUS       = 76
local BUTTON_SIZE  = 46
local ICON_SMALL   = 32
local ICON_BIG     = 44
local CENTER_SIZE  = 52
local DRAG_PIXELS  = 6     -- a click that moved further than this was a camera drag
local PAIR_PIXELS  = 18    -- two clicks further apart than this are not a double-click

local OPEN_TIME    = 0.18   -- seconds for the wheel to grow open

local SIZES  = {0.35, 0.5, 0.7, 0.85, 1, 1.2, 1.4}
local SPEEDS = {0.25, 0.35, 0.5, 0.65}
local DEFAULT_SIZE, DEFAULT_SPEED = 0.5, 0.35   -- half the width, a quarter of the area

-- Secure snippet run before each wheel button's click: remember whether this is the press
-- or the release. The wheel closes on the release, so a click is never cut short.
local PRE_CLICK  = [[ self:SetAttribute("rbdown", down and 1 or nil) ]]
-- A right click does nothing but close, so it closes at once; a left click closes on the
-- release so the press that places the marker is never cut short.
local POST_CLICK = [[ if self:GetAttribute("rbdrag") then return end
if button == "RightButton" or not self:GetAttribute("rbdown") then owner:Hide() end ]]

local M = {}
RaidBarWheels = M

local wheels = {}
local pendingApply = false

-------------------------------------------------------------------------------
-- Settings
-------------------------------------------------------------------------------
local function Saved(key, default)
    local v = RaidBarDB and RaidBarDB[key]
    if v == nil then return default end
    return v
end

function M.IsEnabled()
    return not (RaidBarDB and RaidBarDB.wheelOff)
end

function M.GetSize()
    local v = tonumber(Saved("wheelSize", DEFAULT_SIZE)) or DEFAULT_SIZE
    return math.max(SIZES[1], math.min(SIZES[#SIZES], v))
end

function M.GetSpeed()
    local v = tonumber(Saved("wheelSpeed", DEFAULT_SPEED)) or DEFAULT_SPEED
    return math.max(SPEEDS[1], math.min(SPEEDS[#SPEEDS], v))
end

-- Next value in a list after the current one (wraps around)
local function NextIn(list, current)
    for i, v in ipairs(list) do
        if math.abs(v - current) < 0.001 then
            return list[i % #list + 1]
        end
    end
    return list[1]
end

function M.CycleSize()
    RaidBarDB.wheelSize = NextIn(SIZES, M.GetSize())
    M.Apply()
end

function M.CycleSpeed()
    RaidBarDB.wheelSpeed = NextIn(SPEEDS, M.GetSpeed())
end

function M.ToggleEnabled()
    RaidBarDB.wheelOff = M.IsEnabled() or nil
end

-- Wheel scale (protected frames can only be rescaled out of combat)
function M.Apply()
    if InCombatLockdown() then
        pendingApply = true
        return
    end
    pendingApply = false
    local s = M.GetSize()
    for _, w in pairs(wheels) do
        w:SetScale(s)
    end
end

-------------------------------------------------------------------------------
-- Helpers
-------------------------------------------------------------------------------
local function CanRead(v)
    if v == nil then return false end
    if canaccessvalue then return canaccessvalue(v) end
    return not (issecretvalue and issecretvalue(v))
end

local function Say(text)
    print("|cFFD8DDE6RaidBar:|r " .. text)
end

-- Put the wheel's centre under the mouse, kept fully on screen. Out of combat only.
local function PlaceAtCursor(wheel)
    if InCombatLockdown() then return end
    local cx, cy = GetCursorPosition()
    local ui = UIParent:GetEffectiveScale()
    if not cx or not cy or not ui or ui == 0 then return end
    local s = wheel:GetScale()
    if not s or s <= 0 then s = 1 end
    local half = (RADIUS + BUTTON_SIZE / 2) * s
    local x = math.max(half, math.min(UIParent:GetWidth() - half, cx / ui))
    local y = math.max(half, math.min(UIParent:GetHeight() - half, cy / ui))
    wheel:ClearAllPoints()
    wheel:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / s, y / s)
end

local function ShowTip(owner, title, sub)
    GameTooltip:SetOwner(owner, "ANCHOR_NONE")
    GameTooltip:SetPoint("TOP", owner, "BOTTOM", 0, -4)
    GameTooltip:SetText(title, 1, 1, 1)
    if sub then GameTooltip:AddLine(sub, 0.8, 0.8, 0.8, true) end
    GameTooltip:Show()
end

-------------------------------------------------------------------------------
-- Wheel construction
-------------------------------------------------------------------------------
-- Out of combat the wheel also closes from plain Lua, as a second route next to the secure
-- snippet (which is the only route in combat). A right click closes at once. A left click
-- closes on the phase the game acts on: the press with "cast on key down" on, otherwise the
-- release, so the marker has always been placed by then.
local function UseKeyDown()
    if GetCVarBool then
        return GetCVarBool("ActionButtonUseKeyDown") and true or false
    end
    return true
end

local function CloseAfterClick(btn, wheel)
    btn:HookScript("PostClick", function(self, button, down)
        if InCombatLockdown() or self:GetAttribute("rbdrag") then return end
        if button == "RightButton" then
            wheel:Hide()
        elseif (down and true or false) == UseKeyDown() then
            wheel:Hide()
        end
    end)
end

local function BuildWheel(name, isWorld)
    local w = CreateFrame("Frame", name, UIParent, "SecureHandlerBaseTemplate")
    w:SetSize(WHEEL_SIZE, WHEEL_SIZE)
    w:SetFrameStrata("DIALOG")
    w:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    w:Hide()
    w.isWorld = isWorld
    w.cells = {}
    wheels[name] = w

    -- Black circle behind the centre portrait
    local disc = w:CreateTexture(nil, "BACKGROUND")
    disc:SetTexture(DISC_ART)
    disc:SetPoint("CENTER")
    w.discSize = CENTER_SIZE + 12   -- a black ring behind the portrait only; the rest is clear
    disc:SetSize(w.discSize, w.discSize)
    disc:SetVertexColor(0, 0, 0, 0.95)
    w.disc = disc

    -- Click anywhere outside the wheel to close it (a full-screen secure button)
    local catcher = CreateFrame("Button", name .. "Outside", w, "SecureActionButtonTemplate")
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameLevel(w:GetFrameLevel() + 1)
    catcher:RegisterForClicks("AnyDown", "AnyUp")
    SecureHandlerWrapScript(catcher, "OnClick", w, PRE_CLICK, POST_CLICK)
    CloseAfterClick(catcher, w)

    local targetMacro = SLASH_TARGET_MARKER1 or "/tm"

    for i, m in ipairs(MARKERS) do
        local b = CreateFrame("Button", name .. "Icon" .. i, w, "SecureActionButtonTemplate")
        b:SetSize(BUTTON_SIZE, BUTTON_SIZE)
        b:SetFrameLevel(w:GetFrameLevel() + 5)
        local angle = (i - 1) * (2 * math.pi / #MARKERS)
        b.x, b.y = RADIUS * math.sin(angle), RADIUS * math.cos(angle)
        b:SetPoint("CENTER", w, "CENTER", b.x, b.y)
        b:RegisterForClicks("AnyDown", "AnyUp")

        if isWorld then
            b:SetAttribute("type1", "worldmarker")
            b:SetAttribute("marker", tostring(m[1]))
            b:SetAttribute("action1", "set")
        else
            b:SetAttribute("type1", "macro")
            b:SetAttribute("macrotext1", string.format("%s !%d", targetMacro, m[2]))
        end

        local icon = b:CreateTexture(nil, "ARTWORK")
        -- Anchored to the wheel, not the button, so the grow-open animation can slide it out
        -- from the centre (textures can be moved in combat; the protected buttons cannot)
        icon:SetPoint("CENTER", w, "CENTER", b.x, b.y)
        icon:SetSize(ICON_SMALL, ICON_SMALL)
        icon:SetTexture(string.format(ICON_ART, m[2]))
        b.icon = icon
        b.size = ICON_SMALL
        b.markerName = m[3]

        b:HookScript("OnEnter", function(self)
            self.hover = true
            ShowTip(self, self.markerName,
                isWorld and "Left click: place this ground marker. Right click: close."
                or "Left click: mark your target. Right click: close.")
        end)
        b:HookScript("OnLeave", function(self)
            self.hover = false
            GameTooltip:Hide()
        end)

        SecureHandlerWrapScript(b, "OnClick", w, PRE_CLICK, POST_CLICK)
        CloseAfterClick(b, w)
        w.cells[#w.cells + 1] = b
    end

    -- Centre: clears the target's icon (unit wheel, shows your target) or every ground marker
    local c = CreateFrame("Button", name .. "Center", w, "SecureActionButtonTemplate")
    c:SetSize(CENTER_SIZE, CENTER_SIZE)
    c:SetPoint("CENTER", w, "CENTER")
    c:SetFrameLevel(w:GetFrameLevel() + 5)
    c:RegisterForClicks("AnyDown", "AnyUp")
    c:SetAttribute("type1", "macro")
    if isWorld then
        c:SetAttribute("macrotext1", string.format("%s %s", SLASH_CLEAR_WORLD_MARKER1 or "/cwm", ALL or "all"))
    else
        c:SetAttribute("macrotext1", string.format("%s 0", targetMacro))
    end

    local face = c:CreateTexture(nil, "ARTWORK")
    face:SetPoint("CENTER", w, "CENTER")
    face:SetSize(CENTER_SIZE, CENTER_SIZE)
    pcall(function()
        local mask = c:CreateMaskTexture()
        mask:SetTexture(DISC_ART, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(face)
        face:AddMaskTexture(mask)
    end)
    c.face = face

    c:HookScript("OnEnter", function(self)
        ShowTip(self, isWorld and "Clear all ground markers" or "Clear target's icon",
            "Left click. Right click closes the wheel.")
    end)
    c:HookScript("OnLeave", function() GameTooltip:Hide() end)

    -- Hold the left button on the centre and drag to move the wheel out of the way (out of
    -- combat only; protected frames cannot be moved in combat). While dragging, the click
    -- action is switched off and the release does not close the wheel.
    w:SetMovable(true)
    w:SetClampedToScreen(true)
    c:RegisterForDrag("LeftButton")
    c:HookScript("OnDragStart", function(self)
        if InCombatLockdown() then return end
        self.dragging = true
        self:SetAttribute("rbdrag", 1)
        self:SetAttribute("type1", nil)
        GameTooltip:Hide()
        w:StartMoving()
    end)
    c:HookScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = false
        w:StopMovingOrSizing()
        -- The release's click is already past; give the action back a moment later
        C_Timer.After(0.1, function()
            if InCombatLockdown() then
                M.pendingRestore = M.pendingRestore or {}
                M.pendingRestore[self] = true
                return
            end
            self:SetAttribute("type1", "macro")
            self:SetAttribute("rbdrag", nil)
        end)
    end)
    SecureHandlerWrapScript(c, "OnClick", w, PRE_CLICK, POST_CLICK)
    CloseAfterClick(c, w)
    w.center = c

    w:HookScript("OnShow", function(self)
        self.openT = 0
        M.ApplyOpen(self, 0)
        M.RefreshCenter(self)
        M.StartAnimation()
    end)
    return w
end

-- The centre shows your target's portrait on the unit wheel, a clear icon otherwise
function M.RefreshCenter(w)
    local face = w.center and w.center.face
    if not face then return end
    if not w.isWorld and UnitExists("target") then
        face:SetTexCoord(0, 1, 0, 1)
        SetPortraitTexture(face, "target")
    else
        face:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
        face:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
end

-------------------------------------------------------------------------------
-- Icons grow smoothly under the mouse. This runs only while a wheel is open.
-------------------------------------------------------------------------------
-- Grow-open: 0..1 progress, a little overshoot at the end
local function Ease(t)
    if t >= 1 then return 1 end
    local c = 1.2
    local u = t - 1
    return 1 + (c + 1) * u * u * u + c * u * u
end

-- Scale and fade the wheel's pictures for opening progress t (0 = closed, 1 = open).
-- Only textures are touched, so this is safe in combat.
function M.ApplyOpen(w, t)
    local g = Ease(t)
    local alpha = math.min(1, t * 2.5)
    w.disc:SetSize(w.discSize * g, w.discSize * g)
    w.disc:SetAlpha(alpha)
    for _, b in ipairs(w.cells) do
        b.icon:ClearAllPoints()
        b.icon:SetPoint("CENTER", w, "CENTER", b.x * g, b.y * g)
        b.icon:SetSize(b.size * g, b.size * g)
        b.icon:SetAlpha(alpha)
    end
    local face = w.center.face
    face:SetSize(CENTER_SIZE * g, CENTER_SIZE * g)
    face:SetAlpha(alpha)
end

local animator = CreateFrame("Frame")
animator:Hide()
animator:SetScript("OnUpdate", function(self, elapsed)
    local anyShown = false
    local step = math.min(1, elapsed * 14)
    for _, w in pairs(wheels) do
        if w:IsShown() then
            anyShown = true
            local opening = (w.openT or 1) < 1
            if opening then
                w.openT = math.min(1, (w.openT or 0) + elapsed / OPEN_TIME)
            end
            local changed = opening
            for _, b in ipairs(w.cells) do
                local goal = b.hover and ICON_BIG or ICON_SMALL
                if b.size ~= goal then
                    local nextSize = b.size + (goal - b.size) * step
                    if math.abs(goal - nextSize) < 0.3 then nextSize = goal end
                    b.size = nextSize
                    changed = true
                end
            end
            if changed then
                M.ApplyOpen(w, w.openT or 1)
            end
        end
    end
    if not anyShown then self:Hide() end
end)

function M.StartAnimation()
    animator:Show()
end

-------------------------------------------------------------------------------
-- Key-binding buttons. The click opens or closes the wheel inside secure code, so they
-- work in combat. The mouseover one first targets what is under the mouse.
-------------------------------------------------------------------------------
local function BuildOpener(name, wheel, macro)
    local b = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
    b:SetSize(1, 1)
    b:RegisterForClicks("AnyDown", "AnyUp")
    if macro then
        b:SetAttribute("type", "macro")
        b:SetAttribute("macrotext", macro)
    end
    SecureHandlerWrapScript(b, "OnClick", wheel,
        [[ if down then if owner:IsShown() then owner:Hide() else owner:Show() end end ]])
    b:HookScript("PreClick", function(self, button, down)
        if down then
            PlaceAtCursor(wheel)
        end
    end)
    return b
end

local unitWheel = BuildWheel("RaidBarUnitWheel", false)
local groundWheel = HAS_WORLD_MARKERS and BuildWheel("RaidBarGroundWheel", true) or nil

BuildOpener("RaidBarWheelOpen", unitWheel)
BuildOpener("RaidBarWheelMouseover", unitWheel, "/target mouseover")
if groundWheel then
    BuildOpener("RaidBarGroundWheelOpen", groundWheel)
end

BINDING_HEADER_RAIDBAR = "Raid Markers"
_G["BINDING_NAME_CLICK RaidBarWheelOpen:LeftButton"] = "Marker wheel for current target (works in combat)"
_G["BINDING_NAME_CLICK RaidBarWheelMouseover:LeftButton"] = "Target mouseover and open marker wheel (works in combat)"
_G["BINDING_NAME_CLICK RaidBarGroundWheelOpen:LeftButton"] = "Ground marker wheel (works in combat)"

-------------------------------------------------------------------------------
-- Double-click on the game world (out of combat)
-------------------------------------------------------------------------------
local pressed = false
local pressX, pressY = 0, 0
local lastClickTime, lastClickX, lastClickY = 0, 0, 0

local function Distance(x1, y1, x2, y2)
    local dx, dy = x1 - x2, y1 - y2
    return math.sqrt(dx * dx + dy * dy)
end

-- Is the thing under the mouse the unit you have targeted? (the first click targets it)
local function MouseIsOverTarget()
    if not UnitExists("target") or not UnitExists("mouseover") then
        return false
    end
    local ok, same = pcall(UnitIsUnit, "mouseover", "target")
    if ok and CanRead(same) then
        return same and true or false
    end
    return true
end

local function OpenWheel(wheel)
    if InCombatLockdown() then return end
    for _, other in pairs(wheels) do
        if other ~= wheel and other:IsShown() then other:Hide() end
    end
    PlaceAtCursor(wheel)
    wheel:Show()
end

local function OnDoubleClick()
    if not M.IsEnabled() or InCombatLockdown() then return end
    if IsControlKeyDown() then
        if not groundWheel then return end
        if not IsInGroup() then
            Say("Ground markers need a party or raid.")
            return
        end
        OpenWheel(groundWheel)
    elseif MouseIsOverTarget() then
        OpenWheel(unitWheel)
    end
end

local function OnPress(button)
    if button == "LeftButton" then
        pressed = true
        pressX, pressY = GetCursorPosition()
    end
end

local function OnRelease(button)
    if button ~= "LeftButton" or not pressed then return end
    pressed = false
    -- Clicks on the wheel itself never count
    for _, w in pairs(wheels) do
        if w:IsShown() then
            lastClickTime = 0
            return
        end
    end
    local x, y = GetCursorPosition()
    if not x or Distance(x, y, pressX, pressY) > DRAG_PIXELS or InCombatLockdown() then
        lastClickTime = 0
        return
    end
    local now = GetTime()
    if lastClickTime > 0 and now - lastClickTime <= M.GetSpeed()
        and Distance(x, y, lastClickX, lastClickY) <= PAIR_PIXELS then
        lastClickTime = 0
        OnDoubleClick()
    else
        lastClickTime, lastClickX, lastClickY = now, x, y
    end
end

-- The game's global mouse events see every click, on the world, nameplates and unit frames
-- alike. If a client does not have them, fall back to clicks on the game world only.
local mouseEvents = CreateFrame("Frame")
local haveGlobalMouse = pcall(function()
    mouseEvents:RegisterEvent("GLOBAL_MOUSE_DOWN")
    mouseEvents:RegisterEvent("GLOBAL_MOUSE_UP")
end)
if haveGlobalMouse then
    mouseEvents:SetScript("OnEvent", function(_, event, button)
        if event == "GLOBAL_MOUSE_DOWN" then
            OnPress(button)
        else
            OnRelease(button)
        end
    end)
else
    WorldFrame:HookScript("OnMouseDown", function(_, button) OnPress(button) end)
    WorldFrame:HookScript("OnMouseUp", function(_, button) OnRelease(button) end)
end

-------------------------------------------------------------------------------
-- Commands and housekeeping
-------------------------------------------------------------------------------
-- kind: "unit" or "ground". Out of combat only; in combat use the key bindings.
function M.Toggle(kind)
    local wheel = (kind == "ground") and groundWheel or unitWheel
    if not wheel then
        Say("Ground markers are not available on this client.")
        return
    end
    if InCombatLockdown() then
        Say("In combat, open the wheel with its key binding (Options > Key Bindings > Raid Markers).")
        return
    end
    if wheel:IsShown() then
        wheel:Hide()
    else
        OpenWheel(wheel)
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_TARGET_CHANGED")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_TARGET_CHANGED" then
        if unitWheel:IsShown() then M.RefreshCenter(unitWheel) end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pendingApply then M.Apply() end
        if M.pendingRestore then
            for btn in pairs(M.pendingRestore) do
                btn:SetAttribute("type1", "macro")
                btn:SetAttribute("rbdrag", nil)
            end
            M.pendingRestore = nil
        end
    else
        M.Apply()
    end
end)
