local _, addon = ...

-- Section registry — populated by the section modules at load time
local sections    = {}   -- ordered list: { racials, trinkets, consumables }
local sectionMap  = {}   -- keyed by name
local masqueGroups
local rebuildingSections = false
local DEFAULT_POSITIONS = {
    racials = { point = "CENTER", x = -220, y = 200 },
    trinkets = { point = "CENTER", x = 0, y = 200 },
    consumables = { point = "CENTER", x = 220, y = 200 },
    foodWater = { point = "CENTER", x = 220, y = 140 },
}

local CT = {
    name     = "combatTracker",
    sections = sectionMap,
    frames   = {},   -- { [name] = Frame }
}
-- Expose as addon.combatTracker so section files and Config.lua can reference it
addon.combatTracker = CT
CT.sections = sectionMap

-- ── Section registry ──────────────────────────────────────────────────────────

function CT:RegisterSection(def)
    table.insert(sections, def)
    sectionMap[def.name] = def
end

local function masqueEnabled()
    local db = addon.db.combatTracker
    return db.enabled and db.masque.enabled
end

local function registerButtonWithMasque(button, sectionName)
    local group = masqueGroups and masqueGroups[sectionName]
    if not group or button._masqueRegistered then return end
    button:SetNormalTexture("")
    group:AddButton(button, { Icon = button.icon, Cooldown = button.cooldown }, "Legacy", true)
    button._masqueRegistered = true
end

-- ── Shared button factory ─────────────────────────────────────────────────────

-- Creates a single icon button parented to UIParent.
-- Sections call this to grow their pool as needed.
function CT.CreateButton(sectionName)
    local btn = CreateFrame("Button", nil, UIParent)
    btn:SetSize(36, 36)
    btn:SetFrameLevel(5)

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints(btn)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)  -- trim default icon borders
    btn.icon = icon

    local cd = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
    cd:SetAllPoints(btn)
    cd:SetDrawBling(false)
    cd:SetDrawEdge(true)
    -- Built-in countdown text is shown by default; ApplyCooldownFont toggles it.
    cd:SetHideCountdownNumbers(false)
    btn.cooldown = cd

    -- Stack count label (bottom-right; used by sections that track item quantities)
    local countText = btn:CreateFontString(nil, "OVERLAY")
    countText:SetFont("Fonts\\FRIZQT__.TTF", 12, "OUTLINE")
    countText:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 2, 2)
    countText:SetJustifyH("RIGHT")
    countText:SetTextColor(1, 1, 1, 1)
    countText:Hide()
    btn.countText = countText

    btn._sectionName = sectionName
    if sectionName and masqueGroups and masqueEnabled() then
        local host = addon.db.combatTracker.frames[CT:GetHostKey(sectionName)]
        btn:SetSize(host.iconWidth, host.iconHeight)
        registerButtonWithMasque(btn, sectionName)
    end

    return btn
end

-- ── Shared font applicators ───────────────────────────────────────────────────

-- Applies the section's configured font/size to every button's stack countText.
function CT:ApplySectionFont(sectionName)
    local frameDb  = addon.db.combatTracker.frames[sectionName]
    local font     = frameDb.stackCountFont     or "Fonts\\FRIZQT__.TTF"
    local fontSize = frameDb.stackCountFontSize or 12
    local sec      = sectionMap[sectionName]
    if sec then
        for _, btn in ipairs(sec.buttons) do
            if btn.countText then
                btn.countText:SetFont(font, fontSize, "OUTLINE")
            end
        end
    end
end

