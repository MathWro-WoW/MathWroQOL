local addonName, addon = ...

local frame = CreateFrame("Frame")
-- Core initializes feature catalogs on PLAYER_LOGIN before this frame runs.
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    local UI = addon.SettingsUI
    local root = UI.Page(nil, "MathWro QOL")
    UI.Header(root, "MathWro QOL")
    UI.Text(root, "v" .. C_AddOns.GetAddOnMetadata(addonName, "Version") .. " by MathWro. Choose a page on the left; use Blizzard Edit Mode for tracker positioning and appearance.")
    local general = UI.BuildGeneral(root.category)
    UI.Button(root, "Addon settings", "Open General", function()
        Settings.OpenToCategory(general.category:GetID())
    end)
    UI.BuildSmallTweaks(root.category)
    UI.BuildCombatLog(root.category)
    UI.BuildCVars(root.category)
    UI.BuildCombatTracker(root.category)
    UI.BuildExternalTracker(root.category)
    UI.BuildOtherAddonTweaks(root.category)
    UI.BuildEditMode(root.category)
    UI.BuildDebug(root.category)
    Settings.RegisterAddOnCategory(root.category)

    SLASH_MQOL1 = "/mqol"
    SlashCmdList["MQOL"] = function()
        Settings.OpenToCategory(general.category:GetID())
    end
end)
