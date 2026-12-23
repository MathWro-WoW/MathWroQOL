local _, addon = ...
local UI = addon.SettingsUI
local outputLabels = { icon = "Icon", sound = "Sound", both = "Icon + sound" }

function UI.BuildExternalTracker(parent)
    local page = UI.Page(parent, addon.isForever and "External Tracker" or "Buff Trackers")
    local db = addon.db.externalTracker
    local bloodlust = not addon.isForever and addon.db.bloodlustTracker
    local catalog = addon.externalTracker.spells
    local selected = catalog[1] and catalog[1].spellID or 0
    local empty = { enabled = false, mode = "icon", sound = "None" }
    local events = { "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "ADDON_LOADED" }
    local function editable() return not InCombatLockdown() end
    local function active() return editable() and db.enabled == true end
    local function entry() return db.spells[selected] or empty end
    local function selectedActive() return active() and entry().enabled == true end
    local function media() return LibStub and LibStub("LibSharedMedia-3.0", true) end
    local function wantsSound() return selectedActive() and (entry().mode or "icon") ~= "icon" end
    local function soundEditable() return wantsSound() and media() ~= nil end
    local function setEntry(key, value)
        if not db.spells[selected] then db.spells[selected] = { enabled = false, mode = "icon", sound = "None" } end
        db.spells[selected][key] = value
        addon:NotifyFeature("externalTracker")
    end
    local function fetchSound(library, name)
        local file = library and name and name ~= "None" and library:Fetch("sound", name, true)
        if file and file ~= "" and file ~= 1 then return file end
    end
    local function canPreview() return wantsSound() and fetchSound(media(), entry().sound) ~= nil end
    local function resetPosition(name)
        local tracker, default = addon.db[name], addon.trackerDefaultPositions[name]
        tracker.point, tracker.x, tracker.y = default.point, default.x, default.y
        addon:NotifyFeature(name)
    end
    local watch = { "externalTracker_enabled", "externalTracker_spell", "externalTracker_spell_enabled",
        "externalTracker_spell_mode", "externalTracker_spell_sound" }

    if bloodlust then
        UI.Header(page, "Bloodlust Tracker")
        UI.Checkbox(page, "bloodlustTracker_enabled", "Enable Bloodlust Tracker", false,
            function() return bloodlust.enabled end,
            function(value) bloodlust.enabled = value; addon:NotifyFeature("bloodlustTracker") end,
            { enabled = editable, guard = editable, events = events })
        UI.Text(page, "Show one duration icon for Bloodlust variants and drums, even when External Tracker is off.")
    end

    UI.Header(page, "External Buffs")
    UI.Text(page, "Track buffs on yourself, including self-casts. Alerts trigger when you gain a buff, not when another player's cooldown ends. Settings lock in combat.")
    UI.Checkbox(page, "externalTracker_enabled", "Enable External Tracker", false,
        function() return db.enabled end,
        function(value) db.enabled = value; addon:NotifyFeature("externalTracker") end,
        { enabled = editable, guard = editable, events = events, refresh = true })
    UI.Text(page, function()
        if not db.enabled then return "Enable External Tracker to edit spells. Turning it off keeps your choices." end
        local count = 0
        for _, spell in ipairs(catalog) do
            local settings = db.spells[spell.spellID]
            if settings and settings.enabled then count = count + 1 end
        end
        if count == 0 then return "No spells are being tracked. Choose a spell below and enable Track selected spell." end
        return count == 1 and "1 spell tracked." or count .. " spells tracked."
    end)
    UI.Dropdown(page, "externalTracker_spell", "Selected spell", nil,
        function() return selected end, function(value) selected = value end,
        function()
            local options = {}
            for _, spell in ipairs(catalog) do
                local info = C_Spell.GetSpellInfo(spell.spellID)
                local settings = db.spells[spell.spellID]
                local status = settings and settings.enabled and outputLabels[settings.mode or "icon"] or "Off"
                options[#options + 1] = { label = (info and info.name or spell.label) .. " - " .. status,
                    value = spell.spellID, icon = info and info.iconID }
            end
            return options
        end, { enabled = active, guard = active, watch = watch, events = events, refresh = true })
    UI.Checkbox(page, "externalTracker_spell_enabled", "Track selected spell", false,
        function() return entry().enabled end, function(value) setEntry("enabled", value) end,
        { enabled = active, guard = active, watch = watch, events = events, refresh = true })
    UI.Dropdown(page, "externalTracker_spell_mode", "Output", "icon",
        function() return entry().mode or "icon" end, function(value) setEntry("mode", value) end,
        { { label = "Icon with duration", value = "icon" }, { label = "Sound only", value = "sound" },
          { label = "Icon and sound", value = "both" } },
        { enabled = selectedActive, guard = selectedActive, watch = watch, events = events, refresh = true })
    UI.Dropdown(page, "externalTracker_spell_sound", "Alert sound", "None",
        function() return entry().sound or "None" end, function(value) setEntry("sound", value) end,
        function()
            local options = { { label = "None", value = "None" } }
            local current = entry().sound or "None"
            local found = current == "None"
            local library = media()
            if library then
                for _, name in ipairs(library:List("sound") or {}) do
                    if fetchSound(library, name) then
                        options[#options + 1] = { label = name, value = name }
                        if name == current then found = true end
                    end
                end
            end
            if not found then options[#options + 1] = { label = current .. " (unavailable)", value = current } end
            return options
        end, { enabled = soundEditable, guard = soundEditable, watch = watch, events = events, refresh = true,
            tooltip = "None is silent. Missing sound packs never substitute a different sound." })
    UI.Text(page, function()
        local spell = entry()
        if not spell.enabled then return "Enable Track selected spell to choose its output." end
        if (spell.mode or "icon") == "icon" then return "For sound alerts, set Output to Sound only or Icon and sound." end
        local library = media()
        if fetchSound(library, spell.sound) then return "Preview the sound that plays when you gain this buff." end
        local result = spell.mode == "sound" and "No alert will play. " or "Only the icon will appear. "
        if not library then return result .. "Enable an addon that provides LibSharedMedia-3.0 to choose a sound." end
        if (spell.sound or "None") ~= "None" then
            return result .. "The saved sound is unavailable. Enable its sound pack or choose another sound."
        end
        if spell.mode == "sound" then return result .. "Select an alert sound or change Output to include an icon." end
        return result .. "Select an alert sound to hear it too."
    end):AddShownPredicate(function() return db.enabled end)
    UI.Button(page, "Selected sound", "Preview Sound", function()
        local file = fetchSound(media(), entry().sound)
        if file then PlaySoundFile(file, db.soundChannel or "Master") end
    end, { enabled = canPreview, guard = canPreview, watch = watch, events = events })
    UI.Dropdown(page, "externalTracker_soundChannel", "Sound channel", "Master",
        function() return db.soundChannel or "Master" end,
        function(value) db.soundChannel = value; addon:NotifyFeature("externalTracker") end,
        { { label = "Master", value = "Master" }, { label = "Sound Effects", value = "SFX" },
          { label = "Music", value = "Music" }, { label = "Ambience", value = "Ambience" },
          { label = "Dialog", value = "Dialog" } },
        { enabled = active, guard = active, watch = watch, events = events,
            tooltip = "All external spell alerts and previews use this channel's volume and mute settings." })

    UI.Header(page, "Position and Appearance")
    UI.Text(page, "Enable a tracker to reset its position or see its preview in Blizzard Edit Mode. Drag the preview to move it. Click it for icon size, duration text, zoom and glow.")
    UI.Button(page, "External Tracker position", "Reset External Position", function()
        resetPosition("externalTracker")
    end, { enabled = active, guard = active, watch = watch, events = events })
    if bloodlust then
        local function bloodlustActive() return editable() and bloodlust.enabled == true end
        UI.Button(page, "Bloodlust position", "Reset Bloodlust Position", function()
            resetPosition("bloodlustTracker")
        end, { enabled = bloodlustActive, guard = bloodlustActive, watch = { "bloodlustTracker_enabled" }, events = events })
    end
    return page
end
