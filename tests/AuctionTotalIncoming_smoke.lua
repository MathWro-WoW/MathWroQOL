local H = dofile("tests/SettingsHarness.lua")

for _, interface in ipairs({ 120100, 16001 }) do
    local addon = H.load(interface)
    AuctionHouseFrame = nil
    assert(loadfile("Features/AuctionTotalIncoming.lua"))("MathWroQOL", addon)

    local fullResults, auctions, reads = false, {}, 0
    local itemInfo = { [785] = { isCommodity = true }, [16206] = { isCommodity = false } }
    Enum = { AuctionStatus = { Active = 0, Sold = 1 } }
    C_AuctionHouse = {
        HasFullOwnedAuctionResults = function() return fullResults end,
        GetOwnedAuctions = function() reads = reads + 1; return auctions end,
        GetItemKeyInfo = function(key) return itemInfo[key.itemID] end,
    }
    C_CurrencyInfo = { GetCoinTextureString = function(copper) return tostring(copper) .. " copper" end }

    local Frame = getmetatable(CreateFrame("Frame"))
    function Frame:UnregisterAllEvents() self.events = {} end
    function Frame:IsVisible() return self:IsShown() and (not self.parent or self.parent:IsVisible()) end

    H.fire("PLAYER_LOGIN")
    local page = addon.SettingsUI.BuildGeneral({})
    H.open(page)

    -- Enable before the native auction UI loads; its own load event supplies the frames.
    H.set("auctionTotalIncoming_enabled", true)
    AuctionHouseFrame = CreateFrame("Frame")
    local house = AuctionHouseFrame
    local panel = CreateFrame("Frame", nil, house)
    local list = CreateFrame("Frame", nil, panel)
    local refresh = CreateFrame("Frame", nil, list)
    house.AuctionsFrame, panel.AllAuctionsList, list.RefreshFrame = panel, list, refresh
    refresh.RefreshButton = CreateFrame("Button", nil, refresh)
    local columns = {}
    function refresh:CreateFontString()
        local column = CreateFrame("FontString", nil, self)
        function column:SetPoint() end
        function column:SetJustifyH(justify) self.justify = justify end
        function column:SetSpacing(spacing) self.spacing = spacing end
        function column:SetShown(shown) self.shown = shown end
        columns[#columns + 1] = column
        return column
    end
    local function hasVisibleTotals()
        for _, column in ipairs(columns) do
            if column:IsVisible() then return true end
        end
        return false
    end
    local function showsTotals(incoming, forSale)
        local labels, amounts = columns[1], columns[2]
        return labels and amounts and labels:IsVisible() and amounts:IsVisible()
            and labels:GetText() == "Total Incoming:\nTotal For Sale:"
            and amounts:GetText() == incoming .. " copper\n" .. forSale .. " copper"
    end
    local function showList()
        list:Show()
        if list.scripts.OnShow then list.scripts.OnShow(list) end
    end
    local function listing(id, status, amount, quantity, bid, itemID)
        return {
            auctionID = id, status = status, buyoutAmount = amount, quantity = quantity, bidAmount = bid,
            itemKey = { itemID = itemID or 16206, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            timeLeftSeconds = 3420,
        }
    end

    list:Hide()
    H.fire("ADDON_LOADED", "Blizzard_AuctionHouseUI")
    showList()
    auctions = {
        listing(1, Enum.AuctionStatus.Sold, 84100, 2, nil, 785),
        listing(2, Enum.AuctionStatus.Sold, 560, 5),
        listing(3, Enum.AuctionStatus.Active, 79900, 4, nil, 785),
        listing(4, Enum.AuctionStatus.Sold, nil, 1, 900),
        listing(5, Enum.AuctionStatus.Active, 3010, 7),
        listing(6, Enum.AuctionStatus.Active, nil, 1, 2000),
    }
    H.fire("OWNED_AUCTIONS_UPDATED")
    assert(not hasVisibleTotals() and reads == 0, "partial results must not be presented as the total")

    fullResults = true
    H.fire("OWNED_AUCTIONS_UPDATED")
    assert(showsTotals(84660, 322610),
        "active commodities must count every unit without multiplying item buyouts or sold payouts")
    assert(columns[1].justify == "LEFT" and columns[2].justify == "LEFT",
        "labels and amounts must each start at the same horizontal position across both rows")
    assert((columns[1].spacing or 0) > 0 and columns[1].spacing == columns[2].spacing,
        "both columns must use the same gap between the rows")

    auctions[3].quantity = 3
    H.fire("OWNED_AUCTIONS_UPDATED")
    assert(showsTotals(84660, 242710),
        "a partial sale must reduce the active total to the remaining commodity quantity")

    auctions[3].status = Enum.AuctionStatus.Sold
    auctions[3].buyoutAmount = 76000
    H.fire("OWNED_AUCTIONS_UPDATED")
    assert(showsTotals(160660, 3010),
        "a newly sold auction must move out of the active total and use its payout in the incoming total")

    fullResults = false
    H.fire("OWNED_AUCTIONS_UPDATED")
    assert(not hasVisibleTotals(), "an incomplete refresh must hide both columns")
    fullResults = true

    list:Hide() -- Bids or an item-specific view.
    local previousReads = reads
    auctions = { auctions[2] }
    H.fire("OWNED_AUCTIONS_UPDATED")
    assert(not hasVisibleTotals() and reads == previousReads, "other views must not display or scan the total")
    showList()
    assert(showsTotals(560, 0),
        "returning to All Auctions must show zero for sale when only sold listings remain")

    auctions = { listing(7, Enum.AuctionStatus.Active, 809998, 1) }
    H.fire("OWNED_AUCTIONS_UPDATED")
    assert(showsTotals(0, 809998),
        "zero incoming proceeds and a multi-denomination active total must stay in their respective rows")

    auctions = { auctions[1], listing(8, Enum.AuctionStatus.Active, 159, 39, nil, 3355) }
    H.fire("OWNED_AUCTIONS_UPDATED")
    assert(columns[2]:GetText() == "0 copper\nLoading...",
        "an uncached stack must not display a partial buyout total")
    previousReads = reads
    H.fire("ITEM_KEY_ITEM_INFO_RECEIVED", 785)
    assert(reads == previousReads, "unrelated item metadata must not rescan auctions")
    itemInfo[3355] = { isCommodity = true }
    H.fire("ITEM_KEY_ITEM_INFO_RECEIVED", 3355)
    assert(showsTotals(0, 816199), "the active total must update when the stack's metadata arrives")

    auctions = {}
    H.fire("OWNED_AUCTIONS_UPDATED")
    assert(showsTotals(0, 0), "empty results must clear both totals")
    house:Hide()
    assert(not hasVisibleTotals(), "closing the Auction House must hide both columns")
    house:Show()

    H.set("auctionTotalIncoming_enabled", false)
    previousReads = reads
    H.fire("OWNED_AUCTIONS_UPDATED")
    showList()
    assert(not hasVisibleTotals() and reads == previousReads, "disabling must hide both columns and stop reads")
    H.set("auctionTotalIncoming_enabled", true)
    assert(showsTotals(0, 0),
        "re-enabling with the auction UI already open must restore both totals")
end

print("Auction totals smoke PASS: both clients, active buyouts, sold proceeds, sale transitions, and display lifecycle")
