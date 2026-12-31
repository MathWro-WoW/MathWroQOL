local addonName, addon = ...
MathWroQOL = addon  -- global reference for other files

addon.features = {}

-- Forever shares Mainline's project ID, but uses the 1.60.x interface band.
local interfaceVersion = select(4, GetBuildInfo())
addon.isForever = interfaceVersion >= 16000 and interfaceVersion < 17000

addon.trackerDefaultPositions = {
    externalTracker = { point = "CENTER", x = 0, y = 150 },
    bloodlustTracker = { point = "CENTER", x = 0, y = 90 },
}

-- applyDefaults copies each nested table into SavedVariables, never the catalog itself.
local buffProfiles = { order = {}, defaults = {} }
addon.buffHealthColorProfiles = buffProfiles
local buffFrames = {
    player = false, target = false, party = true,
    raid1 = true, raid2 = true, raid3 = true,
}

local function addBuff(key, label, spellID, color, specID, validSpecs)
    local specs = { [specID] = true }
    buffProfiles.order[#buffProfiles.order + 1] = key
    buffProfiles.defaults[key] = {
        enabled = key == "atonement",
        label = label,
        spellID = spellID,
        color = color,
        allSpecs = false,
        specs = specs,
        validSpecs = validSpecs or specs,
        frames = buffFrames,
    }
end

addBuff("atonement", "Atonement", 194384, { r = 0.95, g = 0.72, b = 0.22 }, 256)
addBuff("lifebloom", "Lifebloom", 33763, { r = 0.20, g = 0.85, b = 0.25 }, 105)
addBuff("prayerOfMending", "Prayer of Mending", 41635, { r = 0.95, g = 0.88, b = 0.42 },
    257, { [256] = true, [257] = true })
addBuff("riptide", "Riptide", 61295, { r = 0.16, g = 0.62, b = 0.95 }, 264)
addBuff("beaconOfTheSavior", "Beacon of the Savior", 1244893, { r = 1.00, g = 0.78, b = 0.50 }, 65)
addBuff("renewingMist", "Renewing Mist", 448430, { r = 0.35, g = 0.92, b = 0.70 }, 270)

local defaults = {
    taintDiagnostics = {
        enabled = false,
    },
    vehicleBar = {
        enabled = false,
        bars = { [1] = true },
    },
    gameMenu = {
        scale = 1.0,
        moveable = false,
    },
    hearthstoneZone = {
        enabled = false,
        characters = {},
    },
    pallyPower = {
        enabled = false,
    },
    restedXP = {
        enabled = false,
    },
    buffHealthColor = {
        enabled = false,
        selectedBuff = buffProfiles.order[1],
        buffs = buffProfiles.defaults,
        customOrder = {},
    },
    cdmButton = {
        enabled = false,
        slashWA = false,
        slashCM = false,
    },
    cmcMasque = {
        enabled = false,
        viewers = {
            essential = true,
            utility = true,
            buffIcons = true,
        },
    },
    heroicStrike = {
        enabled = false,
        glowType = "none",
        side = "right",
    },
    auctionFilter = {
        currentExpansionOnly = false,
        usableOnly = false,
    },
    auctionTotalIncoming = {
        enabled = false,
    },
    folioEquipmentSets = {
        enabled = false,
        characters = {},
    },
    combatLog = {
        dungeon      = false,
        mythicPlus   = false,
        raid         = false,
        scenario     = false,
        pvp          = false,
        arena        = false,
        maxLevelOnly = false,
    },
    cameraDistance = {
        enabled = false,
    },
    spellQueueWindow = {
        enabled = false,
    },
    editModeNudge = {
        enabled = false,
        ellesmereEnabled = false,
    },
    externalTracker = {
        enabled = false,
        iconSize = 40,
        iconZoom = 8,
        glowType = "none",
        durationTextEnabled = true,
        durationTextSize = 18,
        soundChannel = "Master",
        spells = {},
    },
    bloodlustTracker = {
        enabled = false,
        iconSize = 40,
        iconZoom = 8,
        glowType = "none",
        durationTextEnabled = true,
        durationTextSize = 18,
    },
    combatTracker = {
        enabled = false,
        frames = {
            racials = {
                point = "CENTER", x = -220, y = 200,
                layout = "horizontal",
                growDirection = "growRight",
                gridCols = 2,
                iconWidth = 36,
                iconHeight = 36,
                mergeInto = nil,
                enabled = true,
                desaturateOnCD = false,
                stackCountEnabled  = true,
                stackCountFontSize = 12,
                stackCountFont     = "Fonts\\FRIZQT__.TTF",
                cdCountEnabled     = true,
                cdCountFontSize    = 14,
                cdCountFont        = "Fonts\\FRIZQT__.TTF",
            },
            trinkets = {
                point = "CENTER", x = 0, y = 200,
                layout = "horizontal",
                growDirection = "growRight",
                gridCols = 2,
                iconWidth = 36,
                iconHeight = 36,
                mergeInto = nil,
                enabled = true,
                onUseOnly = true,
                excludedItems = {},
                desaturateOnCD = false,
                stackCountEnabled  = true,
                stackCountFontSize = 12,
                stackCountFont     = "Fonts\\FRIZQT__.TTF",
                cdCountEnabled     = true,
                cdCountFontSize    = 14,
                cdCountFont        = "Fonts\\FRIZQT__.TTF",
            },
            consumables = {
                point = "CENTER", x = 220, y = 200,
                layout = "horizontal",
                growDirection = "growRight",
                gridCols = 2,
                iconWidth = 36,
                iconHeight = 36,
                mergeInto = nil,
                enabled = true,
                hideIfMissing = true,
                strongestOnly = false,
                showCombatPotions = true,
                showHealingPotions = true,
                showManaPotions = true,
                showHealthstone = true,
                showFood = false,
                showWater = false,
                clickableFoodWater = false,
                smartFoodWaterMacros = false,
                smartBandageMacro = false,
                foodWaterPreference = "itemLevel",
                excludeBuffFood = false,
                preferMageFood = false,
                customItems = {},
                itemOrder = {},
                desaturateOnCD = false,
                stackCountEnabled  = true,
                stackCountFontSize = 12,
                stackCountFont     = "Fonts\\FRIZQT__.TTF",
                cdCountEnabled     = true,
                cdCountFontSize    = 14,
                cdCountFont        = "Fonts\\FRIZQT__.TTF",
            },
            foodWater = {
                point = "CENTER", x = 220, y = 140,
                layout = "horizontal",
                growDirection = "growRight",
                gridCols = 2,
                iconWidth = 36,
                iconHeight = 36,
                enabled = false,
                desaturateOnCD = false,
                stackCountEnabled = true,
                stackCountFontSize = 12,
                stackCountFont = "Fonts\\FRIZQT__.TTF",
                cdCountEnabled = true,
                cdCountFontSize = 14,
                cdCountFont = "Fonts\\FRIZQT__.TTF",
            },
        },
        racials = {
            hiddenSpells = {},
        },
        masque = {
            enabled = false,
        },
    },
}

local function applyDefaults(target, source)
    for k, v in pairs(source) do
        if type(v) == "table" then
            if type(target[k]) ~= "table" then target[k] = {} end
            applyDefaults(target[k], v)
        elseif target[k] == nil then
            target[k] = v
        end
    end
end

for key, position in pairs(addon.trackerDefaultPositions) do
    applyDefaults(defaults[key], position)
end

function buffProfiles.InitCustom(profile, key)
    if profile.enabled == nil then profile.enabled = true end
    if not profile.label then profile.label = "Spell " .. tostring(profile.spellID or key) end
    if not profile.color then
        profile.color = {}
        applyDefaults(profile.color, buffProfiles.defaults.atonement.color)
    end
    if not profile.frames then
        profile.frames = {}
        applyDefaults(profile.frames, buffFrames)
    end
    if profile.allSpecs == nil then profile.allSpecs = true end
    if not profile.specs then profile.specs = {} end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" and arg1 == addonName then
        MathWroQOLDB = MathWroQOLDB or {}
        applyDefaults(MathWroQOLDB, defaults)
        addon.db = MathWroQOLDB
    elseif event == "PLAYER_LOGIN" then
        for _, feature in ipairs(addon.features) do
            if feature.Initialize then feature:Initialize() end
        end
    end
end)

