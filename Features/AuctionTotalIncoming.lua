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

    local total = 0
    for _, auction in ipairs(C_AuctionHouse.GetOwnedAuctions()) do
        if auction.status == Enum.AuctionStatus.Sold then
            -- Blizzard displays buyoutAmount as the incoming amount for each sold row.
            total = total + (auction.buyoutAmount or 0)
        end
    end

    if not totalText then
        totalText = refreshFrame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        totalText:SetPoint("RIGHT", refreshFrame.RefreshButton, "LEFT", -8, 0)
    end
    totalText:SetText("Total Incoming: " .. C_CurrencyInfo.GetCoinTextureString(total))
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
