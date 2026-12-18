local H = dofile("tests/SettingsHarness.lua")
for _, interface in ipairs({ 120100, 16001 }) do
    local addon = H.load(interface, "Config/CombatTracker.lua")
    local tracker = H.catalogs()
    local frame = addon.db.combatTracker.frames.consumables
    local section = tracker.sections.consumables
    local combatID, healingID = section.CONSUMABLE_IDS.combatPotions[1], section.CONSUMABLE_IDS.healingPotions[1]
    frame.customItems[900001] = true
    frame.itemOrder = { 900001, healingID, combatID }
    local saved = H.snapshot(addon.db)
    local main = addon.SettingsUI.BuildCombatTracker({})
    H.open(main)
    H.click("Open Consumables")
    local page = { category = H.setting("combatTracker_frames_consumables_selectedItem").category }
    page.layout = page.category.layout
    assert(H.openedCategoryID == page.category:GetID() and page.category.parent == main.category,
        "the main tracker page must lead directly to its item editor")
    H.open(page)
    H.options("combatTracker_frames_consumables_selectedItem")
    assert(H.snapshot(addon.db) == saved and #H.notified == 0 and #H.itemRequests == 0,
        "opening the menu must not rewrite item order, add defaults, or scan inventory")
    H.set("combatTracker_frames_consumables_hideIfMissing", false)
    assert(frame.hideIfMissing, "disabled tracker controls must preserve their saved values")
    H.set("combatTracker_enabled", true)
    H.set("combatTracker_frames_consumables_strongestOnly", true)
    assert(frame.strongestOnly and section.rebuilds == 1 and not tracker.sections.racials.rebuilds,
        "changing ranks must rebuild consumables without touching racials")
    H.set("combatTracker_frames_consumables_strongestOnly", false)
    H.click("Add")
    H.input(tostring(section.CONSUMABLE_IDS.healthstone[1]))
    assert(H.popup and not frame.customItems[section.CONSUMABLE_IDS.healthstone[1]],
        "catalog items cannot become unremovable custom entries")
    H.cancelInput()
    H.scrollOffset = 320
    H.set("combatTracker_frames_consumables_selectedItem", healingID)
    assert(H.scrollOffset == 320 and H.button("Move Up").enabled,
        "selecting an item must update the editor without jumping to the top")
    local redraws = H.redraws
    H.fire("GET_ITEM_INFO_RECEIVED", 900009, true)
    H.flush()
    assert(H.redraws == redraws, "unrelated item loads must not interrupt the editor")
    local dropdown = H.setting("combatTracker_frames_consumables_selectedItem").row
    if dropdown.OnShow then dropdown.OnShow() end
    H.items[healingID] = { name = "Healing Potion" }
    H.fire("GET_ITEM_INFO_RECEIVED", healingID, true)
    H.flush()
    assert(H.redraws == redraws, "item data must not rebuild a dropdown while the player scrolls it")
    if dropdown.OnHide then dropdown.OnHide() end
    H.scrollOffset = 405
    H.flush()
    assert(H.scrollOffset == 405 and H.redraws == redraws + 1,
        "loading the selected item must respect scrolling since the event")
    H.click("Move Up")
    assert(H.scrollOffset == 405 and not H.button("Move Up").enabled,
        "moving an item must update the buttons in place")
    assert(frame.itemOrder[1] == healingID and frame.itemOrder[2] == 900001 and frame.itemOrder[3] == combatID)
    H.click("Move Down")
    assert(frame.itemOrder[1] == 900001 and frame.itemOrder[2] == healingID)
    H.set("combatTracker_frames_consumables_selectedItem", combatID)
    H.click("Remove")
    assert(frame.itemOrder[3] == combatID, "catalog items must not be removable as custom items")
    H.set("combatTracker_frames_consumables_selectedItem", 900001)
    H.click("Remove")
    assert(not frame.customItems[900001] and frame.itemOrder[1] == healingID
        and H.get("combatTracker_frames_consumables_selectedItem") == 0)
    H.click("Add")
    H.input("12.5")
    assert(H.popup and not frame.customItems[12.5], "invalid item IDs must leave an editable dialog")
    H.input("900002")
    H.click("Add")
    H.input("900002")
    local count = 0
    for _, id in ipairs(frame.itemOrder) do if id == 900002 then count = count + 1 end end
    assert(frame.customItems[900002] and count == 1, "adding an existing custom item must not duplicate its display order")
    H.set("combatTracker_frames_consumables_showCombatPotions", false)
    for _, id in ipairs(frame.itemOrder) do assert(id ~= combatID, "disabling a category must remove its tracked entries") end
    assert(frame.customItems[900002], "category changes must retain explicit custom items")
    H.set("combatTracker_frames_consumables_showCombatPotions", true)
    H.click("Reset Order")
    assert(H.snapshot(frame.itemOrder) == H.snapshot(section.BuildDefaultOrder(frame)), "reset must restore the real client-specific catalog order")
    local preference = "combatTracker_frames_consumables_foodWaterPreference"
    local food = "combatTracker_frames_consumables_showFood"
    local water = "combatTracker_frames_consumables_showWater"
    assert(not H.setting(preference).row.shown and not H.button("Create Food & Water Macros").shown)
    H.set(preference, "quantity")
    assert(frame.foodWaterPreference == "itemLevel", "hidden preferences must reject writes")
    H.scrollOffset = 125
    H.set(food, true)
    assert(H.scrollOffset == 125 and H.setting(preference).row.shown,
        "revealing dependent settings must not reset scroll position")
    H.set(preference, "quantity")
    H.set(food, false)
    assert(not H.setting(preference).row.shown)
    H.set(water, true)
    assert(H.setting(preference).row.shown and frame.foodWaterPreference == "quantity",
        "water alone must restore the saved selection controls")
    H.open(main)
    local scans = section.rebuilds
    frame.layout, frame.gridCols = "grid", 3
    H.set("combatTracker_frames_consumables_mergeInto", "trinkets")
    H.set("combatTracker_frames_consumables_mergeInto", "none")
    assert(frame.mergeInto == nil and frame.layout == "grid" and frame.gridCols == 3,
        "unmerging must preserve the layout chosen in Edit Mode")

    local function offers(source, target)
        for _, option in ipairs(H.options("combatTracker_frames_" .. source .. "_mergeInto")) do
            if option.value == target then return true end
        end
        return false
    end
    local frames = addon.db.combatTracker.frames
    local racialMerge = "combatTracker_frames_racials_mergeInto"
    local trinketMerge = "combatTracker_frames_trinkets_mergeInto"
    H.set(racialMerge, "trinkets")
    local chainOffered = offers("trinkets", "consumables")
    local cycleOffered = offers("trinkets", "racials")
    H.set(trinketMerge, "consumables")
    assert(not chainOffered and not cycleOffered and frames.trinkets.mergeInto == nil,
        "a host with contributors must not be offered or accept merging into another section")
    H.set("combatTracker_frames_trinkets_enabled", false)
    -- The native setter skips writes when the requested value matches the getter.
    H.set(racialMerge, "none")
    assert(frames.racials.mergeInto == nil, "Standalone must clear a saved merge while its host is disabled")
    H.set("combatTracker_frames_trinkets_enabled", true)
    assert(H.get(racialMerge) == "none", "an explicitly cleared merge must not return on host re-enable")
    H.set(racialMerge, "trinkets")
    H.set("combatTracker_frames_trinkets_enabled", false)
    H.setting(racialMerge):SetValueToDefault()
    assert(frames.racials.mergeInto == nil, "Defaults must clear an unavailable saved merge")
    H.set("combatTracker_frames_trinkets_enabled", true)
    H.set(racialMerge, "trinkets")
    H.set("combatTracker_frames_trinkets_enabled", false)
    local unavailable = H.get(racialMerge)
    assert(unavailable ~= "none" and offers("racials", unavailable) and not offers("racials", "trinkets")
        and tracker:GetHostKey("racials") == "racials",
        "a disabled target must be unavailable and leave the source standalone")
    H.set(racialMerge, "foodWater")
    assert(frames.racials.mergeInto == "trinkets",
        "a direct setting write cannot merge an ordinary section into independent food/water")
    H.set("combatTracker_frames_trinkets_enabled", true)
    assert(H.get(racialMerge) == "trinkets", "re-enabling the target must resume the saved merge")
    H.set(racialMerge, "none")
    H.set(trinketMerge, "consumables")
    H.set(racialMerge, "trinkets")
    assert(not offers("racials", "trinkets") and frames.racials.mergeInto == nil,
        "a merged section must not be offered or accept becoming a host")
    H.set(trinketMerge, "none")

    H.click("Edit Exclusions")
    H.input("321, invalid")
    assert(H.popup and not next(addon.db.combatTracker.frames.trinkets.excludedItems))
    H.input("321, 456, 321")
    local excluded = addon.db.combatTracker.frames.trinkets.excludedItems
    assert(excluded[321] and excluded[456])
    H.click("Edit Exclusions")
    H.input("")
    assert(not next(addon.db.combatTracker.frames.trinkets.excludedItems), "an empty exclusion dialog must clear exclusions")
    H.set("combatTracker_racials_hiddenSpells_Stoneform", false)
    H.set("combatTracker_racials_hiddenSpells_Fireblood", false)
    H.set("combatTracker_racials_hiddenSpells_Stoneform", true)
    assert(not addon.db.combatTracker.racials.hiddenSpells.Stoneform and addon.db.combatTracker.racials.hiddenSpells.Fireblood)

    assert(section.rebuilds == scans and tracker.sections.trinkets.rebuilds and tracker.sections.racials.rebuilds,
        "changing exclusions and racial visibility must not scan bags")
    H.open(page)
    local macros = 0
    function tracker:CreateFoodWaterMacros()
        assert(self == tracker)
        macros = macros + 1
        return true, "Created food and water macros."
    end
    H.inCombat = true
    H.fire("PLAYER_REGEN_DISABLED")
    H.scrollOffset = 170
    H.flush()
    assert(H.scrollOffset == 170 and not H.button("Create Food & Water Macros").enabled,
        "combat updates must lock controls without interrupting scrolling")
    H.set("combatTracker_frames_consumables_clickableFoodWater", true)
    H.set("combatTracker_frames_foodWater_enabled", true)
    H.button("Create Food & Water Macros").data.buttonClick()
    assert(not frame.clickableFoodWater and not addon.db.combatTracker.frames.foodWater.enabled and macros == 0,
        "secure food/water actions must reject combat writes and direct clicks")
    H.inCombat = false
    H.fire("PLAYER_REGEN_ENABLED")
    H.set("combatTracker_frames_consumables_clickableFoodWater", true)
    H.set("combatTracker_frames_foodWater_enabled", true)
    H.click("Create Food & Water Macros")
    assert(frame.clickableFoodWater and addon.db.combatTracker.frames.foodWater.enabled and macros == 1)
    local status
    for _, row in ipairs(page.layout.rows) do if row.displayedText == "Created food and water macros." then status = true end end
    assert(status, "macro action feedback must remain visible in the menu")
end
print("Config Combat Tracker smoke PASS: client catalogs, ordering, exclusions, merging, and secure food/water actions")
