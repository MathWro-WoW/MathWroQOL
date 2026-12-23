-- Developer-only smoke test for bag-selected food and water tracker icons.
-- This file is outside MathWroQOL.toc and is never loaded by the addon.

local section
local bags = {}
local items = {}
local requested = {}
local timers = {}
local eventFrame
local playerLevel = 30
local combat, bagScans = false, 0
local eventFrames = {}
local overlays = {}
GameTooltip = { IsOwned = function() return false end }
function InCombatLockdown() return combat end

local function defineItem(itemID, spellID, minLevel, itemLevel, usable, cached, spellName)
    items[itemID] = {
        spellID = spellID,
        spellName = spellName,
        minLevel = minLevel,
        itemLevel = itemLevel,
        usable = usable ~= false,
        cached = cached ~= false,
    }
end

local function setBags(...)
    bags = { ... }
end

C_Container = {
    GetContainerNumSlots = function(bag)
        if bag == 0 then bagScans = bagScans + 1 end
        return bags[bag + 1] and #bags[bag + 1] or 0
    end,
    GetContainerItemInfo = function(bag, slot)
        return bags[bag + 1] and bags[bag + 1][slot] or nil
    end,
}

C_Item = {
    GetItemInfo = function(itemID)
        local item = items[itemID]
        if not item or not item.cached then return nil end
        return "Item " .. itemID, nil, nil, item.itemLevel, item.minLevel, nil, nil, nil,
            nil, 100000 + itemID, nil, 0, item.subclass or 5
    end,
    GetItemSpell = function(itemID)
        local item = items[itemID]
        if not item or not item.cached then return nil end
        return item.spellName or ("Spell " .. item.spellID), item.spellID
    end,
    IsUsableItem = function(itemID)
        local item = items[itemID]
        return item and item.usable or false, false
    end,
    RequestLoadItemDataByID = function(itemID)
        requested[itemID] = (requested[itemID] or 0) + 1
    end,
    GetItemCount = function(itemID)
        local count = 0
        for _, bag in ipairs(bags) do
            for _, item in ipairs(bag) do
                if item.itemID == itemID then count = count + item.stackCount end
            end
        end
        return count
    end,
}

C_PlayerInfo = {
    CanUseItem = function(itemID)
        local item = items[itemID]
        return item and item.usable or false
    end,
}

