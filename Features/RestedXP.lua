local _, addon = ...
if not addon.isForever then return end

local RestedXP = { name = "restedXP" }
addon:RegisterFeature(RestedXP)

local rxp, events, hooked, scan, route
local marks = {}

local function enabled()
    return addon.db.restedXP.enabled
end

-- ScanRouteQuests reports turn-ins even when a step guard will skip them.
local function requiresCompletion(id, element, step, chapter)
    if element.skipIfIncomplete then return true end
    for _, guard in ipairs(step.elements) do
        if guard.tag == "isQuestComplete" and not guard.reverse
            and rxp.GetQuestId(guard.questId, chapter, true) == id then
            return true
        end
    end
    return false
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
    local function visit(tag, id, element, _, _, required)
        if required and quests[id] == nil then quests[id] = false end
        if tag:find("turnin", 1, true) then pending[id] = element end
    end
    local function finishStep(chapter, step, index, required)
        if not next(pending) then return end
        local location = (chapter == guide and "" or chapter.name .. ", ") .. "step " .. index
        local targets = required and upcoming or optional
        for id, element in pairs(pending) do
            local target = targets[id]
            if not target then
                if requiresCompletion(id, element, step, chapter) then
                    target = { first = location }
                    if not element.skipIfIncomplete then target.manual = location end
                    targets[id] = target
                else
                    targets[id] = location
                end
            elseif type(target) == "table" and not target.always then
                if not element.skipIfIncomplete then target.manual = target.manual or location end
                if not requiresCompletion(id, element, step, chapter) then target.always = location end
            end
        end
        wipe(pending)
    end
    local complete = rxp.orphans:ScanRouteQuests(guide, visit, checkpoint, progress, nil, nil, finishStep) ~= false
    return { guide = guide, progress = progress, quests = next(quests) and quests,
        upcoming = upcoming, optional = optional, complete = complete }
end

-- Keep the earliest eligible step as objectives or auto-skip settings change.
local function eligible(target, id)
    if type(target) ~= "table" then return target end
    local complete = rxp.IsQuestComplete(id)
    if not issecretvalue(complete) and complete then return target.first end
    if rxp.isHidden or rxp.settings.profile.disableAutoSkip then return target.manual end
    return target.always
end

local function status(id)
    if not route or not route.quests or issecretvalue(id) or not id or id <= 0 then return end
    local step = eligible(route.upcoming[id], id)
    if step then return nil, step end
    if route.upcoming[id] then return "?" end
    local past = route.quests[id]
    return past and "!" or "?", past
end

local function guidance(id)
    local symbol, step = status(id)
    if not symbol then return step and ("Turn in at " .. step .. ".") end
    local reason = step and ("Passed " .. step .. ". ") or ""
    local detour = eligible(route.optional[id], id)
    if detour then return reason .. "Optional detour: " .. detour .. "." end
    if not route.complete then
        return (step and reason or "No turn-in found. ") .. "Some chapters are unavailable."
    end
    if not step then reason = step == false and "No turn-in listed. " or "Off route. " end
    return reason .. "Turn in on your own."
end

local function tooltipText(id)
    local text = guidance(id)
    if text then return "|cffffd100RestedXP:|r " .. text end
end

local tracker, card, footer, baseHeight
local pendingButton, nativeOwner

local function clearCard()
    if not baseHeight then return end
    footer:Hide()
    card:SetHeight(baseHeight)
    baseHeight = nil
    if card:IsShown() then EllesmereUI.PaintTooltipLook(card) end
end

local function fillCard()
    if not card or not route or baseHeight then return end
    local owner, id, beside = tracker.QuestCardOwner()
    if not owner or not beside or beside ~= QuestMapFrame then return end
    local text = tooltipText(id)
    if not text then return end

    if tracker.GetFont and EllesmereUI.GetFontOutlineFlag then
        footer:SetFont(tracker.GetFont(), 12, EllesmereUI.GetFontOutlineFlag("questTracker"))
    end
    footer:SetWidth(card:GetWidth() - 20)
    footer:SetText(text)
    footer:Show()
    baseHeight = card:GetHeight()
    card:SetHeight(baseHeight + math.ceil(footer:GetStringHeight()) + 10)
    EllesmereUI.PaintTooltipLook(card)
end

