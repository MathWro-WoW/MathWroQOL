local _, addon = ...
local UI = addon.SettingsUI
local profiles = addon.buffHealthColorProfiles
local defaults = profiles.defaults
local firstKey = profiles.order[1]

local healerSpecs = {
    { id = 256, label = "Discipline Priest" },
    { id = 257, label = "Holy Priest" },
    { id = 65, label = "Holy Paladin" },
    { id = 105, label = "Restoration Druid" },
    { id = 264, label = "Restoration Shaman" },
    { id = 270, label = "Mistweaver Monk" },
}

local function hasSpecs(specs)
    if type(specs) ~= "table" then return false end
    for _, value in pairs(specs) do
        if value == true then return true end
    end
    return false
end

local function containsSpec(specs, id)
    return type(specs) == "table" and (specs[id] == true or specs[tostring(id)] == true)
end

local function inferSpecs(spellID)
    local inferred = {}
    local current
    if GetSpecialization and GetSpecializationInfo then
        local index = GetSpecialization()
        if index then
            local specID = GetSpecializationInfo(index)
            current = tonumber(specID)
        end
    end
    local book = C_SpellBook
    if book and book.GetNumSpellBookSkillLines and book.GetSpellBookSkillLineInfo
        and book.GetSpellBookItemInfo and Enum and Enum.SpellBookSpellBank then
        for lineIndex = 1, book.GetNumSpellBookSkillLines() or 0 do
            local line = book.GetSpellBookSkillLineInfo(lineIndex)
            if line then
                local spec = tonumber(line.offSpecID) or current
                local offset = line.itemIndexOffset or 0
                for slot = offset + 1, offset + (line.numSpellBookItems or 0) do
                    local item = book.GetSpellBookItemInfo(slot, Enum.SpellBookSpellBank.Player)
                    if item and tonumber(item.spellID) == spellID and spec then
                        inferred[spec] = true
                    elseif item and Enum.SpellBookItemType
                        and item.itemType == Enum.SpellBookItemType.Flyout
                        and GetFlyoutInfo and GetFlyoutSlotInfo then
                        local _, _, count = GetFlyoutInfo(item.actionID)
                        for flyoutSlot = 1, count or 0 do
                            local id, _, _, _, slotSpec = GetFlyoutSlotInfo(item.actionID, flyoutSlot)
                            local inferredSpec = tonumber(slotSpec) or spec
                            if tonumber(id) == spellID and inferredSpec then
                                inferred[inferredSpec] = true
                            end
                        end
                    end
                end
            end
        end
    end
    if not hasSpecs(inferred) and current and IsPlayerSpell and IsPlayerSpell(spellID) then
        inferred[current] = true
    end
    return inferred
end

