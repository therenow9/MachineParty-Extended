#!/usr/bin/env bash
# One PERF_PROBE=hitch launch of a named setup, then the probe's lines that matter (hitch.gd says what they mean).
#
#   tools/selftest/perf_probe/hitch.sh <setup> <Minigame> [changes]
#
# Setups, unattended with bots:
#   game4                 the game alone: no Extended, none of our mods
#   ext4 all4 suit4       Extended alone; with our mods; with our mods and every seat in one of our suit colours
#   ext8 all8 suit8       the same at 8 seats
# and with people:
#   pads                  Extended and our mods, the first pad to press A and 7 bots; ends when the game is closed
# changes: hitch.gd's PERF_HITCH switches joined with +. Add lobbypaint to a suit setup: this dresses the seats after
# the lobby, so without it every colour is painted at the first card, which no real game does.
# LOADS (default 1) and GRACE (default 9) end an unattended launch GRACE seconds after its LOADSth load. The grace
# restarts at every load, so a long one never ends a short minigame: for whole rounds use GRACE=0 and rounds + 1.
# TAG names the output file.
set -u
cd "$(dirname "$0")/../../.." || exit 2
setup="${1:-}"; minigame="${2:-}"; changes="${3:-}"
[ -n "$minigame" ] || { sed -n '2,16p' "$0"; exit 2; }

game="none,none,red;none,none,blue;none,none,green;none,none,yellow"
ours="none,none,xc_teal;none,none,xc_pink;none,none,xc_orange;none,none,xc_brown"
bare=(--without couch_lobby --without more_cosmetics --without gamecube_support)
end=(--auto "${LOADS:-1}" --grace "${GRACE:-9}")
case "$setup" in
  game4) outfits="$game"; args=(--bots 3 --overtime=none "${bare[@]}") ;;
  ext4) outfits="$game"; args=(--bots 3 --overtime=mp8 "${bare[@]}") ;;
  all4) outfits="$game"; args=(--bots 3 --overtime=mp8) ;;
  suit4) outfits="$ours"; args=(--bots 3 --overtime=mp8) ;;
  ext8) outfits="$game;none,none,purple;$game"; args=(--overtime=mp8 "${bare[@]}") ;;
  all8) outfits="$game;none,none,purple;$game"; args=(--overtime=mp8) ;;
  suit8) outfits="$ours;none,none,xc_lime;none,none,xc_white;none,none,xc_charcoal;none,none,xc_teal"; args=(--overtime=mp8) ;;
  pads) outfits=""; args=(--overtime=mp8); end=() ;;
  *) echo "unknown setup: $setup" >&2; exit 2 ;;
esac

out="${TEMP:-/tmp}/machine-party-tests"
tag="_${TAG:-$setup-$minigame}"
export PERF_PROBE=hitch PERF_TAG="$tag" PERF_HITCH="$changes" PT_OUTFITS="$outfits"
mkdir -p "$out"
bash tools/run_playtest.sh launch "$minigame" "${args[@]}" "${end[@]}" --local --extra tools/selftest/perf_probe > "$out/hitch_run.txt" 2>&1
rc=$?
file="$(ls -t "$out"/perf_probe/*_hitch"$tag".txt 2>/dev/null | head -1)"
echo "$setup $minigame ${changes:-no changes}: rc=$rc $(grep -E '^(DONE|FAIL|WARN|NOTE)' "$out/hitch_run.txt" | tr '\n' ' ')"
[ -n "$file" ] || { echo "no probe output; the run is in $out/hitch_run.txt" >&2; exit 1; }
echo "$file"
grep -E '^(LOBBY|STEP|MENU|CARD|SLAM|FADE|COVER|FRESH|BLAME|STALL)' "$file"
echo "$(grep -c '^HITCH' "$file") frames over 50 ms; the longest:"
grep '^HITCH' "$file" | sed -E 's/.*wall ([0-9]+) ms.*/\1 &/' | sort -rn | head -5 | cut -d' ' -f2-
exit $rc