local function hookQuestCard()
    if tracker or not EllesmereUI then return end
    local modules = EllesmereUI._ModuleNS
    local module = modules and modules.EllesmereUIQuestTracker
    local eqt = module and module.EQT
    if not eqt or not eqt.ShowQuestCard or not eqt.QuestCardOwner
        or not EllesmereUI.ShowTooltipFrame or not EllesmereUI.PaintTooltipLook then return end
    tracker = eqt

    -- EUI 10.2.8 keeps the card private. ShowQuestCard ends by showing it
    -- through the shared presenter. Confirm the quest-log owner before binding.
    local presented
    hooksecurefunc(EllesmereUI, "ShowTooltipFrame", function(frame)
        if not enabled() or card then return end
        local _, _, beside = tracker.QuestCardOwner()
        if beside and beside == QuestMapFrame then presented = frame end
    end)
    hooksecurefunc(tracker, "ShowQuestCard", function(row, _, beside)
        if not enabled() then return end
        local frame = presented
        presented = nil
        if not beside or beside ~= QuestMapFrame or tracker.QuestCardOwner() ~= row then return end
        if not card then
            if not frame then return end
            card = frame
            footer = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            footer:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 10, 10)
            footer:SetJustifyH("LEFT")
            footer:SetWordWrap(true)
            footer:SetSpacing(2)
            footer:Hide()
            -- FillCard sets the unextended size on reuse and on late rewards.
            hooksecurefunc(card, "SetSize", function()
                if not enabled() then return end
                baseHeight = nil
                footer:Hide()
                fillCard()
            end)
            card:HookScript("OnHide", clearCard)
        end
        fillCard()
    end)
end

local function nativeTooltip(button, id)
    if GameTooltip:IsForbidden() or not GameTooltip:IsOwned(button) then return end
    local text = tooltipText(id)
    if not text then return end
    nativeOwner = button
    GameTooltip:AddLine(text, 1, 1, 1, true)
    GameTooltip:Show()
end

local function tooltip(_, button, id)
    if not enabled() then return end
    hookQuestCard()
    if scan then
        pendingButton = button
    else
        nativeTooltip(button, id)
    end
end

-- The native 20px POI sits 4px below the row top. Compact rows without
-- objectives need extra height to keep the marker clear of the next POI.
local MIN_MARKED_HEIGHT = 42

local function hideMark(button, mark)
    if mark.icon then mark.icon:Hide() end
    if mark.label then
        mark.tint:Hide()
        mark.label:Hide()
    end
    if mark.originalHeight then
        button:SetHeight(mark.originalHeight)
        mark.originalHeight = nil
        return true
    end
end

local function showMark(button, mark, symbol)
    if not mark then
        mark = {}
        marks[button] = mark
    end
    local marker
    if symbol then
        if mark.icon then mark.icon:Hide() end
        if not mark.label then
            mark.tint = button:CreateTexture(nil, "BACKGROUND")
            mark.tint:SetPoint("TOPLEFT", button.Text, -2, 2)
            mark.tint:SetPoint("BOTTOMRIGHT", button.Text, 2, -2)
            mark.label = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        end
        local green = symbol == "!" and 0.22 or 0.78
        mark.tint:SetColorTexture(1, green, 0.1, 0.19)
        mark.tint:Show()
        marker = mark.label
        marker:SetTextColor(1, green, 0.1)
        marker:SetText(symbol)
    else
        if mark.label then
            mark.tint:Hide()
            mark.label:Hide()
        end
        if not mark.icon then
            mark.icon = button:CreateTexture(nil, "OVERLAY")
            mark.icon:SetSize(10, 10)
            mark.icon:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
            mark.icon:SetVertexColor(24 / 255, 210 / 255, 1)  -- RestedXP v2 title cyan
        end
        marker = mark.icon
    end
    local poi = QuestScrollFrame.Contents:FindButtonByQuestID(button.questID)
    marker:ClearAllPoints()
    if poi then
        marker:SetPoint("TOP", poi, "BOTTOM", 0, -2)
    else
        marker:SetPoint("TOP", button, "TOPLEFT", 16, -26)
    end
    marker:Show()
    local height = button:GetHeight()
    if height < MIN_MARKED_HEIGHT then
        mark.originalHeight = height
        button:SetHeight(MIN_MARKED_HEIGHT)
        return true
    end
end

local function paint()
    local contents = QuestScrollFrame.Contents
    local resized = false
    for button in QuestScrollFrame.titleFramePool:EnumerateActive() do
        local mark = marks[button]
        local symbol, step = status(button.questID)
        if symbol or step then
            resized = showMark(button, mark, symbol) or resized
        elseif mark then
            resized = hideMark(button, mark) or resized
        end
    end
    if resized then contents:Layout() end
end

local function clear()
    scan, route, pendingButton = nil, nil, nil
    if nativeOwner and not GameTooltip:IsForbidden() and GameTooltip:IsOwned(nativeOwner) then
        GameTooltip:Hide()
    end
    nativeOwner = nil
    clearCard()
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
            fillCard()
            if pendingButton and GameTooltip:IsShown() then
                nativeTooltip(pendingButton, pendingButton.questID)
            end
            pendingButton = nil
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
