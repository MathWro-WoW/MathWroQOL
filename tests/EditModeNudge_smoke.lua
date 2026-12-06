-- Developer-only smoke test for native coordinate entry and EllesmereUI Unlock Mode.
-- This file is outside MathWroQOL.toc and is never loaded by the addon.

local frames = {}
local scheduled = {}
local enumerationCalls = 0
local scanCallbacks = 0
local registerUnlockElementsHook
local unlockListener
local unlockActive = true

local function newFrame(isMover)
    local frame = {}

    function frame:IsObjectType(kind)
        return isMover and kind == "Button"
    end

    function frame:HookScript(script, callback)
        self[script] = callback
    end

    if isMover then
        frame._barKey = "test"
        frame._bg = {}
        frame._brd = {}
    end

    return frame
end

for index = 1, 250 do
    frames[index] = newFrame(index == 100 or index == 250)
end

for index = 1, 249 do
    frames[index]._next = frames[index + 1]
end

function EnumerateFrames(previous)
    if previous then
        enumerationCalls = enumerationCalls + 1
        return previous._next
    end
    return frames[1]
end

C_Timer = {
    After = function(_, callback)
        scheduled[#scheduled + 1] = callback
    end,
}

EllesmereUI = {
    RegisterUnlockModeListener = function(_, _, listener)
        unlockListener = listener
    end,
    RegisterUnlockElements = function() end,
    IsUnlockModeActive = function() return unlockActive end,
}

function hooksecurefunc(target, method, callback)
    assert(target == EllesmereUI and method == "RegisterUnlockElements")
    registerUnlockElementsHook = callback
end

local addon = {
    db = { editModeNudge = { enabled = false, ellesmereEnabled = true } },
}

function addon:RegisterFeature(feature)
    self.feature = feature
end

assert(loadfile("Features/EditModeNudge.lua"))("MathWroQOL", addon)
assert(addon.feature, "EditModeNudge did not register")
addon.feature:Initialize()
assert(unlockListener, "unlock-mode listener was not registered")
assert(registerUnlockElementsHook, "unlock-element hook was not registered")

-- Only the WoW frame boundary is simulated; the callbacks under test come
-- from the feature, including focus transitions and the mover hooks.
local function noOp() end
local widget = {}
for method in ([[
    ClearAllPoints SetAlpha SetAutoFocus SetBackdrop SetBackdropBorderColor
    SetBackdropColor SetColorTexture SetFrameLevel SetFrameStrata SetJustifyH
    SetJustifyV SetMaxLetters SetPoint SetRotation SetSize SetTexCoord
    SetTextColor SetTextInsets SetTexture SetVertexColor
]]):gmatch("%S+") do
    widget[method] = noOp
end
function widget:SetScript(script, handler) self[script] = handler end
function widget:SetText(text) self.text = text end
function widget:GetText() return self.text end
function widget:SetAllPoints(target) self.anchor = target end
function widget:Show() self.shown = true end
function widget:Hide() self.shown = false end
function widget:HasFocus() return self.focused end
function widget:SetFocus()
    self.focused = true
    if self.OnEditFocusGained then self:OnEditFocusGained() end
end
function widget:ClearFocus()
    if not self.focused then return end
    self.focused = false
    self:OnEditFocusLost()
end
function widget:CreateTexture() return setmetatable({}, { __index = widget }) end
widget.CreateFontString = widget.CreateTexture

local overlay, xInput, xRow, xReset, right
function CreateFrame(kind, name, parent)
    local frame = setmetatable({}, { __index = widget })
    if name == "MathWroQOL_EditModeNudgeOverlay" then overlay = frame end
    if kind == "EditBox" and not xInput then xInput, xRow = frame, parent end
    if kind == "Button" and parent == xRow then xReset = frame end
    if kind == "Button" and parent == overlay then right = frame end
    return frame
end

UIParent = {
    GetWidth = function() return 1920 end,
    GetHeight = function() return 1080 end,
}
local shiftHeld, inCombat
function IsShiftKeyDown() return shiftHeld end
function InCombatLockdown() return inCombat end

local failures = 0
local function check(name, run)
    local ok, err = pcall(run)
    if not ok then
        failures = failures + 1
        io.stderr:write(name, ": ", err, "\n")
    end
end

local native = { x = 0, steps = 0 }
function native:GetCenter() return 960 + self.x, 540 end
function native:ProcessMovementKey(direction)
    self.steps = self.steps + 1
    assert(self.steps <= 64, "invalid coordinate exceeded the test's native movement step budget")
    local amount = shiftHeld and 10 or 1
    self.x = self.x + (direction == "RIGHT" and amount or -amount)
end
function native:GetPoint() error("native edit must not fall through to direct SetPoint") end

local first, second = frames[100], frames[250]
local function selectMover(mover)
    first._selected = mover == first
    second._selected = mover == second
end
for _, mover in ipairs({ first, second }) do
    mover.x = 0
    mover._coordFS = CreateFrame("Frame")
    function mover:UpdateCoordText()
        self._coordFS:SetText(("%d, 0"):format(self.x))
    end
    mover._cogBtn = newFrame(false)
    local providerCogClick = function() selectMover(mover) end
    mover._cogBtn.OnClick = providerCogClick
    function mover._cogBtn:HookScript(script, callback)
        local providerHandler = self[script]
        self[script] = function(button)
            providerHandler(button)
            callback(button)
        end
    end
end
function EllesmereUI._unlockNudge(dx, dy, mover)
    mover.x = mover.x + dx
end

unlockListener(true)
registerUnlockElementsHook()

while #scheduled > 0 do
    local callback = table.remove(scheduled, 1)
    enumerationCalls = 0
    scanCallbacks = scanCallbacks + 1
    callback()
    assert(enumerationCalls <= 100, "unlock-mover scan exceeded its per-callback frame budget")
end

assert(scanCallbacks == 6, "registration during a scan must schedule one complete rescan")
for _, index in ipairs({ 100, 250 }) do
    assert(frames[index].OnClick, "mover was not hooked")
    assert(frames[index].OnHide, "mover hide handler was not hooked")
end

unlockListener(true)
unlockListener(false)
assert(#scheduled == 1, "unlock close should leave only the invalidated callback")
enumerationCalls = 0
table.remove(scheduled, 1)()
assert(enumerationCalls == 0, "invalidated scan callback must not enumerate frames")

check("opening the second mover's cog switches overlay ownership", function()
    selectMover(first)
    first:OnClick()
    while #scheduled > 0 do table.remove(scheduled, 1)() end
    second._cogBtn:OnClick()
    right:OnClick()
    assert(first.x == 0 and second.x == 1 and overlay.anchor == second,
        "the second mover's cog must not leave the first mover as the nudge target")
end)

check("selection change during coordinate read rejects both movement targets", function()
    first.x, second.x = 0, 0
    selectMover(first)
    first:OnClick()
    while #scheduled > 0 do table.remove(scheduled, 1)() end
    xInput:SetFocus()
    xInput:SetText("12")
    local update = first.UpdateCoordText
    first.UpdateCoordText = function(self)
        update(self)
        second._cogBtn:OnClick()
    end
    local ok, err = pcall(xInput.ClearFocus, xInput)
    first.UpdateCoordText = update
    assert(ok, err)
    assert(first.x == 0 and second.x == 0, "a stale coordinate edit moved a provider target")
end)

check("stale button events are rejected before overlay refresh", function()
    first.x, second.x = 0, 0
    selectMover(first)
    first:OnClick()
    while #scheduled > 0 do table.remove(scheduled, 1)() end
    selectMover(second)
    right:OnClick()
    assert(first.x == 0 and second.x == 0, "a deselected mover still accepted an arrow click")
end)

check("cog changes discard coordinate text owned by the previous mover", function()
    first.x, second.x = 0, 20
    selectMover(first)
    first:OnClick()
    while #scheduled > 0 do table.remove(scheduled, 1)() end
    xInput:SetFocus()
    xInput:SetText("12")
    second._cogBtn:OnClick()
    xInput:ClearFocus()
    assert(first.x == 0 and second.x == 20 and xInput:GetText() == "20",
        "the pending edit must not apply to either mover after a cog changes selection")
end)

check("combat and a missing provider bridge do not move a selected mover", function()
    first.x = 0
    selectMover(first)
    first:OnClick()
    while #scheduled > 0 do table.remove(scheduled, 1)() end
    inCombat = true
    right:OnClick()
    inCombat = false
    assert(first.x == 0, "combat allowed a provider move")
    local nudge = EllesmereUI._unlockNudge
    EllesmereUI._unlockNudge = nil
    local ok, err = pcall(right.OnClick, right)
    EllesmereUI._unlockNudge = nudge
    assert(ok, err)
    assert(first.x == 0, "a missing movement bridge allowed a provider move")
end)

unlockActive = false
unlockListener(false)
local hooks = {}
EditModeSystemSettingsDialog = {}
EditModeManagerFrame = {}
local hookUnlock = hooksecurefunc
function hooksecurefunc(target, method, callback)
    if target == EllesmereUI then hookUnlock(target, method, callback) end
    hooks[method] = callback
end
addon.db.editModeNudge.enabled = true
addon.feature:Apply()
hooks.AttachToSystemFrame(nil, native)

local function enterCoord(text, submit)
    xInput:SetFocus()
    xInput:SetText(text)
    xInput[submit](xInput)
end

for _, submit in ipairs({ "ClearFocus", "OnEnterPressed" }) do
    for _, text in ipairs({ "99999999", "1e999", "-1e999", "nan", "1921" }) do
        check(submit .. " rejects " .. text, function()
            native.x, native.steps = 0, 0
            local ok, err = pcall(enterCoord, text, submit)
            if not ok then
                xInput:OnEscapePressed()
                error(err)
            end
            assert(native.x == 0 and native.steps == 0 and xInput:GetText() == "0",
                "invalid native coordinate did not revert without moving")
        end)
    end
end

check("a valid native target still rejects an excessive distance", function()
    native.x, native.steps = 10000, 0
    enterCoord("0", "ClearFocus")
    assert(native.x == 10000 and native.steps == 0 and xInput:GetText() == "10000",
        "resetting a far-off native frame must not run an unbounded movement loop")
end)

check("valid native input, reset and Shift-click retain native motion", function()
    native.x, native.steps = 0, 0
    enterCoord("12", "OnEnterPressed")
    enterCoord("8", "ClearFocus")
    assert(native.x == 8 and native.steps == 16, "valid native edits did not use native movement")
    shiftHeld = true
    right:OnClick()
    shiftHeld = false
    assert(native.x == 18 and native.steps == 17, "shift click must emit one native key step")
    xReset:OnClick()
    assert(native.x == 0 and xInput:GetText() == "0", "zero did not restore the native coordinate")
end)

check("LibEditMode uses its own motion rather than the native step limits", function()
    local custom = { x = 0, GetCenter = native.GetCenter }
    local selection = { parent = custom }
    local lib = {
        internal = {
            MoveParent = function(_, selected, dx)
                selected.parent.x = selected.parent.x + dx
            end,
        },
    }
    function LibStub(name)
        if name == "LibEditMode" then return lib end
    end
    addon.feature:AttachToFrame(custom, selection)
    enterCoord("2200", "OnEnterPressed")
    assert(custom.x == 2200 and xInput:GetText() == "2200",
        "LibEditMode did not receive the requested coordinate")
end)

assert(failures == 0, failures .. " nudge checks failed")

print("EditModeNudge smoke test: PASS")
