local H = dofile("tests/SettingsHarness.lua")

-- Only the native template and cursor are simulated. Exercise real pooled-row handlers.
GameTooltip = {}
function GameTooltip:IsOwned(item) return self.owner == item end
function GameTooltip:SetOwner(item) self.owner = item end
function GameTooltip:SetItemByID(id) self.itemID = id end
function GameTooltip:Show() self.shown = true end
function GameTooltip:Hide() self.shown = false end
local function widget(parent)
    local w = { parent = parent, scripts = {} }
    function w:GetParent() return self.parent end
    function w:SetScript(name, fn) self.scripts[name] = fn end
    function w:RegisterForClicks() end
    function w:RegisterForDrag() end
    function w:RegisterEvent(event) self.event = event end
    function w:UnregisterEvent() self.event = nil end
    function w:SetText(value) self.text = value end
    function w:SetTexture(value) self.texture = value end
    function w:SetShown(value) self.shown = value end
    function w:IsForbidden() return false end
    return w
end

local function bind(index, recycled)
    local row = recycled or setmetatable(widget(), { __index = MathWroQOLOrderRowMixin })
    if not recycled then
        row.Item, row.Remove = widget(row), widget(row)
        row.Item.Number, row.Item.Icon, row.Item.Name, row.Item.Detail = widget(), widget(), widget(), widget()
        row.Item.Selected, row.Item.Before, row.Item.After = widget(), widget(), widget()
        row:OnLoad()
    else
        row:Release()
    end
    for _, entry in ipairs(H.current.layout.rows) do
        if entry.template == "MathWroQOLOrderRowTemplate" and entry.data.index == index and entry:ShouldShow() then
            row:Init(entry)
            return row
        end
    end
end

local function click(row, button)
    row.Item.scripts.OnClick(row.Item, button or "LeftButton")
    H.flush()
end

local function drag(row, target)
    function GetMouseFoci() return { target and target.Item } end
    row.Item.scripts.OnDragStart(row.Item)
    row.Item.scripts.OnDragStop(row.Item)
    H.flush()
