local _, addon = ...
if not addon.isForever then return end

local RestedXP = { name = "restedXP" }
addon:RegisterFeature(RestedXP)

local rxp, events, hooked, scan, route
local marks = {}

local function enabled()
    return addon.db.restedXP.enabled
end

-- Use RestedXP's filtered steps, quest ID conversions and route links. Its own
-- cleanup list excludes completed quests and doesn't distinguish past turn-ins.
local function indexRoute(guide, progress, checkpoint)
    local quests, upcoming, optional = {}, {}, {}
    local function remember(tag, id, _, step, chapter)
        if tag:find("turnin", 1, true) then
            quests[id] = chapter == guide and ("step " .. step.index) or chapter.name
        elseif quests[id] == nil then
            quests[id] = false
        end
    end

    -- Only count earlier chapters if their automatic path actually reaches us.
    local list = not guide.standalone and rxp.guideList and
        (rxp.guideList[guide.groupdisplayname or guide.group] or (guide.group and rxp.guideList["*" .. guide.group]))
    local first = list and rxp:FetchGuide(list.defaultGroup_, list.defaultGuide_)
    local reached
    if first and first.steps and first.key ~= guide.key then
        reached = rxp.orphans:ScanRouteQuests(rxp.ProcessGuideTable(first), remember, checkpoint, 1, guide.key, progress - 1)
        if not reached then wipe(quests) end
    end
    if not reached and progress > 1 then
        rxp.orphans:ScanRouteQuests(guide, remember, checkpoint, 1, guide.key, progress - 1)
    end

    -- RestedXP assigns step.index on display, not when processing a linked
    -- chapter. Its end-of-step callback supplies the filtered index for both.
    local pending = {}
    local function visit(tag, id, _, _, _, required)
        if required and quests[id] == nil then quests[id] = false end
        if tag:find("turnin", 1, true) then pending[#pending + 1] = id end
    end
    local function finishStep(chapter, _, index, required)
        if #pending == 0 then return end
        local targets = required and upcoming or optional
        local location = (chapter == guide and "" or chapter.name .. ", ") .. "step " .. index
        for i, id in ipairs(pending) do
            if not targets[id] then targets[id] = location end
        end
        wipe(pending)
    end
    local complete = rxp.orphans:ScanRouteQuests(guide, visit, checkpoint, progress, nil, nil, finishStep) ~= false
    return { guide = guide, progress = progress, quests = next(quests) and quests,
        upcoming = upcoming, optional = optional, complete = complete }
end

local function status(id)
    if not route or not route.quests or issecretvalue(id) or not id or id <= 0 then return end
    local upcoming = route.upcoming[id]
    if upcoming then return nil, "Turn in at " .. upcoming .. "." end

    local past, optional = route.quests[id], route.optional[id]
    local symbol = past and "!" or "?"
    local reason = past and ("Passed " .. past .. ". ") or ""
    if optional then return symbol, reason .. "Optional detour: " .. optional .. "." end
    if not route.complete then
        return symbol, (past and reason or "No turn-in found. ") .. "Some chapters are unavailable."
    end
    if not past then reason = past == false and "No turn-in listed. " or "Off route. " end
    return symbol, reason .. "Turn in on your own."
end

local function tooltip(_, button, id)
    if not enabled() or GameTooltip:IsForbidden() or not GameTooltip:IsOwned(button) then return end
    local _, guidance = status(id)
    if not guidance then return end
    GameTooltip:AddLine("RestedXP: " .. route.guide.name, 1, 0.82, 0, true)
    GameTooltip:AddLine(guidance, 1, 1, 1, true)
    GameTooltip:Show()
end

-- The native 20px POI sits 4px below the row top. Compact rows without
-- objectives need extra height to keep the marker clear of the next POI.
local MIN_MARKED_HEIGHT = 42

local function hideMark(button, mark)
    mark.note:Hide()
    if mark.tint then
        mark.tint:Hide()
        mark.label:Hide()
    end
    if mark.originalHeight then
        button:SetHeight(mark.originalHeight)
        mark.originalHeight = nil
        return true
    end
end

local function showWarning(button, mark, symbol)
    if not mark.tint then
        mark.tint = button:CreateTexture(nil, "BACKGROUND")
        mark.tint:SetPoint("TOPLEFT", button.Text, -2, 2)
        mark.tint:SetPoint("BOTTOMRIGHT", button.Text, 2, -2)
        mark.label = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    end
    local poi = QuestScrollFrame.Contents:FindButtonByQuestID(button.questID)
    mark.label:ClearAllPoints()
    if poi then
        mark.label:SetPoint("TOP", poi, "BOTTOM", 0, -2)
    else
        mark.label:SetPoint("TOP", button, "TOPLEFT", 16, -26)
    end
    local green = symbol == "!" and 0.22 or 0.78
    mark.tint:SetColorTexture(1, green, 0.1, 0.19)
    mark.label:SetTextColor(1, green, 0.1)
    mark.label:SetText(symbol)
    mark.tint:Show()
    mark.label:Show()
end

local function paint()
    local contents = QuestScrollFrame.Contents
    local resized = false
    for button in QuestScrollFrame.titleFramePool:EnumerateActive() do
        local mark = marks[button]
        local symbol, guidance = status(button.questID)
        if guidance then
            -- Quest log skins can replace GameTooltip with their own card.
            -- Keep the decision visible in the row, below Blizzard's objectives.
            if not mark then
                local note = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                note:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 31, 6)
                note:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -4, 6)
                note:SetJustifyH("LEFT")
                note:SetWordWrap(true)
                mark = { note = note }
                marks[button] = mark
            end
            mark.note:SetText("RXP: " .. guidance)
            mark.note:Show()
            if symbol then
                showWarning(button, mark, symbol)
            elseif mark.tint then
                mark.tint:Hide()
                mark.label:Hide()
            end
            local height = button:GetHeight()
            mark.originalHeight = mark.originalHeight or height
            local needed = mark.originalHeight + math.ceil(mark.note:GetStringHeight()) + 3
            if symbol then needed = math.max(needed, MIN_MARKED_HEIGHT) end
            if height ~= needed then
                button:SetHeight(needed)
                resized = true
            end
        elseif mark then
            resized = hideMark(button, mark) or resized
        end
    end
    if resized then contents:Layout() end
