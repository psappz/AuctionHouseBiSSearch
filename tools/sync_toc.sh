#!/bin/sh
# The WoW Forever client of some players only lists addons with a AuctionHouseBiSSearch_Camelot.toc.
# Keep it identical to AuctionHouseBiSSearch.toc (run before every release).
cd "$(dirname "$0")/.." && cp AuctionHouseBiSSearch.toc AuctionHouseBiSSearch_Camelot.toc && echo "AuctionHouseBiSSearch_Camelot.toc synced"
