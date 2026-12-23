local _, addon = ...
local UI = addon.SettingsUI
local Editor = {}
Editor.__index = Editor

-- The filtered view follows the actual button pool, including strongest-rank
-- selection. Automatic food and water are appended outside the saved order.
function Editor:ItemAt(index)
    if not self.enabled() then return nil end
    if self.fullList then return self.order[index] end
    local button = self.section.buttons[index]
    if button and button._category ~= "food" and button._category ~= "water" then
        return button._itemID
    end
end

function Editor:Cancel()
    self.source, self.position, self.dragging = nil, nil, nil
end

-- Register slots, not items. The native Settings list owns scrolling and pooling.
function Editor:SetOrder(order)
    self:Cancel()
    self.order = order
    for index = self.slots + 1, #order do
        local row = Settings.CreateElementInitializer("MathWroQOLOrderRowTemplate", { editor = self, index = index })
        row:AddShownPredicate(function() return self:ItemAt(index) ~= nil end)
        self.page.layout:AddInitializer(row)
        self.slots = index
    end
end

function Editor:Commit(order)
    self:SetOrder(order)
    self.db.itemOrder = order
    self.changed()
end

local function indexOf(order, id)
    for i, itemID in ipairs(order) do
        if itemID == id then return i end
    end
end

function Editor:Place(target)
    local from = self.source and self:ItemAt(self.position) == self.source and indexOf(self.order, self.source)
    local to = target and indexOf(self.order, target)
    self:Cancel()
    if not from or not to or from == to then
        UI.Refresh(self.page)
        return
    end
    -- Move between IDs in the full order, never save a filtered list.
    table.insert(self.order, to, table.remove(self.order, from))
    self:Commit(self.order)
end

function Editor:Remove(id)
    if not self.enabled() or not self.db.customItems[id] or self.categories[id] then return end
    local index = indexOf(self.order, id)
    if not index then return end
    self.db.customItems[id] = nil
    table.remove(self.order, index)
    self:Commit(self.order)
end

