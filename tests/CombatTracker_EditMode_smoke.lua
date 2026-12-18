-- Developer-only: Combat Tracker appearance controls must use the native LibEditMode dialog.
-- This file is outside MathWroQOL.toc and is never loaded by the addon.

local frames = {}
local inCombat = false

local methods = {}
for _, name in ipairs({
    "ClearAllPoints", "SetAllPoints", "SetClampedToScreen", "SetFrameLevel", "SetFrameStrata",
    "SetDrawBling", "SetDrawEdge", "SetJustifyH", "SetTextColor", "SetNormalTexture",
    "SetDontSavePosition", "RegisterForDrag", "EnableMouse", "RegisterEvent", "UnregisterEvent",
    "StartMoving", "StopMovingOrSizing", "SetPropagateKeyboardInput", "SetPropagateMouseMotion",
    "SetAutoFocus", "ClearFocus", "SetCursorPosition", "Layout", "OnLoad",
}) do
    methods[name] = function() end
end
function methods:SetSize(width, height) self.width, self.height = width, height end
function methods:SetWidth(width) self.width = width end
function methods:SetHeight(height) self.height = height end
function methods:SetPoint(point, relativeTo, relativePoint, x, y)
    if type(relativeTo) == "number" then
        x, y, relativeTo, relativePoint = relativeTo, relativePoint, UIParent, point
    end
    self.point, self.relativeTo, self.relativePoint, self.x, self.y = point, relativeTo, relativePoint, x or 0, y or 0
end
function methods:GetPoint() return self.point or "CENTER", self.relativeTo, self.relativePoint, self.x or 0, self.y or 0 end
local function anchorOffset(point, size, low, high)
    if point:find(low, 1, true) then return 0 end
    if point:find(high, 1, true) then return size end
    return size / 2
end
function methods:GetLeft()
    local point, parent, relative, x = self:GetPoint()
    if not parent then return 0 end
    return parent:GetLeft() + anchorOffset(relative, parent:GetWidth(), "LEFT", "RIGHT") + x
        - anchorOffset(point, self:GetWidth(), "LEFT", "RIGHT")
end
function methods:GetBottom()
    local point, parent, relative, _, y = self:GetPoint()
    if not parent then return 0 end
    return parent:GetBottom() + anchorOffset(relative, parent:GetHeight(), "BOTTOM", "TOP") + y
        - anchorOffset(point, self:GetHeight(), "BOTTOM", "TOP")
end
function methods:GetRight() return self:GetLeft() + self:GetWidth() end
function methods:GetTop() return self:GetBottom() + self:GetHeight() end
function methods:GetCenter() return self:GetLeft() + self:GetWidth()/2, self:GetBottom() + self:GetHeight()/2 end
function methods:GetWidth() return self.width or 1920 end
function methods:GetHeight() return self.height or 1080 end
function methods:GetSize() return self:GetWidth(), self:GetHeight() end
function methods:GetScale() return self.scale or 1 end
function methods:SetScript(event, callback) self.scripts[event] = callback end
function methods:HookScript(event, callback)
    local previous = self.scripts[event]
    self.scripts[event] = function(...)
        if previous then previous(...) end
        callback(...)
    end
end
function methods:SetParent(parent) self.parent = parent end
function methods:GetParent() return self.parent end
function methods:Show() self.shown = true end
function methods:Hide() self.shown = false end
function methods:IsShown() return self.shown ~= false end
function methods:IsVisible() return self:IsShown() end
function methods:SetShown(shown) self.shown = shown end
function methods:SetMovable(movable) self.movable = movable end
function methods:ShowSelected(selected) self.isSelected, self.shown = selected, true end
function methods:ShowHighlighted() self.isSelected, self.shown = false, true end
function methods:SetEnabled(enabled) self.enabled = enabled end
function methods:SetOnClickHandler(handler) self.onClick = handler end
function methods:SetText(text) self.text = text end
function methods:SetFont(path, size, flags) self.fontPath, self.fontSize, self.fontFlags = path, size, flags end
function methods:SetHideCountdownNumbers(hidden) self.hideCountdownNumbers = hidden end
function methods:Clear() self.cleared = true end
function methods:SetTexCoord(...) self.texCoords = { ... } end
function methods:SetTexture(texture) self.texture = texture end
function methods:SetChecked(checked) self.checked = checked end
function methods:Init(value, minValue, maxValue, steps, formatters)
    self.value, self.minValue, self.maxValue, self.steps, self.formatters = value, minValue, maxValue, steps, formatters
