# Changelog

## Next version (not released yet)

### Fixed
- WoW Forever: the addon now also ships a `AuctionHouseBiSSearch_Camelot.toc`. Some Forever clients only list addons that have one, so the addon could be missing from the in-game addon list.

## 1.0.0

First release.

- New **BiS** tab in the Auction House (next to Auctionator's tabs)
- Lists the gear on sale that is an upgrade for your main spec and off specs, scored by Forever Leveling BiS – one column per spec, the same gain as in the item tooltip
- Star on the best offer per slot for each spec
- Filters: spec columns on/off, only upgrades, gear up to 3 levels above you, max. price, slot list with counts
- Uses Forever's full Auction House scan (once every 15 minutes) and reuses a fresh scan from RXPGuides or Auctionator
- Click a row to search it on Buy, Shift-click to link it
- With Auctionator: send all shown items to its Shopping tab
- Shows that the data and scores come from Forever Leveling BiS
- English and German