-- Applies the section's cooldown text font/size and toggles the built-in
-- WoW countdown numbers on the CooldownFrameTemplate.
-- cdCountEnabled=true  → show countdown  → SetHideCountdownNumbers(false)
-- cdCountEnabled=false → hide countdown  → SetHideCountdownNumbers(true)
function CT:ApplyCooldownFont(sectionName)
    local frameDb  = addon.db.combatTracker.frames[sectionName]
    local enabled  = frameDb.cdCountEnabled ~= false
    local font     = frameDb.cdCountFont     or "Fonts\\FRIZQT__.TTF"
    local fontSize = frameDb.cdCountFontSize or 14
    local sec      = sectionMap[sectionName]
    if sec then
        for _, btn in ipairs(sec.buttons) do
            if btn.cooldown then
                btn.cooldown:SetHideCountdownNumbers(not enabled)
                -- CooldownFrameTemplate exposes the text as cooldown.cooldownText
                local t = btn.cooldown.cooldownText
                if t and t.SetFont then
                    t:SetFont(font, fontSize, "OUTLINE")
                end
            end
        end
    end
end

-- ── Shared cooldown updater ───────────────────────────────────────────────────

-- Duration objects carry restricted cooldown timing without exposing secret
-- numbers to addon code. The cooldown frame consumes the object directly.
function CT.UpdateButtonCooldownFromSpell(button, spellID)
    local duration = spellID and C_Spell.GetSpellCooldownDuration(spellID, true)
    if duration then
        button.cooldown:SetCooldownFromDurationObject(duration, true)
    else
        button.cooldown:Clear()
    end

    local sec = button._sectionName
    if sec then
        local desaturate = false
        if addon.db.combatTracker.frames[sec].desaturateOnCD and spellID then
            local info = C_Spell.GetSpellCooldown(spellID)
            desaturate = info and info.isActive and not info.isOnGCD
        end
        button.icon:SetDesaturated(desaturate == true)
    end
end

-- ── Merge helper ──────────────────────────────────────────────────────────────

local function sectionEnabled(key)
    local db = addon.db.combatTracker
    local parent = sectionMap[key].managedBy
    return db.enabled and db.frames[key].enabled and (not parent or db.frames[parent].enabled)
end

local function mergeRoute(key, target)
    return key ~= target and sectionMap[target] and not sectionMap[target].managedBy
        and not sectionMap[key].managedBy
end

local function eligibleTarget(key, target)
    return mergeRoute(key, target) and addon.db.combatTracker.frames[target].enabled
end

-- A saved route is usable only if the target has no eligible outgoing route.
-- Do not flatten chains or mutate saved preferences when a host is unavailable.
function CT:GetHostKey(key)
    local frames = addon.db.combatTracker.frames
    local target = frames[key].mergeInto
    if sectionEnabled(key) and eligibleTarget(key, target)
        and not eligibleTarget(target, frames[target].mergeInto) then
        return target
    end
    return key
end

function CT:CanMergeInto(key, target)
    if not eligibleTarget(key, target) then return false end
    if self:GetHostKey(key) == target then return true end
    if mergeRoute(target, addon.db.combatTracker.frames[target].mergeInto) then return false end
    -- Reject new merges from a host, even if a contributor is temporarily off.
    for _, sec in ipairs(sections) do
        if addon.db.combatTracker.frames[sec.name].mergeInto == key and mergeRoute(sec.name, key) then
            return false
        end
    end
    return true
end

-- ── Layout engine ─────────────────────────────────────────────────────────────

