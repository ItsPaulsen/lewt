#!/usr/bin/env bash
# Regenerates Data/Instances.lua and Lewt_Browser/Data/Loot.lua.
#
# Usage: scripts/build-data.sh <AddOns folder that holds AtlasLoot Forever>
# For example: scripts/build-data.sh "/Applications/World of Warcraft/_forever_/Interface/AddOns"
#
# Needs curl and Lua 5.4 (brew install lua).
set -euo pipefail

ADDONS="${1:?usage: scripts/build-data.sh <AddOns folder that holds AtlasLoot Forever>}"
BRANCH="wowf" # WoW Forever on wago.tools
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

fetch() {
    curl -fsSL -A "Lewt data job" "https://wago.tools/db2/$1/csv?branch=$BRANCH" -o "$TMP/$1.csv"
}

fetch DungeonEncounter
fetch Map
BUILD="$(curl -fsSL -A "Lewt data job" "https://wago.tools/api/builds" \
    | python3 -I -c "import json,sys; print(json.load(sys.stdin)['$BRANCH'][0]['version'])")"

cd "$ROOT"
mkdir -p Lewt_Browser/Data
lua scripts/build-data.lua "$ADDONS" "$TMP/DungeonEncounter.csv" "$TMP/Map.csv" "$BUILD"