local function addCustom(db, id)
    local key = "custom:" .. tostring(id)
    if not db.buffs[key] then
        local info = C_Spell.GetSpellInfo(id)
        local specs = inferSpecs(id)
        local buff = { spellID = id, label = info and info.name, specs = specs }
        if hasSpecs(specs) then
            buff.allSpecs = false
            buff.validSpecs = {}
            for specID in pairs(specs) do buff.validSpecs[specID] = true end
        end
        profiles.InitCustom(buff, key)
        db.buffs[key] = buff
    end
    local order, seen = {}, {}
    for _, existing in ipairs(db.customOrder) do
        if not seen[existing] then
            order[#order + 1], seen[existing] = existing, true
        end
    end
    if not seen[key] then order[#order + 1] = key end
    db.customOrder, db.selectedBuff = order, key
end

local function selectedKey()
    local db = addon.db.buffHealthColor
    if type(db.buffs[db.selectedBuff]) == "table" then return db.selectedBuff end
    return firstKey
end

local function profile()
    return addon.db.buffHealthColor.buffs[selectedKey()]
end

local function editProfile()
    local key = selectedKey()
    local p = addon.db.buffHealthColor.buffs[key]
    if not defaults[key] then profiles.InitCustom(p, key) end
    return p
end

local function options()
    local db, result, seen = addon.db.buffHealthColor, {}, {}
    local function add(key)
        local p = db.buffs[key]
        if type(p) ~= "table" or seen[key] then return end
        seen[key] = true
        result[#result + 1] = {
            value = key, label = p.label or ("Spell " .. tostring(p.spellID or key)),
            icon = p.spellID and C_Spell.GetSpellTexture(p.spellID),
        }
    end
    for _, key in ipairs(profiles.order) do add(key) end
    for _, key in ipairs(db.customOrder) do add(key) end
    return result
end

local function validSpecs()
    local builtin = defaults[selectedKey()]
    if builtin then return builtin.validSpecs end
    local specs = profile().validSpecs
    if hasSpecs(specs) then return specs end
end

local function fixedSpec()
    local specs = validSpecs()
    if not specs then return end
    local only
    for _, option in ipairs(healerSpecs) do
        if containsSpec(specs, option.id) then
            if only then return end
            only = option.id
        end
    end
    return only
end

local function available()
    return ElvUI ~= nil and not InCombatLockdown()
end

local function editable()
    return available() and addon.db.buffHealthColor.enabled == true
end

function UI.BuildBuffHealthColor(page, gate)
    local function changed()
        addon:NotifyFeature("buffHealthColor")
        UI.Refresh(page)
    end

    UI.Header(page, "Buff Health Color")
    UI.Text(page, function()
        if not ElvUI then
            return "Load ElvUI to change buff colors. For EllesmereUI Raid Frames, use its Buff Manager."
        end
        if InCombatLockdown() then return "Leave combat to change buff health colors." end
        return "Enable buff health colors, then choose a buff to edit. Only buffs you cast recolor ElvUI health bars."
    end)
    UI.Checkbox(page, "buffHealthColor_enabled", "Enable buff health colors", false,
        function() return addon.db.buffHealthColor.enabled == true end,
        function(value)
            addon.db.buffHealthColor.enabled = value == true
            changed()
        end, gate(available))

    local watch = { "buffHealthColor_enabled" }
    local config = gate(editable, watch)
    UI.Dropdown(page, "buffHealthColor_selectedBuff", "Selected buff", nil, selectedKey,
        function(value)
            local db = addon.db.buffHealthColor
            if type(db.buffs[value]) ~= "table" then return end
            if not defaults[value] then
                local listed = false
                for _, key in ipairs(db.customOrder) do
                    if key == value then listed = true; break end
                end
                if not listed then return end
            end
            db.selectedBuff = value
            UI.Refresh(page)
        end, options, config)

    UI.Button(page, "Custom buff", "Add custom ID", function()
        local owner = addon.db.buffHealthColor
        local function popupGuard()
            return editable() and addon.db.buffHealthColor == owner
        end
        UI.Input(page, "Add buff spell ID", "", function(text)
            local id = tonumber(text)
            if not id or id < 1 or id == math.huge or id ~= math.floor(id) then
                return false, "Enter a positive whole spell ID."
            end
            addCustom(owner, id)
            changed()
            return true
        end, { guard = popupGuard })
    end, config)

    UI.Text(page, function() return "Spell ID: " .. tostring(profile().spellID or "") end)
    UI.Checkbox(page, "buffHealthColor_buffs_enabled", "Enable selected buff",
        function()
            local builtin = defaults[selectedKey()]
            return not builtin or builtin.enabled
        end,
        function() return profile().enabled == true end,
        function(value)
            profile().enabled = value == true
            changed()
        end, config)
    local function defaultColor()
        return (defaults[selectedKey()] or defaults[firstKey]).color
    end
    UI.Color(page, "buffHealthColor_buffs_color", "Buff color", defaultColor,
        function() return profile().color or defaultColor() end,
        function(color)
            profile().color = color
            changed()
        end, config)

    UI.Header(page, "Frames to Recolor")
    local frames = {
        { "player", "Player" }, { "target", "Target" }, { "party", "Party" },
        { "raid1", "Raid 1" }, { "raid2", "Raid 2" }, { "raid3", "Raid 3" },
    }
    for _, option in ipairs(frames) do
        local key, label = option[1], option[2]
        local default = defaults[firstKey].frames[key]
        UI.Checkbox(page, "buffHealthColor_buffs_frames_" .. key, label, default,
            function()
                local saved = profile().frames
                if not saved or saved[key] == nil then return default end
                return saved[key] == true
            end,
            function(value)
                editProfile().frames[key] = value == true
                changed()
            end, config)
    end

    UI.Header(page, "Active specializations")
    UI.Text(page, function()
        if fixedSpec() then return "Only one specialization can use this buff, so its selection is locked." end
        return "Choose when to recolor health bars for the selected buff."
    end)
    local function allowAll() return not validSpecs() end
    local function allEditable() return editable() and allowAll() end
    UI.Checkbox(page, "buffHealthColor_buffs_allSpecs", "All specializations", true,
        function() return allowAll() and profile().allSpecs ~= false end,
        function(value)
            profile().allSpecs = value == true
            changed()
        end, gate(allEditable, watch, allowAll))

    for _, option in ipairs(healerSpecs) do
        local id, label = option.id, option.label
        local function shown()
            local specs = validSpecs()
            return not specs or containsSpec(specs, id)
        end
        local function specEditable()
            return editable() and shown() and fixedSpec() ~= id
        end
        UI.Checkbox(page, "buffHealthColor_buffs_specs_" .. id, label,
            function()
                local builtin = defaults[selectedKey()]
                if builtin then return containsSpec(builtin.specs, id) end
                return containsSpec(profile().validSpecs, id)
            end,
            function() return fixedSpec() == id or containsSpec(profile().specs, id) end,
            function(value)
                local p = editProfile()
                p.specs[tostring(id)] = nil
                p.specs[id] = value == true
                p.allSpecs = false
                changed()
            end, gate(specEditable, watch, shown))
    end

    local function removable()
        return tostring(selectedKey()):match("^custom:") ~= nil
    end
    local function canRemove() return editable() and removable() end
    UI.Button(page, "Selected custom buff", "Remove", function()
        local key = selectedKey()
        local db = addon.db.buffHealthColor
        db.buffs[key] = nil
        for i = #db.customOrder, 1, -1 do
            if db.customOrder[i] == key then table.remove(db.customOrder, i) end
        end
        db.selectedBuff = firstKey
        changed()
    end, gate(canRemove, watch, removable))
end
