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
    local quests, optional = {}, {}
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

    -- A later opportunity always wins, including active sticky and looping steps.
    local complete = rxp.orphans:ScanRouteQuests(guide, function(tag, id, _, _, _, required)
        if not required then
            if tag:find("turnin", 1, true) then optional[id] = true end
        elseif tag:find("turnin", 1, true) then
            quests[id] = true
        elseif quests[id] == nil then
            quests[id] = false
        end
    end, checkpoint, progress) ~= false
    return { guide = guide, progress = progress, quests = next(quests) and quests, optional = optional, complete = complete }
end

local function status(id)
    if not route or not route.quests or issecretvalue(id) or not id or id <= 0 then return end
    local turnIn = route.quests[id]
    if turnIn ~= true then return turnIn and "!" or "?", turnIn end
end

local function tooltip(_, button, id)
    if not enabled() or GameTooltip:IsForbidden() or not GameTooltip:IsOwned(button) then return end
    local symbol, turnIn = status(id)
    if not symbol then return end
    GameTooltip:AddLine("RestedXP: " .. route.guide.name, 1, 0.82, 0, true)
    if turnIn then
        GameTooltip:AddLine("Turn-in was at " .. turnIn .. ".", 1, 1, 1, true)
    elseif turnIn == false then
        GameTooltip:AddLine("Quest mentioned, but no turn-in on this route.", 1, 1, 1, true)
    else
        GameTooltip:AddLine(route.complete and "Quest not in this route." or "Quest not found in the available chapters.", 1, 1, 1, true)
    end
    if route.optional[id] then
        GameTooltip:AddLine("A turn-in is available on an optional path.", 1, 0.82, 0, true)
    end
    if not route.complete then
        GameTooltip:AddLine("Some linked chapters are unavailable. A later turn-in is possible.", 1, 0.82, 0, true)
    end
    GameTooltip:Show()
end

local function paint()
    for button in QuestScrollFrame.titleFramePool:EnumerateActive() do
        local mark = marks[button]
        local symbol = status(button.questID)
        if symbol then
            if not mark then
                local tint = button:CreateTexture(nil, "BACKGROUND")
                tint:SetPoint("TOPLEFT", button.Text, -2, 2)
                tint:SetPoint("BOTTOMRIGHT", button.Text, 2, -2)
                local label = button:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
                label:SetPoint("TOP", button, "TOPLEFT", 1, -6)
                mark = { tint = tint, label = label }
                marks[button] = mark
            end
            local green = symbol == "!" and 0.22 or 0.78
            mark.tint:SetColorTexture(1, green, 0.1, 0.19)
            mark.label:SetTextColor(1, green, 0.1)
            mark.label:SetText(symbol)
            mark.tint:Show()
            mark.label:Show()
        elseif mark then
            mark.tint:Hide()
            mark.label:Hide()
        end
    end
end

local function clear()
    scan, route = nil, nil
    for _, mark in pairs(marks) do
        mark.tint:Hide()
        mark.label:Hide()
    end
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
        hooksecurefunc("QuestLogQuests_Update", refresh)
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
