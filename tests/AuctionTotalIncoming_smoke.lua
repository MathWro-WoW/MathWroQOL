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
    local label
    function refresh:CreateFontString()
        label = CreateFrame("FontString", nil, self)
        function label:SetPoint() end
        function label:SetJustifyH() end
        function label:SetSpacing() end
        return label
    end
    local function visibleText()
        return label and label:IsVisible() and label:GetText()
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
    assert(not visibleText() and reads == 0, "partial results must not be presented as the total")

    fullResults = true
    H.fire("OWNED_AUCTIONS_UPDATED")
    assert(visibleText() == "Total Incoming: 84660 copper\nTotal For Sale: 82910 copper",
        "sold proceeds and active buyouts must be separate, without counting bids or multiplying by quantity")

    auctions[3].status = Enum.AuctionStatus.Sold
    auctions[3].buyoutAmount = 76000
    H.fire("OWNED_AUCTIONS_UPDATED")
    assert(visibleText() == "Total Incoming: 160660 copper\nTotal For Sale: 3010 copper",
        "a newly sold auction must move out of the active total and use its payout in the incoming total")

    fullResults = false
    H.fire("OWNED_AUCTIONS_UPDATED")
    assert(not visibleText(), "an incomplete refresh must hide the previous total")
    fullResults = true

    list:Hide() -- Bids or an item-specific view.
    local previousReads = reads
    auctions = { auctions[2] }
    H.fire("OWNED_AUCTIONS_UPDATED")
    assert(not visibleText() and reads == previousReads, "other views must not display or scan the total")
    showList()
    assert(visibleText() == "Total Incoming: 560 copper\nTotal For Sale: 0 copper",
        "returning to All Auctions must show zero for sale when only sold listings remain")

    auctions = {}
    H.fire("OWNED_AUCTIONS_UPDATED")
    assert(visibleText() == "Total Incoming: 0 copper\nTotal For Sale: 0 copper", "empty results must clear both totals")
    house:Hide()
    assert(not visibleText(), "closing the Auction House must hide the total")
    house:Show()

    H.set("auctionTotalIncoming_enabled", false)
    previousReads = reads
    H.fire("OWNED_AUCTIONS_UPDATED")
    showList()
    assert(not visibleText() and reads == previousReads, "disabling must hide the label and stop reads")
    H.set("auctionTotalIncoming_enabled", true)
    assert(visibleText() == "Total Incoming: 0 copper\nTotal For Sale: 0 copper",
        "re-enabling with the auction UI already open must restore both totals")
end

print("Auction totals smoke PASS: both clients, active buyouts, sold proceeds, sale transitions, and display lifecycle")