-- Register a feature table. Feature must have a .name string.
-- Optionally: .Initialize() called on PLAYER_LOGIN, .Apply() called when settings change.
function addon:RegisterFeature(feature)
    table.insert(self.features, feature)
end

-- Tell a feature (by name) to re-apply its logic after a settings change.
function addon:NotifyFeature(name)
    for _, feature in ipairs(self.features) do
        if feature.name == name and feature.Apply then
            feature:Apply()
        end
    end
end

local GLOW_STYLES = {
    classic = { texture = "Interface\\SpellActivationOverlay\\IconAlertAnts",
        rows = 5, columns = 5, frames = 22, duration = 0.3, frameSize = 48, padding = 1.25 },
    proc = { atlas = "UI-HUD-ActionBar-Proc-Loop-Flipbook", padding = 1.4 },
    assist = { atlas = "RotationHelper_Ants_Flipbook", padding = 1.6 },
}
-- Native looping glows shared by proc companions and secure aura displays.
-- Pass an addon-owned host; callers retain the state without reading aura buttons.
function addon:ApplyIconGlow(display, host, glowType, width, height)
    local style = GLOW_STYLES[glowType]
    glowType = style and glowType or "none"
    if display.glowType ~= glowType or display.glowWidth ~= width or display.glowHeight ~= height then
        display.glowType, display.glowWidth, display.glowHeight = glowType, width, height
        if display.glowGroup then
            display.glowGroup:Stop()
            display.glowTexture:Hide()
        end
        if not style then return end
        if not display.glowTexture then
            local texture = host:CreateTexture(nil, "OVERLAY")
            texture:SetPoint("CENTER")
            local group = texture:CreateAnimationGroup()
            group:SetLooping("REPEAT")
            display.glowTexture, display.glowGroup = texture, group
            display.glowAnimation = group:CreateAnimation("FlipBook")
        end
        local texture, animation = display.glowTexture, display.glowAnimation
        texture:SetSize(width * style.padding, height * style.padding)
        if style.atlas then texture:SetAtlas(style.atlas) else texture:SetTexture(style.texture) end
        animation:SetFlipBookRows(style.rows or 6)
        animation:SetFlipBookColumns(style.columns or 5)
        animation:SetFlipBookFrames(style.frames or 30)
        animation:SetFlipBookFrameWidth(style.frameSize or 0)
        animation:SetFlipBookFrameHeight(style.frameSize or 0)
        animation:SetDuration(style.duration or 1)
        texture:Show()
    end
    if style and not display.glowGroup:IsPlaying() then display.glowGroup:Play() end
end

SLASH_MQOLBUFFDEBUG1 = "/mqolbuffdebug"
SlashCmdList["MQOLBUFFDEBUG"] = function(message)
    if addon.DebugBuffHealthColor then
        addon.DebugBuffHealthColor(message)
    elseif DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99MQOL BuffHealth:|r diagnostic unavailable; BuffHealthColor did not finish loading")
    else
        print("MQOL BuffHealth: diagnostic unavailable; BuffHealthColor did not finish loading")
    end
end
