local _, addon = ...

local AuctionTotalIncoming = { name = "auctionTotalIncoming" }
addon:RegisterFeature(AuctionTotalIncoming)

local eventFrame, refreshFrame, totals, incomingRow, forSaleRow, loading
local pendingItems

local function createMoneyRow(y, sold)
    local row = CreateFrame("Frame", nil, totals, "AuctionHouseTableMoneyDisplayTemplate")
    row:SetPoint("RIGHT", totals, "RIGHT", 0, y)
    row.MoneyDisplay:ClearAllPoints()
    row.MoneyDisplay:SetPoint("RIGHT")
    row.MoneyDisplay:SetFontAndIconDisabled(sold)
    return row
end

local function createTotals()
    totals = CreateFrame("Frame", nil, refreshFrame)
    totals:SetHeight(32)
    totals:SetPoint("RIGHT", refreshFrame.RefreshButton, "LEFT", -8, 0)
    incomingRow = createMoneyRow(8, true)
    forSaleRow = createMoneyRow(-8, false)

    local incomingLabel = totals:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    incomingLabel:SetPoint("RIGHT", totals, "LEFT", -8, 8)
    incomingLabel:SetText("Total Incoming:")
    local forSaleLabel = totals:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    forSaleLabel:SetPoint("LEFT", incomingLabel, "LEFT", 0, -16)
    forSaleLabel:SetText("Total For Sale:")
    loading = totals:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    loading:SetPoint("RIGHT", totals, "RIGHT", 0, -8)
    loading:SetText("Loading...")
end

local function setAmount(row, amount)
    local money = row.MoneyDisplay
    money:SetAmount(amount)
    money:UpdateWidth()
    local width = money:GetWidth()
    row:SetWidth(width)
    return width
end

local function updateTotal()
    if pendingItems then
        pendingItems = nil
        eventFrame:UnregisterEvent("ITEM_KEY_ITEM_INFO_RECEIVED")
    end
    if not addon.db.auctionTotalIncoming.enabled or not refreshFrame:IsVisible() then return end
    if not C_AuctionHouse.HasFullOwnedAuctionResults() then
        if totals then totals:Hide() end
        return
    end

    local incoming, forSale = 0, 0
    local status = Enum.AuctionStatus
    for _, auction in ipairs(C_AuctionHouse.GetOwnedAuctions()) do
        local amount = auction.buyoutAmount
        if amount and auction.status == status.Sold then
            -- Sold amounts already cover the whole sale.
            incoming = incoming + amount
        elseif amount and auction.status == status.Active then
            if auction.quantity > 1 then
                local itemInfo = C_AuctionHouse.GetItemKeyInfo(auction.itemKey)
                if not itemInfo then
                    pendingItems = pendingItems or {}
                    pendingItems[auction.itemKey.itemID] = true
                elseif itemInfo.isCommodity then
                    amount = amount * auction.quantity
                end
            end
            forSale = forSale + amount
        end
    end

    if not totals then createTotals() end
    local incomingWidth = setAmount(incomingRow, incoming)
    local waiting = pendingItems ~= nil
    if waiting then eventFrame:RegisterEvent("ITEM_KEY_ITEM_INFO_RECEIVED") end
    loading:SetShown(waiting)
    forSaleRow:SetShown(not waiting)
    local forSaleWidth = waiting and loading:GetStringWidth() or setAmount(forSaleRow, forSale)
    totals:SetWidth(math.max(incomingWidth, forSaleWidth))
    totals:Show()
end

function AuctionTotalIncoming:Apply()
    if not addon.db.auctionTotalIncoming.enabled then
        if eventFrame then eventFrame:UnregisterAllEvents() end
        pendingItems = nil
        if totals then totals:Hide() end
        return
    end

    if not eventFrame then
        eventFrame = CreateFrame("Frame")
        eventFrame:SetScript("OnEvent", function(_, event, arg1)
            if event == "OWNED_AUCTIONS_UPDATED"
                or (event == "ITEM_KEY_ITEM_INFO_RECEIVED" and pendingItems[arg1]) then
                updateTotal()
            elseif event == "ADDON_LOADED" and arg1 == "Blizzard_AuctionHouseUI" then
                self:Apply()
            end
        end)
    end

    if not refreshFrame then
        if not AuctionHouseFrame then
            eventFrame:RegisterEvent("ADDON_LOADED")
            return
        end
        local list = AuctionHouseFrame.AuctionsFrame.AllAuctionsList
        refreshFrame = list.RefreshFrame
        list:HookScript("OnShow", updateTotal)
        eventFrame:UnregisterEvent("ADDON_LOADED")
    end
    eventFrame:RegisterEvent("OWNED_AUCTIONS_UPDATED")
    updateTotal()
end

AuctionTotalIncoming.Initialize = AuctionTotalIncoming.Apply
