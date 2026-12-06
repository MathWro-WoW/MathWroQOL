local H = dofile("tests/SettingsHarness.lua")

for _, interface in ipairs({ 120100, 16001 }) do
    local addon = H.load(interface)
    AuctionHouseFrame = nil
    assert(loadfile("Features/AuctionTotalIncoming.lua"))("MathWroQOL", addon)

    local fullResults, auctions, reads = false, {}, 0
    Enum = { AuctionStatus = { Active = 0, Sold = 1 } }
    C_AuctionHouse = {
        HasFullOwnedAuctionResults = function() return fullResults end,
        GetOwnedAuctions = function() reads = reads + 1; return auctions end,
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
    local function listing(id, status, amount, quantity, bid)
        return {
            auctionID = id, status = status, buyoutAmount = amount, quantity = quantity, bidAmount = bid,
            itemKey = { itemID = 16206, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            timeLeftSeconds = 3420,
        }
    end

    list:Hide()
    H.fire("ADDON_LOADED", "Blizzard_AuctionHouseUI")
    showList()
    auctions = {
        listing(1, Enum.AuctionStatus.Sold, 84100, 2),
        listing(2, Enum.AuctionStatus.Sold, 560, 5),
        listing(3, Enum.AuctionStatus.Active, 79900, 4, 77000),
        listing(4, Enum.AuctionStatus.Sold, nil, 1, 900),
        listing(5, Enum.AuctionStatus.Active, 3010, 7),
        listing(6, Enum.AuctionStatus.Active, nil, 1, 2000),
    }
    H.fire("OWNED_AUCTIONS_UPDATED")
    assert(not hasVisibleTotals() and reads == 0, "partial results must not be presented as the total")

    fullResults = true
    H.fire("OWNED_AUCTIONS_UPDATED")
    assert(showsTotals(84660, 82910),
        "sold proceeds and active buyouts must be separate, aligned columns without bid prices or stack multiplication")
    assert(columns[1].justify == "LEFT" and columns[2].justify == "LEFT",
        "labels and amounts must each start at the same horizontal position across both rows")
    assert((columns[1].spacing or 0) > 0 and columns[1].spacing == columns[2].spacing,
        "both columns must use the same gap between the rows")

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