end
for _, interface in ipairs({ 120100, 16001 }) do
    local addon = H.load(interface, "Config/CombatTracker.lua")
    local tracker = H.catalogs()
    local bandages = 0
    function tracker:CreateBandageMacro()
        bandages = bandages + 1
        return true, "MQOL Bandage created."
    end
    local frame = addon.db.combatTracker.frames.consumables
    local section = tracker.sections.consumables
    local combatID, healingID = section.CONSUMABLE_IDS.combatPotions[1], section.CONSUMABLE_IDS.healingPotions[1]
    frame.customItems[900001] = true
    frame.itemOrder = { 900001, healingID, combatID }
    local saved = H.snapshot(addon.db)
    local main = addon.SettingsUI.BuildCombatTracker({})
    H.open(main)
    H.click("Open Consumables")
    local page = { category = H.setting("combatTracker_frames_consumables_strongestOnly").category }
    page.layout = page.category.layout
    assert(H.openedCategoryID == page.category:GetID() and page.category.parent == main.category,
        "the main tracker page must lead directly to its item editor")
    H.open(page)
    assert(not bind(1), "disabled tracking must not expose editable rows")
    H.button("Create Bandage Macro").data.buttonClick()
    assert(bandages == 0, "disabled tracking must block direct macro actions")
    assert(H.snapshot(addon.db) == saved and #H.notified == 0 and #H.itemRequests == 0,
        "opening the menu must not rewrite item order, add defaults, or scan inventory")
    H.set("combatTracker_frames_consumables_hideIfMissing", false)
    assert(frame.hideIfMissing, "disabled tracker controls must preserve their saved values")
    section.buttons = { { _itemID = 900001 }, { _itemID = combatID }, { _category = "food", _itemID = 100 } }
    H.set("combatTracker_enabled", true)
    local onlyShown = "combatTracker_frames_consumables_onTrackerOnly"
    assert(bind(1).Item.itemID == 900001 and bind(2).Item.itemID == combatID and not bind(3),
        "the initial list must omit hidden ranks and automatic food without changing the saved order")
    H.set(onlyShown, false)
    assert(bind(2).Item.itemID == healingID and section.rebuilds == nil and frame.itemOrder[2] == healingID,
        "showing all ranks is an editor choice, not a change to tracking")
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
    local custom, healing, combat = bind(1), bind(2), bind(3)
    assert(custom.Remove.shown and not healing.Remove.shown and healing.Item.Name.text:find(tostring(healingID)),
        "only custom rows offer removal, and uncached items must be identifiable")
    H.items[healingID] = { name = "Healing Potion", icon = 123456 }
    local redraws = H.redraws
    healing.scripts.OnEvent(healing, "GET_ITEM_INFO_RECEIVED", 900009, true)
    assert(healing.Item.Icon.texture ~= 123456)
    healing.scripts.OnEvent(healing, "GET_ITEM_INFO_RECEIVED", healingID, true)
    assert(healing.Item.Icon.texture == 123456 and healing.Item.Name.text:find("Healing Potion") and H.redraws == redraws,
        "late data must update just the relevant row")
    local before = H.snapshot(frame.itemOrder)
    click(healing)
    assert(H.snapshot(frame.itemOrder) == before and bind(2).Item.Selected.shown, "picking a row must not move it")
    combat.Item.scripts.OnEnter(combat.Item)
    assert(combat.Item.After.shown and not combat.Item.Before.shown and GameTooltip.itemID == combatID,
        "moving down must preview insertion after the hovered item")
    combat.Item.scripts.OnLeave(combat.Item)
    assert(not combat.Item.After.shown and not GameTooltip.shown)
    click(combat, "RightButton")
    drag(healing, nil)
    assert(before == H.snapshot(frame.itemOrder) and not bind(2).Item.Selected.shown,
        "right click and dropping outside must cancel")
    drag(combat, custom)
    assert(H.scrollOffset == 320 and frame.itemOrder[1] == combatID and frame.itemOrder[2] == 900001
        and frame.itemOrder[3] == healingID, "dragging to first place must insert, not swap or reset scrolling")
    combat = bind(1, custom)
    assert(not combat.Remove.shown, "recycled rows must clear custom actions")
    combat.Remove.scripts.OnClick(combat.Remove)
    assert(frame.itemOrder[1] == combatID)
    click(combat)
    click(bind(3))
    assert(frame.itemOrder[1] == 900001 and frame.itemOrder[2] == healingID and frame.itemOrder[3] == combatID,
        "two clicks must move to the requested position in either direction")
    H.set(onlyShown, true)
    assert(bind(1).Remove.shown and not bind(3), "omit automatic food and filtered ranks")
    drag(bind(2), bind(1))
    assert(frame.itemOrder[1] == combatID and frame.itemOrder[2] == 900001 and frame.itemOrder[3] == healingID,
        "filtered moves must retain hidden items")
    section.buttons = {}
    section.onItemsChanged()
    H.flush()
    assert(not bind(1), "the filtered order must follow depletion")
    H.set(onlyShown, false)
    local remove = bind(2).Remove
    remove.scripts.OnClick(remove)
    H.flush()
    assert(not frame.customItems[900001] and frame.itemOrder[1] == combatID and frame.itemOrder[2] == healingID)
    H.set(onlyShown, true)
    H.click("Add")
    H.input("12.5")
    assert(H.popup and not frame.customItems[12.5], "invalid item IDs must leave an editable dialog")
    H.input("900002")
    assert(frame.customItems[900002] and not bind(1) and H.get(onlyShown),
        "adding a missing custom item must not expand the entire catalog")
    H.set(onlyShown, false)
    assert(bind(#frame.itemOrder).Item.itemID == 900002, "the full list must still expose the new item")
    H.click("Add")
    H.input("900002")
    local count = 0
    for _, id in ipairs(frame.itemOrder) do if id == 900002 then count = count + 1 end end
    assert(frame.customItems[900002] and count == 1, "adding an existing custom item must not duplicate its display order")
    H.cancelInput()
    H.set("combatTracker_frames_consumables_showCombatPotions", false)
    for _, id in ipairs(frame.itemOrder) do assert(id ~= combatID, "disabling a category must remove its tracked entries") end
    assert(frame.customItems[900002], "category changes must retain explicit custom items")
    H.set("combatTracker_frames_consumables_showCombatPotions", true)
    H.click("Reset Order")
    assert(H.snapshot(frame.itemOrder) == H.snapshot(section.BuildDefaultOrder(frame)), "reset must restore the real client-specific catalog order")
    local last = bind(#frame.itemOrder)
    assert(last.Remove.shown, "custom items must remain accessible at the end of long catalogs")
    click(last)
    EventRegistry:TriggerEvent("SettingsPanel.OnHide")
    assert(not bind(#frame.itemOrder).Item.Selected.shown, "closing Settings cancels a pending move")
    click(last)
    click(bind(1))
    assert(frame.itemOrder[1] == 900002, "a two-click move must work across the whole catalog")
    H.open(main)
    H.open(page)
    assert(bind(1).Remove.shown, "reopening the editor must show the saved order")
    local preference = "combatTracker_frames_consumables_foodWaterPreference"
    local food = "combatTracker_frames_consumables_showFood"
    local water = "combatTracker_frames_consumables_showWater"
    assert(not H.setting(preference).row.shown and not H.button("Create Food & Water Macros").shown)
    H.click("Create Bandage Macro")
    local bandageStatus
    for _, row in ipairs(page.layout.rows) do
        if row.displayedText == "MQOL Bandage created." then bandageStatus = true end
    end
    assert(bandageStatus and bandages == 1 and not frame.showFood and not frame.showWater,
        "bandage creation and feedback must work independently of food and water")
    H.set(preference, "quantity")
    assert(frame.foodWaterPreference == "itemLevel", "hidden preferences must reject writes")
    H.scrollOffset = 125
    H.set(food, true)
    assert(H.scrollOffset == 125 and H.setting(preference).row.shown,
        "revealing dependent settings must not reset scroll position")
    local dropdown = H.setting(preference).row
    local previous = H.redraws
    if dropdown.OnShow then dropdown.OnShow() end
    H.fire("ADDON_LOADED", "Masque")
    H.flush()
    assert(H.redraws == previous, "late data must not rebuild an open dropdown")
    if dropdown.OnHide then dropdown.OnHide() end
    H.scrollOffset = 160
    H.flush()
    assert(H.scrollOffset == 160 and H.redraws == previous + 1, "deferred refresh must keep the latest scroll position")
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
    H.button("Create Bandage Macro").data.buttonClick()
    assert(not H.button("Create Bandage Macro").enabled and bandages == 1, "combat must block bandage creation")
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

    -- The next character opens settings without having clicked either Create button.
    assert(loadfile("Features/CombatTracker/FoodMacros.lua"))("MathWroQOL", addon)
    local general = {
        { "MQOL Food", "# MathWroQOL food\n#showtooltip" },
        { "MQOL Water", "# MathWroQOL water\n#showtooltip" },
        { "MQOL Bandage", "# MathWroQOL bandage\n#showtooltip" },
    }
    function GetNumMacros() return #general, 0 end
    function GetMacroInfo(i) return general[i][1], 134400, general[i][2] end
    frame.smartFoodWaterMacros, frame.smartBandageMacro = true, true
    local function hasStatus(text)
        for _, row in ipairs(page.layout.rows) do
            if row.displayedText and row.displayedText:gsub("|r", ""):find(text, 1, true) then return true end
        end
    end
    H.open(page)
    assert(hasStatus("Active for all characters. MQOL Food") and hasStatus("Active for all characters. MQOL Bandage"),
        "account macros with empty selections must show as active without another click")
    table.remove(general, 2)
    H.open(page)
    assert(hasStatus("MQOL Water is missing") and hasStatus("Active for all characters. MQOL Bandage"),
        "a deleted macro must not be reported as active or affect another group")
end
print("Config Combat Tracker smoke PASS: client catalogs, ordering, exclusions, merging, and secure food/water actions")
