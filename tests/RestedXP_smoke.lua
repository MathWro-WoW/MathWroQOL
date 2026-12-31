local H = dofile("tests/SettingsHarness.lua")
local retail = H.load(120100, "Features/RestedXP.lua")
assert(#retail.features == 0, "RestedXP must not register on Retail")
local addon = H.load(16001, "Features/RestedXP.lua")
local feature = addon.features[1]
local update, visible, clock, scans = nil, false, 0, 0
local rows, messages = {}, {}
local secret = {}
function issecretvalue(value) return value == secret end
function debugprofilestop() clock = clock + 1; return clock end
function wipe(t) for k in pairs(t) do t[k] = nil end end
function QuestLogQuests_Update()
    for button in pairs(rows) do button.height = button.nativeHeight end
    update()
end
function hooksecurefunc(name, callback)
    assert(name == "QuestLogQuests_Update" and not update)
    update = callback
end
local create = CreateFrame
function CreateFrame(...)
    local frame = create(...)
    function frame:UnregisterAllEvents() wipe(self.events) end
    return frame
end
QuestScrollFrame = CreateFrame("Frame")
function QuestScrollFrame:IsVisible() return visible end
QuestScrollFrame.titleFramePool = { EnumerateActive = function() return pairs(rows) end }
local function region()
    local r = CreateFrame("Frame")
    function r:SetPoint(point, anchor, relative, x, y)
        self.point, self.anchor, self.relative, self.x, self.y = point, anchor, relative, x, y
    end
    function r:ClearAllPoints() self.anchor = nil end
    function r:SetColorTexture(_, green) self.green = green end
    function r:SetTextColor() end
    return r
end
local row = { Text = {}, questID = 99, nativeHeight = 32, height = 32 }
rows[row] = true
function row:GetHeight() return self.height end
function row:SetHeight(height) self.height = height end
local bubble = {}
QuestScrollFrame.Contents = {}
function QuestScrollFrame.Contents:FindButtonByQuestID(id)
    if id == row.questID then return bubble end
end
function QuestScrollFrame.Contents:Layout() self.nextRow = row.height - 3 end
function row:CreateTexture() self.tint = region(); return self.tint end
function row:CreateFontString() self.label = region(); return self.label end
GameTooltip = CreateFrame("Frame")
function GameTooltip:IsForbidden() return false end
function GameTooltip:IsOwned(button) return button == row end
function GameTooltip:AddLine(line) self.text = self.text .. line .. "\n" end
local function inspect(id, expected)
    row.questID = id
    QuestLogQuests_Update()
    H.flush()
    assert(row.tint:IsShown() == (expected ~= nil) and row.label:IsShown() == (expected ~= nil),
        "wrong highlight after recycling row for " .. tostring(id))
    if expected then
        assert(row.label.text == expected, "wrong status for " .. id)
        assert(row.label.anchor == bubble and row.label.point == "TOP" and row.label.relative == "BOTTOM"
            and row.label.x == 0 and row.label.y < 0, "center the warning under the current quest bubble")
        if row.nativeHeight < 38 then
            assert(QuestScrollFrame.Contents.nextRow >= 24 - row.label.y + 12, "leave space before the next bubble")
        else
            assert(row.height == row.nativeHeight, "do not expand rows with room for a marker")
        end
    end
    GameTooltip.text = ""
    EventRegistry:TriggerEvent("QuestMapLogTitleButton.OnEnter", row, id)
    return GameTooltip.text
end

local progress = 3
local guide = { key = "a", name = "Elwynn", group = "Leveling", steps = {
    { index = 1, elements = { { tag = "turnin", questId = 10 }, { tag = "turnin", questId = 11 } } },
    { index = 2, sticky = true, active = true, elements = { { tag = "turnin", questId = 12 } } },
    { index = 3, elements = { { tag = "turnin", questId = 13 }, { tag = "accept", questId = 14 } } },
    { index = 4, elements = { { tag = "turninmultiple", ids = { 11, 15 } }, { tag = "clicknext", next = "side" } } },
}, next = "b" }
local chapters = {
    a = guide,
    start = { key = "start", name = "Northshire", steps = { { elements = { { tag = "turnin", questId = 9 } } } }, next = "a" },
    b = { key = "b", name = "Westfall", steps = { { elements = { { tag = "dailyturnin", ids = { 16 } } } } } },
    side = { key = "side", name = "Optional", steps = { { elements = { { tag = "turnin", questId = 17 } } } } },
}
local rxp = {
    guideList = { Leveling = { defaultGroup_ = "Leveling", defaultGuide_ = "start" } },
    GetGuideProgress = function() return progress end,
    ProcessGuideTable = function(g) return g end,
    GetQuestId = function(id) return id end,
    ResolveNextGuide = function(_, key) return chapters[key] end,
    stepLogic = { SeasonCheck = function() return true end },
    locale = {}, orphans = {},
}
function rxp:FetchGuide(g, name) return name and chapters[name] or g end
function rxp:RegisterMessage(key, callback) messages[key] = callback end
function rxp:UnregisterMessage(key, callback) assert(messages[key] == callback); messages[key] = nil end

-- The optional path runs the same scenarios against the installed provider's scanner.
if arg[1] then
    assert(loadfile(arg[1]))("RXPGuides", rxp)
else
    function rxp.orphans:ScanRouteQuests(g, visit, checkpoint, first, stopKey, stopStep, onStep)
        local function emit(tag, id, index, chapter, required)
            checkpoint()
            visit(tag, id, nil, chapter.steps[index], chapter, required)
            if onStep then onStep(chapter, chapter.steps[index], index, required) end
        end
        if g == chapters.start then
            emit("turnin", 9, 1, g, true)
            g = guide
        end
        if g == chapters.b then
            emit("dailyturnin", 16, 1, g, true)
            return
        end
        for i, step in ipairs(g.steps) do
            if (i >= first or (step.sticky and step.active)) and (not stopKey or i <= stopStep) then
                for _, e in ipairs(step.elements) do
                    if e.next then
                        emit("turnin", 17, 1, chapters.side, false)
                    else
                        for _, id in ipairs(e.ids or { e.questId }) do emit(e.tag, id, i, g, true) end
                    end
                end
            end
        end
        if stopKey then return g end
        if not chapters[g.next] then return false end
        emit("dailyturnin", 16, 1, chapters.b, true)
    end
end
local scan = rxp.orphans.ScanRouteQuests
function rxp.orphans:ScanRouteQuests(...)
    scans = scans + 1
    return scan(self, ...)
end

feature:Initialize()
assert(not update, "disabled login must not hook the log")
addon.db.restedXP.enabled = true
feature:Apply()
assert(not update, "missing provider must stay inert")
H.libs["AceAddon-3.0"] = { GetAddon = function(_, name) if name == "RXPGuides" then return rxp end end }
H.fire("ADDON_LOADED", "RXPGuides")
visible = true
QuestScrollFrame.scripts.OnShow()
H.flush()
assert(not row.label, "no active guide must leave quests alone")
rxp.currentGuide = guide
messages.RXP_GUIDE_LOADED()
H.flush()
local initial = scans
local outside = inspect(99, "?")
assert(outside:find("Elwynn") and outside:find("not in this route"))
local gold = row.tint.green
bubble = {}
row.nativeHeight = 58
assert(inspect(10, "!"):find("step 1") and row.tint.green ~= gold)
assert(inspect(9, "!"):find("Northshire"), "previous chapter turn-in")
assert(inspect(14, "?"):find("mentioned"), "accept without a turn-in")
assert(inspect(17, "?"):find("Optional turn%-in: Optional, step 1"))
assert(inspect(11):find("Turn in at step 4"), "later turn-in overrides the past one")
assert(inspect(12):find("Turn in at step 2"), "active sticky turn-in")
assert(inspect(13):find("Turn in at step 3"), "current step")
assert(inspect(15):find("Turn in at step 4"), "multi-quest turn-in")
assert(inspect(16):find("Turn in at Westfall, step 1"), "linked chapter without display indices")
assert(inspect(secret) == "" and inspect(0) == "", "unavailable quest IDs have no tooltip")
assert(scans == initial, "row refreshes must reuse the route")
progress = 4
messages.RXP_STEP_ACTIVATED()
inspect(13, "!")
progress = 1
messages.RXP_STEP_ACTIVATED()
assert(inspect(10):find("Turn in at step 1"))
assert(inspect(11):find("Turn in at step 1"), "first of two upcoming turn-ins wins")
guide.next = "missing"
H.fire("QUEST_ACCEPTED")
assert(inspect(99, "?"):find("unavailable"), "incomplete routes must not claim certainty")
visible = false
local before = scans
rxp.currentGuide = chapters.b
messages.RXP_GUIDE_LOADED()
H.flush()
assert(scans == before and not row.label:IsShown(), "hidden guide changes must only clear old results")
visible, H.inCombat = true, true
QuestScrollFrame.scripts.OnShow()
H.flush()
assert(scans == before, "no guide loading in combat")
H.inCombat = false
H.fire("PLAYER_REGEN_ENABLED")
assert(inspect(10, "?"):find("Westfall"))
assert(inspect(16):find("Turn in at step 1"))
row.nativeHeight = 32
inspect(99, "?")
addon.db.restedXP.enabled = false
feature:Apply()
assert(row.height == 32 and QuestScrollFrame.Contents.nextRow == 29, "restore compact spacing on disable")
addon.db.restedXP.enabled = true
feature:Apply()
rxp.currentGuide = guide
messages.RXP_GUIDE_LOADED()
addon.db.restedXP.enabled = false
feature:Apply()
H.flush()
assert(not next(messages) and not row.label:IsShown(), "disable cancels queued work and removes marks")
assert(inspect(99) == "", "disabled tooltip must be inert")
addon.db.restedXP.enabled = true
feature:Apply()
inspect(99, "?")
rxp.currentGuide = nil
messages.RXP_GUIDE_LOADED()
assert(inspect(99) == "", "unloading guide must clear the tooltip")
print("RestedXP quest log smoke PASS: turn-in steps, linked chapters, marker placement, row reuse and cleanup")
