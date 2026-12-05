local _, ns = ...
local L = ns.L

-- Reading the Auction House and scoring its gear.
--   * Offers come from Forever's full scan (C_AuctionHouse.ReplicateItems),
--     which the server allows once every 15 minutes. A snapshot another addon
--     asked for (RXPGuides, Auctionator) is used as it is while it's fresh.
--   * Every offer is scored with Forever Leveling BiS's GetGain, once for
--     each of the player's spec lines (its main spec and up to three off
--     specs), the same number its tooltips show.

local S = {}
ns.Scan = S

local COOLDOWN = 15 * 60       -- the server's full scan cooldown
local KEEP = 2 * 60 * 60       -- a saved scan older than this isn't shown
local READ_BATCH = 500
local SCORE_BATCH = 120
local LEVELS_BELOW = 12        -- gear further below the player's level is skipped

local Info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local InfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

S.offers = nil   -- { key = { link, itemID, price, qty } }, the scan read
S.rows = {}      -- scored offers (UI.lua shows them)
S.lines = {}     -- Forever Leveling BiS's spec lines when scored
S.status = nil   -- progress or problem text, nil when idle
S.scanAt = nil
S.offerCount = 0

local generation = 0
local waiting, timeout, pendingInfo, gearTimer

local function Refresh()
    if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
end

local function SetStatus(text)
    S.status = text
    Refresh()
end

local function Clock(t)
    return date("%H:%M", t)
end
S.Clock = Clock

local function Duration(sec)
    return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end

-- Seconds since the last full scan anyone on this account asked for.
function S.SnapshotAge()
    local at = ns.db and ns.db.replicateAt
    return at and (time() - at) or nil
end

function S.CooldownLeft()
    local age = S.SnapshotAge()
    if not age then return 0 end
    return math.max(0, COOLDOWN - age)
end

function S.Busy()
    return S.status ~= nil and (waiting or S.reading or S.scoring) and true or false
end

---------------------------------------------------------------- slots

-- Equip slots folded together, in the order the list shows them.
local SLOT_OF = {
    INVTYPE_HEAD = "INVTYPE_HEAD", INVTYPE_NECK = "INVTYPE_NECK", INVTYPE_SHOULDER = "INVTYPE_SHOULDER",
    INVTYPE_CLOAK = "INVTYPE_CLOAK", INVTYPE_CHEST = "INVTYPE_CHEST", INVTYPE_ROBE = "INVTYPE_CHEST",
    INVTYPE_WRIST = "INVTYPE_WRIST", INVTYPE_HAND = "INVTYPE_HAND", INVTYPE_WAIST = "INVTYPE_WAIST",
    INVTYPE_LEGS = "INVTYPE_LEGS", INVTYPE_FEET = "INVTYPE_FEET", INVTYPE_FINGER = "INVTYPE_FINGER",
    INVTYPE_TRINKET = "INVTYPE_TRINKET", INVTYPE_2HWEAPON = "INVTYPE_2HWEAPON",
    INVTYPE_WEAPON = "INVTYPE_WEAPON", INVTYPE_WEAPONMAINHAND = "INVTYPE_WEAPON",
    INVTYPE_WEAPONOFFHAND = "INVTYPE_WEAPONOFFHAND", INVTYPE_SHIELD = "INVTYPE_SHIELD",
    INVTYPE_HOLDABLE = "INVTYPE_HOLDABLE", INVTYPE_RANGED = "INVTYPE_RANGED",
    INVTYPE_RANGEDRIGHT = "INVTYPE_RANGED", INVTYPE_THROWN = "INVTYPE_RANGED",
    INVTYPE_RELIC = "INVTYPE_RELIC",
}
S.SLOT_ORDER = {
    "INVTYPE_HEAD", "INVTYPE_NECK", "INVTYPE_SHOULDER", "INVTYPE_CLOAK", "INVTYPE_CHEST",
    "INVTYPE_WRIST", "INVTYPE_HAND", "INVTYPE_WAIST", "INVTYPE_LEGS", "INVTYPE_FEET",
    "INVTYPE_FINGER", "INVTYPE_TRINKET", "INVTYPE_2HWEAPON", "INVTYPE_WEAPON",
    "INVTYPE_WEAPONOFFHAND", "INVTYPE_SHIELD", "INVTYPE_HOLDABLE", "INVTYPE_RANGED", "INVTYPE_RELIC",
}
S.SLOT_RANK = {}
for i, s in ipairs(S.SLOT_ORDER) do S.SLOT_RANK[s] = i end

function S.SlotLabel(slot)
    if slot == "INVTYPE_WEAPON" then return _G.INVTYPE_WEAPON or "One-Hand" end
    return _G[slot] or slot
