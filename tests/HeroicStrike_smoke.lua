-- Developer-only regression smoke: late CDM loading and disable/spec transitions
-- must not lose an active proc or revive a disabled icon. WoW frames are simulated.
local frames = {}
local spec = 71
local proc = false
local queries = 0
local Frame = {}
Frame.__index = Frame

function Frame:RegisterEvent(event) self.events[event] = true end
function Frame:UnregisterEvent(event) self.events[event] = nil end
function Frame:UnregisterAllEvents() self.events = {} end
function Frame:SetScript(script, callback) self[script] = callback end
function Frame:HookScript(script, callback)
    local original = self[script]
    self[script] = function(...)
        if original then original(...) end
        callback(...)
    end
end
function Frame:SetSize(width, height) self.width, self.height = width, height end
function Frame:GetSize() return self.width, self.height end
function Frame:GetParent() return self.parent end
function Frame:SetParent(parent) self.parent = parent end
function Frame:GetEffectiveScale()
    return (self.scale or 1) * (self.parent and self.parent:GetEffectiveScale() or 1)
end
function Frame:SetAlpha(alpha) self.alpha = alpha end
function Frame:GetAlpha() return self.alpha or 1 end
function Frame:GetRect()
    local scale = self:GetEffectiveScale()
    local width, height = self.width * scale, self.height * scale
    if not self.point then return self.left or 0, self.bottom or 0, width, height end
    local point, relative, relativePoint, x, y = unpack(self.point)
    local l, b, w, h = relative:GetRect()
    local function offset(p, pw, ph)
        local ox = p:find("LEFT") and 0 or (p:find("RIGHT") and pw or pw / 2)
        local oy = p:find("BOTTOM") and 0 or (p:find("TOP") and ph or ph / 2)
        return ox, oy
    end
    local rx, ry = offset(relativePoint, w, h)
    local sx, sy = offset(point, width, height)
    return l + rx + (x or 0) * scale - sx, b + ry + (y or 0) * scale - sy, width, height
end
function Frame:SetFrameStrata() end
function Frame:SetFrameLevel() end
function Frame:GetFrameLevel() return 1 end
function Frame:ClearAllPoints() self.point = nil end
function Frame:SetPoint(...) self.point = {...} end
function Frame:SetShown(shown) self.shown = shown end
function Frame:Show() self.shown = true end
function Frame:Hide() self.shown = false end
function Frame:IsShown() return self.shown end
function Frame:IsVisible()
    return self.shown and (not self.parent or self.parent:IsVisible())
