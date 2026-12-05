local ADDON, ns = ...
local L = ns.L

ns.TITLE = "Auction House BiS Search"
ns.CALLER = "Auction House BiS Search" -- (names Auctionator's temporary shopping list)

-- Forever Leveling BiS's public API, version 4 or newer (spec lines), else nil.
function ns.FLB()
    local api = _G.ForeverLevelingBiS_API
    if type(api) == "table" and (api.version or 1) >= 4 then return api end
    return nil
end

-- Auctionator's public API, nil without it.
function ns.Auctionator()
    local a = _G.Auctionator
    local api = type(a) == "table" and a.API and a.API.v1
    if type(api) == "table" and type(api.MultiSearch) == "function" then return api end
    return nil
end

function ns.Print(msg)
    print("|cffffd100ABS|r " .. tostring(msg))
end

local CHAR_DEFAULTS = {
    hidden = {},        -- spec line key -> true: its column is switched off
    onlyUpgrades = true,
    later = false,      -- gear for up to 3 levels above the player
    maxPrice = nil,     -- gold
    slot = "all",
    scan = nil,         -- the last scan's offers (Scan.lua)
}

local function Defaults(t, d)
    for k, v in pairs(d) do
        if t[k] == nil then
            if type(v) == "table" then t[k] = {} else t[k] = v end
        end
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("AUCTION_HOUSE_SHOW")
events:RegisterEvent("AUCTION_HOUSE_CLOSED")
events:RegisterEvent("REPLICATE_ITEM_LIST_UPDATE")

events:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then return end
        AuctionHouseBiSSearchDB = AuctionHouseBiSSearchDB or {}
        AuctionHouseBiSSearchChar = AuctionHouseBiSSearchChar or {}
        Defaults(AuctionHouseBiSSearchChar, CHAR_DEFAULTS)
        ns.db = AuctionHouseBiSSearchDB
        ns.char = AuctionHouseBiSSearchChar
        local api = ns.FLB()
        if api and api.OnChanged then
            api.OnChanged(function() if ns.Scan then ns.Scan.GearChanged() end end)
        end
    elseif event == "AUCTION_HOUSE_SHOW" then
        ns.ahOpen = true
        if not ns.FLB() then
            ns.Print(L["Forever Leveling BiS (API 4+) is missing."])
            return
        end
        ns.UI.Create()
    elseif event == "AUCTION_HOUSE_CLOSED" then
        ns.ahOpen = false
        ns.Scan.Cancel()
    elseif event == "REPLICATE_ITEM_LIST_UPDATE" then
        ns.Scan.OnReplicate()
    end
end)

SLASH_AUCTIONHOUSEBISSEARCH1 = "/abs"
SLASH_AUCTIONHOUSEBISSEARCH2 = "/ahbis"
SlashCmdList.AUCTIONHOUSEBISSEARCH = function(msg)
    if msg and msg:lower():match("^%s*icons") and ns.ShowIcons then
        ns.ShowIcons()
        return
    end
    if ns.ahOpen and ns.UI.Select then
        ns.UI.Select()
    else
        ns.Print(L["Open the Auction House to use the BiS tab."])
    end
end