local function synchronizedOrder(defaults, source)
    if not source or #source == 0 then return defaults end
    local tracked, result = {}, {}
    for _, id in ipairs(defaults) do tracked[id] = true end
    for _, id in ipairs(source) do
        if tracked[id] then
            result[#result + 1] = id
            tracked[id] = nil
        end
    end
    for _, id in ipairs(defaults) do
        if tracked[id] then result[#result + 1] = id end
    end
    return result
end

function UI.BuildConsumableOrder(page, section, db, categories, config, changed)
    local editor = setmetatable({ page = page, section = section, db = db, enabled = config.enabled,
        changed = changed, categories = {}, slots = 0 }, Editor)
    for _, category in ipairs(categories) do
        for _, id in ipairs(section.CONSUMABLE_IDS[category.catalog]) do editor.categories[id] = category.category end
    end
    EventRegistry:RegisterCallback("Settings.CategoryChanged", Editor.Cancel, editor)
    EventRegistry:RegisterCallback("SettingsPanel.OnHide", Editor.Cancel, editor)

    local function refreshVisible()
        if SettingsPanel:IsShown() and SettingsPanel:GetCurrentLayout() == page.layout then
            if editor.source and editor:ItemAt(editor.position) ~= editor.source then editor:Cancel() end
            UI.Refresh(page)
        end
    end
    section.onItemsChanged = refreshVisible

    UI.Header(page, "Item Display Order")
    UI.Checkbox(page, "combatTracker_frames_consumables_onTrackerOnly", "Show only items currently on your tracker", true,
        function() return not editor.fullList end,
        function(value)
            editor:Cancel()
            editor.fullList = not value
            section.onItemsChanged = value and refreshVisible or nil
            UI.Refresh(page)
        end, {
            enabled = config.enabled, guard = config.guard, watch = config.watch,
            tooltip = "Uncheck to arrange missing items and hidden ranks. This does not change what the tracker shows.",
        })
    UI.Button(page, "Custom item by ID", "Add", function()
        UI.Input(page, "Add custom item ID", "", function(text)
            local id = UI.PositiveInteger(text)
            if not id then return false, "Enter a positive integer item ID." end
            if editor.categories[id] then return false, "Already built in: " .. editor.categories[id] .. ". Enable its category above instead." end
            if db.customItems[id] then return false, "That custom item is already tracked." end
            db.customItems[id] = true
            table.insert(editor.order, id)
            editor:Commit(editor.order)
            if not editor.fullList then
                for index = 1, #section.buttons do
                    if editor:ItemAt(index) == id then return true end
                end
                return true, "Item added. Uncheck 'Show only items currently on your tracker' to arrange it now."
            end
            return true
        end, config)
    end, config)
    UI.Button(page, "Restore the default item order", "Reset Order", function()
        editor:Commit(section.BuildDefaultOrder(db))
    end, config)
    UI.Text(page, function()
        if not editor.enabled() then return "Enable Combat Tracker and Consumables to arrange items." end
        if #editor.order == 0 then return "Enable a potion or Healthstone category above, or add a custom item." end
        if not editor:ItemAt(1) then return "No sortable items are on the tracker. Uncheck 'Show only items currently on your tracker' to arrange missing items and hidden ranks." end
        local scope = editor.fullList and "Showing all tracked items." or "Showing only items currently on your tracker."
        return "|cffffd100" .. scope .. "|r Automatic food and water stay last.\nDrag to move, or click an item and then its destination. Right-click to cancel."
    end)
    editor:SetOrder(synchronizedOrder(section.BuildDefaultOrder(db), db.itemOrder))
    return function(field, value)
        db[field] = value
        editor:Commit(synchronizedOrder(section.BuildDefaultOrder(db), editor.order))
    end
end

MathWroQOLOrderRowMixin = {}
local Row = MathWroQOLOrderRowMixin

local function pick(item, drag)
    local editor = item.mqolEditor
    if not editor or editor:ItemAt(item.index) ~= item.itemID then return end
    editor.source, editor.position, editor.dragging = item.itemID, item.index, drag
    item.Selected:SetShown(true)
    if not drag then UI.Refresh(editor.page) end
end

local function click(item, button)
    local editor = item.mqolEditor
    if not editor then return end
    if button == "RightButton" then
        editor:Place(nil)
    elseif editor.source then
        editor:Place(editor:ItemAt(item.index) == item.itemID and item.itemID)
    else
        pick(item, false)
    end
end

local function dragStop(item)
    local editor = item.mqolEditor
    if not editor or not editor.dragging then return end
    local hit = GetMouseFoci()[1]
    local target = hit and not hit:IsForbidden() and hit.mqolEditor == editor and hit.itemID
    editor:Place(target and editor:ItemAt(hit.index) == target and target)
end

local function enter(item)
    local editor = item.mqolEditor
    if not editor then return end
    if editor.source and editor.source ~= item.itemID then
        item.Before:SetShown(item.index < editor.position)
        item.After:SetShown(item.index > editor.position)
    end
    if not editor.dragging then
        GameTooltip:SetOwner(item, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(item.itemID)
        GameTooltip:Show()
    end
end

local function leave(item)
    item.Before:SetShown(false)
    item.After:SetShown(false)
    if GameTooltip:IsOwned(item) then GameTooltip:Hide() end
end

function Row:OnLoad()
    local item = self.Item
    item:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    item:RegisterForDrag("LeftButton")
    item:SetScript("OnClick", click)
    item:SetScript("OnDragStart", function(button) leave(button); pick(button, true) end)
    item:SetScript("OnDragStop", dragStop)
    item:SetScript("OnEnter", enter)
    item:SetScript("OnLeave", leave)
    self.Remove:SetScript("OnClick", function()
        local editor = item.mqolEditor
        if editor and editor:ItemAt(item.index) == item.itemID then editor:Remove(item.itemID) end
    end)
    self:SetScript("OnEvent", function(row, _, id, success)
        if row.Item.itemID == id then
            row:UnregisterEvent("GET_ITEM_INFO_RECEIVED")
            if success then row:UpdateLabel() end
        end
    end)
end

function Row:UpdateLabel()
    local item = self.Item
    local id = item.itemID
    local name, link, _, _, _, _, _, _, _, icon = C_Item.GetItemInfo(id)
    local editor = item.mqolEditor
    local rank = editor.section.ITEM_RANK[id]
    if not rank and not editor.categories[id] and link and C_TradeSkillUI and C_TradeSkillUI.GetItemCraftedQualityByItemInfo then
        rank = C_TradeSkillUI.GetItemCraftedQualityByItemInfo(link)
    end
    local label = name or ("Item #" .. id)
    if rank then label = "|A:Professions-Icon-Quality-12-Tier" .. rank .. "-Small:14:14|a " .. label end
    item.Name:SetText(label)
    item.Icon:SetTexture(icon or 134400)
    if not name then self:RegisterEvent("GET_ITEM_INFO_RECEIVED") end
end

function Row:Init(initializer)
    local editor, index = initializer.data.editor, initializer.data.index
    local item = self.Item
    local id = editor:ItemAt(index)
    if not id then self:Hide(); return end
    item.mqolEditor, item.index, item.itemID = editor, index, id
    local selected = editor.source == id
    item.Selected:SetShown(selected)
    item.Number:SetText(index)
    item.Detail:SetText(selected and "|cffffd100Moving|r" or editor.categories[id] or ("Custom · " .. id))
    self.Remove:SetShown(not editor.categories[id])
    self:UpdateLabel()
end

function Row:Release()
    local item = self.Item
    local editor = item.mqolEditor
    if editor and editor.dragging and editor.source == item.itemID then editor:Cancel() end
    leave(item)
    self:UnregisterEvent("GET_ITEM_INFO_RECEIVED")
    item.mqolEditor, item.index, item.itemID = nil, nil, nil
end
