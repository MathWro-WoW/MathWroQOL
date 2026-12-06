local _, addon = ...

local AuctionTotalIncoming = { name = "auctionTotalIncoming" }
addon:RegisterFeature(AuctionTotalIncoming)

local eventFrame, refreshFrame, totalLabels, totalAmounts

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
    if not addon.db.auctionTotalIncoming.enabled or not refreshFrame:IsVisible() then return end
    if not C_AuctionHouse.HasFullOwnedAuctionResults() then
        setTotalsShown(false)
        return
    end

    local incoming, forSale = 0, 0
    local status = Enum.AuctionStatus
    for _, auction in ipairs(C_AuctionHouse.GetOwnedAuctions()) do
        local amount = auction.buyoutAmount or 0
        if auction.status == status.Sold then
            -- Blizzard displays buyoutAmount as the incoming amount for each sold row.
            incoming = incoming + amount
        elseif auction.status == status.Active then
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
    totalAmounts:SetText(C_CurrencyInfo.GetCoinTextureString(incoming)
        .. "\n" .. C_CurrencyInfo.GetCoinTextureString(forSale))
    setTotalsShown(true)
end

function AuctionTotalIncoming:Apply()
    if not addon.db.auctionTotalIncoming.enabled then
        if eventFrame then eventFrame:UnregisterAllEvents() end
        setTotalsShown(false)
        return
    end

    if not eventFrame then
        eventFrame = CreateFrame("Frame")
        eventFrame:SetScript("OnEvent", function(_, event, name)
            if event == "OWNED_AUCTIONS_UPDATED" then
                updateTotal()
            elseif name == "Blizzard_AuctionHouseUI" then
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
