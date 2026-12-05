local _, ns = ...
local L, W, S = ns.L, ns.W, ns.Scan

-- The "BiS" tab in the Auction House (LibAHTab): the scanned gear that's an
-- upgrade for any of the player's spec lines, one column per line.

local UI = {}
ns.UI = UI

local TAB_ID = "AuctionHouseBiSSearch"
local ROW_H = 20
local MAX_ROWS = 30
local GAIN_W = 76
local STAR = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:12:12|t"
local LATER = { 0.40, 0.70, 1.00 }
local QualityColor = (C_Item and C_Item.GetItemQualityColor) or GetItemQualityColor

local frame, list, header, thumb, emptyText, statusText, summaryText
local scanButton, shopButton, upgradesCheck, laterCheck, priceBox
local chips, slotButtons, rows = {}, {}, {}
local visible, activeLines, offset = {}, {}, 0

---------------------------------------------------------------- helpers

local function Lines()
    if S.lines and #S.lines > 0 then return S.lines end
    local api = ns.FLB()
    return api and api.GetSpecLines() or {}
end

local function GainText(r, li)
    local g = r.gains[li]
    local up = S.upgrade or 0.05
    if g == nil then return "–", 0.36, 0.33, 0.27 end
    local text = string.format("%+.1f", g)
    if r.best[li] then text = STAR .. " " .. text end
    if g >= up then
        if r.later[li] then return text, LATER[1], LATER[2], LATER[3] end
        if r.best[li] then return text, 0.24, 1, 0.42 end
        return text, 0.62, 0.85, 0.65
    end
    if g <= -up then return text, 1, 0.35, 0.3 end
    return text, 0.55, 0.52, 0.45
end

local function SearchInAH(name)
    local f = _G.AuctionHouseFrame
    if not (f and name) then return end
    local tab = _G.AuctionHouseFrameBuyTab
    if tab and tab.Click then
        tab:Click()
    elseif f.SetDisplayMode and _G.AuctionHouseFrameDisplayMode then
        f:SetDisplayMode(_G.AuctionHouseFrameDisplayMode.Buy)
    end
    local bar = f.SearchBar
    if bar and bar.SearchBox then
        bar.SearchBox:SetText(name)
        if bar.StartSearch then bar:StartSearch() end
    end
end

---------------------------------------------------------------- layout

-- Column positions for `n` gain columns, as right offsets from the list's edge.
local function Columns(n)
    local c = {}
    c.qty = -6
    c.price = -44
    c.gain = {}
    for j = 1, n do c.gain[j] = -(140 + (n - j) * GAIN_W) end
    c.lvl = -(140 + n * GAIN_W)
    return c
end

local function PlaceRow(r, n)
    local c = Columns(n)
    r.slot:SetPoint("LEFT", 6, 0)
    r.icon:SetPoint("LEFT", 96, 0)
    r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
    r.lvl:SetPoint("RIGHT", r, "RIGHT", c.lvl, 0)
    r.name:SetPoint("RIGHT", r.lvl, "LEFT", -6, 0)
    for j = 1, 4 do
        local g = r.gain[j]
        g:ClearAllPoints()
        if j <= n then
            g:SetPoint("RIGHT", r, "RIGHT", c.gain[j], 0)
            g:Show()
        else
            g:Hide()
        end
    end
    r.price:SetPoint("RIGHT", r, "RIGHT", c.price, 0)
    r.qty:SetPoint("RIGHT", r, "RIGHT", c.qty, 0)
end

local function MakeCells(parent, template)
    local cells = {}
    cells.slot = W.Text(parent, template, W.DIM)
    cells.slot:SetWidth(86); cells.slot:SetJustifyH("LEFT")
    cells.lvl = W.Text(parent, template, W.DIM)
    cells.lvl:SetWidth(40); cells.lvl:SetJustifyH("RIGHT")
    cells.gain = {}
    for j = 1, 4 do
        cells.gain[j] = W.Text(parent, template)
        cells.gain[j]:SetWidth(GAIN_W - 4); cells.gain[j]:SetJustifyH("RIGHT")
    end
    cells.price = W.Text(parent, template, W.TEXT)
    cells.price:SetWidth(92); cells.price:SetJustifyH("RIGHT")
    cells.qty = W.Text(parent, template, W.DIM)
    cells.qty:SetWidth(34); cells.qty:SetJustifyH("RIGHT")
    return cells
