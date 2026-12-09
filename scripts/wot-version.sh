#!/usr/bin/env bash
# Reads the installed WoT version from <game dir>/version.xml and prints it in the forms this repo uses.
#
#   scripts/wot-version.sh [--game-dir DIR] [raw|full|short|branch|tag|readme|all]
#
# Game dir defaults to $WOT_GAME_DIR, then /mnt/hgfs/wot (the root, NOT its `res` subdir).
# version.xml contains e.g. `<version> v.2.4.2.1 #1011 </version>`:
#   full   2.4.2.1.1011        exact version incl. build (5 parts)
#   short  2.4.2.1             without build; fine for README
#   branch wot.2.4.2.1.1011
#   tag    v2.4.2.1.1011
#   readme 2.4.2.1
set -euo pipefail

dir="${WOT_GAME_DIR:-/mnt/hgfs/wot}"
if [[ "${1:-}" == "--game-dir" ]]; then dir="${2:?--game-dir needs a path}"; shift 2; fi
what="${1:-all}"

file="$dir/version.xml"
[[ -r "$file" ]] || { echo "version.xml not found at $file (set WOT_GAME_DIR or --game-dir)" >&2; exit 1; }

raw=$(sed -n 's:.*<version>[[:space:]]*\(.*[^[:space:]]\)[[:space:]]*</version>.*:\1:p' "$file" | head -1)
[[ "$raw" =~ ^v\.([0-9]+(\.[0-9]+)*)[[:space:]]*#([0-9]+)$ ]] || { echo "cannot parse version from: '$raw'" >&2; exit 1; }
short="${BASH_REMATCH[1]}"
full="$short.${BASH_REMATCH[3]}"

case "$what" in
  raw)    echo "$raw" ;;
  full)   echo "$full" ;;
  short|readme) echo "$short" ;;
  branch) echo "wot.$full" ;;
  tag)    echo "v$full" ;;
  all)    printf 'raw:    %s\nfull:   %s\nbranch: wot.%s\ntag:    v%s\nreadme: %s\n' "$raw" "$full" "$full" "$full" "$short" ;;
  *) echo "unknown form: $what" >&2; exit 2 ;;
esac
