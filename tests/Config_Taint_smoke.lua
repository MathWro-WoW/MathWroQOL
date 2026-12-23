-- Native ProxySettingMixin validates function defaults by calling them directly.
-- That call occurs before SettingsPanel stores the setting in its shared registry.
-- Source: Forever 1.60.1.71037, 734f0653, Blizzard_Settings_Shared/Blizzard_Setting.lua.
local H = dofile("tests/SettingsHarness.lua")
local addon = H.load(16001, "Config/Integrations.lua")
local UI = addon.SettingsUI
local nativeRegister = Settings.RegisterProxySetting
Settings.RegisterProxySetting = function(category, variable, valueType, name, default, get, set)
    assert(type(default) ~= "function", "native validation would execute an addon callback for " .. variable)
    return nativeRegister(category, variable, valueType, name, default, get, set)
end

ElvUI = {}
local saved = H.snapshot(addon.db)
local page = UI.BuildIntegrations({}, "elvui")
assert(H.snapshot(addon.db) == saved, "resolving native metadata must not apply profile defaults")
H.open(page)
H.set("buffHealthColor_enabled", true)
local enabled = H.setting("buffHealthColor_buffs_enabled")
local color = H.setting("buffHealthColor_buffs_color")
local firstColor = color:GetValue()
H.set("buffHealthColor_buffs_enabled", false)
H.set("buffHealthColor_buffs_color", "ff112233")
H.set("buffHealthColor_selectedBuff", "lifebloom")
local secondColor = color:GetValue()
H.set("buffHealthColor_buffs_enabled", true)
H.set("buffHealthColor_buffs_color", "ff445566")
enabled:SetValueToDefault()
color:SetValueToDefault()
assert(not enabled:GetValue() and color:GetValue() == secondColor,
    "Defaults must resolve against the selected buff, not freeze registration-time defaults")
H.set("buffHealthColor_selectedBuff", "atonement")
assert(not enabled:GetValue() and color:GetValue() == "ff112233",
    "resetting one buff must leave the other unchanged")
enabled:SetValueToDefault()
color:SetValueToDefault()
assert(enabled:GetValue() and color:GetValue() == firstColor,
    "switching back must retain dynamic boolean and color default behavior")

H.set("buffHealthColor_selectedBuff", "prayerOfMending")
H.set("buffHealthColor_buffs_specs_257", false)
H.set("buffHealthColor_buffs_specs_256", true)
H.setting("buffHealthColor_buffs_specs_257"):SetValueToDefault()
H.setting("buffHealthColor_buffs_specs_256"):SetValueToDefault()
assert(H.get("buffHealthColor_buffs_specs_257") and not H.get("buffHealthColor_buffs_specs_256"),
    "editing the selected specializations must not mutate their defaults")
print("Config callable-default taint boundary smoke: PASS")
