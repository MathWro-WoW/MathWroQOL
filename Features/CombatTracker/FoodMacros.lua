local _, addon = ...
local CT = addon.combatTracker
local QUESTION_MARK = 134400
local foodWater = { "food", "water" }
local bandages = { "bandage" }
local macros = {
    food = { name = "MQOL Food", selection = "selectedFood", toggle = "showFood", condition = "[nocombat]" },
    water = { name = "MQOL Water", selection = "selectedWater", toggle = "showWater", condition = "[nocombat]" },
    bandage = { name = "MQOL Bandage", selection = "selectedBandage", condition = "[help,nodead][@player]" },
}
local byName = {}
for kind, macro in pairs(macros) do
    macro.marker = "# MathWroQOL " .. kind .. "\n"
    byName[macro.name] = kind
end

-- Only inspect General slots. False marks a duplicate or player-owned name;
-- a conflict must not block updates to unrelated macros.
local function findMacros()
    local found = {}
    local count = GetNumMacros()
    for index = 1, count do
        local name, _, body = GetMacroInfo(index)
        local kind = byName[name]
        if kind then
            local marker = macros[kind].marker
            found[kind] = found[kind] == nil and body and body:sub(1, #marker) == marker and index or false
        end
    end
    return found, count
end

function CT:GetSmartMacroStatus(flag)
    local db = addon.db.combatTracker
    local frame = db.frames.consumables
    local found = findMacros()
    local kinds = flag == "smartFoodWaterMacros" and foodWater or bandages
    for _, kind in ipairs(kinds) do
        if found[kind] == false then
            return macros[kind].name .. " has a name conflict in General Macros. Rename the conflicting macro, then try again."
        elseif not found[kind] then
            return macros[kind].name .. " is missing from General Macros. Click Create to restore it."
        end
    end
    if not db.enabled or not frame.enabled then
        return "Set up for all characters. Enable Combat Tracker and Consumables to resume automatic updates."
    end
    local active = "|cff66ff99Active for all characters.|r "
    if InCombatLockdown() then return active .. "Macro updates resume after combat." end
    if kinds == foodWater then
        return active .. "MQOL Food and MQOL Water use this character's supplies. Drag them from General Macros to your bars."
    end
    return active .. "MQOL Bandage uses this character's best available bandage. Drag it from General Macros to your bar."
end

local function macroBody(kind)
    local db = addon.db.combatTracker
    local frame = db.frames.consumables
    local macro = macros[kind]
    local selected = CT.sections.consumables[macro.selection]
    local body = macro.marker .. "#showtooltip"
    if db.enabled and frame.enabled and selected and (not macro.toggle or frame[macro.toggle]) then
        local item = "item:" .. selected.itemID
        body = body .. " " .. item .. "\n/use " .. macro.condition .. " " .. item
    end
    return body
end

local function updateMacro(kind, index)
    local _, _, current = GetMacroInfo(index)
    local body = macroBody(kind)
    if current ~= body then EditMacro(index, nil, nil, body) end
end

function CT:UpdateConsumableMacros()
    local frame = addon.db.combatTracker.frames.consumables
    if not (frame.smartFoodWaterMacros or frame.smartBandageMacro) or InCombatLockdown() then return end
    local found = findMacros()
    if frame.smartFoodWaterMacros then
        if found.food then updateMacro("food", found.food) end
        if found.water then updateMacro("water", found.water) end
    end
    if frame.smartBandageMacro and found.bandage then updateMacro("bandage", found.bandage) end
end

local function createMacros(kinds, flag)
    local db = addon.db.combatTracker
    local frame = db.frames.consumables
    if InCombatLockdown() then return false, "Leave combat before creating macros." end
    if not db.enabled or not frame.enabled then return false, "Enable Combat Tracker and Consumables first." end
    if kinds == foodWater and not (frame.showFood or frame.showWater) then
        return false, "Enable food or water tracking first."
    end
    local found, count = findMacros()
    local missing = 0
    for _, kind in ipairs(kinds) do
        if found[kind] == false then
            return false, "A General macro named " .. macros[kind].name .. " already exists and is not uniquely owned by MathWroQOL. Rename it first."
        end
        if not found[kind] then missing = missing + 1 end
    end
    local needed = count + missing - Constants.MacroConsts.MAX_ACCOUNT_MACROS
    if needed > 0 then return false, "Not enough General macro slots. Free " .. needed .. " slot(s), then try again." end

    CT.sections.consumables:ScanBags(kinds == bandages)
    for i, kind in ipairs(kinds) do
        if found[kind] then
            updateMacro(kind, found[kind])
        else
            if not CreateMacro(macros[kind].name, QUESTION_MARK, macroBody(kind), nil) then
                return false, "Could not create " .. macros[kind].name .. ". Try again."
            end
            -- Creation can reorder the remaining General slots.
            if i < #kinds then found = findMacros() end
        end
    end
    frame[flag] = true
    return true
end

function CT:CreateFoodWaterMacros()
    local ok, message = createMacros(foodWater, "smartFoodWaterMacros")
    if not ok then return false, message end
    return true, "MQOL Food and MQOL Water are ready in General Macros. Drag them onto your action bars; they follow the current character's selected food and water."
end

function CT:CreateBandageMacro()
    local ok, message = createMacros(bandages, "smartBandageMacro")
    if not ok then return false, message end
    local status = "Drag MQOL Bandage from General Macros onto your action bar."
    if not self.sections.consumables.selectedBandage then
        status = status .. " No usable bandages yet. The macro updates when you get one."
    end
    return true, status
end