end
function methods:SetupMenu(generator) self.menuGenerator = generator end
function methods:SetCooldownFromDurationObject() end
function methods:SetDesaturated(value) self.desaturated = value end
function methods:CreateTexture()
    local texture = setmetatable({ parent = self, scripts = {}, shown = true }, { __index = methods })
    self.textures[#self.textures + 1] = texture
    return texture
end
function methods:CreateFontString()
    local text = setmetatable({ parent = self, scripts = {}, shown = true }, { __index = methods })
    self.fontStrings[#self.fontStrings + 1] = text
    return text
end

function CreateFrame(kind, name, parent, template)
    local frame = setmetatable({
        kind = kind, name = name, parent = parent, template = template, scripts = {}, textures = {}, fontStrings = {}, shown = true,
    }, { __index = methods })
    frames[#frames + 1] = frame
    if name then _G[name] = frame end
    if template == "CooldownFrameTemplate" then
        frame.cooldownText = frame:CreateFontString()
    elseif template == "EditModeSettingSliderTemplate" then
        frame.Label = frame:CreateFontString()
        frame.Slider = CreateFrame("Slider", nil, frame)
        frame.Slider.MinText = frame.Slider:CreateFontString()
        frame.Slider.MaxText = frame.Slider:CreateFontString()
        frame.Slider.RightText = frame.Slider:CreateFontString()
    elseif template == "EditModeSettingCheckboxTemplate" then
        frame.Label = frame:CreateFontString()
        frame.Button = CreateFrame("CheckButton", nil, frame)
    end
    return frame
end

UIParent = CreateFrame("Frame", "UIParent")
UIParent:SetSize(1920, 1080)

function InCombatLockdown() return inCombat end
local timers = {}
C_Timer = { After = function(_, callback) timers[#timers + 1] = callback end }
function CopyTable(value)
    local result = {}
    for key, entry in pairs(value) do result[key] = entry end
    return result
end
function Mixin(object, mixin)
    for key, value in pairs(mixin) do object[key] = value end
    return object
end
function GenerateClosure(func, ...)
    local args = { ... }
    return function(...) return func(unpack(args), ...) end
end
function securecallfunction(callback, ...) return callback(...) end
table.wipe = function(t) for key in pairs(t) do t[key] = nil end return t end

WHITE_FONT_COLOR = { GetRGB = function() return 1, 1, 1 end }
DISABLED_FONT_COLOR = { GetRGB = function() return 0.5, 0.5, 0.5 end }
RESET_TO_DEFAULT = "Reset"
HUD_EDIT_MODE_RESET_POSITION = "Reset position"

local eventCallbacks = {}
EventRegistry = {
    RegisterFrameEventAndCallback = function(_, event, callback) eventCallbacks[event] = callback end,
    RegisterCallback = function(_, event, callback)
        eventCallbacks[event] = eventCallbacks[event] or {}
        table.insert(eventCallbacks[event], callback)
    end,
    TriggerEvent = function(_, event, ...)
        for _, callback in ipairs(eventCallbacks[event] or {}) do callback(...) end
    end,
}
EditModeManagerFrame = CreateFrame("Frame")
function EditModeManagerFrame:ClearSelectedSystem() end
EditModeSystemSettingsDialog = CreateFrame("Frame")
function hooksecurefunc(target, method, callback)
    local previous = target[method]
    target[method] = function(...)
        if previous then previous(...) end
        callback(...)
    end
end
C_EditMode = { GetLayouts = function() return { layouts = {}, activeLayout = 1 } end }
Enum = { EditModeSettingDisplayType = { Slider = 1, Dropdown = 2, Checkbox = 3 } }
DefaultTooltipMixin = { OnLeave = function() end }
SettingsTooltip = {}
SOUNDKIT = { IG_MAINMENU_OPTION_CHECKBOX_ON = 1 }
function PlaySound() end
MinimalSliderWithSteppersMixin = { Label = { Right = {} } }
function CreateMinimalSliderFormatter() return {} end

function CreateUnsecuredObjectPool(creationFunc, resetterFunc)
    local pool = { creationFunc = creationFunc, resetterFunc = resetterFunc, active = {}, inactive = {} }
    function pool:Acquire()
        local object = table.remove(self.inactive)
        local new = object == nil
        if new then object = self.creationFunc(self) end
        table.insert(self.active, object)
        return object, new
    end
    function pool:ReleaseAll()
        for _, object in ipairs(self.active) do
            if self.resetterFunc then self.resetterFunc(self, object) end
            table.insert(self.inactive, object)
        end
        self.active = {}
    end
    return pool
end

local libraries = {}
LibStub = setmetatable({}, {
    __call = function(_, name) return libraries[name] end,
})
function LibStub:NewLibrary(name)
    libraries[name] = libraries[name] or {}
    return libraries[name]
end

local namespace = {}
assert(loadfile("Libs/LibEditMode/LibEditMode.lua"))("LibEditMode", namespace)
local editMode = assert(libraries["LibEditMode"], "bundled LibEditMode did not load")
namespace.LibEditMode = editMode
assert(loadfile("Libs/LibEditMode/pools.lua"))("LibEditMode", namespace)
assert(loadfile("Libs/LibEditMode/widgets/button.lua"))("LibEditMode", namespace)
assert(loadfile("Libs/LibEditMode/widgets/slider.lua"))("LibEditMode", namespace)
assert(loadfile("Libs/LibEditMode/widgets/checkbox.lua"))("LibEditMode", namespace)
assert(loadfile("Libs/LibEditMode/widgets/dropdown.lua"))("LibEditMode", namespace)
assert(loadfile("Libs/LibEditMode/widgets/dialog.lua"))("LibEditMode", namespace)

local addon = {
    db = {
        combatTracker = {
            enabled = true,
            masque = { enabled = false },
            frames = {
                racials = {
                    point = "CENTER", x = -220, y = 200, layout = "horizontal", growDirection = "growRight", gridCols = 2,
                    iconWidth = 31, iconHeight = 32, enabled = true,
                    stackCountEnabled = true, stackCountFontSize = 11, stackCountFont = "Fonts\\ARIALN.TTF",
                    cdCountEnabled = true, cdCountFontSize = 13, cdCountFont = "Fonts\\MORPHEUS.TTF",
                },
                trinkets = {
                    point = "CENTER", x = 0, y = 200, layout = "horizontal", growDirection = "growRight", gridCols = 2,
                    iconWidth = 41, iconHeight = 42, enabled = true, mergeInto = "racials",
                    stackCountEnabled = false, stackCountFontSize = 15, stackCountFont = "Fonts\\skurri.TTF",
                    cdCountEnabled = false, cdCountFontSize = 17, cdCountFont = "Fonts\\ARIALN.TTF",
                },
                consumables = {
                    point = "CENTER", x = 220, y = 200, layout = "horizontal", growDirection = "growRight", gridCols = 2,
                    iconWidth = 51, iconHeight = 52, enabled = true,
                    stackCountEnabled = true, stackCountFontSize = 19, stackCountFont = "Fonts\\FRIZQT__.TTF",
                    cdCountEnabled = true, cdCountFontSize = 21, cdCountFont = "Fonts\\skurri.TTF",
                },
                foodWater = {
                    point = "CENTER", x = 220, y = 140, layout = "horizontal", growDirection = "growRight", gridCols = 2,
                    iconWidth = 36, iconHeight = 36, enabled = true,
                    stackCountEnabled = true, stackCountFontSize = 12, stackCountFont = "Fonts\\FRIZQT__.TTF",
                    cdCountEnabled = true, cdCountFontSize = 14, cdCountFont = "Fonts\\FRIZQT__.TTF",
                },
            },
        },
    },
}
function addon:RegisterFeature(feature) self.feature = feature end
function addon:NotifyFeature() self.feature:Apply() end
assert(loadfile("Features/CombatTracker/Tracker.lua"))("MathWroQOL", addon)
local tracker = assert(addon.feature, "Combat Tracker did not register")

local function makeSection(name)
    local section = { name = name, buttons = {} }
    function section:GetIcons()
        local visible = {}
        for _, button in ipairs(self.buttons) do if button:IsShown() then visible[#visible + 1] = button end end
        return visible
    end
    function section:RebuildIcons()
        local db = addon.db.combatTracker
        local enabled = db.enabled and db.frames[name].enabled and (not self.managedBy or db.frames[self.managedBy].enabled)
        if enabled and #self.buttons < (self.poolSize or 1) then
            while #self.buttons < (self.poolSize or 1) do
                local button = tracker.CreateButton(self.name)
                self.buttons[#self.buttons + 1] = button
            end
        end
        for _, button in ipairs(self.buttons) do
            button:SetShown(enabled)
            if button.countText then
                button._stackCount = self.stackCount
                button.countText:SetShown(enabled and self.stackCount ~= nil and db.frames[name].stackCountEnabled ~= false)
            end
        end
        tracker:ApplySectionFont(self.name)
        tracker:ApplyCooldownFont(self.name)
        tracker:LayoutSection(tracker:GetHostKey(self.name))
    end
    function section:Initialize() end
    tracker:RegisterSection(section)
    return section
end

local racials = makeSection("racials")
local trinkets = makeSection("trinkets")
local consumables = makeSection("consumables")
local foodWater = makeSection("foodWater")
foodWater.managedBy = "consumables"
consumables.stackCount, foodWater.stackCount = 8, 1
foodWater.displayName = "Food & Water"
local rebuildFood = foodWater.RebuildIcons
local rebuildConsumables = consumables.RebuildIcons
local consumableScans = 0
function consumables:RebuildIcons()
    consumableScans = consumableScans + 1
    rebuildFood(foodWater)
    rebuildConsumables(self)
end
function foodWater:RebuildIcons() consumables:RebuildIcons() end
do
    local saved = addon.db.combatTracker.frames
    saved.trinkets.mergeInto = nil
    saved.racials.mergeInto = "consumables"
    tracker:Initialize()
    local x, y = tracker.frames.consumables:GetCenter()
    assert(x == UIParent:GetWidth() / 2 + 220 and y == UIParent:GetHeight() / 2 + 200,
        "cold reload after a position reset must center the full merged group, not just its first contributor")
    saved.trinkets.mergeInto = "racials"
    saved.racials.mergeInto = nil
    tracker:ResetPositions()
    tracker:ApplyMergeLayout()
end
assert(consumableScans == 1, "initialization and managed food/water must share one consumable scan")
EditModeManagerFrame.scripts.OnShow(EditModeManagerFrame)
assert(editMode:IsInEditMode(), "the bundled library must enter Edit Mode before CT selections can be clicked")


local function clickAnchor(frame)
    local selection = assert(editMode.frameSelections[frame], "section must have a LibEditMode selection")
    assert(selection.scripts.OnMouseDown, "selection must retain bundled click routing")
    selection.scripts.OnMouseDown(selection)
    local dialog = assert(editMode.internal.dialog, "bundled LibEditMode must create its floating dialog")
    assert(dialog:IsShown() and dialog.selection == selection, "clicking CT selection must open its floating dialog")
    assert(#dialog.Settings.widgets > 0, "clicking CT selection must produce visible native setting rows")
end

local function visibleWidget(name)
    for _, widget in ipairs(editMode.internal.dialog.Settings.widgets) do
        if widget:IsShown() and widget.setting.name == name then return widget end
    end
end

local function widget(name)
    return assert(visibleWidget(name), "missing visible native setting: " .. name)
end

local function menu(name)
    local dropdown = widget(name).Dropdown
    local choices, labels, selected = {}, {}
    dropdown.menuGenerator(dropdown, {
        CreateRadio = function(_, label, checked, select, data)
            labels[#labels + 1] = label
            choices[label] = function() select(data) end
            if checked(data) then selected = label end
        end,
    })
    return choices, table.concat(labels, ", "), selected
end

local function choose(name, label)
    local choices = menu(name)
    assert(choices[label], "missing " .. name .. " option: " .. label)()
end

local function checkGrowth(expected, selected)
    local _, labels, checked = menu("Growth direction")
    assert(labels == expected and checked == selected, "unexpected directions: " .. labels .. "; selected " .. tostring(checked))
end

local db = addon.db.combatTracker
local saved = db.frames
local dialog = editMode.internal.dialog
clickAnchor(tracker.frames.racials)
assert(dialog.Title.text == "MathWroQOL - Racials" and not visibleWidget("Show stack count")
    and not racials.buttons[1].countText and not trinkets.buttons[1].countText,
    "non-stacking sections must not expose or allocate stack labels")
choose("Text section", "Trinkets")
assert(not visibleWidget("Show stack count") and not visibleWidget("Stack count font") and not visibleWidget("Stack count size"),
    "trinkets must not offer stack settings inside a merged display")
assert(not widget("Cooldown font").Dropdown.enabled and not widget("Cooldown size").Slider.enabled,
    "hidden cooldown text must disable both font controls on selection")
widget("Cooldown size"):OnSliderValueChanged(24)
widget("Cooldown font").setting.set("Modern", "Fonts\\skurri.TTF")
assert(saved.trinkets.cdCountFontSize == 17 and saved.trinkets.cdCountFont == "Fonts\\ARIALN.TTF",
    "disabled text controls must reject writes")
widget("Show cooldown text"):OnCheckButtonClick()
assert(widget("Cooldown font").Dropdown.enabled and widget("Cooldown size").Slider.enabled,
    "showing cooldown text must immediately enable both controls")
widget("Cooldown size"):OnSliderValueChanged(23)
choose("Cooldown font", "Skurri")
assert(saved.trinkets.cdCountFontSize == 23 and saved.trinkets.cdCountEnabled
    and trinkets.buttons[1].cooldown.cooldownText.fontPath == "Fonts\\skurri.TTF"
    and trinkets.buttons[1].cooldown.cooldownText.fontSize == 23
    and not trinkets.buttons[1].cooldown.hideCountdownNumbers,
    "merged cooldown preferences must update the contributor's existing icon")
clickAnchor(tracker.frames.racials)
assert(widget("Text section").setting.get() == "trinkets", "reopening a host must retain its selected text section")
dialog.Settings.ResetButton.onClick()
assert(saved.trinkets.cdCountEnabled and saved.trinkets.cdCountFontSize == 14
    and saved.trinkets.cdCountFont == "Fonts\\FRIZQT__.TTF" and not saved.trinkets.stackCountEnabled
    and saved.trinkets.stackCountFontSize == 15 and saved.trinkets.stackCountFont == "Fonts\\skurri.TTF",
    "reset must target selected trinket cooldowns without rewriting obsolete stack preferences")

-- Add a count-bearing contributor while the host dialog is open.
local scans = consumableScans
saved.consumables.mergeInto = "racials"
tracker:ApplyMergeLayout()
choose("Text section", "Consumables")
assert(widget("Stack count size").Slider.value == 19 and widget("Cooldown size").Slider.value == 21,
    "switching contributors must refresh the visible values")
widget("Show stack count"):OnCheckButtonClick()
assert(not consumables.buttons[1].countText:IsShown() and not widget("Stack count size").Slider.enabled
    and not widget("Stack count font").Dropdown.enabled, "hiding stack text must gate both font controls")
widget("Stack count size"):OnSliderValueChanged(22)
widget("Stack count font").setting.set("Modern", "Fonts\\skurri.TTF")
assert(saved.consumables.stackCountFontSize == 19 and saved.consumables.stackCountFont == "Fonts\\FRIZQT__.TTF",
    "hidden stack font controls must reject edits")
widget("Show stack count"):OnCheckButtonClick()
assert(consumables.buttons[1].countText:IsShown() and consumables.buttons[1].countText.text == "8",
    "showing stacks must restore cached counts")
widget("Stack count size"):OnSliderValueChanged(22)
choose("Stack count font", "Morpheus")
assert(consumables.buttons[1].countText.fontPath == "Fonts\\MORPHEUS.TTF"
    and consumables.buttons[1].countText.fontSize == 22,
    "stack appearance must update the selected contributor's live icon")
choose("Text section", "Racials")
assert(not visibleWidget("Show stack count") and not visibleWidget("Stack count size")
    and not visibleWidget("Stack count font") and widget("Cooldown size").Slider.value == 13,
    "switching back to the host must remove the previous contributor's stack controls")
choose("Text section", "Consumables")

checkGrowth("Left, Center, Right", "Right")
assert(not visibleWidget("Icons per row"), "horizontal layout must hide columns")
choose("Growth direction", "Left")
assert(trinkets.buttons[1].x < 0 and trinkets.buttons[1].y == 0, "left growth must reverse icon order")
choose("Layout", "Vertical")
checkGrowth("Up, Center, Down", "Down")
assert(not visibleWidget("Icons per row") and trinkets.buttons[1].x == 0 and trinkets.buttons[1].y < 0,
    "vertical layout must use the previous direction's effective top-to-bottom order")
choose("Growth direction", "Up")
assert(trinkets.buttons[1].y > 0, "upward growth must immediately reverse the vertical order")
choose("Layout", "Grid")
checkGrowth("Right, Left, Up, Down, Center", "Up")
local _, columns = menu("Icons per row")
assert(columns == "2, 3, 4, 5" and consumables.buttons[1].x == 0 and consumables.buttons[1].y > 0,
    "grid must wrap the third icon into a second row")
choose("Icons per row", "3")
widget("Icon width"):OnSliderValueChanged(46)
assert(saved.racials.gridCols == 3 and saved.racials.layout == "grid" and saved.racials.growDirection == "growUp"
    and consumables.buttons[1].x == 96 and consumables.buttons[1].y == 0 and consumables.buttons[1].width == 46
    and saved.consumables.iconWidth == 51 and saved.consumables.layout == "horizontal" and saved.consumables.gridCols == 2,
    "merged geometry edits must move all icons immediately and belong only to the host")
choose("Growth direction", "Center")
local host = tracker.frames.racials
host:SetPoint("CENTER", UIParent, "CENTER", -80, 31)
editMode.frameCallbacks[host](host, "Modern", "CENTER", -80, 31)
widget("Show stack count"):OnCheckButtonClick()
dialog.Settings.ResetButton.onClick()
assert(saved.racials.iconWidth == 36 and saved.racials.iconHeight == 36 and saved.racials.layout == "horizontal"
    and saved.racials.gridCols == 2 and saved.racials.growDirection == "growRight"
    and not visibleWidget("Icons per row") and host:GetCenter() ~= 960 - 220,
    "Reset Settings must restore host geometry without resetting position")
assert(widget("Text section").setting.get() == "consumables" and saved.consumables.stackCountEnabled
    and saved.consumables.stackCountFontSize == 12 and saved.consumables.stackCountFont == "Fonts\\FRIZQT__.TTF"
    and saved.consumables.cdCountFontSize == 14 and saved.racials.cdCountFontSize == 13
    and saved.racials.cdCountFont == "Fonts\\MORPHEUS.TTF",
    "Reset Settings must reset only the selected contributor's text, even when initially hidden")
assert(consumableScans == scans, "editing and resetting a merged display must not rescan inventory")
saved.consumables.mergeInto = nil
tracker:ApplyMergeLayout()
assert(widget("Text section").setting.get() == "racials" and not visibleWidget("Show stack count"),
    "unmerging the selected contributor must restore host controls in the open dialog")

saved.consumables.growDirection = "centerV"
clickAnchor(tracker.frames.consumables)
checkGrowth("Left, Center, Right", "Center")
assert(saved.consumables.growDirection == "centerV", "opening the dialog must not rewrite a legacy selection")
choose("Layout", "Grid")
checkGrowth("Right, Left, Up, Down, Center", "Center")
choose("Growth direction", "Down")
choose("Layout", "Horizontal")
checkGrowth("Left, Center, Right", "Right")
widget("Icon width"):OnSliderValueChanged(64)
widget("Icon height"):OnSliderValueChanged(29)
assert(saved.consumables.iconWidth == 64 and saved.consumables.iconHeight == 29
    and consumables.buttons[1].width == 64 and consumables.buttons[1].height == 29,
    "native icon controls must immediately resize live icons")

clickAnchor(tracker.frames.foodWater)
assert(dialog.Title.text == "MathWroQOL - Food & Water", "managed displays must use their own selection label")
local foodWidth = widget("Icon width").setting
widget("Icon width"):OnSliderValueChanged(47)
widget("Stack count size"):OnSliderValueChanged(18)
choose("Stack count font", "Morpheus")
widget("Cooldown size"):OnSliderValueChanged(20)
widget("Show stack count"):OnCheckButtonClick()
widget("Show stack count"):OnCheckButtonClick()
choose("Layout", "Vertical")
choose("Growth direction", "Center")
assert(foodWater.buttons[1].width == 47 and foodWater.buttons[1].countText.fontSize == 18
    and foodWater.buttons[1].countText.fontPath == "Fonts\\MORPHEUS.TTF"
    and foodWater.buttons[1].countText:IsShown() and foodWater.buttons[1].countText.text == "1"
    and foodWater.buttons[1].cooldown.cooldownText.fontSize == 20
    and saved.foodWater.layout == "vertical" and saved.consumables.layout == "horizontal"
    and consumables.buttons[1].width == 64 and consumableScans == scans,
    "food/water appearance and single counts must update independently without rescanning")
local foodFrame = tracker.frames.foodWater
foodFrame:ClearAllPoints()
foodFrame:SetPoint("CENTER", UIParent, "CENTER", 310, 110)
editMode.frameCallbacks[foodFrame](foodFrame, "Modern", "CENTER", 310, 110)
assert(addon.db.combatTracker.frames.foodWater.x ~= 220
    and addon.db.combatTracker.frames.consumables.iconWidth == 64,
    "food/water movement must save independently")
inCombat = true
foodWidth.set("Modern", 25)
widget("Layout").setting.set("Modern", "horizontal")
widget("Growth direction").setting.set("Modern", "growUp")
dialog.Buttons.ResetPositionButton.onClick()
inCombat = false
assert(saved.foodWater.iconWidth == 47 and saved.foodWater.layout == "vertical"
    and saved.foodWater.point == "CENTER" and saved.foodWater.x == 310,
    "food/water geometry and position must remain combat gated")
dialog.Buttons.ResetPositionButton.onClick()
local foodX, foodY = foodFrame:GetCenter()
assert(foodX == 1180 and foodY == 680 and saved.foodWater.iconWidth == 47 and saved.foodWater.layout == "vertical",
    "Reset Position must restore the food/water anchor without changing appearance")
addon.db.combatTracker.frames.foodWater.enabled = false
foodWidth.set("Modern", 25)
tracker:Apply()
assert(addon.db.combatTracker.frames.foodWater.iconWidth == 47 and not foodFrame:IsShown()
    and not foodWater.buttons[1]:IsShown(), "food/water own enable gate must hide its display and block edits")
addon.db.combatTracker.frames.foodWater.enabled = true
addon.db.combatTracker.frames.foodWater.mergeInto = "consumables"
addon.db.combatTracker.frames.racials.mergeInto = "foodWater"
assert(tracker:GetHostKey("foodWater") == "foodWater" and tracker:GetHostKey("racials") == "racials",
    "managed food/water must neither merge nor become an ordinary merge target")
addon.db.combatTracker.frames.foodWater.mergeInto = nil
addon.db.combatTracker.frames.racials.mergeInto = nil
addon.db.combatTracker.frames.consumables.enabled = false
foodWidth.set("Modern", 30)
assert(foodWidth.disabled() and addon.db.combatTracker.frames.foodWater.iconWidth == 47,
    "food/water native settings must honor their parent section gate")
tracker:Apply()
assert(not foodFrame:IsShown() and not foodWater.buttons[1]:IsShown(),
    "parent disable must hide the independent anchor and UIParent-owned food/water icons")
addon.db.combatTracker.frames.consumables.enabled = true
tracker:Apply()
clickAnchor(tracker.frames.consumables)

-- Empty anchors retain their configured footprint, so users can select and size them.
for _, button in ipairs(consumables.buttons) do button:Hide() end
tracker:LayoutSection("consumables")
assert(tracker.frames.consumables.width == 64 and tracker.frames.consumables.height == 29,
    "empty Combat Tracker anchors must use their configured icon size")

local savedWidth = addon.db.combatTracker.frames.consumables.iconWidth
inCombat = true
widget("Icon width"):OnSliderValueChanged(20)
assert(addon.db.combatTracker.frames.consumables.iconWidth == savedWidth,
    "combat must not mutate native Combat Tracker settings")
inCombat = false
addon.db.combatTracker.frames.consumables.enabled = false
widget("Icon width"):OnSliderValueChanged(20)
assert(addon.db.combatTracker.frames.consumables.iconWidth == savedWidth,
    "disabled sections must not mutate native Combat Tracker settings")
addon.db.combatTracker.frames.consumables.enabled = true
addon.db.combatTracker.enabled = false
widget("Icon width"):OnSliderValueChanged(20)
assert(addon.db.combatTracker.frames.consumables.iconWidth == savedWidth,
    "disabled Combat Tracker must not mutate native Combat Tracker settings")
tracker:Apply()
assert(not tracker.frames.consumables:IsShown(), "disabling Combat Tracker must hide its anchor")
assert(not foodWater.buttons[1]:IsShown() and not racials.buttons[1]:IsShown(),
    "master disable must hide actual UIParent-owned display icons")

EditModeManagerFrame.scripts.OnHide(EditModeManagerFrame)
assert(not editMode.internal.dialog:IsShown(), "leaving Edit Mode must clean up the floating dialog")
inCombat = true
local selection = editMode.frameSelections[tracker.frames.racials]
selection.scripts.OnMouseDown(selection)
assert(not editMode.internal.dialog:IsShown(), "combat must not reopen a cleaned-up Edit Mode dialog")
inCombat = false

-- Exercise the settings actions against these live anchors rather than just saved coordinates.
local reset
addon.SettingsUI = setmetatable({
    Page = function() return {} end,
    Button = function(_, _, label, action) if label == "Reset Positions" then reset = action end end,
}, { __index = function() return function() end end })
assert(loadfile("Config/CombatTracker.lua"))("MathWroQOL", addon)
addon.SettingsUI.BuildCombatTracker({})
local positions = {
    racials = { -220, 200 }, trinkets = { 0, 200 },
    consumables = { 220, 200 }, foodWater = { 220, 140 },
}
local failures = {}
local function expect(condition, message)
    if not condition then failures[#failures + 1] = message end
end
local function defaultPosition(key)
    local frame = tracker.frames[key]
    local x, y = frame:GetCenter()
    return x == 960 + positions[key][1] and y == 540 + positions[key][2]
end
db.enabled = true
db.frames.foodWater.enabled = false
tracker:Apply()
for key, frame in pairs(tracker.frames) do
    frame:SetPoint("CENTER", UIParent, "CENTER", 363, -201)
    local saved = db.frames[key]
    saved.point, saved.x, saved.y = "CENTER", 363, -201
end
scans = consumableScans
reset()
expect(consumableScans == scans, "Reset Positions must not rescan inventory")
for key, position in pairs(positions) do
    local saved = db.frames[key]
    expect(defaultPosition(key), "Reset Positions must move the live " .. key .. " anchor")
    expect(saved.point == "CENTER" and saved.x == position[1] and saved.y == position[2],
        "Reset Positions must persist " .. key .. " defaults instead of its old live point")
end
db.frames.trinkets.mergeInto = nil
db.frames.foodWater.enabled = true
tracker:Apply()
expect(defaultPosition("trinkets") and defaultPosition("foodWater"),
    "unmerge and re-enable must not restore pre-reset anchor coordinates")
db.frames.consumables.growDirection = "centerH"
db.frames.consumables.iconWidth = 37
consumables.poolSize = 2
tracker:Apply()
scans = consumableScans
EditModeManagerFrame.scripts.OnShow(EditModeManagerFrame)
clickAnchor(tracker.frames.consumables)
choose("Layout", "Vertical")
checkGrowth("Up, Center, Down", "Center")
EditModeManagerFrame.scripts.OnHide(EditModeManagerFrame)
expect(consumableScans == scans and consumables.buttons[2].relativePoint == "TOPLEFT"
        and consumables.buttons[2].x == 0 and consumables.buttons[2].y < 0,
    "changing layout must move live icons without a bag scan")

local framesDB = db.frames
framesDB.trinkets.mergeInto = "racials"
framesDB.racials.mergeInto = "consumables"
tracker:Apply()
expect(tracker.frames.trinkets:IsShown() and trinkets.buttons[1].relativeTo == tracker.frames.trinkets
        and not tracker.frames.racials:IsShown() and racials.buttons[1].relativeTo == tracker.frames.consumables,
    "saved chain must fall back standalone at the source, without icons anchored to a merged target")
framesDB.consumables.mergeInto = "trinkets"
tracker:Apply()
expect(tracker.frames.trinkets:IsShown() and tracker.frames.racials:IsShown() and tracker.frames.consumables:IsShown(),
    "saved merge cycle must keep all three anchors selectable")
framesDB.racials.mergeInto, framesDB.consumables.mergeInto = nil, nil
framesDB.racials.enabled = false
tracker:Apply()
expect(tracker.frames.trinkets:IsShown() and trinkets.buttons[1].relativeTo == tracker.frames.trinkets,
    "turning a merge target off must return its contributors to visible standalone anchors")
framesDB.racials.enabled = true
tracker:Apply()
expect(not tracker.frames.trinkets:IsShown() and trinkets.buttons[1].relativeTo == tracker.frames.racials,
    "re-enabling a valid host must resume the saved merge")

local groups = {}
libraries.Masque = {
    Group = function(_, _, name)
        if groups[name] then return groups[name] end
        local group = { registered = {}, adds = 0, removes = 0, skins = 0 }
        function group:AddButton(button)
            expect(not self.registered[button], "Masque attempted to register the same pool button twice")
            self.registered[button] = true
            self.adds = self.adds + 1
        end
        function group:RemoveButton(button)
            expect(self.registered[button], "Masque attempted to remove a button it did not own")
            self.registered[button] = nil
            self.removes = self.removes + 1
        end
        function group:ReSkin(button)
            expect(self.registered[button], "layout sent Masque an unregistered button")
            self.skins = self.skins + 1
        end
        function group:RegisterCallback(callback)
            expect(not self.callback, "re-enabling Masque must reuse its registered callback")
            self.callback = callback
        end
        groups[name] = group
        return group
    end,
}
db.masque.enabled = true
tracker:Apply()
local masqueConsumables = groups["CT Consumables"]
expect(masqueConsumables.adds == 2, "first Masque enable must register the existing pool")
consumables.poolSize = 3
consumables:RebuildIcons()
expect(masqueConsumables.adds == 3, "pool growth must register only the newly created button")
local skins = masqueConsumables.skins
tracker:LayoutSection("consumables")
expect(masqueConsumables.skins == skins + 3, "layout must reskin each button in its lexical group")
masqueConsumables.callback()
db.masque.enabled = false
tracker:Apply()
expect(masqueConsumables.removes == 3 and not next(masqueConsumables.registered),
    "disabling Masque must remove the full pool")
scans = consumableScans
local queued = #timers
masqueConsumables.callback()
expect(#timers == queued, "Masque callback must be inert while disabled")
for _, callback in ipairs(timers) do callback() end
expect(consumableScans == scans, "already queued skin changes must not scan after disable")
db.masque.enabled = true
tracker:Apply()
expect(masqueConsumables.adds == 6 and masqueConsumables.registered[consumables.buttons[3]],
    "re-enabling Masque must register the pool again")
db.enabled = false
tracker:Apply()
expect(masqueConsumables.removes == 6 and not next(masqueConsumables.registered),
    "master disable must remove all Masque registrations")
assert(#failures == 0, table.concat(failures, "\n"))
print("Combat Tracker Edit Mode smoke: native controls, reset, topology, geometry, and Masque PASS")
