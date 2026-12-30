local H = dofile("tests/SettingsHarness.lua")
for _, interface in ipairs({16001, 120100}) do
    local addon = H.load(interface, "Config/Integrations.lua")
    function UnitClass() return "Paladin", "PALADIN" end
    local UI = addon.SettingsUI
    if interface == 120100 then addon.db.pallyPower.enabled = true end
    local root = UI.Page(nil, "MathWro QOL")
    assert(UI.BuildOtherAddonTweaks, "grouped addon settings must be available")
    local saved = H.snapshot(addon.db)
    local page = UI.BuildOtherAddonTweaks(root.category)
    assert(H.snapshot(addon.db) == saved, "group registration must preserve saved preferences")
    H.open(page)
    H.click("Open ElvUI")
    local selected
    for _, category in ipairs(H.categories) do
        if category.id == H.openedCategoryID then selected = category end
    end
    assert(selected and selected.name == "ElvUI" and selected.parent == page.category,
        "group navigation must open the nested integration page")
    ElvUI, EllesmereUI = {}, {}
    H.loaded.EllesmereUIActionBars = true
    H.fire("ADDON_LOADED", "EllesmereUIActionBars")
    H.open({ category = selected })
    H.set("vehicleBar_enabled_elvui", true)
    H.set("vehicleBar_bars_1_elvui", false)
    H.inCombat = true; H.fire("PLAYER_REGEN_DISABLED")
    H.setting("vehicleBar_bars_1_ellesmere"):SetValueToDefault()
    H.set("vehicleBar_enabled_elvui", false)
    assert(addon.db.vehicleBar.enabled and not H.get("vehicleBar_bars_1_ellesmere")
        and not H.setting("vehicleBar_bars_1_elvui").row.enabled,
        "combat must lock shared bar preferences against edits and Defaults from either provider")
    H.inCombat = false; H.fire("PLAYER_REGEN_ENABLED")
    H.set("buffHealthColor_enabled", true)
    function GetSpecializationInfo() return 256, "Discipline" end
    function IsPlayerSpell(id) return id == 53000 end
    H.click("Add custom ID")
    H.input("53000")
    H.set("buffHealthColor_buffs_specs_256", false)
    H.set("buffHealthColor_buffs_allSpecs", true)
    local custom = addon.db.buffHealthColor.buffs["custom:53000"]
    assert(custom.specs[256] and not custom.allSpecs and not H.setting("buffHealthColor_buffs_specs_256").row.enabled,
        "an inferred single specialization must stay selected and reject edits to hidden or fixed choices")
    H.open(page)
    H.click("Open Cooldown Manager")
    assert(H.openedCategoryID == H.setting("cmcMasque_enabled").category:GetID(),
        "the Cooldown Manager shortcut must open the viewer settings")
    local pally, rested
    for _, category in ipairs(H.categories) do
        if category.name == "PallyPower" then pally = category end
        if category.name == "RestedXP" then rested = category end
    end
    if interface == 120100 then
        assert(not rested and not H.settings.MathWroQOL_restedXP_enabled, "RestedXP is Forever-only")
        assert(not pally and not H.settings.MathWroQOL_pallyPower_enabled,
            "Retail must omit the entire PallyPower page and controls")
        for _, row in ipairs(H.rows) do
            assert(row.data.buttonText ~= "Open PallyPower", "Retail must omit PallyPower navigation")
            assert(row.data.buttonText ~= "Open RestedXP", "Retail must omit RestedXP navigation")
        end
    else
        H.click("Open RestedXP")
        assert(rested.parent == page.category and H.openedCategoryID == rested:GetID())
        H.open({ category = rested })
        H.set("restedXP_enabled", true)
        assert(not addon.db.restedXP.enabled, "require RestedXP before enabling highlights")
        H.loaded.RXPGuides = true
        H.fire("ADDON_LOADED", "RXPGuides")
        H.set("restedXP_enabled", true)
        assert(addon.db.restedXP.enabled and H.notified[#H.notified] == "restedXP")
        H.inCombat = true; H.fire("PLAYER_REGEN_DISABLED")
        H.setting("restedXP_enabled"):SetValueToDefault()
        assert(addon.db.restedXP.enabled, "combat must reject RestedXP Defaults")
        H.inCombat = false; H.fire("PLAYER_REGEN_ENABLED")
        H.setting("restedXP_enabled"):SetValueToDefault(); H.flush()
        assert(not addon.db.restedXP.enabled and H.notified[#H.notified] == "restedXP")

        assert(pally and pally.parent == page.category)
        H.open({ category = pally })
        H.set("pallyPower_enabled", true)
        assert(not addon.db.pallyPower.enabled, "missing provider must reject saved changes")
        H.loaded.PallyPower = true
        H.fire("ADDON_LOADED", "PallyPower")
        H.set("pallyPower_enabled", true)
        assert(addon.db.pallyPower.enabled)
        H.inCombat = true; H.fire("PLAYER_REGEN_DISABLED")
        H.set("pallyPower_enabled", false)
        assert(addon.db.pallyPower.enabled, "combat must reject edits")
        H.inCombat = false; H.fire("PLAYER_REGEN_ENABLED")
        H.setting("pallyPower_enabled"):SetValueToDefault(); H.flush()
        assert(not addon.db.pallyPower.enabled and H.notified[#H.notified] == "pallyPower",
            "Defaults must disable through the ordinary feature handler")
    end
end
print("Addon tweaks settings smoke PASS: nested navigation, saved values, and provider/client/combat guards")
