local _, addon = ...
local UI = addon.SettingsUI

local SECTION_KEYS = { "racials", "trinkets", "consumables" }
local SECTION_NAMES = {
    racials = "Racials",
    trinkets = "Trinkets",
    consumables = "Consumables",
}
local CATEGORIES = {
    { field = "showCombatPotions", catalog = "combatPotions", label = "Combat Potions", category = "Combat Potion", default = true },
    { field = "showHealingPotions", catalog = "healingPotions", label = "Healing Potions", category = "Healing Potion", default = true },
    { field = "showManaPotions", catalog = "manaPotions", label = "Mana Potions", category = "Mana Potion", default = true },
    { field = "showHealthstone", catalog = "healthstone", label = "Healthstone", category = "Healthstone", default = true },
}
local COMBAT_EVENTS = { "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }

local function outOfCombat()
    return not InCombatLockdown()
end

function UI.BuildCombatTracker(parentCategory)
    local main = UI.Page(parentCategory, "Combat Tracker")
    local page = UI.Page(main.category, "Consumables")
    local setCategory
    local tracker = addon.combatTracker

    local function db()
        return addon.db.combatTracker
    end

    local function frameDB(key)
        return db().frames[key]
    end

    local function trackerEnabled()
        return db().enabled == true
    end

    local function sectionEnabled(key)
        return trackerEnabled() and frameDB(key).enabled == true
    end

    local function consumablesEnabled()
        return sectionEnabled("consumables")
    end

    local function changed(key)
        if key then
            tracker.sections[key]:RebuildIcons()
        else
            addon:NotifyFeature("combatTracker")
        end
        UI.Refresh(key == "consumables" and page or main)
    end

    local function frameID(key, field)
        return "combatTracker_frames_" .. key .. "_" .. field
    end

    local function frameWatch(key)
        return { "combatTracker_enabled", frameID(key, "enabled") }
    end

    local function frameCheckbox(key, field, label, default, extra)
        local config = {
            enabled = function() return sectionEnabled(key) end,
            guard = function() return sectionEnabled(key) end,
            watch = frameWatch(key),
        }
        for name, value in pairs(extra or {}) do
            config[name] = value
        end
        local target = key == "consumables" and field ~= "desaturateOnCD" and page or main
        UI.Checkbox(target, frameID(key, field), label, default,
            function()
                local value = frameDB(key)[field]
                if value == nil then return default end
                return value == true
            end,
            function(value)
                frameDB(key)[field] = value
                if field == "desaturateOnCD" then
                    tracker.sections[key]:UpdateCooldowns()
                else
                    changed(key)
                end
            end,
            config)
    end

    local function buildSection(key)
        UI.Header(main, SECTION_NAMES[key])
        UI.Checkbox(main, frameID(key, "enabled"), "Enable " .. SECTION_NAMES[key], true,
            function() return frameDB(key).enabled == true end,
            function(value)
                frameDB(key).enabled = value
                changed()
            end,
            {
                enabled = trackerEnabled,
                guard = trackerEnabled,
                watch = { "combatTracker_enabled" },
            })

        local function standalone()
            return tracker:GetHostKey(key) == key
        end

        local function mergeOptions()
            local options = { { label = "Standalone", value = "none" } }
            local savedTarget = frameDB(key).mergeInto
            if savedTarget and standalone() then
                local name = SECTION_NAMES[savedTarget] or "Saved destination"
                options[#options + 1] = { label = name .. " (unavailable)", value = "unavailable" }
            end
            for _, other in ipairs(SECTION_KEYS) do
                if tracker:CanMergeInto(key, other) then
                    options[#options + 1] = { label = "-> " .. SECTION_NAMES[other], value = other }
                end
            end
            return options
        end

        local mergeID = frameID(key, "mergeInto")

        UI.Dropdown(main, mergeID, "Merge into", "none",
            function()
                local host = tracker:GetHostKey(key)
                -- A saved fallback must differ from Standalone so the native setter can clear it.
                return host ~= key and host or (frameDB(key).mergeInto and "unavailable" or "none")
            end,
            function(value)
                if value ~= "none" and not tracker:CanMergeInto(key, value) then
                    C_Timer.After(0, function() Settings.NotifyUpdate("MathWroQOL_" .. mergeID) end)
                    return
                end
                frameDB(key).mergeInto = value ~= "none" and value or nil
                tracker:ApplyMergeLayout()
            end,
            mergeOptions,
            {
                enabled = function() return sectionEnabled(key) end,
                guard = function() return sectionEnabled(key) end,
                watch = frameWatch(key),
                refresh = true,
                tooltip = "Merge only into an enabled standalone section. If a saved host is unavailable, this section displays on its own.",
            })

        frameCheckbox(key, "desaturateOnCD", "Desaturate icon on cooldown", false)
    end

    UI.Header(main, "Combat Tracker")
    UI.Text(main, "Enable the tracker and the sections you want. In Blizzard Edit Mode, click a section to change layout, growth, size and text. For merged icons, click the group and choose Text section.")
    UI.Checkbox(main, "combatTracker_enabled", "Enable Combat Tracker", false,
        function() return db().enabled == true end,
        function(value)
            db().enabled = value
            changed()
        end)

    UI.Button(main, "All sections, including hidden ones", "Reset Positions", function()
        tracker:ResetPositions()
    end)

    buildSection("racials")
    UI.Text(main, "Choose which racial abilities to show.")
    local racials = tracker and tracker.sections and tracker.sections.racials
    for _, entry in ipairs(racials and racials._allRacialNames or {}) do
        local name = entry.name
        if name then
            UI.Checkbox(main, "combatTracker_racials_hiddenSpells_" .. name, name, true,
                function() return db().racials.hiddenSpells[name] ~= true end,
                function(value)
                    db().racials.hiddenSpells[name] = not value and true or nil
                    changed("racials")
                end,
                {
                    enabled = function() return sectionEnabled("racials") end,
                    guard = function() return sectionEnabled("racials") end,
                    watch = frameWatch("racials"),
                })
        end
    end

    buildSection("trinkets")
    frameCheckbox("trinkets", "onUseOnly", "On-use only (hide passive trinkets)", true)

    local function exclusionsText()
        local ids = {}
        for id in pairs(frameDB("trinkets").excludedItems or {}) do
            ids[#ids + 1] = id
        end
        table.sort(ids)
        for index, id in ipairs(ids) do ids[index] = tostring(id) end
        return table.concat(ids, ", ")
    end

    local function trinketsEnabled()
        return sectionEnabled("trinkets")
    end

    UI.Button(main, "Excluded trinket item IDs", "Edit Exclusions", function()
        UI.Input(main, "Exclude trinket item IDs (comma-separated)", exclusionsText(),
            function(text)
                if not trinketsEnabled() then
                    return false, "Enable the Trinkets section first."
                end
                local excluded = {}
                local trimmed = text:match("^%s*(.-)%s*$")
                if trimmed ~= "" then
                    if trimmed:sub(1, 1) == "," or trimmed:sub(-1) == ","
                        or trimmed:match(",%s*,") then
                        return false, "Enter positive integer item IDs separated by commas."
                    end
                    for token in trimmed:gmatch("[^,]+") do
                        local id = UI.PositiveInteger(token)
                        if not id then
                            return false, "Enter positive integer item IDs separated by commas."
                        end
                        excluded[id] = true
                    end
                end
                frameDB("trinkets").excludedItems = excluded
                changed("trinkets")
                return true
            end,
            { guard = trinketsEnabled })
    end, {
        enabled = trinketsEnabled,
        guard = trinketsEnabled,
        watch = frameWatch("trinkets"),
    })
    UI.Text(main, function()
        local text = exclusionsText()
        return "Excluded trinkets: " .. (text ~= "" and text or "None")
    end)

    buildSection("consumables")
    UI.Button(main, "Potions, food, macros and item order", "Open Consumables", function()
        Settings.OpenToCategory(page.category:GetID())
    end)

    UI.Header(page, "Potions and Healthstones")
    UI.Text(page, function()
        if not consumablesEnabled() then return "Enable Combat Tracker and Consumables on the Combat Tracker page to edit these settings." end
        return "Choose which potions and Healthstones to track. Custom items are managed under Item Display Order."
    end)
    frameCheckbox("consumables", "strongestOnly", "Show only the strongest rank", false, {
        tooltip = "Show the best usable rank in your bags for each potion or Healthstone family. Different combat effects stay separate. Custom items and food are unaffected.",
    })
    frameCheckbox("consumables", "hideIfMissing", "Hide missing items", true, {
        tooltip = "Hide items you don't have. Strongest rank always requires a carried item for built-in potions and Healthstones.",
    })
    for _, entry in ipairs(CATEGORIES) do
        local category = entry
        UI.Checkbox(page, frameID("consumables", category.field), category.label, category.default,
            function()
                local value = frameDB("consumables")[category.field]
                if value == nil then return category.default end
                return value == true
            end,
            function(value) setCategory(category.field, value) end,
            {
                enabled = consumablesEnabled,
                guard = consumablesEnabled,
                watch = frameWatch("consumables"),
            })
    end

    UI.Header(page, "Food & Water")
    frameCheckbox("consumables", "showFood", "Food", false)
    frameCheckbox("consumables", "showWater", "Water", false)
    local function trackingFood()
        local frame = frameDB("consumables")
        return frame.showFood or frame.showWater
    end
    local function foodEnabled()
        return consumablesEnabled() and trackingFood()
    end
    local foodOptions = { shown = trackingFood, enabled = foodEnabled, guard = foodEnabled }
    UI.Text(page, "Mage food takes priority when preferred, then highest required level. Click actions, separate display and macro creation lock in combat.", foodOptions)
    UI.Dropdown(page, frameID("consumables", "foodWaterPreference"),
        "Prefer when levels match", "itemLevel",
        function() return frameDB("consumables").foodWaterPreference or "itemLevel" end,
        function(value)
            frameDB("consumables").foodWaterPreference = value
            changed("consumables")
        end,
        {
            { label = "Highest item level", value = "itemLevel" },
            { label = "Most in bags", value = "quantity" },
        },
        foodOptions)

    frameCheckbox("consumables", "preferMageFood", "Prefer mage food and water", false, foodOptions)
    frameCheckbox("consumables", "excludeBuffFood", "Exclude food that grants buffs", false, {
        shown = trackingFood, enabled = foodEnabled, guard = foodEnabled,
        tooltip = "Only verified restoration-only food effects are eligible. Buff-granting and unrecognized food effects are excluded, including food used by automatic water selection. Explicit Custom Items are unaffected.",
    })

    local function secureFoodWaterAvailable()
        return foodEnabled() and outOfCombat()
    end

    frameCheckbox("consumables", "clickableFoodWater", "Click food and water out of combat", false, {
        shown = trackingFood,
        enabled = secureFoodWaterAvailable,
        guard = secureFoodWaterAvailable,
        events = COMBAT_EVENTS,
    })

    UI.Checkbox(page, frameID("foodWater", "enabled"), "Show food and water in a separate frame", false,
        function() return frameDB("foodWater").enabled == true end,
        function(value)
            frameDB("foodWater").enabled = value
            tracker:ApplyMergeLayout()
            changed("consumables")
        end,
        {
            enabled = secureFoodWaterAvailable,
            guard = secureFoodWaterAvailable,
            watch = frameWatch("consumables"),
            events = COMBAT_EVENTS,
            shown = trackingFood,
            tooltip = "In Blizzard Edit Mode, click MathWroQOL - Food & Water to change its position, layout, icon size and text.",
        })

    UI.Header(page, "Smart Macros")
    local function macroButton(label, action, method, flag, description, shown)
        local feedback
        local function available()
            return consumablesEnabled() and outOfCombat() and (not shown or shown()) and type(tracker[method]) == "function"
        end
        UI.Button(page, label, action, function()
            local ok, message = tracker[method](tracker)
            feedback = message
            if not ok and frameDB("consumables")[flag] then UI.Message(message) end
            UI.Refresh(page)
        end, {
            shown = shown,
            enabled = available,
            guard = available,
            watch = frameWatch("consumables"),
            events = COMBAT_EVENTS,
        })
        UI.Text(page, function()
            if frameDB("consumables")[flag] then return tracker:GetSmartMacroStatus(flag) end
            if not outOfCombat() then return "Leave combat to create macros." end
            return feedback or description
        end, { shown = shown })
    end

    macroButton("Food & Water", "Create Food & Water Macros", "CreateFoodWaterMacros", "smartFoodWaterMacros",
        "Creates two account-wide General macros. Each follows this character's selection and has no action when that type is off or missing.", trackingFood)
    macroButton("Bandages", "Create Bandage Macro", "CreateBandageMacro", "smartBandageMacro",
        "Creates one General macro that follows this character's highest-level usable bandage. It bandages your living friendly target, or you otherwise.")

    setCategory = UI.BuildConsumableOrder(page, tracker.sections.consumables, frameDB("consumables"), CATEGORIES, {
        enabled = consumablesEnabled,
        guard = consumablesEnabled,
        watch = frameWatch("consumables"),
    }, function() changed("consumables") end)

    UI.Header(main, "Masque")
    local function masqueAvailable()
        return LibStub ~= nil and LibStub("Masque", true) ~= nil
    end
    local function masqueEnabled()
        return trackerEnabled() and masqueAvailable()
    end

    UI.Checkbox(main, "combatTracker_masque_enabled", "Enable Masque skinning", false,
        function() return db().masque.enabled == true end,
        function(value)
            db().masque.enabled = value
            tracker:ApplyMasque()
        end,
        {
            enabled = masqueEnabled,
            guard = masqueEnabled,
            watch = { "combatTracker_enabled" },
            events = { "ADDON_LOADED" },
        })
    UI.Text(main, function()
        if masqueAvailable() then
            return "When enabled, Masque groups appear under MathWroQOL: CT Racials, CT Trinkets, CT Consumables, and CT Food & Water."
        end
        return "Install the Masque addon to enable icon skinning."
    end)

    return main
end