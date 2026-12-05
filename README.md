# Auction House BiS Search (ABS)

WoW Forever addon (Interface 16001) that adds a **BiS** tab to the Auction House: every piece of gear on sale that is an upgrade for your main spec or one of your off specs, scored by [Forever Leveling BiS](https://www.curseforge.com/wow/addons/forever-leveling-bis).

- Requires Forever Leveling BiS (public API version 4 or newer).
- Optional: Auctionator (send the list to its Shopping tab).
- Tab via the embedded [LibAHTab](https://github.com/Auctionator/LibAHTab) (MIT, see `Libs/LibAHTab/LICENSE`).
- Languages: enUS, deDE.

CurseForge description: [docs/curseforge-description.md](docs/curseforge-description.md).

## Files

| File | Purpose |
|---|---|
| `Core.lua` | Init, saved variables, events, slash commands (`/abs`, `/ahbis`) |
| `Scan.lua` | Full scan (`C_AuctionHouse.ReplicateItems`), offers per item and suffix, scoring with `ForeverLevelingBiS_API.GetGain` per spec line |
| `Widgets.lua` | Own flat buttons, tick boxes and number box (no Blizzard button templates) |
| `UI.lua` | The tab: spec chips, filters, slot list, table, footer |
| `Locale.lua` | English keys, German strings |

## Data

Only Forever Leveling BiS's public API is used (`GetSpecLines`, `GetGain`, `UPGRADE_GAIN`, `OnChanged`). No data or code of Forever Leveling BiS is copied.