end
function Frame:CreateTexture()
    local texture = setmetatable({ parent = self, shown = true }, Frame)
    function texture:SetAllPoints() end
    function texture:SetTexCoord() end
    function texture:SetTexture(value) self.value = value end
    function texture:SetAtlas(value) self.atlas = value end
    self.textures = self.textures or {}
    self.textures[#self.textures + 1] = texture
    return texture
end
function Frame:CreateAnimationGroup()
    local group = {}
    function group:SetLooping() end
    function group:Play() self.playing = true end
    function group:Stop() self.playing = false end
    function group:IsPlaying() return self.playing == true end
    function group:CreateAnimation()
        local animation = {}
        for _, method in ipairs({ "SetFlipBookRows", "SetFlipBookColumns", "SetFlipBookFrames",
            "SetFlipBookFrameWidth", "SetFlipBookFrameHeight", "SetDuration" }) do
            animation[method] = function() end
        end
        return animation
    end
    self.animation = group
    return group
end
function CreateFrame(_, name, parent)
    local frame = setmetatable({ events = {}, shown = true, parent = parent }, Frame)
    frames[#frames + 1] = frame
    if name then _G[name] = frame end
    return frame
end
function hooksecurefunc(object, method, callback)
    local original = object[method]
    object[method] = function(...)
        original(...)
        callback(...)
    end
end
function UnitClass() return "Warrior", "WARRIOR" end
function GetSpecialization() return 1 end
function GetSpecializationInfo() return spec end
C_SpellBook = { IsSpellInSpellBook = function(spellID)
    queries = queries + 1
    return spellID == 1269383 and proc
end }
C_Spell = { GetSpellTexture = function() return 132282 end }
local pending = {}
C_Timer = { After = function(_, callback) pending[#pending + 1] = callback end }
local function flush()
    while #pending > 0 do table.remove(pending, 1)() end
end
local addon = { db = { heroicStrike = { enabled = false } } }
SlashCmdList = {}
function GetBuildInfo() return "12.1.0", "70000", "", 120100 end
assert(loadfile("Core.lua"))("MathWroQOL", addon)
function addon:RegisterFeature(feature) self.feature = feature end

local function fire(event, ...)
    for _, frame in ipairs(frames) do
        if frame.events[event] then frame.OnEvent(frame, event, ...) end
    end
end
local function loadViewer()
    BuffIconCooldownViewer = CreateFrame("Frame")
    BuffIconCooldownViewer.iconScale = 1
    BuffIconCooldownViewer:SetSize(600, 48)
    function BuffIconCooldownViewer:RefreshLayout() end
    fire("ADDON_LOADED", "Blizzard_CooldownViewer")
end

local chunk = loadfile("Features/HeroicStrike.lua")
if chunk then chunk("MathWroQOL", addon) end
assert(addon.feature, "Heroic Strike feature must register")
addon.feature:Initialize()
assert(not MathWroQOL_HeroicStrike and queries == 0, "disabled login must stay inert")

addon.db.heroicStrike.enabled = true
addon.feature:Apply()
proc = true
fire("SPELLS_CHANGED")
assert(not MathWroQOL_HeroicStrike, "missing CDM must not produce a detached icon")
loadViewer()
local icon = MathWroQOL_HeroicStrike
assert(icon and icon:IsVisible(), "late CDM loading must display an already-active proc")
assert(icon:GetRect() == 606, "unset placement must retain the native right-side default")
addon.db.heroicStrike.side = "left"
addon.feature:Apply()
assert(icon:GetRect() == -46, "Left must place the native companion outside the viewer's left edge")
addon.db.heroicStrike.side = "right"
addon.feature:Apply()
assert(icon:GetRect() == 606, "Right must restore the original native placement")
addon.db.heroicStrike.glowType = "classic"
addon.feature:Apply()
local glow = icon.textures[2]
assert(glow and glow:IsVisible() and glow.animation:IsPlaying(),
    "selecting a glow for an active proc must start a visible animation")
assert(glow.width == 50 and glow.height == 50, "native glow must fit the displayed icon")
addon.db.heroicStrike.glowType = "none"
addon.feature:Apply()
assert(icon:IsVisible() and not glow:IsVisible() and not glow.animation:IsPlaying(),
    "None must remove the glow without hiding an available proc")
addon.db.heroicStrike.glowType = "proc"
addon.feature:Apply()
assert(glow:IsVisible() and glow.animation:IsPlaying() and #icon.textures == 2,
    "changing glow style must reuse and restart the existing effect")

proc = false
fire("SPELLS_CHANGED")
assert(not icon:IsVisible(), "consuming Heroic Strike must hide its icon")
assert(not glow.animation:IsPlaying(), "consuming the proc must stop its glow")
proc = true
fire("SPELLS_CHANGED")
assert(icon:IsVisible(), "a subsequent proc must show again")
assert(glow:IsVisible() and glow.animation:IsPlaying(), "the next proc must restart its glow")
BuffIconCooldownViewer:Hide()
assert(not icon:IsVisible(), "hidden CDM must hide the companion")
assert(not glow:IsVisible(), "hidden native CDM must also hide the glow")
BuffIconCooldownViewer:Show()
assert(icon:IsVisible(), "showing CDM must restore a still-active proc")
BuffIconCooldownViewer.iconScale = 1.5
BuffIconCooldownViewer:RefreshLayout()
assert(icon.width == 60 and icon.height == 60, "CDM icon scaling must resize the companion")

spec = 72
fire("PLAYER_SPECIALIZATION_CHANGED", "player")
assert(not icon:IsVisible(), "leaving Arms must clear the icon even while the spell query is stale")
assert(not glow.animation:IsPlaying(), "leaving Arms must stop the proc glow")
spec = 71
fire("PLAYER_SPECIALIZATION_CHANGED", "player")
assert(icon:IsVisible(), "returning to Arms must resynchronize an available proc")

addon.db.heroicStrike.enabled = false
addon.feature:Apply()
local before = queries
fire("SPELLS_CHANGED")
fire("PLAYER_ENTERING_WORLD")
BuffIconCooldownViewer:RefreshLayout()
assert(not icon:IsVisible() and queries == before, "disabled events/hooks must not query or revive the icon")
assert(not glow.animation:IsPlaying(), "disabling the feature must stop its glow")
addon.db.heroicStrike.enabled = true
addon.feature:Apply()
assert(icon:IsVisible(), "re-enabling must restore an existing proc")

-- Ellesmere relocates native icons, leaving the Blizzard viewer's rect unrelated.
-- Docking to that rect or its iconScale reproduces the screenshot's gap/size mismatch.
local bar = CreateFrame("Frame")
bar:SetSize(300, 48)  -- Deliberately wider than its two visible icons.
bar.left, bar.bottom = 200, 100
local first = CreateFrame("Frame")
first:SetSize(48, 48)
first:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
local last = CreateFrame("Frame")
last.scale = 1.5
last:SetSize(32, 32)  -- Native scale and rendered size differ.
last:SetPoint("TOPLEFT", bar, "TOPLEFT", 50 / 1.5, 0)
local bd = { enabled = true, iconSize = 48, spacing = 2, iconShape = "none", growDirection = "CENTER" }
local buffIcons = { first, last }
-- Match the namespace exports in EllesmereUICooldownManager 10.0.7.
local eui = {
    ECME = { db = { profile = { cdmBars = { enabled = true } } } },
    cdmBarFrames = { buffs = bar },
    cdmBarIcons = { buffs = buffIcons },
    barDataByKey = { buffs = bd },
    _ecmeFC = {},
    EffectiveBarAlpha = function() return 0.7 end,
    ApplyShapeToCDMIcon = function(frame, shape, style)
        frame.shape, frame.borderSize = shape, style.borderSize
    end,
    _AuraCustomPoke = function() end,
    RefreshAuraCustomStyle = function() end,
}
EllesmereUI = {
    _ModuleNS = { EllesmereUICooldownManager = eui },
    PP = { mult = 1, CreateBorder = function() end },
}
fire("ADDON_LOADED", "EllesmereUICooldownManager")
fire("PLAYER_ENTERING_WORLD")
flush()
local left, bottom, width, height = icon:GetRect()
assert(icon:IsVisible() and left == 300 and bottom == 100 and width == 48 and height == 48,
    "Ellesmere 10.0.7 namespace exports must dock the companion to the rendered buff row")
assert(icon:GetParent() == bar and icon:GetAlpha() == 0.7, "companion must follow Ellesmere visibility and opacity")
bar:Hide()
assert(not icon:IsVisible(), "hiding Ellesmere must hide its companion")
bar:Show()
addon.db.heroicStrike.side = "left"
addon.feature:Apply()
left, bottom, width, height = icon:GetRect()
assert(left == 150 and bottom == 100 and width == 48 and height == 48,
    "Left must adjoin the first Ellesmere icon without changing the row")
addon.db.heroicStrike.side = "right"
addon.feature:Apply()
assert(icon:GetRect() == 300, "Right must restore the Ellesmere row's right edge")

-- Deferred provider layout: the notification precedes the final icon positions.
eui._AuraCustomPoke("buffs")
last:SetSize(40, 24)
last:SetPoint("TOPLEFT", bar, "TOPLEFT", 70 / 1.5, 0)
flush()
left, bottom, width, height = icon:GetRect()
assert(left == 332 and bottom == 112 and width == 60 and height == 36,
    "companion must follow settled provider geometry, including cropped/matched icon sizes")
assert(math.abs(glow.width - 84) < 0.0001 and math.abs(glow.height - 50.4) < 0.0001,
    "glow dimensions must follow the rendered rectangular Ellesmere icon")
addon.db.heroicStrike.glowType = "assist"
addon.feature:Apply()
assert(glow:IsVisible() and glow.animation:IsPlaying() and #icon.textures == 2,
    "Assisted Combat glow must work on Ellesmere without allocating another effect")

-- A settings-only appearance pass need not emit a layout notification.
last:SetSize(32, 32)
bd.iconShape, bd.borderSize = "cropped", 2
eui.RefreshAuraCustomStyle("buffs")
flush()
left, bottom, width, height = icon:GetRect()
assert(left == 320 and bottom == 100 and width == 48 and height == 48,
    "provider appearance changes must refresh the companion without a native layout event")
assert(icon.shape == "cropped" and icon.borderSize == 2, "the companion must pick up the provider's new style")
bd.iconShape = "none"

eui._ecmeFC[last] = { _cdStateShiftHidden = true }
eui._AuraCustomPoke("buffs")
flush()
left = icon:GetRect()
assert(left == 250, "shift-hidden icons must not leave a gap at the end of the visible row")
eui._ecmeFC[last] = nil
bd.growDirection = "LEFT"
addon.db.heroicStrike.side = "left"
eui._AuraCustomPoke("buffs")
flush()
left = icon:GetRect()
assert(left == 150, "explicit Left must remain at the left edge on a left-growing bar")
addon.db.heroicStrike.side = "right"
addon.feature:Apply()
assert(icon:GetRect() == 320, "explicit Right must use the right edge regardless of horizontal growth")
bd.growDirection = "DOWN"
bd.verticalOrientation = true
last:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, -50 / 1.5)
eui._AuraCustomPoke("buffs")
flush()
left, bottom = icon:GetRect()
assert(left == 200 and bottom == 0, "vertical bars must append below their final icon")
addon.db.heroicStrike.side = "left"
addon.feature:Apply()
left, bottom = icon:GetRect()
assert(left == 200 and bottom == 150, "Left must use the opposite end of a vertical Ellesmere row")
bd.growDirection = "UP"
addon.db.heroicStrike.side = "right"
addon.feature:Apply()
left, bottom = icon:GetRect()
assert(left == 200 and bottom == 150, "Right must use the upper growth end of an upward Ellesmere row")
bd.growDirection = "CENTER"
bd.verticalOrientation = false

-- An empty row retains stale bounds in Ellesmere; the companion becomes the row.
bar._acLiveW = 0
eui.cdmBarIcons.buffs = {}
eui._AuraCustomPoke("buffs")
flush()
left, bottom = icon:GetRect()
assert(left == 326 and bottom == 100, "empty centered buff row must center the companion, not append to stale bounds")
proc = false
fire("SPELLS_CHANGED")
eui._AuraCustomPoke("buffs")
flush()
assert(not icon:IsVisible(), "provider layout must not resurrect a consumed proc")
proc = true
fire("SPELLS_CHANGED")
assert(icon:IsVisible(), "new procs must remain visible on an empty Ellesmere row")

-- A disabled provider bar is not a reason to fall back to the misplaced native anchor.
bd.enabled = false
eui._AuraCustomPoke("buffs")
flush()
assert(not icon:IsVisible(), "disabled Ellesmere buff bar must suppress the companion")
bd.enabled = true
eui._AuraCustomPoke("buffs")
addon.db.heroicStrike.enabled = false
addon.feature:Apply()
before = queries
flush()
assert(not icon:IsVisible() and queries == before, "queued provider layout must stay inert after feature disable")

addon.db.heroicStrike.enabled = true
addon.feature:Apply()
eui.cdmBarIcons.buffs = nil
eui._AuraCustomPoke("buffs")
flush()
assert(not icon:IsVisible() and not glow.animation:IsPlaying(),
    "an enabled provider without a buff icon list must suppress the companion, not use an empty or native row")
eui.cdmBarIcons.buffs = buffIcons
last:SetPoint("TOPLEFT", bar, "TOPLEFT", 70 / 1.5, 0)
bar._acLiveW = 48
eui._AuraCustomPoke("buffs")
flush()
assert(icon:IsVisible() and icon:GetParent() == bar and glow.animation:IsPlaying(),
    "publishing the buff icon list again must restore the active proc on the provider")
local applyShape = eui.ApplyShapeToCDMIcon
eui.ApplyShapeToCDMIcon = nil
eui._AuraCustomPoke("buffs")
flush()
assert(not icon:IsVisible(), "missing provider styling must not fall back to a misplaced native icon")
eui.ApplyShapeToCDMIcon = applyShape
eui.ECME.db.profile.cdmBars.enabled = false
fire("PLAYER_ENTERING_WORLD")
assert(icon:IsVisible() and icon:GetParent() == BuffIconCooldownViewer and icon:GetAlpha() == 1,
    "turning off Ellesmere's CDM must restore the native companion")
print("HeroicStrike lifecycle smoke test: PASS")