end

local function MakeRow(i)
    local r = CreateFrame("Button", nil, list)
    r:SetHeight(ROW_H)
    r:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -22 - (i - 1) * ROW_H)
    r:SetPoint("RIGHT", list, "RIGHT", -10, 0)
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    r.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.03 or 0)
    r.hl = r:CreateTexture(nil, "HIGHLIGHT")
    r.hl:SetAllPoints()
    r.hl:SetColorTexture(1, 0.82, 0, 0.08)
    for k, v in pairs(MakeCells(r, "GameFontHighlightSmall")) do r[k] = v end
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(16, 16)
    r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    r.name = W.Text(r, "GameFontHighlightSmall")
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r:SetScript("OnEnter", function(self)
        if not self.data then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink(self.data.link)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["Click: search in Buy · Shift-click: link"], 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:SetScript("OnClick", function(self)
        if not self.data then return end
        if IsModifierKeyDown() and HandleModifiedItemClick(self.data.link) then return end
        SearchInAH(self.data.name)
    end)
    return r
end

---------------------------------------------------------------- refresh

local function RowPasses(r, slot)
    local up = S.upgrade or 0.05
    local any, upgrade = false, false
    for _, a in ipairs(activeLines) do
        local g = r.gains[a.index]
        if g ~= nil then
            any = true
            if g >= up then upgrade = true end
        end
    end
    if not any then return false end
    if ns.char.onlyUpgrades and not upgrade then return false end
    local max = ns.char.maxPrice
    if max and max > 0 and r.price > max * 10000 then return false end
    if slot and slot ~= "all" and r.slot ~= slot then return false end
    return true
end

local function BestActive(r)
    local m = -math.huge
    for _, a in ipairs(activeLines) do
        local g = r.gains[a.index]
        if g and g > m then m = g end
    end
    return m
end

local function RefreshChips(lines)
    local prev
    for i, line in ipairs(lines) do
        local b = chips[i]
        if not b then
            b = W.Button(frame, "", function(self)
                local key = self.lineKey
                ns.char.hidden[key] = not ns.char.hidden[key] or nil
                offset = 0
                UI.Refresh()
            end)
            chips[i] = b
        end
        b.lineKey = S.LineKey(line)
        b:SetLabel(line.label or line.spec or "?")
        b:SetSelected(not ns.char.hidden[b.lineKey])
        b:ClearAllPoints()
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 6, 0) else b:SetPoint("LEFT", frame.specLabel, "RIGHT", 8, 0) end
        b:Show()
        prev = b
    end
    for i = #lines + 1, #chips do chips[i]:Hide() end
end

local function RefreshSlots(counts)
    local entries = { { id = "all", label = L["All slots"], count = counts.all or 0 } }
    for _, slot in ipairs(S.SLOT_ORDER) do
        if counts[slot] then entries[#entries + 1] = { id = slot, label = S.SlotLabel(slot), count = counts[slot] } end
    end
    for i, e in ipairs(entries) do
        local b = slotButtons[i]
        if not b then
            b = CreateFrame("Button", nil, frame.side)
            b:SetHeight(18)
            b:SetPoint("TOPLEFT", 0, -(i - 1) * 19)
            b:SetPoint("RIGHT", 0, 0)
            b.label = W.Text(b, "GameFontHighlightSmall")
            b.label:SetPoint("LEFT", 8, 0)
            b.count = W.Text(b, "GameFontHighlightSmall", W.DIM)
            b.count:SetPoint("RIGHT", -6, 0)
            b.sel = b:CreateTexture(nil, "BACKGROUND")
            b.sel:SetAllPoints()
            b.sel:SetColorTexture(1, 0.82, 0, 0.10)
            local hl = b:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 1, 1, 0.05)
            b:SetScript("OnClick", function(self)
                ns.char.slot = self.id
                offset = 0
                UI.Refresh()
            end)
            slotButtons[i] = b
        end
        b.id = e.id
        b.label:SetText(e.label)
        b.count:SetText(e.count)
        local sel = (ns.char.slot or "all") == e.id
        b.sel:SetShown(sel)
        b.label:SetTextColor(unpack(sel and W.GOLD or W.TEXT))
        b:Show()
    end
    for i = #entries + 1, #slotButtons do slotButtons[i]:Hide() end
    -- the picked slot has no rows any more: back to all
    local found = false
    for _, e in ipairs(entries) do if e.id == ns.char.slot then found = true end end
    return found
