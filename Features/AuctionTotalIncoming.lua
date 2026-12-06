local _, addon = ...

local AuctionTotalIncoming = { name = "auctionTotalIncoming" }
addon:RegisterFeature(AuctionTotalIncoming)

local eventFrame, refreshFrame, totalText

local function updateTotal()
    if not addon.db.auctionTotalIncoming.enabled or not refreshFrame:IsVisible() then return end
    if not C_AuctionHouse.HasFullOwnedAuctionResults() then
        if totalText then totalText:Hide() end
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

    if not totalText then
        totalText = refreshFrame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        totalText:SetPoint("RIGHT", refreshFrame.RefreshButton, "LEFT", -8, 0)
        totalText:SetJustifyH("RIGHT")
        totalText:SetSpacing(3)
    end
    totalText:SetText("Total Incoming: " .. C_CurrencyInfo.GetCoinTextureString(incoming)
        .. "\nTotal For Sale: " .. C_CurrencyInfo.GetCoinTextureString(forSale))
    totalText:Show()
end

function AuctionTotalIncoming:Apply()
    if not addon.db.auctionTotalIncoming.enabled then
        if eventFrame then eventFrame:UnregisterAllEvents() end
        if totalText then totalText:Hide() end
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
