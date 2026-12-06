-- Exercise layout-driven skinning and teardown through a simulated next frame.
local env = setmetatable({}, { __index = _G })
env._G = env
local db = { enabled = false, viewers = { essential = true, utility = true } }
local addon = { db = { cmcMasque = db } }
function addon:RegisterFeature(feature) self.feature = feature end

local layouts, dependencyReads, hooks = 0, 0, 0
local skinned, timers = {}, {}
local function viewer()
    return {
        RefreshLayout = function() layouts = layouts + 1 end,
        GetItemFrames = function(self) return self.items end,
        items = { { Icon = {} } },
    }
end
local essential, utility = viewer(), viewer()
env.EssentialCooldownViewer, env.UtilityCooldownViewer = essential, utility
local masque = {}
function masque:Group()
    local buttons = {}
    return {
        AddButton = function(_, button) buttons[button] = true end,
        ReSkin = function(_, button)
            if buttons[button] then skinned[button] = true end
        end,
        RemoveButton = function(_, button)
            buttons[button], skinned[button] = nil, nil
        end,
    }
end
function env.LibStub() return masque end
env.C_AddOns = { IsAddOnLoaded = function(name)
    dependencyReads = dependencyReads + 1
    return name == "CooldownManagerCentered"
end }
env.C_Timer = { After = function(_, callback) timers[#timers + 1] = callback end }
function env.hooksecurefunc(frame, method, callback)
    hooks = hooks + 1
    local original = frame[method]
    frame[method] = function(...)
        original(...)
        callback(...)
    end
end

local function flush()
    local pending = timers
    timers = {}
    for _, callback in ipairs(pending) do callback() end
end

setfenv(assert(loadfile("Features/CMCMasque.lua")), env)("MathWroQOL", addon)
addon.feature:Initialize()
local failures = {}
local function check(condition, message)
    if not condition then failures[#failures + 1] = message end
end
for _ = 1, 3 do essential:RefreshLayout() end
check(hooks == 0 and #timers == 0 and dependencyReads == 0, "disabled startup must leave layouts unhooked and idle")
assert(layouts == 3, "the provider's layouts must still run")
flush()

local old, other = essential.items[1], utility.items[1]
db.enabled = true
addon.feature:Apply()
assert(skinned[old] and skinned[other], "first enable should skin both selected viewers")
local replacement = { Icon = {} }
essential.items[1] = replacement
essential:RefreshLayout()
assert(skinned[old] and not skinned[replacement], "a layout must wait for the next frame before changing skins")
flush()
assert(not skinned[old] and skinned[replacement], "a layout should skin the new button and release the old one")

essential:RefreshLayout()
db.viewers.essential = false
addon.feature:Apply()
local reads = dependencyReads
flush()
check(dependencyReads == reads, "a pending refresh must skip work after its viewer is disabled")
assert(not skinned[replacement] and skinned[other], "disabling a viewer should unskin only that viewer")
for _ = 1, 3 do essential:RefreshLayout() end
check(#timers == 0, "disabled viewer layouts must not schedule refreshes")
flush()

utility:RefreshLayout()
db.enabled = false
addon.feature:Apply()
reads = dependencyReads
flush()
check(dependencyReads == reads, "a pending refresh must skip work after the master is disabled")
for _ = 1, 3 do utility:RefreshLayout() end
check(#timers == 0, "retained layout hooks must not schedule refreshes while master is disabled")
flush()
assert(next(skinned) == nil, "master disable should unskin all buttons and pending callbacks must not reskin them")

db.enabled, db.viewers.essential = true, true
addon.feature:Apply()
assert(skinned[replacement] and skinned[other], "re-enable should restore both skins")
local final = { Icon = {} }
essential.items[1] = final
essential:RefreshLayout()
assert(#timers == 1, "re-enable must not install duplicate layout hooks")
flush()
assert(not skinned[replacement] and skinned[final], "retained hook should skin replacement buttons after re-enable")
assert(#failures == 0, table.concat(failures, "\n"))
print("CMCMasque smoke PASS: lazy layout hooks, disabled callbacks, teardown, and re-enable")
