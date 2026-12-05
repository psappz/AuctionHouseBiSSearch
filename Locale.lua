local _, ns = ...

-- English strings are the keys; a missing translation shows the key.
local L = setmetatable({}, { __index = function(_, k) return k end })
ns.L = L

if GetLocale() == "deDE" then
    L["Specs:"] = "Specs:"
    L["Data and scores: %s"] = "Daten und Bewertung: %s"
    L["Only upgrades"] = "Nur Upgrades"
    L["Higher level (+3)"] = "Auch höhere Stufe (+3)"
    L["Max. price (gold)"] = "Max. Preis (Gold)"
    L["Scan"] = "Scannen"
    L["All slots"] = "Alle Slots"
    L["Slot"] = "Slot"
    L["Item"] = "Gegenstand"
    L["Price"] = "AH-Preis"
    L["Qty"] = "Anz."
    L["Lvl"] = "Stufe"
    L["Shopping list"] = "Alle als Einkaufsliste"
    L["Needs Auctionator"] = "Braucht Auctionator"
    L["%s = best offer for this spec · gain as in the item tooltip"] = "%s = bestes Angebot für diese Spec · Gewinn wie im Tooltip"
    L["%d upgrades · %d offers checked · scan %s"] = "%d Upgrades · %d Angebote geprüft · Scan %s"
    L["No scan yet. Click Scan."] = "Noch kein Scan. Klick auf „Scannen“."
    L["No upgrades match the filters."] = "Keine Upgrades für diese Filter."
    L["Requesting full scan…"] = "Vollscan angefordert…"
    L["Reading offers %d / %d"] = "Lese Angebote %d / %d"
    L["Scoring %d / %d"] = "Bewerte %d / %d"
    L["Full scan available again in %s"] = "Vollscan wieder möglich in %s"
    L["Full scan unavailable, try again later"] = "Vollscan gerade nicht möglich, bitte später erneut"
    L["Scan from %s"] = "Scan von %s"
    L["Click: search in Buy · Shift-click: link"] = "Klick: im Kaufen-Tab suchen · Shift-Klick: verlinken"
    L["Forever Leveling BiS (API 4+) is missing."] = "Forever Leveling BiS (API 4+) fehlt."
    L["Open the Auction House to use the BiS tab."] = "Öffne das Auktionshaus, um den BiS-Tab zu nutzen."
    L["%d searches sent to Auctionator's Shopping tab."] = "%d Suchen an Auctionators Einkaufs-Tab übergeben."
    L["Auction House BiS upgrades for your specs"] = "BiS-Upgrades im Auktionshaus für deine Specs"
end
