local _, addon = ...
local CT = addon.combatTracker

-- ── Known consumable item IDs ─────────────────────────────────────────────────
-- Keep display order independent of strength and crafted-quality badges.
local CONSUMABLE_IDS = { combatPotions = {}, healingPotions = {}, manaPotions = {}, healthstone = {} }
local FAMILY, STRENGTH = {}, {}
local ITEM_RANK, FLEETING_OF = {}, {}
local HEALTHSTONE_CD_SPELLS = {}

local function add(category, family, itemID, strength)
    local ids = CONSUMABLE_IDS[category]
    ids[#ids + 1] = itemID
    FAMILY[itemID], STRENGTH[itemID] = family, strength
end

if addon.isForever then
    local function ranks(category, family, ...)
        for rank = 1, select("#", ...) do
            add(category, family, select(rank, ...), rank)
        end
    end
    ranks("combatPotions", "frenzy", 250938, 250939, 250940, 250941, 250942, 250943)
    ranks("combatPotions", "spellblasting", 250932, 250933, 250934, 250935, 250936, 250937)
    ranks("combatPotions", "mender", 250944, 250945, 250946, 250947, 250948, 250949)
    ranks("combatPotions", "rage", 5631, 5633, 13442)
    for _, id in ipairs({ 250952, 250951, 250953 }) do
        add("combatPotions", id, id, 1)  -- distinct offensive effects
    end

    add("healingPotions", "health", 287966, 0)
    ranks("healingPotions", "health", 118, 858, 929, 1710, 3928, 13446)
    add("healingPotions", "health", 223913, 0)
    ranks("healingPotions", "health", 4596, 247239, 247240, 247241, 247242, 241650)
    ranks("manaPotions", "mana", 2455, 3385, 3827, 6149, 13443, 13444)

    local function stones(tier, base, improved, best)
        add("healthstone", "stone", base, tier * 3)
        add("healthstone", "stone", improved, tier * 3 + 1)
        add("healthstone", "stone", best, tier * 3 + 2)
    end
    stones(5, 9421, 19012, 19013)
    stones(4, 5510, 19010, 19011)
    stones(3, 5509, 19008, 19009)
    stones(2, 5511, 19006, 19007)
    stones(1, 5512, 19004, 19005)
    for _, itemID in ipairs(CONSUMABLE_IDS.healthstone) do
        HEALTHSTONE_CD_SPELLS[itemID] = 6262
    end
else
    local function potion(category, family, itemID, rank, fleetingID, strength)
        add(category, family, itemID, strength or rank)
        ITEM_RANK[itemID], FLEETING_OF[itemID] = rank, fleetingID
    end
    potion("combatPotions", "recklessness", 245902, 2)
    potion("combatPotions", "recklessness", 245903, 1)
    potion("combatPotions", "potential", 245897, 1)
    potion("combatPotions", "potential", 245898, 2)
    potion("combatPotions", "recklessness", 241288, 2, 245902)
    potion("combatPotions", "recklessness", 241289, 1, 245903)
    potion("combatPotions", "potential", 241308, 2, 245898)
    potion("combatPotions", "potential", 241309, 1, 245897)

    -- Both Concentrated qualities heal more than ordinary Silvermoon R2.
    potion("healingPotions", "health", 241304, 2)
    potion("healingPotions", "health", 241305, 1)
    potion("healingPotions", "health", 271883, 1, nil, 3)
    potion("healingPotions", "health", 271884, 2, nil, 4)

    potion("manaPotions", "mana", 245916, 2)
    potion("manaPotions", "mana", 245917, 1)
    potion("manaPotions", "mana", 241300, 2, 245916)
    potion("manaPotions", "mana", 241301, 1, 245917)

    add("healthstone", "demonic", 224464, 1)
    add("healthstone", "stone", 5512, 1)
    HEALTHSTONE_CD_SPELLS[224464], HEALTHSTONE_CD_SPELLS[5512] = 452930, 6262
end

-- Food and drink use stable effect spell IDs, rather than localized item names
-- or tooltip text. Their localized spell names extend that classification to
-- future ranks without parsing an item tooltip.
local FOOD_SPELL_IDS = { [433] = true, [434] = true, [435] = true,
    [1127] = true, [1129] = true, [1131] = true, [274911] = true }
local WATER_SPELL_IDS = { [430] = true, [431] = true, [432] = true,
    [1133] = true, [1135] = true }
local HYBRID_FOOD_WATER_SPELL_IDS = { [65422] = true, [283383] = true, [1291857] = true }
local FOOD_SPELL_NAME_IDS = { 433, 274911 }
local WATER_SPELL_NAME_IDS = { 430 }
local HYBRID_FOOD_WATER_SPELL_NAME_IDS = { 283383, 1291857 }
-- Forever's cooked buff foods use Nutritious Food rather than the plain Food effect.
local BUFF_FOOD_SPELL_IDS = { [1248378] = true, [1249513] = true }
local BUFF_FOOD_SPELL_NAME_IDS = { 1248378 }

-- Fallback icon shown when hideIfMissing=false and item is not in bags
local FALLBACK_ICON = 134400  -- classic potion flask icon

-- Builds the default display order from enabled categories + custom items.
-- Used to populate itemOrder when empty and by Config.lua to reset order.
local function buildDefaultOrder(frameDb)
    local order = {}
    if frameDb.showCombatPotions then
        for _, id in ipairs(CONSUMABLE_IDS.combatPotions) do
            table.insert(order, id)
        end
    end
    if frameDb.showHealingPotions then
        for _, id in ipairs(CONSUMABLE_IDS.healingPotions) do
            table.insert(order, id)
        end
    end
    if frameDb.showManaPotions then
        for _, id in ipairs(CONSUMABLE_IDS.manaPotions) do
            table.insert(order, id)
        end
    end
    if frameDb.showHealthstone then
        for _, id in ipairs(CONSUMABLE_IDS.healthstone) do
            table.insert(order, id)
        end
    end
    local customIDs = {}
    for id in pairs(frameDb.customItems or {}) do
        table.insert(customIDs, id)
    end
    table.sort(customIDs)
    for _, id in ipairs(customIDs) do
        table.insert(order, id)
    end
    return order
end

local consumables = {
    name           = "consumables",
    buttons        = {},
    eventFrame     = nil,
    bagScanPending = false,
    pendingItems   = {},
}

-- This display is populated by the same bag scan, not a second inventory tracker.
local foodWater = {
    name = "foodWater",
    displayName = "Food & Water",
    managedBy = "consumables",
    buttons = {},
}

local function requestItemData(self, itemID)
    if self.pendingItems[itemID] then return end
    self.pendingItems[itemID] = true
    C_Item.RequestLoadItemDataByID(itemID)
end

local function isStronger(id, current, found)
    if not current then return true end
    -- Forever's regular and discolored lines share a slot. Compare their
    -- level requirements and item levels before breaking ties by catalog rank.
    if addon.isForever and (FAMILY[id] == "health" or FAMILY[id] == "mana") then
        local item, best = found[id], found[current]
        if item.minLevel ~= best.minLevel then return item.minLevel > best.minLevel end
        if item.itemLevel ~= best.itemLevel then return item.itemLevel > best.itemLevel end
    end
    if STRENGTH[id] ~= STRENGTH[current] then return STRENGTH[id] > STRENGTH[current] end
    if FLEETING_OF[current] == id then return true end
    if FLEETING_OF[id] == current then return false end
    return id < current
end

local function strongestByFamily(self, found)
    local winners = {}
    local level = UnitLevel("player")
    for id, item in pairs(found) do
        local family = FAMILY[id]
        if family then
            local name, _, _, itemLevel, minLevel = C_Item.GetItemInfo(id)
            if not name then
                requestItemData(self, id)
            elseif (minLevel or 0) <= level and C_PlayerInfo.CanUseItem(id) then
                item.minLevel, item.itemLevel = minLevel or 0, itemLevel or 0
                if isStronger(id, winners[family], found) then winners[family] = id end
            end
        end
    end
    return winners
end

local function matchesEffectSpellName(spellName, referenceSpellIDs)
    if not spellName or not C_Spell or not C_Spell.GetSpellName then return false end
    for _, spellID in ipairs(referenceSpellIDs) do
        if spellName == C_Spell.GetSpellName(spellID) then return true end
    end
    return false
end

local function getFoodWaterType(itemID, excludeBuffFood)
    local spellName, spellID = C_Item.GetItemSpell(itemID)
    if not spellID then return nil end
    local isHybrid = HYBRID_FOOD_WATER_SPELL_IDS[spellID] == true
        or matchesEffectSpellName(spellName, HYBRID_FOOD_WATER_SPELL_NAME_IDS)
    local isFood = isHybrid or FOOD_SPELL_IDS[spellID] == true
        or BUFF_FOOD_SPELL_IDS[spellID] == true
        or matchesEffectSpellName(spellName, FOOD_SPELL_NAME_IDS)
        or matchesEffectSpellName(spellName, BUFF_FOOD_SPELL_NAME_IDS)
    local isWater = isHybrid or WATER_SPELL_IDS[spellID] == true
        or matchesEffectSpellName(spellName, WATER_SPELL_NAME_IDS)
    if not isFood and not isWater then return nil end

    -- No buff flag exists in the item API. When requested, only allow effects
    -- verified to restore health/mana without an additional food buff.
    if excludeBuffFood and isFood
        and not FOOD_SPELL_IDS[spellID] and not HYBRID_FOOD_WATER_SPELL_IDS[spellID] then
        return nil
    end

    return isFood, isWater, spellID
end

local function isConjuredFood(itemID)
    local tooltip = C_TooltipInfo.GetItemByID(itemID)
    if not tooltip then return false end
    for _, line in ipairs(tooltip.lines) do
        if line.leftText == ITEM_CONJURED then return true end
    end
    return false
end

local function isBetterCandidate(candidate, current, preference)
    if not current then return true end
    if candidate.isMageFood ~= current.isMageFood then
        return candidate.isMageFood
    end
    if candidate.minLevel ~= current.minLevel then
        return candidate.minLevel > current.minLevel
    end
    if preference == "quantity" and candidate.count ~= current.count then
        return candidate.count > current.count
    end
    if candidate.itemLevel ~= current.itemLevel then
        return candidate.itemLevel > current.itemLevel
    end
    if candidate.quality ~= current.quality then return candidate.quality > current.quality end
    return candidate.itemID < current.itemID
end

local function selectBagItems(self, bagItems, frameDb, bandages)
    local food, water, bandage
    local level = UnitLevel("player")
    local refreshments = frameDb.showFood or frameDb.showWater
    for id, item in pairs(bagItems) do
        local name, _, _, itemLevel, minLevel, _, _, _, _, _, _, class, subclass = C_Item.GetItemInfo(id)
        if not name then
            requestItemData(self, id)
        elseif class == 0 and ((refreshments and subclass == 5) or (bandages and subclass == 7))
            and (minLevel or 0) <= level and C_PlayerInfo.CanUseItem(id) then
            -- Character requirements, not temporary usability at full health or in combat.
            item.itemID, item.minLevel, item.itemLevel = id, minLevel or 0, itemLevel or 0
            if subclass == 7 then
                item.quality = C_TradeSkillUI.GetItemCraftedQualityByItemInfo(id) or 0
                if isBetterCandidate(item, bandage) then bandage = item end
            else
                local isFood, isWater, spellID = getFoodWaterType(id, frameDb.excludeBuffFood)
                if isFood or isWater then
                    item.spellID = spellID
                    item.isMageFood = frameDb.preferMageFood == true and isConjuredFood(id)
                    if isFood and frameDb.showFood and isBetterCandidate(item, food, frameDb.foodWaterPreference) then
                        food = item
                    end
                    if isWater and frameDb.showWater and isBetterCandidate(item, water, frameDb.foodWaterPreference) then
                        water = item
                    end
                end
            end
        end
    end
    return food, water, bandage
end

function consumables:GetIcons()
    local visible = {}
    for _, btn in ipairs(self.buttons) do
        if btn:IsShown() then table.insert(visible, btn) end
    end
    return visible
end

foodWater.GetIcons = consumables.GetIcons
function foodWater:RebuildIcons()
    consumables:ScanBags()
end

local function updateButtons(owner, active)
    local frameDb = addon.db.combatTracker.frames[owner.name]
    while #owner.buttons < #active do
        table.insert(owner.buttons, CT.CreateButton(owner.name))
    end
    local itemsChanged = false
    for i, btn in ipairs(owner.buttons) do
        local entry = active[i]
        local itemID = entry and entry.itemID
        if owner.onItemsChanged and btn._itemID ~= itemID then itemsChanged = true end
        btn._itemID = itemID
        btn._category = entry and entry.category
        btn._spellID = entry and entry.spellID
        btn._isFoodWater = entry and entry.showSingleCount == true or false
        btn._stackCount = entry and (entry.count > 1 or entry.showSingleCount) and entry.count or nil
        if entry then
            btn.icon:SetTexture(entry.icon)
            if btn.countText then
                if frameDb.stackCountEnabled ~= false and btn._stackCount then
                    btn.countText:SetText(tostring(btn._stackCount))
                    btn.countText:Show()
                else
                    btn.countText:Hide()
                end
            end
            btn:Show()
        else
            if btn.countText then btn.countText:Hide() end
            btn:Hide()
        end
    end
    CT:ApplySectionFont(owner.name)
    CT:ApplyCooldownFont(owner.name)
    CT:LayoutSection(CT:GetHostKey(owner.name))
    if itemsChanged then owner.onItemsChanged() end
end

function CT:RefreshConsumableActions()
    local frameDb = addon.db.combatTracker.frames.consumables
    consumables.macrosPending = (frameDb.smartFoodWaterMacros or frameDb.smartBandageMacro) and InCombatLockdown()
    if self.UpdateFoodActions then self:UpdateFoodActions() end
    if self.UpdateConsumableMacros then self:UpdateConsumableMacros() end
end

-- Full bag scan. Builds active item list and updates button pool.
function consumables:ScanBags(includeBandages)
    self.bagScanPending = false
    local db      = addon.db.combatTracker
    local frameDb = db.frames.consumables

    if not db.enabled or not frameDb.enabled then
        self.selectedFood, self.selectedWater, self.selectedBandage = nil, nil, nil
        updateButtons(self, {})
        if db.frames.foodWater then updateButtons(foodWater, {}) end
        CT:RefreshConsumableActions()
        return
    end

    -- Build lookup set of all tracked item IDs → category
    local tracked = {}
    if frameDb.showCombatPotions then
        for _, id in ipairs(CONSUMABLE_IDS.combatPotions) do
            tracked[id] = "combatPotions"
        end
    end
    if frameDb.showHealingPotions then
        for _, id in ipairs(CONSUMABLE_IDS.healingPotions) do
            tracked[id] = "healingPotions"
        end
    end
    if frameDb.showManaPotions then
        for _, id in ipairs(CONSUMABLE_IDS.manaPotions) do
            tracked[id] = "manaPotions"
        end
    end
    if frameDb.showHealthstone then
        for _, id in ipairs(CONSUMABLE_IDS.healthstone) do
            tracked[id] = "healthstone"
        end
    end
    for id in pairs(frameDb.customItems or {}) do
        tracked[id] = "custom"
    end

    -- Scan character bags only. Food and water candidates are evaluated from
    -- their item data after their stacks have been combined.
    local found = {}  -- { [itemID] = { icon, count } }
    local bandages = frameDb.smartBandageMacro or includeBandages
    local bagItems = (frameDb.showFood or frameDb.showWater or bandages) and {} or nil
    for bag = 0, 4 do
        local numSlots = C_Container.GetContainerNumSlots(bag)
        for slot = 1, numSlots do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID then
                local itemID = info.itemID
                local count = info.stackCount or 1
                if tracked[itemID] then
                    local existing = found[itemID]
                    if existing then
                        existing.count = existing.count + count
                    else
                        found[itemID] = { icon = info.iconFileID, count = count }
                    end
                end
                if bagItems and not FAMILY[itemID] then
                    local existing = bagItems[itemID]
                    if existing then
                        existing.count = existing.count + count
                    else
                        bagItems[itemID] = { icon = info.iconFileID, count = count }
                    end
                end
            end
        end
    end

    local foodCandidate, waterCandidate, bandageCandidate
    if bagItems then
        foodCandidate, waterCandidate, bandageCandidate = selectBagItems(self, bagItems, frameDb, bandages)
    end
    self.selectedFood, self.selectedWater, self.selectedBandage = foodCandidate, waterCandidate, bandageCandidate

    -- Build ordered active list using saved itemOrder (or default fallback)
    local active = {}

    local showMissing = (frameDb.hideIfMissing == false)

    local order = frameDb.itemOrder
    if not order or #order == 0 then
        order = buildDefaultOrder(frameDb)
        frameDb.itemOrder = order
    else
        --  Append any tracked IDs missing from saved order (covers addon updates
        --  that introduce new built-in IDs like Demonic Healthstone).
        local inOrder = {}
        for _, id in ipairs(order) do inOrder[id] = true end
        for id in pairs(tracked) do
            if not inOrder[id] then table.insert(order, id) end
        end
    end

    local winners = frameDb.strongestOnly and strongestByFamily(self, found)
    local added = {}
    for _, id in ipairs(order) do
        if tracked[id] and not added[id] then
            local include
            if winners and FAMILY[id] then
                include = winners[FAMILY[id]] == id
            else
                include = (found[id] or showMissing) and not found[FLEETING_OF[id]]
            end
            if include then
                local f = found[id]
                if not f then
                    local _, _, _, _, _, _, _, _, _, itemIcon = C_Item.GetItemInfo(id)
                    f = { icon = itemIcon or FALLBACK_ICON, count = 0 }
                end
                local _, spellID = C_Item.GetItemSpell(id)
                if tracked[id] == "healthstone" then
                    spellID = HEALTHSTONE_CD_SPELLS[id] or spellID
                end
                table.insert(active, {
                    itemID   = id,
                    icon     = f.icon,
                    count    = f.count,
                    category = tracked[id],
                    spellID  = spellID,
                })
                added[id] = true
            end
        end
    end
    local activeByItemID = {}
    for _, entry in ipairs(active) do activeByItemID[entry.itemID] = entry end
    if foodCandidate then
        local entry = activeByItemID[foodCandidate.itemID]
        if entry then
            entry.showSingleCount = true
        else
            entry = {
                itemID = foodCandidate.itemID, icon = foodCandidate.icon, count = foodCandidate.count,
                category = "food", spellID = foodCandidate.spellID, showSingleCount = true,
            }
            table.insert(active, entry)
            activeByItemID[entry.itemID] = entry
        end
    end
    if waterCandidate then
        local entry = activeByItemID[waterCandidate.itemID]
        if entry then
            entry.showSingleCount = true
        else
            table.insert(active, {
                itemID = waterCandidate.itemID, icon = waterCandidate.icon, count = waterCandidate.count,
                category = "water", spellID = waterCandidate.spellID, showSingleCount = true,
            })
        end
    end

    local foodActive = {}
    if db.frames.foodWater and db.frames.foodWater.enabled then
        local regularActive = {}
        for _, entry in ipairs(active) do
            if entry.showSingleCount then
                if foodCandidate and entry.itemID == foodCandidate.itemID then
                    table.insert(foodActive, 1, entry)
                else
                    table.insert(foodActive, entry)
                end
            else
                table.insert(regularActive, entry)
            end
        end
        active = regularActive
    end
    updateButtons(self, active)
    if db.frames.foodWater then updateButtons(foodWater, foodActive) end
    CT:RefreshConsumableActions()
    C_Timer.After(0, function() self:UpdateCooldowns() end)
end

function consumables:RebuildIcons()
    self:ScanBags()
end

-- Ordinary Retail stones lock on use, but their timer starts only after combat.
-- The item flag also covers a missed cast (e.g. /reload). Never read timer values.
local function stoneLocked()
    if not InCombatLockdown() then return false end
    if consumables.stoneUsed then return true end
    local _, _, ticking = C_Item.GetItemCooldown(5512)
    return not issecretvalue(ticking) and ticking == false
end

local function updateCooldowns(owner)
    for _, btn in ipairs(owner.buttons) do
        if btn:IsShown() and btn._itemID then
            local locked = not addon.isForever and btn._itemID == 5512 and stoneLocked()
            if locked then
                btn.cooldown:Clear()
                btn.icon:SetDesaturated(addon.db.combatTracker.frames.consumables.desaturateOnCD == true)
                btn.icon:SetVertexColor(0.4, 0.4, 0.4)
                btn._stoneDimmed = true
            else
                if btn._stoneDimmed then
                    btn.icon:SetVertexColor(1, 1, 1)
                    btn._stoneDimmed = nil
                end
                CT.UpdateButtonCooldownFromSpell(btn, btn._spellID)
            end
        end
    end
end

function consumables:UpdateCooldowns()
    updateCooldowns(self)
    updateCooldowns(foodWater)
end

function consumables:QueueBagScan()
    if self.bagScanPending then return end
    self.bagScanPending = true
    C_Timer.After(0, function()
        if not self.bagScanPending then return end
        self.bagScanPending = false
        local db = addon.db.combatTracker
        if db.enabled and db.frames.consumables.enabled then self:ScanBags() end
    end)
end

function consumables:Initialize()
    local self = self
    -- Ensure hideIfMissing is a boolean; nil (missing from old saves) defaults to true
    local frameDb = addon.db.combatTracker.frames.consumables
    if frameDb.hideIfMissing == nil then
        frameDb.hideIfMissing = true
    end
    -- Old custom entries could override built-in toggles and duplicate order rows.
    local custom, order = frameDb.customItems, frameDb.itemOrder
    if custom and next(custom) then
        local overlap = {}
        for id in pairs(custom) do
            if FAMILY[id] then
                custom[id] = nil
                overlap[id] = true
            end
        end
        if order and next(overlap) then
            local write = 1
            for _, id in ipairs(order) do
                if overlap[id] ~= false then
                    order[write] = id
                    write = write + 1
                    if overlap[id] then overlap[id] = false end
                end
            end
            for index = write, #order do order[index] = nil end
        end
    end
    self.eventFrame = CreateFrame("Frame")
    self.eventFrame:RegisterEvent("BAG_UPDATE")
    self.eventFrame:RegisterEvent("ITEM_DATA_LOAD_RESULT")
    self.eventFrame:RegisterEvent("PLAYER_LEVEL_UP")
    self.eventFrame:RegisterEvent("SKILL_LINES_CHANGED")
    self.eventFrame:RegisterEvent("BAG_UPDATE_COOLDOWN")
    self.eventFrame:RegisterEvent("SPELL_UPDATE_COOLDOWN")
    self.eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
    self.eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")

    if not addon.isForever then
        self.eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    end
    self.eventFrame:SetScript("OnEvent", function(_, event, arg1, arg2, spellID)
        local db = addon.db.combatTracker
        local frameDb = db.frames.consumables
        local active = db.enabled and frameDb.enabled
        if event == "UNIT_SPELLCAST_SUCCEEDED" then
            if active and frameDb.showHealthstone and not issecretvalue(spellID)
                and spellID == 6262 and InCombatLockdown() then
                self.stoneUsed = true
                updateCooldowns(self)
            end
            return
        elseif event == "PLAYER_REGEN_DISABLED" then
            if active and frameDb.clickableFoodWater then CT:UpdateFoodActions() end
            return
        elseif event == "PLAYER_REGEN_ENABLED" then
            self.stoneUsed = nil
            if active and (frameDb.clickableFoodWater or frameDb.smartFoodWaterMacros or frameDb.smartBandageMacro) then
                -- Share the next-frame scan with any pending bag or item-data event.
                self:QueueBagScan()
                return
            elseif self.macrosPending then
                CT:RefreshConsumableActions()
            end
            if not active or addon.isForever or not frameDb.showHealthstone then return end
        end
        if not active then return end

        if event == "BAG_UPDATE" or event == "PLAYER_LEVEL_UP"
            or (event == "SKILL_LINES_CHANGED" and frameDb.smartBandageMacro) then
            -- BAG_UPDATE and level changes can arrive before item state settles.
            self:QueueBagScan()
        elseif event == "ITEM_DATA_LOAD_RESULT" then
            local itemID, success = arg1, arg2
            if itemID and self.pendingItems[itemID] then
                self.pendingItems[itemID] = nil
                if success ~= false then self:QueueBagScan() end
            end
        elseif event == "BAG_UPDATE_COOLDOWN" or event == "SPELL_UPDATE_COOLDOWN"
            or event == "PLAYER_REGEN_ENABLED" then
            if not self._cdPending then
                self._cdPending = true
                C_Timer.After(0, function()
                    self._cdPending = false
                    self:UpdateCooldowns()
                end)
            end
        end
    end)
end

consumables.BuildDefaultOrder = buildDefaultOrder
consumables.CONSUMABLE_IDS    = CONSUMABLE_IDS
consumables.ITEM_RANK         = ITEM_RANK

CT:RegisterSection(foodWater)
CT:RegisterSection(consumables)