end

local function clear()
    scan, route = nil, nil
    local resized = false
    for button, mark in pairs(marks) do
        resized = hideMark(button, mark) or resized
    end
    if resized then QuestScrollFrame.Contents:Layout() end
end

local function refresh()
    if not enabled() or not rxp or not QuestScrollFrame:IsVisible() then return end
    local guide = rxp.currentGuide
    if not guide or guide.empty or not guide.key or not guide.steps or not guide.steps[1] then
        clear()
        return
    end
    local progress = rxp.GetGuideProgress()
    if route and route.guide == guide and route.progress == progress then
        paint()
        return
    end
    if route then clear() end
    if scan or InCombatLockdown() or not guide.steps[progress] then return end

    -- A leveling route can span thousands of steps. Don't take over the
    -- provider's single cleanup coroutine or publish a partial index.
    local started
    local job = coroutine.create(function()
        return indexRoute(guide, progress, function()
            if debugprofilestop() - started >= 2 then coroutine.yield() end
        end)
    end)
    scan = job
    local function resume()
        if scan ~= job then return end
        if not QuestScrollFrame:IsVisible() or InCombatLockdown() or guide ~= rxp.currentGuide
            or progress ~= rxp.GetGuideProgress() then
            scan = nil
            refresh()
            return
        end
        started = debugprofilestop()
        local ok, result = coroutine.resume(job)
        if not ok then
            scan = nil
            error(result)
        elseif coroutine.status(job) == "dead" then
            scan, route = nil, result
            paint()
        else
            C_Timer.After(0, resume)
        end
    end
    C_Timer.After(0, resume)
end

local function invalidate()
    if not enabled() then return end
    if scan or route then clear() end
    refresh()
end

local messages = { "RXP_GUIDE_LOADED", "RXP_STEP_ACTIVATED", "RXP_STEP_DEACTIVATED", "RXP_STEP_COMPLETE" }

local function attach()
    if not QuestScrollFrame or not QuestScrollFrame.titleFramePool or not QuestLogQuests_Update then return end
    local ace = LibStub("AceAddon-3.0", true)
    local provider = ace and ace:GetAddon("RXPGuides", true)
    if not provider or not provider.GetGuideProgress or not provider.orphans or not provider.orphans.ScanRouteQuests then return end
    rxp = provider
    events:UnregisterEvent("ADDON_LOADED")
    if not hooked then
        hooked = true
        hooksecurefunc("QuestLogQuests_Update", function()
            if not enabled() then return end
            -- Blizzard recalculates each acquired row's height on every rebuild.
            for _, mark in pairs(marks) do mark.originalHeight = nil end
            refresh()
        end)
        QuestScrollFrame:HookScript("OnShow", refresh)
        EventRegistry:RegisterCallback("QuestMapLogTitleButton.OnEnter", tooltip, RestedXP)
    end
    for _, message in ipairs(messages) do rxp:RegisterMessage(message, invalidate) end
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterEvent("PLAYER_LEVEL_UP")
    events:RegisterEvent("QUEST_ACCEPTED")
    events:RegisterEvent("QUEST_REMOVED")
    refresh()
end

function RestedXP:Apply()
    if not enabled() then
        if not events then return end
        events:UnregisterAllEvents()
        if rxp then
            for _, message in ipairs(messages) do rxp:UnregisterMessage(message, invalidate) end
            rxp = nil
        end
        clear()
        return
    end
    if rxp then return end
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", function(_, event, name)
            if not enabled() then return end
            if event == "ADDON_LOADED" then
                if name == "RXPGuides" or name == "Blizzard_UIPanels_Game" then attach() end
            elseif event == "PLAYER_REGEN_ENABLED" then
                refresh()
            else
                invalidate()
            end
        end)
    end
    events:RegisterEvent("ADDON_LOADED")
    attach()
end

function RestedXP:Initialize()
    self:Apply()
end