ITEM_CONJURED = "Herbeigezaubert"
C_TooltipInfo = {
    GetItemByID = function(itemID)
        local item = items[itemID]
        if not item or not item.cached or item.tooltipMissing then return nil end
        local lines = { { leftText = "Item " .. itemID } }
        if item.conjured then lines[#lines + 1] = { leftText = ITEM_CONJURED } end
        return { lines = lines }
    end,
}

C_Spell = {
    GetSpellName = function(spellID)
        if spellID == 433 or spellID == 274911 or spellID == 65422 then return "Food" end
        if spellID == 430 then return "Drink" end
        if spellID == 283383 then return "Eat" end
        if spellID == 1291857 then return "Food & Drink" end
        if spellID == 1248378 then return "Nahrhafte Nahrung" end
    end,
}

function UnitLevel(unit)
    assert(unit == "player")
    return playerLevel
end

C_Timer = {
    After = function(_, callback)
        timers[#timers + 1] = callback
    end,
}

local function flushTimers()
    while #timers > 0 do
        local pending = timers
        timers = {}
        for _, callback in ipairs(pending) do callback() end
    end
end

function CreateFrame(_, _, _, template)
    if template == "InsecureActionButtonTemplate" then
        local button = { attributes = {} }
        function button:SetAttribute(key, value) self.attributes[key] = value end
        function button:Show() self.shown = true end
        function button:Hide() self.shown = false end
        for _, method in ipairs({
            "RegisterForClicks", "SetHighlightTexture", "SetScript", "SetParent",
            "ClearAllPoints", "SetAllPoints", "SetFrameStrata", "SetFrameLevel",
        }) do button[method] = function() end end
        overlays[#overlays + 1] = button
        return button
    end
    local frame = { events = {} }
    function frame:RegisterEvent(event) self.events[event] = true end
    function frame:RegisterUnitEvent(event, unit)
        assert(unit == "player")
        self:RegisterEvent(event)
    end
    function frame:UnregisterEvent(event) self.events[event] = nil end
    function frame:UnregisterAllEvents() self.events = {} end
    function frame:SetScript(_, handler) self.onEvent = handler end
    eventFrame = frame
    eventFrames[#eventFrames + 1] = frame
    return frame
end

local CT = { sections = {} }
function CT:RegisterSection(def)
    self.sections[def.name] = def
    section = def
end
function CT:GetHostKey(key) return key end
function CT:ApplySectionFont() end
function CT:ApplyCooldownFont() end
function CT:LayoutSection() end
function CT.UpdateButtonCooldownFromSpell() end
function CT.CreateButton(sectionName)
    local button = { cooldown = {}, countText = {}, _sectionName = sectionName }
    button.icon = { SetTexture = function(_, texture) button.texture = texture end }
    function button.countText:SetText(text) button.count = text end
    function button.countText:Show() button.countShown = true end
    function button.countText:Hide() button.countShown = false end
    function button:SetSize() end
    function button:Show() self.shown = true end
    function button:Hide() self.shown = false end
    function button:IsShown() return self.shown == true end
    button.IsVisible = button.IsShown
    function button:GetFrameStrata() return "MEDIUM" end
    function button:GetFrameLevel() return 5 end
    return button
end

local addon = {
    combatTracker = CT,
    db = {
        combatTracker = {
            enabled = true,
            masque = { enabled = false },
            frames = {
                consumables = {
                    enabled = true,
                    hideIfMissing = false,
                    showCombatPotions = false,
                    showHealingPotions = false,
                    showManaPotions = false,
                    showHealthstone = false,
                    showFood = true,
                    showWater = true,
                    customItems = {},
                    itemOrder = {},
                    iconWidth = 36,
                    iconHeight = 36,
                    stackCountEnabled = true,
                },
                foodWater = {
                    enabled = false,
                    iconWidth = 42,
                    iconHeight = 42,
                    stackCountEnabled = true,
                },
            },
        },
    },
}

assert(loadfile("Features/CombatTracker/Consumables.lua"))("MathWroQOL", addon)
assert(section, "consumables section did not register")

-- Food spell ranks, drink spell ranks, and the health-and-mana Food spell use
-- stable spell IDs, rather than localized item names or tooltip text.
defineItem(100, 433, 20, 30)       -- food, lower required level
defineItem(101, 434, 30, 25)       -- food, selected over 100
-- Same level: higher item level wins; same item level: lowest item ID wins.
defineItem(102, 435, 30, 50)
defineItem(103, 900003, 30, 50, true, true, "Food")  -- future Food rank
defineItem(200, 430, 30, 60)       -- water; must not displace food
-- Current Food & Drink effect can satisfy both toggles, but remains one icon.
defineItem(300, 1291857, 30, 70)
-- A food-class item with an unrelated use spell must not be shown.
defineItem(400, 900000, 30, 999)
-- A level-locked and an otherwise unusable food must not replace the usable best item.
defineItem(500, 1129, 31, 999)
defineItem(600, 1129, 30, 999, false)
setBags(
    {
        { itemID = 100, iconFileID = 100100, stackCount = 2 },
        { itemID = 102, iconFileID = 100102, stackCount = 3 },
        { itemID = 103, iconFileID = 100103, stackCount = 4 },
        { itemID = 200, iconFileID = 100200, stackCount = 1 },
        { itemID = 300, iconFileID = 100300, stackCount = 5 },
        { itemID = 400, iconFileID = 100400, stackCount = 9 },
        { itemID = 500, iconFileID = 100500, stackCount = 9 },
        { itemID = 600, iconFileID = 100600, stackCount = 9 },
    },
    {
        { itemID = 102, iconFileID = 100102, stackCount = 7 },
        { itemID = 200, iconFileID = 100200, stackCount = 2 },
    }
)
section:ScanBags()
assert(#section.buttons == 1 and section.buttons[1]._itemID == 300,
    "the highest eligible hybrid must satisfy both categories with one icon")
assert(section.buttons[1]:IsShown(), "a hybrid food and water selection must render")
assert(section.buttons[1].count == "5" and section.buttons[1].countShown,
    "food and water stack counts must include one-stack-capable count rendering")

-- Removing the hybrid makes food select by required level, item level, then item ID.
setBags(
    {
        { itemID = 100, iconFileID = 100100, stackCount = 2 },
        { itemID = 102, iconFileID = 100102, stackCount = 3 },
        { itemID = 103, iconFileID = 100103, stackCount = 4 },
        { itemID = 200, iconFileID = 100200, stackCount = 1 },
    },
    {
        { itemID = 102, iconFileID = 100102, stackCount = 7 },
        { itemID = 200, iconFileID = 100200, stackCount = 2 },
    }
)
section:ScanBags()
assert(section.buttons[1]._itemID == 102 and section.buttons[1].count == "10",
    "food selection must sum matching bag stacks and break equal item-level ties by item ID")
assert(section.buttons[2]._itemID == 200 and section.buttons[2].count == "3",
    "water selection must sum matching bag stacks")

addon.db.combatTracker.frames.consumables.stackCountEnabled = false
section:ScanBags()
assert(not section.buttons[1].countShown and not section.buttons[2].countShown,
    "the stack-count setting must hide food and water counts")
addon.db.combatTracker.frames.consumables.stackCountEnabled = true

-- Depleting the best food falls back to the remaining eligible food, never a missing icon.
setBags({ { itemID = 100, iconFileID = 100100, stackCount = 1 } })
section:ScanBags()
assert(section.buttons[1]._itemID == 100 and section.buttons[1].count == "1" and section.buttons[1].countShown,
    "depleting the selected food must choose the next usable bag food and show one")
assert(not section.buttons[2]:IsShown(), "food/water icons must disappear when their bag match is absent")

addon.db.combatTracker.frames.consumables.showFood = false
section:ScanBags()
assert(not section.buttons[1]:IsShown(), "disabled food tracking must show no food icon")
addon.db.combatTracker.frames.consumables.showFood = true
local consumablesFrameDb = addon.db.combatTracker.frames.consumables
consumablesFrameDb.customItems = { [100] = true }
consumablesFrameDb.itemOrder = { 100 }
section:ScanBags()
assert(section.buttons[1]._category == "custom" and section.buttons[1].countShown,
    "a selected food also tracked as custom must still show its one-item count")
consumablesFrameDb.customItems = {}
consumablesFrameDb.itemOrder = {}

-- Old custom entries can duplicate catalog IDs, even with their categories disabled.
consumablesFrameDb.customItems = { [241304] = true, [5512] = true, [9000] = true }
consumablesFrameDb.itemOrder = { 241304, 9000, 241304, 5512, 5512 }
section:Initialize()
assert(not consumablesFrameDb.customItems[241304] and not consumablesFrameDb.customItems[5512]
    and consumablesFrameDb.customItems[9000]
    and table.concat(consumablesFrameDb.itemOrder, ",") == "241304,9000,5512",
    "login must remove catalog overlaps before settings open and keep the first saved position")
consumablesFrameDb.customItems, consumablesFrameDb.itemOrder = {}, {}

-- Uncached food is requested once and becomes eligible through ITEM_DATA_LOAD_RESULT.
defineItem(700, 1129, 30, 70, true, false)
setBags({ { itemID = 700, iconFileID = 100700, stackCount = 6 } })
section:ScanBags()
assert(requested[700] == 1 and not section.buttons[1]:IsShown(),
    "uncached bag food must request data and remain hidden until data is available")
items[700].cached = true
eventFrame:onEvent("ITEM_DATA_LOAD_RESULT", 700, true)
flushTimers()
assert(section.buttons[1]._itemID == 700 and section.buttons[1].count == "6",
    "item-data completion must refresh the selected food without polling")

-- Level changes must reevaluate selection, including candidates previously too high.
defineItem(701, 1129, 31, 80)
setBags({ { itemID = 700, iconFileID = 100700, stackCount = 6 }, { itemID = 701, iconFileID = 100701, stackCount = 2 } })
playerLevel = 30
section:ScanBags()
assert(section.buttons[1]._itemID == 700, "items above the player level must not be selected")
playerLevel = 31
eventFrame:onEvent("PLAYER_LEVEL_UP")
flushTimers()
assert(section.buttons[1]._itemID == 701, "level-up must refresh to the highest newly usable food")

-- Inventory display must not depend on temporary eating/drinking usability.
local policyDb = addon.db.combatTracker.frames.consumables
policyDb.excludeBuffFood = true
policyDb.foodWaterPreference = "quantity"
defineItem(2070, 433, 1, 5)
defineItem(961, 433, 0, 5)
defineItem(159, 430, 1, 5)
local originalIsUsableItem = C_Item.IsUsableItem
C_Item.IsUsableItem = function() return false, false end
setBags({
    { itemID = 2070, stackCount = 2, iconFileID = 132354 },
    { itemID = 961, stackCount = 8, iconFileID = 134181 },
    { itemID = 159, stackCount = 4, iconFileID = 132794 },
}, { { itemID = 2070, stackCount = 3, iconFileID = 132354 } })
section:ScanBags()
assert(section.buttons[1]:IsShown() and section.buttons[1]._itemID == 2070
    and section.buttons[1].count == "5" and section.buttons[2]._itemID == 159,
    "food and water must remain visible when temporarily unusable, including with buff exclusion enabled")
setBags({ { itemID = 961, stackCount = 8, iconFileID = 134181 } })
section:ScanBags()
assert(section.buttons[1]:IsShown() and section.buttons[1]._itemID == 961
    and section.buttons[1].count == "8",
    "Healing Herb must remain an eligible plain-food fallback")
C_Item.IsUsableItem = originalIsUsableItem
policyDb.excludeBuffFood = false
policyDb.foodWaterPreference = "itemLevel"

-- Quantity preference uses total bag counts only after required level matches.
local selectionDb = addon.db.combatTracker.frames.consumables
defineItem(800, 435, 31, 80)
defineItem(801, 435, 31, 70)
defineItem(802, 435, 30, 99)
defineItem(810, 430, 31, 80)
defineItem(811, 430, 31, 70)
setBags({
    { itemID = 800, stackCount = 2 },
    { itemID = 801, stackCount = 3 },
    { itemID = 802, stackCount = 100 },
    { itemID = 810, stackCount = 6 },
    { itemID = 811, stackCount = 4 },
}, {
    { itemID = 801, stackCount = 17 },
    { itemID = 811, stackCount = 8 },
})
section:ScanBags()
assert(section.buttons[1]._itemID == 800 and section.buttons[2]._itemID == 810,
    "existing selection must prefer item level when no quantity preference is saved")
selectionDb.foodWaterPreference = "quantity"
section:ScanBags()
assert(section.buttons[1]._itemID == 801 and section.buttons[1].count == "20"
    and section.buttons[2]._itemID == 811 and section.buttons[2].count == "12",
    "same-level quantity preference must sum all stacks for both food and water, without preferring lower-level food")
bags[1][1].stackCount = 20
eventFrame:onEvent("BAG_UPDATE")
flushTimers()
assert(section.buttons[1]._itemID == 800,
    "equal quantities must fall back to item level on a bag refresh")
selectionDb.foodWaterPreference = "itemLevel"

-- Forever's Nutritious Food grants a buff; identify its localized effect, not an item name.
defineItem(2680, 1248378, 31, 90, true, true, "Nahrhafte Nahrung")
setBags({ { itemID = 800, stackCount = 2 }, { itemID = 2680, stackCount = 10 },
    { itemID = 810, stackCount = 6 } })
section:ScanBags()
assert(section.buttons[1]._itemID == 2680,
    "buff-granting food must remain eligible when exclusion is off")
selectionDb.excludeBuffFood = true
section:ScanBags()
assert(section.buttons[1]._itemID == 800 and section.buttons[2]._itemID == 810,
    "buff exclusion must retain plain restoration food and water")

-- Unknown effects cannot safely be called restoration-only, including hybrid effects.
defineItem(899, 900899, 31, 100, true, true, "Food & Drink")
setBags({ { itemID = 899, stackCount = 100 }, { itemID = 800, stackCount = 2 },
    { itemID = 810, stackCount = 6 } })
section:ScanBags()
assert(section.buttons[1]._itemID == 800 and section.buttons[2]._itemID == 810,
    "an unverified hybrid must not bypass buff exclusion through the water selection")
selectionDb.excludeBuffFood = false
section:ScanBags()
assert(section.buttons[1]._itemID == 899 and not section.buttons[2]:IsShown(),
    "turning exclusion off must restore normal hybrid recognition and de-duplication")
selectionDb.excludeBuffFood = true
setBags({ { itemID = 2680, stackCount = 10 } })
section:ScanBags()
assert(not section.buttons[1]:IsShown() and not section.buttons[2]:IsShown(),
    "an all-buff-food bag must show no automatic food icon rather than a missing-item fallback")
selectionDb.excludeBuffFood = false

-- Opt-in mage priority outranks level/quantity, but never character requirements.
defineItem(1113, 433, 1, 5)
defineItem(5350, 430, 1, 5)
items[1113].conjured, items[5350].conjured = true, true
setBags({
    { itemID = 1113, stackCount = 1 }, { itemID = 5350, stackCount = 2 },
    { itemID = 800, stackCount = 40 }, { itemID = 810, stackCount = 40 },
})
selectionDb.foodWaterPreference = "quantity"
section:ScanBags()
assert(section.buttons[1]._itemID == 800 and section.buttons[2]._itemID == 810,
    "without mage priority, higher-level ordinary food and water must still win")
selectionDb.preferMageFood = true
section:ScanBags()
assert(section.buttons[1]._itemID == 1113 and section.buttons[1].count == "1"
    and section.buttons[2]._itemID == 5350 and section.buttons[2].count == "2",
    "mage priority must prefer eligible conjured food and water over higher-level, more plentiful ordinary items")

defineItem(1114, 434, 1, 10)
items[1114].conjured = true
bags[1][#bags[1] + 1] = { itemID = 1114, stackCount = 3 }
section:ScanBags()
assert(section.buttons[1]._itemID == 1114,
    "normal same-level preference must still choose among mage foods")
bags[1][1].stackCount = 8
section:ScanBags()
assert(section.buttons[1]._itemID == 1113,
    "quantity preference must rank mage foods by count rather than item level")
selectionDb.foodWaterPreference = "itemLevel"
section:ScanBags()
assert(section.buttons[1]._itemID == 1114,
    "item-level preference must still rank mage foods by item level")
items[1114].minLevel = 32
items[1113].usable = false
section:ScanBags()
assert(section.buttons[1]._itemID == 800 and section.buttons[2]._itemID == 5350,
    "unusable mage food must fall back to eligible ordinary food without losing mage water")

-- A mage refreshment can satisfy both categories without creating duplicate icons.
defineItem(113509, 1291857, 20, 30)
items[113509].conjured = true
setBags({
    { itemID = 113509, stackCount = 2 },
    { itemID = 800, stackCount = 40 }, { itemID = 810, stackCount = 40 },
}, { { itemID = 113509, stackCount = 4 } })
selectionDb.excludeBuffFood = true
section:ScanBags()
assert(section.buttons[1]._itemID == 113509 and section.buttons[1].count == "6"
    and not section.buttons[2]:IsShown(),
    "mage food/water hybrids must sum stacks, remain one icon, and work with buff exclusion")
items[113509].tooltipMissing = true
section:ScanBags()
assert(section.buttons[1]._itemID == 800 and section.buttons[2]._itemID == 810,
    "missing conjured tooltip metadata must leave normal selection available")
items[113509].tooltipMissing = false
items[113509].spellID, items[113509].spellName = 1248378, "Nahrhafte Nahrung"
section:ScanBags()
assert(section.buttons[1]._itemID == 800 and section.buttons[2]._itemID == 810,
    "mage priority must not bypass buff-food exclusion")
items[113509].spellID, items[113509].spellName = 1291857, nil
selectionDb.preferMageFood = false
section:ScanBags()
assert(section.buttons[1]._itemID == 800 and section.buttons[2]._itemID == 810,
    "turning mage priority off must restore normal food/water ranking")
selectionDb.excludeBuffFood = false
selectionDb.foodWaterPreference = "itemLevel"

-- Splitting moves only the selected automatic food/water, including custom overlap.
defineItem(9000, 9000, 1, 1)
selectionDb.customItems = { [9000] = true, [800] = true }
selectionDb.itemOrder = { 9000, 800 }
selectionDb.hideIfMissing = true
setBags({
    { itemID = 9000, stackCount = 3 }, { itemID = 800, stackCount = 1 },
    { itemID = 810, stackCount = 4 },
})
section:ScanBags()
assert(#section:GetIcons() == 3, "combined display must retain custom consumables, food, and water")
addon.db.combatTracker.frames.foodWater.enabled = true
section:ScanBags()
assert(#section:GetIcons() == 1 and section:GetIcons()[1]._itemID == 9000,
    "separate frame must remove selected food/water from the ordinary consumables group")
local foodWater = assert(CT.sections.foodWater, "food/water display must register independently")
assert(#foodWater:GetIcons() == 2 and foodWater:GetIcons()[1]._itemID == 800
    and foodWater:GetIcons()[1].count == "1" and foodWater:GetIcons()[2]._itemID == 810,
    "separate display must preserve food-then-water ordering and custom-overlap single counts")
selectionDb.customItems[810] = true
selectionDb.itemOrder = { 9000, 810, 800 }
bags[1][3].stackCount = 1
section:ScanBags()
assert(#section:GetIcons() == 1 and #foodWater:GetIcons() == 2
    and foodWater:GetIcons()[1]._itemID == 800 and foodWater:GetIcons()[2]._itemID == 810
    and foodWater:GetIcons()[2].count == "1",
    "selected custom water must move once, after food, and retain its single-item count")
addon.db.combatTracker.frames.foodWater.stackCountEnabled = false
foodWater:RebuildIcons()
assert(not foodWater:GetIcons()[1].countShown and selectionDb.stackCountEnabled,
    "separate food/water count preferences must not change ordinary consumable text")
addon.db.combatTracker.frames.foodWater.stackCountEnabled = true
setBags({ { itemID = 9000, stackCount = 3 }, { itemID = 113509, stackCount = 2 } })
section:ScanBags()
assert(#foodWater:GetIcons() == 1 and foodWater:GetIcons()[1]._itemID == 113509,
    "a split hybrid must remain a single icon without displacing ordinary consumables")
selectionDb.enabled = false
section:ScanBags()
assert(#section:GetIcons() == 0 and #foodWater:GetIcons() == 0,
    "disabling consumables must clear both combined and separate displays")
selectionDb.enabled = true
addon.db.combatTracker.frames.foodWater.enabled = false
section:ScanBags()
assert(#section:GetIcons() == 2 and #foodWater:GetIcons() == 0,
    "turning separate display off must return food/water to the original group without duplicates")
selectionDb.customItems, selectionDb.itemOrder = {}, {}

local function assertIcons(expected, message)
    local ids = {}
    for _, button in ipairs(section:GetIcons()) do ids[#ids + 1] = button._itemID end
    local actual = table.concat(ids, ",")
    assert(actual == expected, message .. ": " .. actual)
end

-- Concentrated R1 beats ordinary R2 despite its lower item level. A pending
-- stronger rank must not displace a usable potion until its data arrives.
selectionDb.showHealingPotions, selectionDb.strongestOnly = true, true
selectionDb.hideIfMissing = false
selectionDb.customItems = { [9000] = true }
selectionDb.itemOrder = { 241305, 9000, 241304, 271884, 271883 }
defineItem(241305, 1234768, 31, 278)
defineItem(241304, 1234768, 31, 295)
defineItem(271883, 1295247, 31, 278)
defineItem(271884, 1295247, 31, 295, true, false)
setBags({ { itemID = 241305, stackCount = 20 }, { itemID = 241304, stackCount = 3 },
    { itemID = 271883, stackCount = 2 }, { itemID = 271884, stackCount = 1 },
    { itemID = 800, stackCount = 2 } }, { { itemID = 271883, stackCount = 3 } })
local orderUpdates = {}
section.onItemsChanged = function()
    local button = section.buttons[2]
    orderUpdates[#orderUpdates + 1] = button and button._itemID or 0
end
section:ScanBags()
section:ScanBags()
assertIcons("9000,271883,800", "strongest-only must preserve custom placeholders, order and automatic food")
assert(requested[271884] == 1 and section.buttons[2].count == "5" and section.buttons[2].countShown,
    "only the selected rank's stacks should count while a stronger rank is pending")
items[271884].cached = true
eventFrame:onEvent("ITEM_DATA_LOAD_RESULT", 271884, true)
flushTimers()
assertIcons("9000,271884,800", "item data should promote the strongest carried rank")
assert(not section.buttons[2].countShown, "a single potion must not retain an earlier rank's stack count")
setBags({ { itemID = 241305, stackCount = 20 }, { itemID = 241304, stackCount = 3 } })
eventFrame:onEvent("BAG_UPDATE")
flushTimers()
assertIcons("9000,241304", "depleted concentrated potions should fall back to ordinary R2")
setBags({})
section:ScanBags()
assertIcons("9000", "no carried rank must mean no built-in placeholder")
assert(table.concat(orderUpdates, ",") == "271883,271884,241304,0",
    "the order editor must see the completed rank changes and depletion, not identical bag scans")
section.onItemsChanged = nil
selectionDb.strongestOnly = false
section:ScanBags()
assertIcons("241305,9000,241304,271884,271883", "normal mode must restore all missing icons in saved order")

selectionDb.customItems, selectionDb.itemOrder = {}, {}
selectionDb.showFood, selectionDb.showWater, selectionDb.showHealingPotions = false, false, false
selectionDb.showCombatPotions, selectionDb.showManaPotions, selectionDb.showHealthstone = true, true, true
selectionDb.hideIfMissing, selectionDb.strongestOnly = true, true
local retailBag = {}
for _, id in ipairs({ 245903, 241288, 245898, 241308, 245916, 241300, 241301, 224464, 5512 }) do
    defineItem(id, id + 1, 31, 295)
    retailBag[#retailBag + 1] = { itemID = id, stackCount = 1 }
end
setBags(retailBag)
C_Item.IsUsableItem = function() return false, false end
section:ScanBags()
assertIcons("245898,241288,245916,224464,5512",
    "quality must beat fleeting, fleeting must win ties, and distinct effects and stones must survive")
items[245916].usable = false
section:ScanBags()
assertIcons("245898,241288,241300,224464,5512", "ineligible fleeting must not hide a usable regular potion")
items[245916].usable = true
selectionDb.strongestOnly = false
section:ScanBags()
assertIcons("245903,245898,241288,245916,241301,224464,5512",
    "normal mode must suppress only the regular counterpart of a carried fleeting rank")
C_Item.IsUsableItem = originalIsUsableItem
flushTimers()

-- Forever uses a separate verified catalog and retains item-spell cooldowns.
eventFrame:UnregisterAllEvents()
addon.isForever = true
assert(loadfile("Features/CombatTracker/Consumables.lua"))("MathWroQOL", addon)
local frameDb = addon.db.combatTracker.frames.consumables
frameDb.showFood = false
frameDb.showWater = false
frameDb.showCombatPotions = true
frameDb.showHealingPotions = false
frameDb.showManaPotions = false
frameDb.showHealthstone = false
frameDb.hideIfMissing = true
frameDb.itemOrder = {}
defineItem(250938, 910001, 1, 1)
setBags({ { itemID = 250938, iconFileID = 350938, stackCount = 2 } })
section:ScanBags()
assert(section.buttons[1] and section.buttons[1]._itemID == 250938 and section.buttons[1]._spellID == 910001,
    "Forever combat potions must use their verified catalog and item spell")

frameDb.showCombatPotions = false
frameDb.showHealthstone = true
frameDb.itemOrder = {}
defineItem(9421, 910002, 1, 1)
setBags({ { itemID = 9421, iconFileID = 309421, stackCount = 1 } })
section:ScanBags()
assert(section.buttons[1] and section.buttons[1]._itemID == 9421 and section.buttons[1]._spellID == 6262,
    "Forever Healthstone ranks must use the shared Healthstone cooldown")

frameDb.strongestOnly, frameDb.hideIfMissing = true, false
frameDb.showCombatPotions, frameDb.showHealingPotions, frameDb.showManaPotions = true, true, true
frameDb.itemOrder = {}
local foreverBag = {}
for _, id in ipairs({ 250938, 250940, 250932, 250933, 250944, 5631, 5633, 250952, 250951, 250953,
    118, 858, 929, 1710, 2455, 3385, 9421, 19012, 19013, 19011, 5512 }) do
    defineItem(id, id + 1, 1, 1)
    foreverBag[#foreverBag + 1] = { itemID = id, stackCount = 1 }
end
items[929].minLevel, items[929].itemLevel = 12, 22
items[858].minLevel, items[858].itemLevel = 3, 25
items[1710].minLevel = playerLevel + 1
items[3385].itemLevel = 15
setBags(foreverBag)
section:ScanBags()
assertIcons("250940,250933,250944,5633,250952,250951,250953,929,3385,19013",
    "Forever must select one eligible health and mana potion, one per combat effect and the improved stone")
assert(section.buttons[10]._spellID == 6262, "improved Healthstones must retain their shared cooldown")
items[929].usable = false
setBags({ { itemID = 118 }, { itemID = 858 }, { itemID = 929 }, { itemID = 1710 }, { itemID = 5512 } })
section:ScanBags()
assertIcons("858,5512", "Forever should fall back past locked and unusable potions and retain the base stone")
frameDb.showCombatPotions, frameDb.showHealingPotions, frameDb.showManaPotions = false, false, false
frameDb.strongestOnly, frameDb.hideIfMissing = false, true

-- A real bag scan publishes to both food extensions. Combat exit shares the
-- pending bag refresh and only clears macro commands when disabled in combat.
local function fire(event)
    for _, frame in ipairs(eventFrames) do
        if frame.events[event] then frame:onEvent(event) end
    end
end
local macros = {
    { "MQOL Food", "# MathWroQOL food\n#showtooltip" },
    { "MQOL Water", "# MathWroQOL water\n#showtooltip" },
}
local reads = 0
function GetNumMacros() reads = reads + 1; return #macros, 0 end
function GetMacroInfo(index) return macros[index][1], 134400, macros[index][2] end
function EditMacro(index, _, _, body)
    assert(not combat, "never update a macro in combat")
    macros[index][2] = body
end
assert(loadfile("Features/CombatTracker/FoodActions.lua"))("MathWroQOL", addon)
assert(loadfile("Features/CombatTracker/FoodMacros.lua"))("MathWroQOL", addon)
frameDb.showFood, frameDb.showWater = true, true
frameDb.clickableFoodWater, frameDb.smartFoodWaterMacros = true, true
section:Initialize()
combat = true
setBags({ { itemID = 800, stackCount = 1 } })
section:ScanBags()
flushTimers()
assert(#overlays == 0, "cold combat must not create clickable overlays")
local scanCount = bagScans
setBags({ { itemID = 113509, stackCount = 2 } })
combat = false
fire("PLAYER_REGEN_ENABLED")
flushTimers()
local exitScans = bagScans - scanCount
assert(macros[1][2]:find("/use [nocombat] item:113509", 1, true)
    and macros[2][2]:find("/use [nocombat] item:113509", 1, true),
    "combat reload must refresh both macro targets even without a bag event")
assert(#overlays == 1 and overlays[1].shown and overlays[1].attributes.item1 == "item:113509",
    "combat reload must re-arm clicks on the updated hybrid without a bag event")

scanCount = bagScans
local macroReads = reads
combat = true
setBags({ { itemID = 810, stackCount = 3 } })
fire("BAG_UPDATE")
combat = false
fire("PLAYER_REGEN_ENABLED")
flushTimers()
local coalescedScans, coalescedMacroReads = bagScans - scanCount, reads - macroReads
assert(not macros[1][2]:find("/use", 1, true) and macros[2][2]:find("item:810", 1, true),
    "the shared refresh must clear depleted food and synchronize the water target")

scanCount = bagScans
combat = true
fire("BAG_UPDATE")
frameDb.enabled = false
section:ScanBags()
combat = false
fire("PLAYER_REGEN_ENABLED")
flushTimers()
assert(scanCount == bagScans and not macros[2][2]:find("/use", 1, true)
    and not overlays[1].shown and overlays[1].attributes.item1 == nil
    and #section:GetIcons() == 0 and #CT.sections.foodWater:GetIcons() == 0,
    "combat exit must clear owned macro commands without scanning or reviving disabled displays")
assert(exitScans == 1 and coalescedScans == 1 and coalescedMacroReads == 1,
    ("combat exit must publish one shared scan, even with a bag event (alone=%d, with bags=%d, macro passes=%d)")
        :format(exitScans, coalescedScans, coalescedMacroReads))

Constants = { MacroConsts = { MAX_ACCOUNT_MACROS = 3 } }
function CreateMacro(name, icon, body, perCharacter)
    assert(not combat and not perCharacter)
    macros[#macros + 1] = { name, body }
    return #macros
end
C_TradeSkillUI = { GetItemCraftedQualityByItemInfo = function(id) return items[id].quality end }
frameDb.enabled, frameDb.showFood, frameDb.showWater = true, false, false
frameDb.clickableFoodWater, frameDb.smartFoodWaterMacros = false, false
defineItem(1251, 746, 1, 5)
defineItem(2581, 1159, 1, 10, true, false)
defineItem(3530, 3267, 1, 15, false)
defineItem(3531, 3268, playerLevel + 1, 20)
for _, id in ipairs({ 1251, 2581, 3530, 3531 }) do items[id].subclass = 7 end
setBags({ { itemID = 1251 }, { itemID = 2581 }, { itemID = 3530 }, { itemID = 3531 }, { itemID = 800 } })
assert(CT:CreateBandageMacro())
assert(macros[3][2]:find("item:1251", 1, true) and requested[2581] and #section:GetIcons() == 0,
    "select a usable bandage immediately, without adding a tracker icon or waiting for locked ranks")
items[2581].cached = true
eventFrame:onEvent("ITEM_DATA_LOAD_RESULT", 2581, true)
flushTimers()
assert(macros[3][2]:find("item:2581", 1, true), "late data must upgrade the selected bandage")
items[3530].usable = true
fire("SKILL_LINES_CHANGED")
flushTimers()
assert(macros[3][2]:find("item:3530", 1, true), "gaining First Aid skill must unlock the better bandage")
combat = true
setBags({ { itemID = 1251 } })
fire("BAG_UPDATE")
flushTimers()
assert(macros[3][2]:find("item:3530", 1, true), "leave the current macro alone during combat")
combat = false
fire("PLAYER_REGEN_ENABLED")
flushTimers()
assert(macros[3][2]:find("item:1251", 1, true), "bandages alone must refresh on combat exit")
setBags({})
fire("BAG_UPDATE")
flushTimers()
assert(not macros[3][2]:find("/use", 1, true), "depletion must clear stale bandage commands")

eventFrame:UnregisterAllEvents()
addon.isForever = false
assert(loadfile("Features/CombatTracker/Consumables.lua"))("MathWroQOL", addon)
section:Initialize()
items[2581].itemLevel, items[2581].quality, items[1251].quality = 5, 2, 1
setBags({ { itemID = 1251, stackCount = 10 }, { itemID = 2581 } })
section:ScanBags()
assert(macros[3][2]:find("item:2581", 1, true), "prefer crafted quality over quantity on equal-level bandages")
combat = true
frameDb.enabled = false
section:ScanBags()
combat = false
fire("PLAYER_REGEN_ENABLED")
flushTimers()
assert(not macros[3][2]:find("/use", 1, true), "disabling in combat must clear the bandage action on exit")
print("CombatTracker consumables food/water and bandages smoke test: PASS")
