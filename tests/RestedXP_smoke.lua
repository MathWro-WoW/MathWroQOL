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
function hooksecurefunc(target, key, callback)
    if type(target) == "string" then
        assert(target == "QuestLogQuests_Update" and not update)
        update = key
    else
        local original = assert(target[key])
        target[key] = function(...)
            original(...)
            callback(...)
        end
    end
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
    function r:SetSize(w, h) self.width, self.height = w, h end
    function r:SetTexture(texture) self.texture = texture end
    function r:SetVertexColor(red, green, blue) self.red, self.green, self.blue = red, green, blue end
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
function row:CreateTexture(_, layer)
    local key = layer == "OVERLAY" and "icon" or "tint"
    self[key] = region()
    return self[key]
end
function row:CreateFontString()
    assert(not self.label, "the only row text should be the reusable warning marker")
    self.label = region()
    return self.label
end
GameTooltip = CreateFrame("Frame")
function GameTooltip:IsForbidden() return false end
function GameTooltip:IsOwned(button) return button == row end
function GameTooltip:AddLine(line) self.text = self.text .. line .. "\n" end
local function inspect(id, expected)
    row.questID = id
    QuestLogQuests_Update()
    H.flush()
    local warning = expected == "?" or expected == "!"
    assert(row.tint:IsShown() == warning and row.label:IsShown() == warning, "stale warning for " .. tostring(id))
    assert((row.icon and row.icon:IsShown() or false) == (expected == "dot"), "wrong dot for " .. tostring(id))
    if expected then
        local marker = warning and row.label or row.icon
        if warning then
            assert(marker.text == expected, "wrong status for " .. id)
        else
            assert(marker.width == marker.height and marker.width <= 14 and marker.texture:find("TempPortraitAlphaMask"))
            assert(marker.blue > marker.green and marker.green > marker.red, "upcoming turn-ins use RestedXP cyan")
        end
        assert(marker.anchor == bubble and marker.point == "TOP" and marker.relative == "BOTTOM"
            and marker.x == 0 and marker.y < 0, "center the marker under the current quest bubble")
        if row.nativeHeight < 38 then
            assert(QuestScrollFrame.Contents.nextRow >= 24 - marker.y + 12, "leave space before the next bubble")
        end
    end
    if row.nativeHeight >= 42 or not expected then
        assert(row.height == row.nativeHeight, "guidance must not expand the list")
    end
    GameTooltip.text = ""
    GameTooltip:Show()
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
local journalComplete = false
local chapters = {
    a = guide,
    start = { key = "start", name = "Northshire", steps = { { elements = { { tag = "turnin", questId = 9 } } } }, next = "a" },
    b = { key = "b", name = "Westfall", steps = {
        { elements = { { tag = "dailyturnin", ids = { 16 } } } },
        { elements = { { tag = "turnin", questId = 18, skipIfIncomplete = true } } },
        { elements = { { tag = "isQuestComplete", questId = 19 }, { tag = "turnin", questId = 19 } } },
        { elements = { { tag = "turnin", questId = 19 } } },
        { elements = { { tag = "isQuestComplete", questId = 18 }, { tag = "turnin", questId = 18 } } },
        { elements = { { tag = "isQuestComplete", questId = 96772 }, { tag = "turnin", questId = 96772 } } },
    } },
    side = { key = "side", name = "Optional", steps = {
        { elements = { { tag = "turnin", questId = 17 }, { tag = "turnin", questId = 20, skipIfIncomplete = true } } },
    } },
}
local rxp = {
    settings = { profile = {} },
    IsQuestComplete = function(id) return id == 96772 and journalComplete end,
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
        local function emit(tag, id, index, chapter, required, element)
            checkpoint()
            visit(tag, id, element or chapter.steps[index].elements[1], chapter.steps[index], chapter, required)
            if onStep then onStep(chapter, chapter.steps[index], index, required) end
        end
        if g == chapters.start then
            emit("turnin", 9, 1, g, true)
            g = guide
        end
        for i, step in ipairs(g.steps) do
            if (i >= first or (step.sticky and step.active)) and (not stopKey or i <= stopStep) then
                for _, e in ipairs(step.elements) do
                    if e.next then
                        for _, turnin in ipairs(chapters.side.steps[1].elements) do
                            emit("turnin", turnin.questId, 1, chapters.side, false, turnin)
                        end
                    else
                        for _, id in ipairs(e.ids or { e.questId }) do emit(e.tag, id, i, g, true, e) end
                    end
                end
            end
        end
        if stopKey then return g end
        if not g.next then return end
        if not chapters[g.next] then return false end
        return self:ScanRouteQuests(chapters[g.next], visit, checkpoint, 1, nil, nil, onStep)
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
GameTooltip.text = ""
GameTooltip:Show()
EventRegistry:TriggerEvent("QuestMapLogTitleButton.OnEnter", row, row.questID)
H.flush()
assert(GameTooltip.text:find("Off route"), "hovering while the route loads must not require a second hover")
local initial = scans
local outside = inspect(99, "?")
assert(not outside:find("Elwynn") and outside:find("Off route") and outside:find("Turn in on your own"))
local gold = row.tint.green
bubble = {}
row.nativeHeight = 58
local missed = inspect(10, "!")
assert(missed:find("Passed step 1") and missed:find("Turn in on your own") and row.tint.green ~= gold)
assert(inspect(9, "!"):find("Northshire"), "previous chapter turn-in")
assert(inspect(14, "?"):find("No turn%-in listed"), "accept without a turn-in")
assert(inspect(17, "?"):find("Optional detour: Optional, step 1"))
assert(inspect(11, "dot"):find("Turn in at step 4"), "later turn-in overrides the past one")
assert(inspect(12, "dot"):find("Turn in at step 2"), "active sticky turn-in")
assert(inspect(13, "dot"):find("Turn in at step 3"), "current step")
assert(inspect(15, "dot"):find("Turn in at step 4"), "multi-quest turn-in")
assert(inspect(16, "dot"):find("Turn in at Westfall, step 1"), "linked chapter without display indices")
assert(inspect(96772, "?") == outside, "do not suggest waiting for a conditional turn-in")
assert(inspect(18, "?") == outside, "turn-in element can require completion too")
assert(inspect(19, "dot"):find("Westfall, step 4"), "later unconditional turn-in is still on route")
journalComplete = true
assert(inspect(96772, "dot"):find("Turn in at Westfall, step 6"), "completion changes without a new route")
journalComplete = false
assert(inspect(secret) == "" and inspect(0) == "", "unavailable quest IDs have no tooltip")
assert(scans == initial, "row refreshes must reuse the route")

-- EUI replaces the native tooltip after the Blizzard hover event. Its card
-- is shared between the quest log and the tracker and can refill while open.
QuestMapFrame = {}
local card = CreateFrame("Frame")
card:Hide()
function card:GetWidth() return self.width end
function card:GetHeight() return self.height end
function card:SetHeight(h) self.height = h end
function card:SetSize(w, h) self.width, self.height = w, h end
function card:CreateFontString()
    assert(not self.footer, "reuse the tooltip footer")
    local fs = region()
    function fs:SetWidth(width) self.width = width end
    function fs:SetJustifyH() end
    function fs:SetSpacing() end
    function fs:SetWordWrap(wrap) self.wrap = wrap end
    function fs:GetStringHeight() return self.wrap and #self.text > 60 and 36 or 24 end
    self.footer = fs
    return fs
end
local eqt = {}
EllesmereUI = {
    _ModuleNS = { EllesmereUIQuestTracker = { EQT = eqt } },
    ShowTooltipFrame = function(frame) frame:Show() end,
    PaintTooltipLook = function(frame) frame.paintedHeight = frame.height end,
}
function eqt.QuestCardOwner()
    if card:IsShown() then return card.owner, card.id, card.beside end
end
function eqt.ShowQuestCard(owner, id, beside)
    card.owner, card.id, card.beside = owner, id, beside
    card:SetSize(280, 100)
    EllesmereUI.ShowTooltipFrame(card)
end
assert(inspect(13, "dot"):find("step 3"), "EUI without the quest skin must keep native guidance")
local unrelated = CreateFrame("Frame")
EllesmereUI.ShowTooltipFrame(unrelated)
local function hoverCard(id, marker)
    inspect(id, marker)
    GameTooltip:Hide()
    eqt.ShowQuestCard(row, id, QuestMapFrame)
    assert(card.footer:IsShown() and card.footer.anchor == card and not GameTooltip:IsShown())
    assert(not card.footer.text:find(rxp.currentGuide.name, 1, true), "omit the current chapter")
    assert(card.height >= 100 + card.footer:GetStringHeight() and card.paintedHeight == card.height)
    return card.footer.text
end
assert(hoverCard(99, "?"):find("Turn in on your own"))
assert(hoverCard(96772, "?") .. "\n" == outside, "both tooltips recommend an independent turn-in")
rxp.settings.profile.disableAutoSkip = true
assert(hoverCard(96772, "dot"):find("Turn in at Westfall, step 6"))
assert(hoverCard(18, "dot"):find("Westfall, step 5"), "explicit skip still applies before a later eligible step")
assert(hoverCard(20, "?") .. "\n" == outside, "do not recommend a skipped optional detour")
rxp.settings.profile.disableAutoSkip = false
assert(hoverCard(96772, "?") .. "\n" == outside, "auto-skip can change without a new scan")
assert(hoverCard(16, "dot"):find("Westfall, step 1"))
local extra = card.height - 100
card:SetSize(280, 147)
assert(card.height == 147 + extra and card.footer.text:find("Westfall"), "late reward data must reflow once")
eqt.ShowQuestCard({}, 16)
assert(not card.footer:IsShown() and card.height == 100, "standalone tracker must not inherit log guidance")
assert(hoverCard(10, "!"):find("Passed step 1"))
card:Hide()
card.scripts.OnHide()
assert(not card.footer:IsShown() and card.height == 100, "hiding the card releases its extra height")
inspect(13, "dot")
progress = 4
messages.RXP_STEP_ACTIVATED()
assert(not GameTooltip:IsShown(), "do not leave stale native advice visible after advancing")
inspect(13, "!")
progress = 1
messages.RXP_STEP_ACTIVATED()
assert(inspect(10, "dot"):find("Turn in at step 1"))
assert(inspect(11, "dot"):find("Turn in at step 1"), "first of two upcoming turn-ins wins")
guide.next = "missing"
H.fire("QUEST_ACCEPTED")
row.questID = 99
GameTooltip:Hide()
eqt.ShowQuestCard(row, 99, QuestMapFrame)
H.flush()
assert(card.footer:IsShown() and card.footer.text:find("unavailable"), "finish a scan under an open card")
local uncertain = hoverCard(99, "?")
assert(uncertain:find("unavailable") and not uncertain:find("on your own"), "incomplete routes must not claim certainty")
assert(card.height >= 136, "wrapped guidance must fit inside the quest card")
visible = false
local before = scans
rxp.currentGuide = chapters.b
messages.RXP_GUIDE_LOADED()
H.flush()
assert(scans == before and not row.label:IsShown() and not card.footer:IsShown(), "hidden guide changes must clear old results")
visible, H.inCombat = true, true
QuestScrollFrame.scripts.OnShow()
H.flush()
assert(scans == before, "no guide loading in combat")
H.inCombat = false
H.fire("PLAYER_REGEN_ENABLED")
local other = hoverCard(10, "?")
assert(other:find("Off route") and not other:find("Westfall"))
row.nativeHeight = 32
assert(hoverCard(16, "dot"):find("Turn in at step 1"))
addon.db.restedXP.enabled = false
feature:Apply()
assert(not row.icon:IsShown() and row.height == 32 and QuestScrollFrame.Contents.nextRow == 29,
    "remove dot and restore compact spacing on disable")
assert(not card.footer:IsShown() and card.height == 100, "restore a visible card on disable")
addon.db.restedXP.enabled = true
feature:Apply()
rxp.currentGuide = guide
messages.RXP_GUIDE_LOADED()
addon.db.restedXP.enabled = false
feature:Apply()
H.flush()
assert(not next(messages) and not row.label:IsShown(), "disable cancels queued work and removes marks")
assert(inspect(99) == "", "disabled guidance must be inert")
addon.db.restedXP.enabled = true
feature:Apply()
inspect(99, "?")
rxp.currentGuide = nil
messages.RXP_GUIDE_LOADED()
assert(inspect(99) == "" and not card.footer:IsShown(), "unloading guide must clear all guidance")
print("RestedXP quest log smoke PASS: native tooltip, EUI card, turn-in steps, detours, icon reuse and cleanup")
