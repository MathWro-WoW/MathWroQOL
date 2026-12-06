-- Model the provider fade targets without loading either addon.
local function runtime(provider)
    local env = setmetatable({}, { __index = _G })
    env._G = env
    env.SlashCmdList = {}
    env.NUM_ACTIONBAR_BUTTONS = 12
    local db = { enabled = true, bars = { true } }
    local addon = { db = { vehicleBar = db } }
    function addon:RegisterFeature(feature) self.feature = feature end

    local eventFrame = { events = {} }
    function eventFrame:RegisterEvent(event) self.events[event] = true end
    eventFrame.RegisterUnitEvent = eventFrame.RegisterEvent
    function eventFrame:SetScript(script, callback) self[script] = callback end
    function env.CreateFrame() return eventFrame end

    local stateReads = 0
    function env.HasOverrideActionBar()
        stateReads = stateReads + 1
        return false
    end
    function env.HasVehicleActionBar() return true end -- also stale at exit
    function env.GetVehicleBarIndex() return 12 end
    function env.HasAction(slot) return slot == 133 end

    function env.hooksecurefunc(frame, method, callback)
        if type(frame) == "string" then
            assert(frame == (provider == "ElvUI" and "RegisterStateDriver" or "RegisterAttributeDriver"),
                "vehicle feature hooked the other provider's driver")
            return
        end
        local original = frame[method]
        frame[method] = function(...)
            original(...)
            callback(...)
        end
    end

    local bar = { mouseover = true, db = { alpha = 0.7 }, alpha = 0 }
    function bar:GetAlpha() return self.alpha end
    function bar:SetAlpha(alpha) self.alpha = alpha end

    local fadeOut
    if provider == "ElvUI" then
        local E = { GetModule = function() end }
        function E:UIFrameFadeOut(frame, _, _, target) frame:SetAlpha(target) end
        E.UIFrameFadeIn = E.UIFrameFadeOut
        env.ElvUI, env.ElvUI_Bar1 = { E }, bar
        fadeOut = function(frame) E:UIFrameFadeOut(frame, 0.2, frame:GetAlpha(), 0) end
    else
        local EAB = { db = { profile = { bars = { MainBar = { mouseoverEnabled = true, _savedBarAlpha = 0.7 } } } } }
        function EAB:RefreshMouseover() bar:SetAlpha(0) end
        env.EllesmereUI = { Lite = { GetAddon = function() return EAB end } }
        env.EABBar_MainBar = bar
        env.RegisterAttributeDriver = function() end
        fadeOut = function(frame) frame:SetAlpha(0) end
    end

    setfenv(assert(loadfile("Features/VehicleBar.lua")), env)("MathWroQOL", addon)
    addon.feature:Initialize()
    return {
        bar = bar,
        fadeOut = fadeOut,
        fire = function(event)
            assert(eventFrame.events[event], "unregistered vehicle event: " .. event)
            eventFrame:OnEvent(event, "player")
        end,
        disable = function()
            db.enabled = false
            addon.feature:Apply()
            stateReads = 0
        end,
        stateReads = function() return stateReads end,
    }
end

local failures = {}
for _, provider in ipairs({ "ElvUI", "EllesmereUI" }) do
    local H = runtime(provider)
    assert(H.bar.alpha == 0.7, provider .. " should show a selected bar with vehicle abilities")
    H.fadeOut(H.bar)
    assert(H.bar.alpha == 0.7, provider .. " should prevent a real vehicle fade")
    for _, exitEvent in ipairs({ "UNIT_EXITING_VEHICLE", "UNIT_EXITED_VEHICLE" }) do
        H.fire(exitEvent)
        if H.bar.alpha ~= 0 then
            failures[#failures + 1] = provider .. " reversed the exit fade during stale state: " .. exitEvent
        end
        H.fire("UNIT_ENTERED_VEHICLE")
        assert(H.bar.alpha == 0.7, provider .. " should show the bar on the next vehicle entry")
    end
    H.disable()
    H.fadeOut(H.bar)
    assert(H.bar.alpha == 0, provider .. " should allow fade with the feature disabled")
    if H.stateReads() ~= 0 then
        failures[#failures + 1] = provider .. " read vehicle state from a disabled fade hook"
    end
end
assert(#failures == 0, table.concat(failures, "\n"))
print("VehicleBar smoke PASS: stale exit state, actual vehicle fades, disabled hooks, and provider isolation")
