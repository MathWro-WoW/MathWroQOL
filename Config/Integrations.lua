local _, addon = ...
local UI = addon.SettingsUI

local function readDB(key)
    return addon.db and addon.db[key] or {}
end

local function editDB(key)
    addon.db = addon.db or {}
    if type(addon.db[key]) ~= "table" then addon.db[key] = {} end
    return addon.db[key]
end

local function outOfCombat()
    return not InCombatLockdown()
end

local function boolean(value, fallback)
    if value == nil then return fallback == true end
    return value == true
end

local events = { "ADDON_LOADED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }

local function gate(check, watch, shown)
    return {
        enabled = check,
        guard = check,
        watch = watch,
        events = events,
        shown = shown,
    }
end

local function elvAvailable()
    return ElvUI ~= nil
end

local function ellesmereBarsAvailable()
    return EllesmereUI ~= nil and UI.IsAddonLoaded("EllesmereUIActionBars")
end

function UI.BuildIntegrations(parentCategory, provider)
    local isElv = provider == "elvui"
    local page = UI.Page(parentCategory, isElv and "ElvUI" or "EllesmereUI")
    local suffix = isElv and "elvui" or "ellesmere"
    local function providerAvailable()
        if isElv then return elvAvailable() end
        return ellesmereBarsAvailable()
    end
    local function available()
        return providerAvailable() and outOfCombat()
    end
    local enabledID = "vehicleBar_enabled_" .. suffix
    local function barsEnabled()
        return available() and readDB("vehicleBar").enabled == true
    end
    UI.Header(page, "Vehicle Bar Visibility")
    UI.Text(page, "ElvUI and EllesmereUI share the same vehicle bar toggle and bar selections. Changes on either page apply to both.")
    UI.Text(page, function()
        if not providerAvailable() then
            return isElv and "Load ElvUI to change vehicle bars here."
                or "Load EllesmereUI Action Bars to change vehicle bars here."
        end
        if not outOfCombat() then return "Leave combat to change vehicle bar settings." end
        return "Enable vehicle bar visibility, then choose which bars stay visible in vehicles and override states."
    end)
    UI.Checkbox(page, enabledID, "Enable vehicle bar visibility", false,
        function() return readDB("vehicleBar").enabled == true end,
        function(value)
            if not available() then return end
            editDB("vehicleBar").enabled = value == true
            addon:NotifyFeature("vehicleBar")
        end, gate(available))
    for i = 1, 10 do
        local index = i
        UI.Checkbox(page, "vehicleBar_bars_" .. index .. "_" .. suffix, "Bar " .. index, index == 1,
            function()
                local bars = readDB("vehicleBar").bars
                return bars and bars[index] == true or false
            end,
            function(value)
                if not barsEnabled() then return end
                local db = editDB("vehicleBar")
                db.bars = db.bars or {}
                db.bars[index] = value == true
                addon:NotifyFeature("vehicleBar")
            end, gate(barsEnabled, { enabledID }))
    end
    if isElv then
        UI.BuildBuffHealthColor(page, gate)
    else
        UI.Header(page, "Buff Health Color")
        UI.Text(page, function()
            if EllesmereUI and UI.IsAddonLoaded("EllesmereUIRaidFrames") then
                return "Built into EllesmereUI Raid Frames: create a Buff Manager indicator and choose Health Bar Color."
            end
            return "EllesmereUI Raid Frames must be loaded to use native Buff Manager health bar coloring."
        end)
        UI.Header(page, "Unlock Mode Nudge")
        local function nudgeAvailable()
            return EllesmereUI ~= nil and type(EllesmereUI.RegisterUnlockModeListener) == "function"
                and outOfCombat()
        end
        UI.Text(page, function()
            if not outOfCombat() then return "Leave combat to change Unlock Mode settings." end
            if not nudgeAvailable() then return "Load EllesmereUI with Unlock Mode support to show positioning arrows." end
            return "Show arrows and pixel coordinates in EllesmereUI Unlock Mode. Blizzard Edit Mode has a separate setting in General."
        end)
        UI.Checkbox(page, "editModeNudge_ellesmereEnabled", "Show positioning arrows", false,
            function() return readDB("editModeNudge").ellesmereEnabled == true end,
            function(value)
                if not nudgeAvailable() then return end
                editDB("editModeNudge").ellesmereEnabled = value == true
                addon:NotifyFeature("editModeNudge")
            end, gate(nudgeAvailable))
    end
    return page
end

function UI.BuildCDMPlugins(parentCategory)
    local page = UI.Page(parentCategory, "Cooldown Manager")
    local function available()
        return UI.IsAddonLoaded("CooldownManagerCentered")
            and LibStub ~= nil and LibStub("Masque", true) ~= nil and outOfCombat()
    end
    local function viewersEnabled()
        return available() and readDB("cmcMasque").enabled == true
    end
    UI.Header(page, "Centered Cooldown Manager")
    UI.Text(page, function()
        if not outOfCombat() then return "Leave combat to change Cooldown Manager settings." end
        if not available() then return "Load CooldownManagerCentered and Masque to skin the icon viewers." end
        return "Enable Masque skinning, then choose which icon viewers to skin."
    end)
    UI.Checkbox(page, "cmcMasque_enabled", "Enable Masque skinning", false,
        function() return readDB("cmcMasque").enabled == true end,
        function(value)
            if not available() then return end
            editDB("cmcMasque").enabled = value == true
            addon:NotifyFeature("cmcMasque")
        end, gate(available))
    local viewers = {
        { "essential", "Essential icons" }, { "utility", "Utility icons" },
        { "buffIcons", "Buff icons" },
    }
    for _, option in ipairs(viewers) do
        local key, label = option[1], option[2]
        UI.Checkbox(page, "cmcMasque_viewers_" .. key, label, true,
            function()
                local db = readDB("cmcMasque")
                return boolean(db.viewers and db.viewers[key], true)
            end,
            function(value)
                if not viewersEnabled() then return end
                local db = editDB("cmcMasque")
                db.viewers = db.viewers or {}
                db.viewers[key] = value == true
                addon:NotifyFeature("cmcMasque")
            end, gate(viewersEnabled, { "cmcMasque_enabled" }))
    end
    if addon.isForever then return page end

    UI.Header(page, "Arms Warrior — Heroic Strike")
    UI.Text(page, function()
        if not outOfCombat() then return "Leave combat to change Heroic Strike settings." end
        return "Enable the icon to choose its placement and glow beside EllesmereUI's Buffs row or Blizzard's Buff Icons. Arms only; Masque is not required."
    end)
    UI.Checkbox(page, "heroicStrike_enabled", "Enable Heroic Strike proc icon", false,
        function() return readDB("heroicStrike").enabled == true end,
        function(value)
            if not outOfCombat() then return end
            editDB("heroicStrike").enabled = value == true
            addon:NotifyFeature("heroicStrike")
        end, gate(outOfCombat))
    local function heroicEnabled()
        return outOfCombat() and readDB("heroicStrike").enabled == true
    end
    UI.Dropdown(page, "heroicStrike_side", "Placement", "right",
        function() return readDB("heroicStrike").side or "right" end,
        function(value)
            if not heroicEnabled() then return end
            if value == "right" or value == "left" then
                editDB("heroicStrike").side = value
                addon:NotifyFeature("heroicStrike")
            end
        end, {
            { value = "right", label = "Right" }, { value = "left", label = "Left" },
        }, gate(heroicEnabled, { "heroicStrike_enabled" }))
    UI.Dropdown(page, "heroicStrike_glowType", "Glow", "none",
        function() return readDB("heroicStrike").glowType or "none" end,
        function(value)
            if not heroicEnabled() then return end
            if value == "none" or value == "classic" or value == "proc" or value == "assist" then
                editDB("heroicStrike").glowType = value
                addon:NotifyFeature("heroicStrike")
            end
        end, {
            { value = "none", label = "None" }, { value = "classic", label = "Classic" },
            { value = "proc", label = "Modern Proc" }, { value = "assist", label = "Assisted Combat" },
        }, gate(heroicEnabled, { "heroicStrike_enabled" }))
    UI.Text(page, "Follows EllesmereUI row size, spacing, appearance and visibility. Empty rows use their starting position. On vertical rows, Right uses the growth end; Left uses the opposite end.")
    UI.Text(page, "Without EllesmereUI CDM, enable Blizzard's Cooldown Manager. Glow appears only while the proc is available.")
    return page
end

function UI.BuildOtherAddonTweaks(parentCategory)
    local page = UI.Page(parentCategory, "Integrations")
    UI.Header(page, "Integrations")
    UI.Text(page, "Expand this category on the left to choose an addon. Unavailable integrations remain disabled; existing preferences are preserved.")
    local children = {
        UI.BuildIntegrations(page.category, "elvui"),
        UI.BuildIntegrations(page.category, "ellesmere"),
        UI.BuildCDMPlugins(page.category),
    }
    if addon.isForever then
        local pally = UI.Page(page.category, "PallyPower")
        local function available()
            return UI.IsAddonLoaded("PallyPower")
                and select(2, UnitClass("player")) == "PALADIN" and outOfCombat()
        end
        UI.Header(pally, "PallyPower Forever")
        UI.Checkbox(pally, "pallyPower_enabled", "Hide when assigned blessings are satisfied", false,
            function() return readDB("pallyPower").enabled == true end,
            function(value)
                if not available() then return end
                editDB("pallyPower").enabled = value == true
                addon:NotifyFeature("pallyPower")
            end, gate(available))
        UI.Text(pally, "Requires PallyPower Forever and a Paladin. Outside combat, hide the buff bar only when your assigned blessings are confirmed present with more than four minutes remaining. Missing or unknown buffs keep it visible.")
        UI.Text(pally, "Combat restores normal access to the enabled buff buttons. Other paladins' assignments, seals, Righteous Fury and auras are not checked. Assignments and minimap access are unchanged. This option cannot be changed in combat.")
        children[#children + 1] = pally

        local rested = UI.Page(page.category, "RestedXP")
        local function restedAvailable()
            return UI.IsAddonLoaded("RXPGuides") and outOfCombat()
        end
        UI.Header(rested, "Quest Log")
        UI.Checkbox(rested, "restedXP_enabled", "Show turn-in guidance in the quest log", false,
            function() return readDB("restedXP").enabled == true end,
            function(value)
                editDB("restedXP").enabled = value == true
                addon:NotifyFeature("restedXP")
            end, gate(restedAvailable))
        UI.Text(rested, "Hover over a quest to see its turn-in step in the Blizzard or EllesmereUI tooltip. The RestedXP logo means a turn-in is ahead. A gold ? means none was found on the main route. A red ! marks a step you passed.")
        UI.Text(rested, "Only available chapters can be checked. Quests are never abandoned. Requires RestedXP Guides and can only be changed outside combat.")
        children[#children + 1] = rested
    end
    for _, child in ipairs(children) do
        local target = child.category
        UI.Button(page, target:GetName(), "Open " .. target:GetName(), function()
            Settings.OpenToCategory(target:GetID())
        end)
    end
    return page
end

function UI.BuildDebug(parentCategory)
    local page = UI.Page(parentCategory, "Troubleshooting")
    UI.Header(page, "Blocked actions")
    UI.Text(page, "If WoW blocks an addon action, type /mqoltaint on, then /reload and reproduce the problem. Type /mqoltaint to check the status and /mqoltaint off to stop recording. Log out to save the report.")
    UI.Header(page, "Buff Health Color")
    UI.Text(page, "With ElvUI loaded, choose a unit to print buff health color diagnostics in chat.")
    local function buffAvailable()
        return elvAvailable() and type(addon.DebugBuffHealthColor) == "function"
    end
    local units = {
        { "Target", "target" }, { "Party 1", "party1" },
        { "Raid 1", "raid1" }, { "Player", "player" },
    }
    for _, option in ipairs(units) do
        local label, unit = option[1], option[2]
        UI.Button(page, "Buff diagnostics: " .. label, label, function()
            if not buffAvailable() then return end
            addon.DebugBuffHealthColor(unit)
        end, gate(buffAvailable))
    end
    UI.Header(page, "Vehicle Bar")
    UI.Text(page, "Load ElvUI or EllesmereUI Action Bars to print vehicle and action slot details in chat or watch for changes.")
    local function vehicleAvailable()
        return (elvAvailable() or ellesmereBarsAvailable())
            and type(addon.DebugVehicleBar) == "function"
    end
    UI.Button(page, "Vehicle diagnostics", "Print State", function()
        if not vehicleAvailable() then return end
        addon.DebugVehicleBar("button")
    end, gate(vehicleAvailable))
    UI.Button(page, "Vehicle diagnostic watching", "Toggle Watch", function()
        if not vehicleAvailable() then return end
        addon.DebugVehicleBar("watch")
    end, gate(vehicleAvailable))
    return page
end