end

---------------------------------------------------------------- reading

-- "itemID:suffix": offers of one item with one random suffix count as one row.
local function OfferKey(itemID, link)
    local suffix = link:match("item:%d+:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:([%-]?%d+)") or "0"
    return itemID .. ":" .. suffix
end

-- Adds the offer at replicate index `i` to `offers` (or to `pendingInfo` while
-- its item info is loading).
local function ReadOffer(i, offers, minLevel, maxLevel)
    local _, _, _, quality, _, _, _, _, _, buyout, _, _, _, _, _, _, itemID = C_AuctionHouse.GetReplicateItemInfo(i)
    if not (itemID and itemID > 0 and buyout and buyout > 0 and quality and quality >= 1) then return end
    local _, _, _, equipLoc, _, classID = InfoInstant(itemID)
    if not (classID == 2 or classID == 4) or not SLOT_OF[equipLoc or ""] then return end
    local link = C_AuctionHouse.GetReplicateItemLink(i)
    if not link then return end
    local _, _, _, _, reqLevel = Info(link)
    if reqLevel == nil then
        pendingInfo = pendingInfo or {}
        pendingInfo[#pendingInfo + 1] = { link = link, itemID = itemID, price = buyout }
        return
    end
    if reqLevel < minLevel or reqLevel > maxLevel then return end
    local key = OfferKey(itemID, link)
    local o = offers[key]
    if o then
        o.qty = o.qty + 1
        if buyout < o.price then o.price, o.link = buyout, link end
    else
        offers[key] = { link = link, itemID = itemID, price = buyout, qty = 1 }
    end
end

local function LevelRange()
    local level = UnitLevel("player")
    return math.max(0, level - LEVELS_BELOW), level + 3 -- (the +3 levels are shown only with "Higher level" on)
end

local function SaveScan()
    local list = {}
    for _, o in pairs(S.offers) do list[#list + 1] = { o.link, o.price, o.qty } end
    ns.char.scan = { at = S.scanAt, level = UnitLevel("player"), offers = list }
end

-- Reads the replicate snapshot in batches, then scores it.
local function ReadSnapshot()
    generation = generation + 1
    local gen = generation
    local total = C_AuctionHouse.GetNumReplicateItems()
    local offers, index = {}, 0
    local minLevel, maxLevel = LevelRange()
    pendingInfo = nil
    S.reading = true

    local function Finish()
        S.reading = false
        S.offers = offers
        S.offerCount = total
        S.scanAt = ns.db.replicateAt or time()
        SaveScan()
        S.Score()
    end

    local function Batch()
        if gen ~= generation then return end
        local last = math.min(index + READ_BATCH, total) - 1
        for i = index, last do ReadOffer(i, offers, minLevel, maxLevel) end
        index = last + 1
        if index < total then
            SetStatus(string.format(L["Reading offers %d / %d"], index, total))
            C_Timer.After(0, Batch)
            return
        end
        -- Items whose info was still loading: one more look a moment later.
        if pendingInfo then
            local pend = pendingInfo
            pendingInfo = nil
            C_Timer.After(1.5, function()
                if gen ~= generation then return end
                for _, p in ipairs(pend) do
                    local _, _, _, _, reqLevel = Info(p.link)
                    if reqLevel and reqLevel >= minLevel and reqLevel <= maxLevel then
                        local key = OfferKey(p.itemID, p.link)
                        local o = offers[key]
                        if o then
                            o.qty = o.qty + 1
                            if p.price < o.price then o.price, o.link = p.price, p.link end
                        else
                            offers[key] = { link = p.link, itemID = p.itemID, price = p.price, qty = 1 }
                        end
                    end
                end
                Finish()
            end)
            return
        end
        Finish()
    end
    Batch()
end

-- Starts a scan: the fresh snapshot if there is one, else a new full scan.
function S.Start(retries)
    if S.reading or S.scoring or waiting then return end
    local n = C_AuctionHouse.GetNumReplicateItems and C_AuctionHouse.GetNumReplicateItems() or 0
    local age = S.SnapshotAge()
    if n > 0 and age and age < COOLDOWN then
        ReadSnapshot()
        return
    end
    local left = S.CooldownLeft()
    if left > 0 then
        SetStatus(string.format(L["Full scan available again in %s"], Duration(left)))
        return
    end
    if not C_AuctionHouse.IsThrottledMessageSystemReady() then
        retries = (retries or 0) + 1
        if retries > 10 then
            SetStatus(L["Full scan unavailable, try again later"])
        else
            C_Timer.After(1, function() S.Start(retries) end)
        end
        return
    end
    waiting = true
    SetStatus(L["Requesting full scan…"])
    timeout = C_Timer.NewTimer(60, function()
        timeout = nil
        if waiting then
            waiting = false
            SetStatus(L["Full scan unavailable, try again later"])
        end
    end)
    C_AuctionHouse.ReplicateItems()
end

function S.OnReplicate()
    if not ns.db then return end
    if C_AuctionHouse.GetNumReplicateItems() > 0 then
        local age = S.SnapshotAge()
        if not age or age >= COOLDOWN then ns.db.replicateAt = time() end
    end
    if waiting then
        waiting = false
        if timeout then timeout:Cancel(); timeout = nil end
        ReadSnapshot()
    end
end

function S.Cancel()
    generation = generation + 1
    waiting, S.reading, S.scoring = false, false, false
    if timeout then timeout:Cancel(); timeout = nil end
    S.status = nil
end

-- The saved scan, if it's recent and for this level.
function S.LoadSaved()
    local saved = ns.char.scan
    if S.offers or not saved or not saved.offers then return false end
    if time() - (saved.at or 0) > KEEP or saved.level ~= UnitLevel("player") then return false end
    local offers = {}
    for _, e in ipairs(saved.offers) do
        local link, price, qty = e[1], e[2], e[3]
        local itemID = tonumber(link:match("item:(%d+)"))
        if itemID then offers[OfferKey(itemID, link)] = { link = link, itemID = itemID, price = price, qty = qty } end
    end
    S.offers, S.scanAt, S.offerCount = offers, saved.at, #saved.offers
    S.Score()
    return true
end

---------------------------------------------------------------- scoring

-- A stable name for a spec line (line numbers change when lines are edited).
function S.LineKey(line)
    return tostring(line.spec) .. ":" .. tostring(line.setup) .. ":" .. tostring(line.weights)
end

local loadingRetries = 0

function S.Score()
    local api = ns.FLB()
    if not (api and S.offers) then return end
    generation = generation + 1
    local gen = generation
    S.lines = api.GetSpecLines() or {}
    local upgrade = api.UPGRADE_GAIN or 0.05
    local later = ns.char.later
    local list = {}
    for _, o in pairs(S.offers) do list[#list + 1] = o end
    local rows, index, loading = {}, 0, false
    S.scoring = true

    local function Finish()
        S.scoring = false
        -- the best offer of each slot for each spec line
        local best = {}
        for _, r in ipairs(rows) do
            for li in ipairs(S.lines) do
                local g = r.gains[li]
                if g and g >= upgrade then
                    local k = r.slot .. "#" .. li
                    if not best[k] or g > best[k].gains[li] then best[k] = r end
                end
            end
        end
        for k, r in pairs(best) do r.best[tonumber(k:match("#(%d+)$"))] = true end
        S.rows = rows
        S.upgrade = upgrade
        S.status = nil
        Refresh()
        -- Items still loading: score again a little later (three times at most).
        if loading and loadingRetries < 3 then
            loadingRetries = loadingRetries + 1
            C_Timer.After(2, function() if gen == generation then S.Score() end end)
        else
            loadingRetries = 0
        end
    end

    local function Batch()
        if gen ~= generation then return end
        local last = math.min(index + SCORE_BATCH, #list)
        for i = index + 1, last do
            local o = list[i]
            local name, _, quality, _, reqLevel, _, _, _, equipLoc, icon = Info(o.link)
            local gains, laterFlags, any = {}, {}, false
            for li in ipairs(S.lines) do
                local g, isLoading = api.GetGain(o.link, li)
                if g == nil and later then
                    local g2, l2 = api.GetGain(o.link, li, { later = true })
                    if g2 then g, laterFlags[li] = g2, true end
                    isLoading = isLoading or l2
                end
                if isLoading then loading = true end
                gains[li] = g
                if g then any = true end
            end
            if not name then loading = true end
            if any and name then
                rows[#rows + 1] = {
                    link = o.link, itemID = o.itemID, name = name, quality = quality or 1,
                    icon = icon, reqLevel = reqLevel or 0, slot = SLOT_OF[equipLoc or ""] or "INVTYPE_HEAD",
                    price = o.price, qty = o.qty, gains = gains, later = laterFlags, best = {},
                }
            end
        end
        index = last
        if index < #list then
            SetStatus(string.format(L["Scoring %d / %d"], index, #list))
            C_Timer.After(0, Batch)
            return
        end
        Finish()
    end
    Batch()
end

-- Gear, spec lines or weights changed: score again (once things settle).
function S.GearChanged()
    if not S.offers or S.reading then return end
    if gearTimer then gearTimer:Cancel() end
    gearTimer = C_Timer.NewTimer(0.5, function() gearTimer = nil; S.Score() end)
end
