local _, ns = ...
local W = ns.W

-- /abs icons: candidate game icons for the addon's logo, side by side.
-- (temporary, while the logo is chosen)

local CANDIDATES = {
    "Interface\\Icons\\INV_Misc_Spyglass_01",
    "Interface\\Icons\\INV_Misc_Spyglass_02",
    "Interface\\Icons\\INV_Misc_Spyglass_03",
    "Interface\\Minimap\\Tracking\\Auctioneer",
    "Interface\\Icons\\INV_Misc_Coin_01",
    "Interface\\Icons\\INV_Misc_Coin_02",
    "Interface\\Icons\\INV_Misc_Coin_04",
    "Interface\\Icons\\INV_Misc_Coin_17",
    "Interface\\Icons\\INV_Misc_Bag_10",
    "Interface\\Icons\\INV_Misc_Bag_08",
    "Interface\\Icons\\INV_Hammer_04",
    "Interface\\Icons\\INV_Hammer_16",
    "Interface\\Icons\\INV_Chest_Chain",
    "Interface\\Icons\\INV_Shoulder_02",
    "Interface\\Icons\\INV_Helmet_03",
    "Interface\\Icons\\INV_Misc_Eye_01",
    "Interface\\Icons\\Spell_Holy_MindVision",
    "Interface\\Icons\\Ability_TownWatch",
    "Interface\\Icons\\INV_Misc_Note_01",
    "Interface\\Icons\\INV_Scroll_03",
    "Interface\\Icons\\INV_Misc_Book_09",
    "Interface\\Icons\\INV_Misc_Gear_01",
    "Interface\\Icons\\INV_Misc_Map_01",
    "Interface\\Icons\\INV_Misc_QuestionMark",
}

local frame

function ns.ShowIcons()
    if frame then frame:SetShown(not frame:IsShown()); return end
    local COLS, CELL = 6, 118
    frame = CreateFrame("Frame", "AuctionHouseBiSSearchIcons", UIParent, "BackdropTemplate")
    frame:SetSize(COLS * CELL + 24, math.ceil(#CANDIDATES / COLS) * CELL + 60)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    W.Box(frame, { 0.07, 0.06, 0.05, 0.97 })
    tinsert(UISpecialFrames, "AuctionHouseBiSSearchIcons")

    local title = W.Text(frame, "GameFontNormal")
    title:SetPoint("TOP", 0, -12)
    title:SetText("Auction House BiS Search – icon candidates (number = name in chat on click)")
    local close = W.Button(frame, "X", function() frame:Hide() end, 20)
    close:SetPoint("TOPRIGHT", -8, -8)

    for i, path in ipairs(CANDIDATES) do
        local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
        local b = CreateFrame("Button", nil, frame)
        b:SetSize(CELL, CELL)
        b:SetPoint("TOPLEFT", 12 + col * CELL, -40 - row * CELL)
        local tex = b:CreateTexture(nil, "ARTWORK")
        tex:SetSize(64, 64)
        tex:SetPoint("TOP", 0, -6)
        tex:SetTexture(path)
        local label = W.Text(b, "GameFontHighlightSmall")
        label:SetPoint("TOP", tex, "BOTTOM", 0, -6)
        label:SetWidth(CELL - 6)
        label:SetText(i .. "  " .. path:match("([^\\]+)$"))
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 0.82, 0, 0.08)
        b:SetScript("OnClick", function() ns.Print(i .. ": " .. path) end)
    end
    frame:Show()
end