-- Positions all icons that belong to the host frame `key`.
-- Includes icons from sections that have mergeInto == key.
-- Called by section:RebuildIcons() and CT:Apply().
function CT:LayoutSection(key)
    if rebuildingSections then return end

    local db      = addon.db.combatTracker
    local frameDb = db.frames[key]
    local frame   = self.frames[key]
    if not frame or not sectionEnabled(key) or self:GetHostKey(key) ~= key then return end

    local masqueOn = masqueGroups and masqueEnabled()

    -- Collect icons: host section first, then merged-in sections in registration order
    local icons = {}
    local hostSec = sectionMap[key]
    if hostSec then
        for _, btn in ipairs(hostSec:GetIcons()) do
            table.insert(icons, btn)
        end
    end
    for _, sec in ipairs(sections) do
        if sec.name ~= key and self:GetHostKey(sec.name) == key then
            for _, btn in ipairs(sec:GetIcons()) do
                table.insert(icons, btn)
            end
        end
    end

    local w        = frameDb.iconWidth
    local h        = frameDb.iconHeight
    local layout   = frameDb.layout
    local cols     = frameDb.gridCols
    local growDir  = frameDb.growDirection or "growRight"
    local padding  = 2

    -- Compute new frame size
    local newW, newH
    if #icons > 0 then
        local totalCols, totalRows
        if layout == "horizontal" then
            totalCols, totalRows = #icons, 1
        elseif layout == "vertical" then
            totalCols, totalRows = 1, #icons
        else
            totalCols = math.min(#icons, cols)
            totalRows = math.ceil(#icons / cols)
        end
        newW = totalCols * w + (totalCols - 1) * padding
        newH = totalRows * h + (totalRows - 1) * padding
    else
        newW, newH = w, h
    end

    -- Convert a centered position (including a reset) using its new footprint.
    -- After that conversion, keep the chosen growth edge stable across resizes.
    local wasCentered = frameDb.point == "CENTER"
    if wasCentered then frame:SetSize(newW, newH) end
    local scW, scH = UIParent:GetWidth(), UIParent:GetHeight()
    local stableAnchor, stableX, stableY
    if growDir == "growLeft" then
        stableAnchor = "TOPRIGHT"
        stableX = (frame:GetRight() or (scW/2 + (frameDb.x or 0) + 18)) - scW
        stableY = (frame:GetTop()   or (scH/2 + (frameDb.y or 0) + 18)) - scH
    elseif growDir == "growUp" then
        stableAnchor = "BOTTOMLEFT"
        stableX = frame:GetLeft()   or (scW/2 + (frameDb.x or 0) - 18)
        stableY = frame:GetBottom() or (scH/2 + (frameDb.y or 0) - 18)
    elseif growDir == "centerH" or growDir == "centerV" then
        stableAnchor = "CENTER"
        local cx, cy = frame:GetCenter()
        if cx and cy then
            stableX = cx - scW/2
            stableY = cy - scH/2
        else
            stableX = frameDb.x or 0
            stableY = frameDb.y or 0
        end
    else  -- growRight, growDown (anchor top-left edge)
        stableAnchor = "TOPLEFT"
        stableX = frame:GetLeft() or (scW/2 + (frameDb.x or 0) - 18)
        stableY = (frame:GetTop() or (scH/2 + (frameDb.y or 0) + 18)) - scH
    end

    -- Position icons relative to the appropriate frame corner
    for i, btn in ipairs(icons) do
        btn:SetSize(w, h)
        btn:ClearAllPoints()
        local col, row
        if layout == "horizontal" then
            col, row = i - 1, 0
        elseif layout == "vertical" then
            col, row = 0, i - 1
        else  -- "grid"
            col = (i - 1) % cols
            row = math.floor((i - 1) / cols)
        end

        if growDir == "growLeft" then
            -- Anchor icons from the right edge; col=0 is rightmost
            btn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -(col * (w + padding)), -(row * (h + padding)))
        elseif growDir == "growUp" then
            -- Anchor icons from the bottom edge; row=0 is bottommost
            btn:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", col * (w + padding), row * (h + padding))
        else
            btn:SetPoint("TOPLEFT", frame, "TOPLEFT", col * (w + padding), -(row * (h + padding)))
        end

        if masqueOn and btn._masqueRegistered then
            masqueGroups[btn._sectionName]:ReSkin(btn)
        end
    end

    -- Resize and re-anchor at the stable edge so icons don't drift when count changes
    if not wasCentered then frame:SetSize(newW, newH) end
    frame:ClearAllPoints()
    frame:SetPoint(stableAnchor, UIParent, stableAnchor, stableX, stableY)
    frame:SetClampedToScreen(true)
    frameDb.point = stableAnchor
    frameDb.x     = math.floor(stableX + 0.5)
    frameDb.y     = math.floor(stableY + 0.5)
end

local FONT_OPTIONS = {
    { text = "Friz Quadrata (Default)", value = "Fonts\\FRIZQT__.TTF" },
    { text = "Arial Narrow", value = "Fonts\\ARIALN.TTF" },
    { text = "Morpheus", value = "Fonts\\MORPHEUS.TTF" },
    { text = "Skurri", value = "Fonts\\skurri.TTF" },
}

local function canEditSection(key)
    return sectionEnabled(key) and not InCombatLockdown()
end

function CT:UpdateSectionFrameSettings(frame, key, LibEditMode)
    local db = addon.db.combatTracker
    local textSections = { key }
    for _, sec in ipairs(sections) do
        if sec.name ~= key and self:GetHostKey(sec.name) == key then
            table.insert(textSections, sec.name)
        end
    end

    local selected = frame._ctTextSection or key
    local valid = false
    for _, sectionKey in ipairs(textSections) do
        if sectionKey == selected then valid = true break end
    end
    if not valid then
        selected = key
        frame._ctTextSection = key
    end

    local function getTextKey()
        return frame._ctTextSection or key
    end

    local function refreshDialog()
        LibEditMode:RefreshFrameSettings(frame)
    end

    local settings = {
        {
            kind = LibEditMode.SettingType.Slider, name = "Icon width", default = 36,
            minValue = 16, maxValue = 80, valueStep = 1,
            disabled = function() return not canEditSection(key) end,
            get = function() return db.frames[key].iconWidth or 36 end,
            set = function(_, value)
                if not canEditSection(key) then return end
                db.frames[key].iconWidth = math.max(16, math.min(80, math.floor(value + 0.5)))
                CT:LayoutSection(key)
            end,
        },
        {
            kind = LibEditMode.SettingType.Slider, name = "Icon height", default = 36,
            minValue = 16, maxValue = 80, valueStep = 1,
            disabled = function() return not canEditSection(key) end,
            get = function() return db.frames[key].iconHeight or 36 end,
            set = function(_, value)
                if not canEditSection(key) then return end
                db.frames[key].iconHeight = math.max(16, math.min(80, math.floor(value + 0.5)))
                CT:LayoutSection(key)
            end,
        },
    }

    if #textSections > 1 then
        local values = {}
        for _, sectionKey in ipairs(textSections) do
            table.insert(values, { text = sectionKey:sub(1, 1):upper() .. sectionKey:sub(2), value = sectionKey })
        end
        table.insert(settings, {
            kind = LibEditMode.SettingType.Dropdown, name = "Text section", default = key,
            values = values,
            get = getTextKey,
            set = function(_, value, fromReset)
                if fromReset then return end
                frame._ctTextSection = value
                refreshDialog()
            end,
        })
    end

    table.insert(settings, {
        kind = LibEditMode.SettingType.Checkbox, name = "Show stack count", default = true,
        disabled = function() return not canEditSection(getTextKey()) end,
        get = function() return db.frames[getTextKey()].stackCountEnabled ~= false end,
        set = function(_, value)
            local textKey = getTextKey()
            if not canEditSection(textKey) then return end
            db.frames[textKey].stackCountEnabled = value
            sectionMap[textKey]:RebuildIcons()
        end,
    })
    table.insert(settings, {
        kind = LibEditMode.SettingType.Slider, name = "Stack count font size", default = 12,
        minValue = 8, maxValue = 24, valueStep = 1,
        disabled = function() return not canEditSection(getTextKey()) end,
        get = function() return db.frames[getTextKey()].stackCountFontSize or 12 end,
        set = function(_, value)
            local textKey = getTextKey()
            if not canEditSection(textKey) then return end
            db.frames[textKey].stackCountFontSize = math.max(8, math.min(24, math.floor(value + 0.5)))
            CT:ApplySectionFont(textKey)
        end,
    })
    table.insert(settings, {
        kind = LibEditMode.SettingType.Dropdown, name = "Stack count font", default = "Fonts\\FRIZQT__.TTF",
        values = FONT_OPTIONS,
        disabled = function() return not canEditSection(getTextKey()) end,
        get = function() return db.frames[getTextKey()].stackCountFont or "Fonts\\FRIZQT__.TTF" end,
        set = function(_, value)
            local textKey = getTextKey()
            if not canEditSection(textKey) then return end
            db.frames[textKey].stackCountFont = value
            CT:ApplySectionFont(textKey)
        end,
    })
    table.insert(settings, {
        kind = LibEditMode.SettingType.Checkbox, name = "Show cooldown count", default = true,
        disabled = function() return not canEditSection(getTextKey()) end,
        get = function() return db.frames[getTextKey()].cdCountEnabled ~= false end,
        set = function(_, value)
            local textKey = getTextKey()
            if not canEditSection(textKey) then return end
            db.frames[textKey].cdCountEnabled = value
            CT:ApplyCooldownFont(textKey)
        end,
    })
    table.insert(settings, {
        kind = LibEditMode.SettingType.Slider, name = "Cooldown count font size", default = 14,
        minValue = 8, maxValue = 24, valueStep = 1,
        disabled = function() return not canEditSection(getTextKey()) end,
        get = function() return db.frames[getTextKey()].cdCountFontSize or 14 end,
        set = function(_, value)
            local textKey = getTextKey()
            if not canEditSection(textKey) then return end
            db.frames[textKey].cdCountFontSize = math.max(8, math.min(24, math.floor(value + 0.5)))
            CT:ApplyCooldownFont(textKey)
        end,
    })
    table.insert(settings, {
        kind = LibEditMode.SettingType.Dropdown, name = "Cooldown count font", default = "Fonts\\FRIZQT__.TTF",
        values = FONT_OPTIONS,
        disabled = function() return not canEditSection(getTextKey()) end,
        get = function() return db.frames[getTextKey()].cdCountFont or "Fonts\\FRIZQT__.TTF" end,
        set = function(_, value)
            local textKey = getTextKey()
            if not canEditSection(textKey) then return end
            db.frames[textKey].cdCountFont = value
            CT:ApplyCooldownFont(textKey)
        end,
    })

    LibEditMode:AddFrameSettings(frame, settings)
end

function CT:RefreshSectionFrameSettings()
    local LibEditMode = LibStub and LibStub("LibEditMode", true)
    if not LibEditMode then return end
    for _, sec in ipairs(sections) do
        local frame = self.frames[sec.name]
        if frame then self:UpdateSectionFrameSettings(frame, sec.name, LibEditMode) end
    end
end

-- ── Section anchor frames ─────────────────────────────────────────────────────

-- Creates an invisible anchor frame for a section and registers it with
-- LibEditMode so it gets the native gold-glow highlight and drag in Edit Mode.
function CT:CreateSectionFrame(key)
    local db      = addon.db.combatTracker
    local frameDb = db.frames[key]

    local frame = CreateFrame("Frame", "MathWroQOL_CT_" .. key, UIParent)
    frame:SetSize(36, 36)
    frame:SetPoint(
        frameDb.point or "CENTER",
        UIParent,
        frameDb.point or "CENTER",
        frameDb.x or 0,
        frameDb.y or 0
    )
    frame:SetClampedToScreen(true)

    local LibEditMode = LibStub and LibStub("LibEditMode", true)
    if LibEditMode then
        local displayName = "MathWroQOL - CT " .. (sectionMap[key].displayName or key:sub(1,1):upper() .. key:sub(2))
        LibEditMode:AddFrame(frame, function(_, _, point, x, y)
            if not canEditSection(key) then return end
            db.frames[key].point = point
            db.frames[key].x     = math.floor(x + 0.5)
            db.frames[key].y     = math.floor(y + 0.5)
            CT:LayoutSection(CT:GetHostKey(key))
        end, DEFAULT_POSITIONS[key], displayName)
        self:UpdateSectionFrameSettings(frame, key, LibEditMode)
    end

    return frame
end

function CT:ResetPositions()
    local frames = addon.db.combatTracker.frames
    for key, position in pairs(DEFAULT_POSITIONS) do
        local saved = frames[key]
        saved.point, saved.x, saved.y = position.point, position.x, position.y
        local frame = self.frames[key]
        if frame then
            frame:ClearAllPoints()
            frame:SetPoint(position.point, UIParent, position.point, position.x, position.y)
        end
    end
end

local function updateAnchors(self)
    self:RefreshSectionFrameSettings()
    for _, sec in ipairs(sections) do
        local key = sec.name
        local frame = self.frames[key]
        if frame then frame:SetShown(sectionEnabled(key) and self:GetHostKey(key) == key or false) end
    end
end

local function relayoutHosts(self)
    for _, sec in ipairs(sections) do
        local key = sec.name
        if sectionEnabled(key) and self:GetHostKey(key) == key then self:LayoutSection(key) end
    end
end

function CT:ApplyMergeLayout()
    updateAnchors(self)
    relayoutHosts(self)
end

-- ── Feature contract ──────────────────────────────────────────────────────────

function CT:Initialize()
    -- Register inert anchors and section events before the first apply.
    for _, sec in ipairs(sections) do
        self.frames[sec.name] = self:CreateSectionFrame(sec.name)
    end

    for _, sec in ipairs(sections) do
        if not sec.managedBy and sec.Initialize then sec:Initialize() end
    end

    self:Apply()
end

function CT:Apply()
    updateAnchors(self)
    for _, sec in ipairs(sections) do
        if not sectionEnabled(sec.name) then
            for _, button in ipairs(sec.buttons) do button:Hide() end
        end
    end
    self:ApplyMasque()
    if not addon.db.combatTracker.enabled then
        if self.RefreshFoodWater then self:RefreshFoodWater() end
        return
    end

    -- Full data scan for all sections (handles enabled/disabled toggles, filter changes)
    -- Centered hosts need the full group before choosing a fixed growth edge.
    rebuildingSections = true
    for _, sec in ipairs(sections) do
        if not sec.managedBy then sec:RebuildIcons() end
    end
    rebuildingSections = false
    relayoutHosts(self)
end

-- ── Masque skinning ───────────────────────────────────────────────────────────

local function CreateMasqueGroups()
    local MSQ = LibStub and LibStub("Masque", true)
    if not MSQ then return nil end

    local groups = {
        racials     = MSQ:Group("MathWroQOL", "CT Racials",     "MathWroQOL_CT_Racials"),
        trinkets    = MSQ:Group("MathWroQOL", "CT Trinkets",    "MathWroQOL_CT_Trinkets"),
        consumables = MSQ:Group("MathWroQOL", "CT Consumables", "MathWroQOL_CT_Consumables"),
        foodWater   = MSQ:Group("MathWroQOL", "CT Food & Water", "MathWroQOL_CT_FoodWater"),
    }

    -- Provider callbacks may run before all skin changes settle.
    local pending = false
    local function onSkinChanged()
        if pending or not masqueEnabled() then return end
        pending = true
        C_Timer.After(0, function()
            pending = false
            if masqueEnabled() then relayoutHosts(CT) end
        end)
    end
    for _, group in pairs(groups) do group:RegisterCallback(onSkinChanged) end

    return groups
end

function CT:ApplyMasque()
    local enabled = masqueEnabled()
    if enabled and not masqueGroups then masqueGroups = CreateMasqueGroups() end
    if not masqueGroups then return end

    for _, sec in ipairs(sections) do
        local group = masqueGroups[sec.name]
        if group then
            for _, button in ipairs(sec.buttons) do
                if enabled then
                    registerButtonWithMasque(button, sec.name)
                elseif button._masqueRegistered then
                    group:RemoveButton(button)
                    button._masqueRegistered = nil
                    button.icon:ClearAllPoints()
                    button.icon:SetAllPoints(button)
                end
            end
        end
    end
end

addon:RegisterFeature(CT)
