local _, addon = ...

local AuctionTotalIncoming = { name = "auctionTotalIncoming" }
addon:RegisterFeature(AuctionTotalIncoming)

local eventFrame, refreshFrame, totalLabels, totalAmounts
local pendingItems

local function createColumn()
    local text = refreshFrame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:SetJustifyH("LEFT")
    text:SetSpacing(3)
    return text
end

local function setTotalsShown(shown)
    if not totalLabels then return end
    totalLabels:SetShown(shown)
    totalAmounts:SetShown(shown)
end

local function updateTotal()
    if pendingItems then
        pendingItems = nil
        eventFrame:UnregisterEvent("ITEM_KEY_ITEM_INFO_RECEIVED")
    end
    if not addon.db.auctionTotalIncoming.enabled or not refreshFrame:IsVisible() then return end
    if not C_AuctionHouse.HasFullOwnedAuctionResults() then
        setTotalsShown(false)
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

    if not totalLabels then
        totalLabels = createColumn()
        totalAmounts = createColumn()
        totalAmounts:SetPoint("RIGHT", refreshFrame.RefreshButton, "LEFT", -8, 0)
        totalLabels:SetPoint("TOPRIGHT", totalAmounts, "TOPLEFT", -8, 0)
        totalLabels:SetText("Total Incoming:\nTotal For Sale:")
    end
    if pendingItems then eventFrame:RegisterEvent("ITEM_KEY_ITEM_INFO_RECEIVED") end
    totalAmounts:SetText(C_CurrencyInfo.GetCoinTextureString(incoming)
        .. "\n" .. (pendingItems and "Loading..." or C_CurrencyInfo.GetCoinTextureString(forSale)))
    setTotalsShown(true)
end

function AuctionTotalIncoming:Apply()
    if not addon.db.auctionTotalIncoming.enabled then
        if eventFrame then eventFrame:UnregisterAllEvents() end
        pendingItems = nil
        setTotalsShown(false)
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