end

function UI.Refresh()
    if not (frame and frame:IsShown()) then return end
    local lines = Lines()
    RefreshChips(lines)

    activeLines = {}
    for i, line in ipairs(lines) do
        if not ns.char.hidden[S.LineKey(line)] then activeLines[#activeLines + 1] = { index = i, line = line } end
    end
    local n = #activeLines

    -- rows for every slot (counts), then for the picked one
    local counts, all = {}, {}
    for _, r in ipairs(S.rows or {}) do
        if RowPasses(r) then
            all[#all + 1] = r
            counts[r.slot] = (counts[r.slot] or 0) + 1
        end
    end
    counts.all = #all
    if not RefreshSlots(counts) then
        ns.char.slot = "all"
        RefreshSlots(counts)
    end
    visible = {}
    for _, r in ipairs(all) do
        if ns.char.slot == "all" or r.slot == ns.char.slot then visible[#visible + 1] = r end
    end
    table.sort(visible, function(a, b)
        local sa, sb = S.SLOT_RANK[a.slot] or 99, S.SLOT_RANK[b.slot] or 99
        if sa ~= sb then return sa < sb end
        local ga, gb = BestActive(a), BestActive(b)
        if ga ~= gb then return ga > gb end
        return a.price < b.price
    end)

    -- header
    PlaceRow(header, n)
    for j = 1, n do
        local line = activeLines[j].line
        local spec = tostring(line.spec or "")
        header.gain[j]:SetText((line.icon and ("|T" .. line.icon .. ":14:14|t ") or "") .. spec:sub(1, 1):upper() .. spec:sub(2))
        header.gain[j]:SetWordWrap(false)
    end

    -- rows
    local shown = math.min(MAX_ROWS, math.max(1, math.floor((list:GetHeight() - 24) / ROW_H)))
    offset = math.max(0, math.min(offset, #visible - shown))
    for i = 1, MAX_ROWS do
        local r = rows[i]
        local d = (i <= shown) and visible[offset + i]
        if d then
            PlaceRow(r, n)
            r.data = d
            r.slot:SetText(S.SlotLabel(d.slot))
            r.icon:SetTexture(d.icon)
            local cr, cg, cb = QualityColor(d.quality or 1)
            r.name:SetText(d.name)
            r.name:SetTextColor(cr, cg, cb)
            r.lvl:SetText(d.reqLevel > 0 and d.reqLevel or "")
            for j = 1, n do
                local t, gr, gg, gb = GainText(d, activeLines[j].index)
                r.gain[j]:SetText(t)
                r.gain[j]:SetTextColor(gr, gg, gb)
            end
            r.price:SetText(W.Money(d.price))
            r.qty:SetText(d.qty)
            r:Show()
        else
            r.data = nil
            r:Hide()
        end
    end

    -- scroll thumb
    if #visible > shown then
        local h = list:GetHeight() - 24
        local th = math.max(16, h * shown / #visible)
        thumb:SetHeight(th)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOPRIGHT", list, "TOPRIGHT", -2, -22 - (h - th) * offset / (#visible - shown))
        thumb:Show()
    else
        thumb:Hide()
    end

    -- texts
    if not S.offers then
        emptyText:SetText(S.status or L["No scan yet. Click Scan."])
        emptyText:Show()
    elseif #visible == 0 then
        emptyText:SetText(S.status or L["No upgrades match the filters."])
        emptyText:Show()
    else
        emptyText:Hide()
    end
    if S.status then
        statusText:SetText(S.status)
    elseif S.scanAt then
        statusText:SetText(string.format(L["Scan from %s"], S.Clock(S.scanAt)))
    else
        statusText:SetText("")
    end
    summaryText:SetText(S.offers and string.format(L["%d upgrades · %d offers checked · scan %s"],
        #visible, S.offerCount or 0, S.scanAt and S.Clock(S.scanAt) or "–") or "")

    scanButton:SetEnabled(not S.Busy())
    local left = S.CooldownLeft()
    scanButton.tooltip = left > 0 and (C_AuctionHouse.GetNumReplicateItems() == 0) and
        string.format(L["Full scan available again in %s"], string.format("%d:%02d", math.floor(left / 60), left % 60)) or nil
    shopButton:SetEnabled(ns.Auctionator() ~= nil and #visible > 0)
    shopButton.tooltip = ns.Auctionator() == nil and L["Needs Auctionator"] or nil
end

---------------------------------------------------------------- building

local function ShoppingList()
    local api = ns.Auctionator()
    if not api then return end
    local names, seen = {}, {}
    for _, r in ipairs(visible) do
        if r.name and not seen[r.name] then
            seen[r.name] = true
            names[#names + 1] = r.name
        end
    end
    if #names == 0 then return end
    local fn = api.MultiSearchExact or api.MultiSearch
    if pcall(fn, ns.CALLER, names) then
        ns.Print(string.format(L["%d searches sent to Auctionator's Shopping tab."], #names))
    end
end

function UI.Create()
    if frame then return end
    local LibAHTab = LibStub and LibStub("LibAHTab-1-0", true)
    if not (LibAHTab and _G.AuctionHouseFrame) then return end

    frame = CreateFrame("Frame", "AuctionHouseBiSSearchFrame", AuctionHouseFrame, "BackdropTemplate")
    frame:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPLEFT", 6, -26)
    frame:SetPoint("BOTTOMRIGHT", AuctionHouseFrame, "BOTTOMRIGHT", -6, 28)
    frame:SetFrameLevel(AuctionHouseFrame:GetFrameLevel() + 10)
    W.Box(frame, { 0.07, 0.06, 0.05, 0.97 }, { 0.29, 0.25, 0.17 })

    -- row 1: spec chips, status, scan
    frame.specLabel = W.Text(frame, "GameFontNormalSmall", W.DIM)
    frame.specLabel:SetPoint("TOPLEFT", 12, -14)
    frame.specLabel:SetText(L["Specs:"])
    scanButton = W.Button(frame, L["Scan"], function() S.Start() end, 24)
    scanButton:SetPoint("TOPRIGHT", -10, -8)
    statusText = W.Text(frame, "GameFontHighlightSmall", W.DIM)
    statusText:SetPoint("RIGHT", scanButton, "LEFT", -10, 0)

    -- row 2: filters
    upgradesCheck = W.Check(frame, L["Only upgrades"], function(on)
        ns.char.onlyUpgrades = on
        offset = 0
        UI.Refresh()
    end)
    upgradesCheck:SetPoint("TOPLEFT", 12, -40)
    laterCheck = W.Check(frame, L["Higher level (+3)"], function(on)
        ns.char.later = on
        S.Score()
    end)
    laterCheck:SetPoint("LEFT", upgradesCheck, "RIGHT", 18, 0)
    local priceLabel = W.Text(frame, "GameFontHighlightSmall")
    priceLabel:SetPoint("LEFT", laterCheck, "RIGHT", 18, 0)
    priceLabel:SetText(L["Max. price (gold)"])
    priceBox = W.NumberBox(frame, 56, function(v)
        ns.char.maxPrice = (v and v > 0) and v or nil
        offset = 0
        UI.Refresh()
    end)
    priceBox:SetPoint("LEFT", priceLabel, "RIGHT", 8, 0)

    -- where the scores come from
    local credit = W.Text(frame, "GameFontHighlightSmall", W.DIM)
    credit:SetPoint("TOPRIGHT", -12, -42)
    credit:SetText(string.format(L["Data and scores: %s"],
        "|TInterface\\AddOns\\ForeverLevelingBiS\\Media\\Icon:14:14|t |cffffd100Forever Leveling BiS|r"))

    -- sidebar with the slots
    frame.side = CreateFrame("Frame", nil, frame)
    frame.side:SetPoint("TOPLEFT", 8, -66)
    frame.side:SetPoint("BOTTOMLEFT", 8, 40)
    frame.side:SetWidth(128)
    local sep = frame:CreateTexture(nil, "ARTWORK")
    sep:SetColorTexture(0.29, 0.25, 0.17, 1)
    sep:SetWidth(1)
    sep:SetPoint("TOPLEFT", frame.side, "TOPRIGHT", 4, 0)
    sep:SetPoint("BOTTOMLEFT", frame.side, "BOTTOMRIGHT", 4, 0)

    -- the list
    list = CreateFrame("Frame", nil, frame)
    list:SetPoint("TOPLEFT", frame.side, "TOPRIGHT", 10, 0)
    list:SetPoint("BOTTOMRIGHT", -8, 40)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta)
        offset = math.max(0, offset - delta * 3)
        UI.Refresh()
    end)
    list:SetScript("OnSizeChanged", function() UI.Refresh() end)

    header = CreateFrame("Frame", nil, list)
    header:SetHeight(20)
    header:SetPoint("TOPLEFT")
    header:SetPoint("RIGHT", -10, 0)
    for k, v in pairs(MakeCells(header, "GameFontNormalSmall")) do header[k] = v end
    header.icon = header:CreateTexture()
    header.icon:SetSize(16, 16)
    header.name = W.Text(header, "GameFontNormalSmall")
    header.name:SetJustifyH("LEFT")
    header.slot:SetText(L["Slot"]); header.name:SetText(L["Item"]); header.lvl:SetText(L["Lvl"])
    header.price:SetText(L["Price"]); header.qty:SetText(L["Qty"])
    for _, fs in ipairs({ header.slot, header.name, header.lvl, header.price, header.qty }) do fs:SetTextColor(unpack(W.DIM)) end
    local line = header:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(0.29, 0.25, 0.17, 1)
    line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT", 0, -1)
    line:SetPoint("BOTTOMRIGHT", 0, -1)

    for i = 1, MAX_ROWS do rows[i] = MakeRow(i) end

    thumb = list:CreateTexture(nil, "OVERLAY")
    thumb:SetColorTexture(1, 0.82, 0, 0.35)
    thumb:SetWidth(4)
    thumb:Hide()

    emptyText = W.Text(list, "GameFontNormal", W.DIM)
    emptyText:SetPoint("CENTER", 0, 10)

    -- footer
    local legend = W.Text(frame, "GameFontHighlightSmall", W.DIM)
    legend:SetPoint("BOTTOMLEFT", 12, 14)
    legend:SetText(string.format(L["%s = best offer for this spec · gain as in the item tooltip"], STAR))
    shopButton = W.Button(frame, L["Shopping list"], ShoppingList, 24)
    shopButton:SetPoint("BOTTOMRIGHT", -10, 8)
    summaryText = W.Text(frame, "GameFontHighlightSmall", W.DIM)
    summaryText:SetPoint("RIGHT", shopButton, "LEFT", -12, 0)

    frame:SetScript("OnShow", function()
        upgradesCheck:SetChecked(ns.char.onlyUpgrades)
        laterCheck:SetChecked(ns.char.later)
        priceBox:SetText(ns.char.maxPrice and tostring(ns.char.maxPrice) or "")
        if not S.offers then S.LoadSaved() end
        UI.Refresh()
    end)

    LibAHTab:CreateTab(TAB_ID, frame, "BiS", ns.TITLE)
end

function UI.Select()
    local LibAHTab = LibStub and LibStub("LibAHTab-1-0", true)
    if frame and LibAHTab then LibAHTab:SetSelected(TAB_ID) end
end
