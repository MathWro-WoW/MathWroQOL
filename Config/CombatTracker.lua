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

local function positiveInteger(text)
    local value = tonumber(text)
    if not value or value ~= value or value == math.huge
        or value <= 0 or value ~= math.floor(value) then
        return nil
    end
    return value
end

local function outOfCombat()
    return not InCombatLockdown()
end

function UI.BuildCombatTracker(parentCategory)
    local main = UI.Page(parentCategory, "Combat Tracker")
    local page = UI.Page(main.category, "Consumables")
    local itemInfo = CreateFrame("Frame")
    itemInfo:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    itemInfo:SetScript("OnEvent", function()
        if SettingsPanel:IsShown() and SettingsPanel:GetCurrentCategory() == page.category then UI.Refresh(page) end
    end)
    local selectedItem = 0
    local tracker = addon.combatTracker
    local macroStatus = "Creates two account-wide General macros. Each follows this character's selection and has no action when that type is off or missing."

    local function db()
        return addon.db.combatTracker
    end

    local function frameDB(key)
        return db().frames[key]
    end

    local function consumablesSection()
        local tracker = addon.combatTracker
        return tracker and tracker.sections and tracker.sections.consumables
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

    local function orderAvailable()
        local section = consumablesSection()
        return consumablesEnabled() and section ~= nil
            and type(section.BuildDefaultOrder) == "function"
            and type(section.CONSUMABLE_IDS) == "table"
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

    -- The section's static catalog builder returns a fresh order without writes.
    local function defaultOrder()
        local section = consumablesSection()
        if not section or type(section.BuildDefaultOrder) ~= "function" then
            return {}
        end
        return section.BuildDefaultOrder(frameDB("consumables"))
    end

    local function synchronizedOrder(source)
        local defaults = defaultOrder()
        if not source or #source == 0 then return defaults end
        local tracked, result = {}, {}
        for _, id in ipairs(defaults) do tracked[id] = true end
        for _, id in ipairs(source) do
            if tracked[id] then
                result[#result + 1] = id
                tracked[id] = nil
            end
        end
        for _, id in ipairs(defaults) do
            if tracked[id] then result[#result + 1] = id end
        end
        return result
    end

    local function currentOrder()
        return synchronizedOrder(frameDB("consumables").itemOrder)
    end

    local function selectedIndex(order)
        if selectedItem == 0 then return nil end
        for index, id in ipairs(order) do
            if id == selectedItem then return index end
        end
    end

    local function selectedValue()
        if selectedIndex(currentOrder()) then return selectedItem end
        return 0
    end

    local function itemCategory(id)
        local section = consumablesSection()
        local catalog = section and section.CONSUMABLE_IDS or {}
        for _, category in ipairs(CATEGORIES) do
            for _, catalogID in ipairs(catalog[category.catalog] or {}) do
                if id == catalogID then
                    return category.category, section.ITEM_RANK and section.ITEM_RANK[id]
                end
            end
        end
        return "Custom"
    end

    local function itemOptions()
        local options = {}
        local order = currentOrder()
        if #order == 0 then
            return { { value = 0, label = "No items" } }
        end
        options[#options + 1] = { value = 0, label = "Select an item" }
        for index, id in ipairs(order) do
            local name, link, icon
            if C_Item and C_Item.GetItemInfo then
                local info = { C_Item.GetItemInfo(id) }
                name, link, icon = info[1], info[2], info[10]
            end
            local category, rank = itemCategory(id)
            if not rank and category ~= "Healthstone"
                and C_TradeSkillUI and C_TradeSkillUI.GetItemCraftedQualityByItemInfo then
                rank = C_TradeSkillUI.GetItemCraftedQualityByItemInfo(link or id)
            end
            local label = tostring(index) .. ". " .. (name or ("Item #" .. tostring(id)))
                .. " (" .. category .. ")"
            if rank then
                label = label .. " |A:Professions-Icon-Quality-12-Tier"
                    .. tostring(rank) .. "-Small:14:14|a"
            end
            options[#options + 1] = {
                value = id,
                label = label,
                icon = icon or 134400,
            }
        end
        return options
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
                        local id = positiveInteger(token)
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
            function(value)
                local frame = frameDB("consumables")
                -- Materialize the old effective order before changing its tracked set.
                local order = currentOrder()
                frame[category.field] = value
                frame.itemOrder = synchronizedOrder(order)
                changed("consumables")
            end,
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

    local function macroAvailable()
        return secureFoodWaterAvailable() and addon.combatTracker ~= nil
            and type(addon.combatTracker.CreateFoodWaterMacros) == "function"
    end

    UI.Button(page, "General macros", "Create Food & Water Macros", function()
        local _, message = addon.combatTracker:CreateFoodWaterMacros()
        macroStatus = message
        UI.Refresh(page)
    end, {
        shown = trackingFood,
        enabled = macroAvailable,
        guard = macroAvailable,
        watch = frameWatch("consumables"),
        events = COMBAT_EVENTS,
    })
    UI.Text(page, function() return macroStatus end, foodOptions)

    UI.Header(page, "Item Display Order")
    UI.Button(page, "Restore the default item order", "Reset Order", function()
        frameDB("consumables").itemOrder = defaultOrder()
        changed("consumables")
    end, {
        enabled = orderAvailable,
        guard = orderAvailable,
        watch = frameWatch("consumables"),
    })

    UI.Dropdown(page, frameID("consumables", "selectedItem"), "Selected item", nil,
        selectedValue,
        function(value)
            selectedItem = tonumber(value) or 0
            UI.Refresh(page)
        end,
        itemOptions,
        {
            variableType = "number",
            enabled = orderAvailable,
            guard = orderAvailable,
            watch = frameWatch("consumables"),
            events = { "GET_ITEM_INFO_RECEIVED" },
            refresh = true,
        })

    local function canMove(direction)
        if not orderAvailable() then return false end
        local order = currentOrder()
        local index = selectedIndex(order)
        return index ~= nil and index + direction >= 1 and index + direction <= #order
    end

    local function moveSelected(direction)
        local order = currentOrder()
        local index = selectedIndex(order)
        if not index or index + direction < 1 or index + direction > #order then return end
        order[index], order[index + direction] = order[index + direction], order[index]
        frameDB("consumables").itemOrder = order
        changed("consumables")
    end

    local selectionWatch = {
        "combatTracker_enabled",
        frameID("consumables", "enabled"),
        frameID("consumables", "selectedItem"),
    }
    UI.Button(page, "Move selected item earlier", "Move Up", function()
        moveSelected(-1)
    end, {
        enabled = function() return canMove(-1) end,
        guard = function() return canMove(-1) end,
        watch = selectionWatch,
    })
    UI.Button(page, "Move selected item later", "Move Down", function()
        moveSelected(1)
    end, {
        enabled = function() return canMove(1) end,
        guard = function() return canMove(1) end,
        watch = selectionWatch,
    })

    local function canRemove()
        if not orderAvailable() or not selectedIndex(currentOrder()) then return false end
        return itemCategory(selectedItem) == "Custom"
    end

    UI.Button(page, "Remove selected custom item", "Remove", function()
        local id = selectedItem
        local order = currentOrder()
        local index = selectedIndex(order)
        if not index then return end
        local frame = frameDB("consumables")
        if frame.customItems then frame.customItems[id] = nil end
        table.remove(order, index)
        frame.itemOrder = order
        selectedItem = 0
        changed("consumables")
    end, {
        enabled = canRemove,
        guard = canRemove,
        watch = selectionWatch,
    })

    UI.Button(page, "Add a custom item by item ID", "Add", function()
        UI.Input(page, "Add custom item ID", "", function(text)
            if not orderAvailable() then
                return false, "The consumable catalog is unavailable or the section is disabled."
            end
            local id = positiveInteger(text)
            if not id then return false, "Enter a positive integer item ID." end
            local category = itemCategory(id)
            if category ~= "Custom" then
                return false, "Already built in: " .. category .. ". Enable its category above instead."
            end
            local order = currentOrder()
            local frame = frameDB("consumables")
            frame.customItems = frame.customItems or {}
            frame.customItems[id] = true
            local found = false
            for _, existingID in ipairs(order) do
                if existingID == id then
                    found = true
                    break
                end
            end
            if not found then order[#order + 1] = id end
            frame.itemOrder = order
            selectedItem = id
            changed("consumables")
            return true
        end, { guard = orderAvailable })
    end, {
        enabled = orderAvailable,
        guard = orderAvailable,
        watch = frameWatch("consumables"),
    })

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