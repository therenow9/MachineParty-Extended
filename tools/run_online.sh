#!/usr/bin/env bash
# Plays one online match between several game instances on this PC, over the game's own ENet debug lobby,
# headless, driven by the dev mod tools/selftest/net_peer. Each peer runs from its own folder beside the game
# (the exe, DLLs and pck hard-linked, so a peer costs no disk) with its own mods/ and its own user dir
# (override.cfg), so the owner's install, mods and saves are only read. Run it from Git Bash; a full
# playlist takes longer than a tool call allows, so run it in the background.
#
#   tools/run_online.sh <roles> [--minigames=A,B|all] [--cap=S] [--limit=S] [--dhold=S] [--spoof=<tag>] [--last=joined|spectator|refused:<Reason>]
#                       [--cast] [--window=<i> [--record=ddagrab:<file.mkv>|movie:<dir>/frame.png|movie:<file.avi>] [--extra=<mod dir>]]
#                       [--restyle=<i>:<hat>,<glasses>,<suit>@<s>]... [--outfit=<i>:<hat>,<glasses>,<suit>]... [--hold=S] [--all=<mod dir>[,...]]
#
#   <roles>      the peers, host first, comma-separated: ext (Machine Party: Extended, $MP_MP8_BUILD, plus the
#                driver) or van (the driver alone: the game's own scripts and wire). E.g. ext,van or van,van,van.
#                cl and extcl are van and ext with mods/couch_lobby (Better Couch Lobby's online outfits)
#   --restyle    peer I picks that outfit in the lobby, that many seconds after joining (the host: after the last
#                peer joined, so every other peer joined on its first outfit). Checked: every
#                peer with couch_lobby has it on peer I's player at the match's first load. A peer without it has
#                the pick too when the host has couch_lobby (the host passes it on, or the game's join data carries
#                the host's view), on its last lobby line's slot as well; under a vanilla host, the outfit peer I
#                joined in. No peer sent an outfit to a peer without couch_lobby, and only the host passed one on,
#                only to such peers
#   --outfit     peer I joins in that outfit (the game's join data, which every peer reads; no mod needed).
#                Not checked: each peer's OUTFITS lines show what its lobby slots and its match hold
#   --hold       the host waits that many seconds more once everyone is seated, before it starts
#   --minigames  the playlist, by Globals.MinigameIdentifier name, 1 round each; all = the custom-game list.
#                The game picks their order at random
#   --cap        end the run this many seconds into a minigame that hasn't ended (players who press at random
#                never finish some, Firearm Factory among them); the run then passes as "capped"
#   --limit      seconds each peer may run before it gives up (default 1200)
#   --spoof=TAG  van peers send game_version+TAG, as Extended before 0.22 did (an old Extended joiner)
#   --last       what the last joiner should see (default joined); every other joiner must join. A reason
#                past the peer's own list (a vanilla peer refused with MP8RoomFull) reads reason_<n>
#   --cast       a trailer take: each seat is tools/trailer_cast/trailer.json's
#                cast, long name and outfit, and every peer gets mods/more_cosmetics (most of the cast's items)
#   --window=I   peer I (0 = host) runs windowed, borderless and on top, 960x540 at (WIN_X, WIN_Y) on the screen
#                left of the primary (MP_WINDOW_SCREEN=primary: on the primary),
#                with the music bus muted; the rest stay headless
#   --record     the windowed peer's take, never overwriting one: ddagrab (real time, ffmpeg's Desktop
#                Duplication of the window into Ut Video, the game's sound recorded by the peer beside it as
#                <file>.wav) or movie (Movie Maker's PNGs and WAV at a fixed 60 fps; pack with tools/trailer_pack.sh).
#                movie:<file.avi> is Movie Maker's MJPEG at 30 fps: lossy, but it keeps up with the other peers where
#                PNGs at 60 slow the windowed peer until the room stalls (a still to look at, never a trailer take)
#   --all        mods for every peer, comma-separated: an online mod of the compatibility set (MachineParty+ sends
#                its chat to every peer and errs on one without it)
#   --extra      mods for the windowed peer alone, comma-separated (a dev mod such as tools/selftest/mp8_render,
#                or one of the compatibility set), with the environment the runner was given
#   NP_JAM=1     in the environment: the host stages one caught player emptying their plate in Table Manners (and
#                at 6 or more a second who is shot); every peer of an all-Extended room must show the same
#   NP_RESTYLE_BURST=<name>:<count>  in the environment: the --restyle peer of that name first makes <count>
#                picks one frame apart (alternating red and blue suits), then its --restyle pick, which the
#                checks below hold every peer to; the run fails unless that peer made every pick of the burst
#   --dhold=S    Debris Platforms with no fall or collapse for S seconds, so cubes pile up as in a long round
#                (the host's upload under a full pool); give --cap enough room
#   MP_GAME_ARGS extra arguments for every peer's game, space-separated (Extended's dev switches, which only
#                a -test build reads), as in run_selftest.sh
#
# Pass: every expected join happened; no peer logged a multiplayer error outside the known vanilla ones
# (KNOWN below); every joined peer saw the same minigames load and the same scores at each briefing, and
# reached the session's end or the cap; no save of the owner's changed. Exits 0 on a pass.
set -u

REPO="$(cd "$(dirname "$0")/.." && pwd)"
# Steam's default library. A game in another library: MP_GAME_DIR, or the same line in tools/local.env (gitignored).
[ -z "${MP_GAME_DIR:-}" ] && [ -f "$REPO/tools/local.env" ] && . "$REPO/tools/local.env"
# Notepad saves CRLF, which would leave a carriage return on the path.
[ -n "${MP_GAME_DIR:-}" ] && MP_GAME_DIR="${MP_GAME_DIR%$'\r'}"
GAME="${MP_GAME_DIR:-/c/Program Files (x86)/Steam/steamapps/common/party project/Machine Party_Windows}"
MP8="${MP_MP8_BUILD:-}"
SAVES="$APPDATA/Godot/app_userdata/Machine Party"
LOGS="${MP_LOG_DIR:-${TEMP:-/tmp}/machine-party-tests}/online"
# Beside the game on its drive: hard links can't cross drives. The loader reads mods/ beside the exe.
PEERS="$(dirname "$GAME")/mp_online_peers"
LINKED=("Machine Party.exe" "Machine Party.pck" libaudio_gate.windows.release.x86_64.dll
  libgodotsteam.windows.template_release.x86_64.dll steam-multiplayer-peer.windows.template_release.x86_64.dll steam_api64.dll)
# Multiplayer errors the game logs with no mod at all (van,van, 2026-10-29): a minigame node's path
# reaching a peer before it loads or after it leaves, a despawn of a node this peer never spawned (a
# minigame's teardown), and minigame_end_state.gd:28 sending update_playlist_state_rpc 1 of its 3 arguments.
# Extended's relay (mp8_net.gd) logs the first of these its own way; any other relay error fails.
KNOWN='\[MP8\] relay: no node Game/Minigame/|Node not found: "Game/Minigame/|Parameter "node" is null\.|Failed to get path from RPC: Game/Minigame/|Failed to get cached node from peer|Invalid packet received\. Requested node was not found\.|Condition "!pinfo\.recv_nodes\.has\(net_id\)" is true|update_playlist_state_rpc.: Method expected 3 argument\(s\), but called with 1'

die() { echo "$1" >&2; exit "${2:-2}"; }

# A tasklist that fails counts as "running": the check must fail closed.
game_running() {
  local out
  out="$(tasklist //NH //FO CSV //FI "IMAGENAME eq Machine Party.exe" 2>&1)" || return 0
  case "$out" in *'"Machine Party.exe"'*) return 0 ;; esac
  return 1
}

roles_arg="${1:-}"
[[ "$roles_arg" =~ ^(ext|van|cl|extcl)(,(ext|van|cl|extcl))+$ ]] || die "usage: $0 <roles: ext|van|cl|extcl, host first, at least two> [--minigames=A,B|all] [--limit=S] [--spoof=<tag>] [--last=joined|spectator|refused:<Reason>] [--restyle=<i>:<outfit>@<s>]..."
shift
IFS=, read -r -a roles <<< "$roles_arg"
[ "${#roles[@]}" -le 8 ] || die "at most 8 peers, not ${#roles[@]}"
minigames=all
cap=""
limit=1200
spoof=""
last=joined
cast=""
window=""
take=""
extra=()
all=()
declare -A restyle=()
declare -A join_outfit=()
hold_extra=0
dhold=""
for a in "$@"; do
  case "$a" in
    --minigames=*) minigames="${a#--minigames=}" ;;
    --cap=*) cap="${a#--cap=}"; [[ "$cap" =~ ^[0-9]+$ ]] || die "--cap: seconds, not '$cap'" ;;
    --limit=*) limit="${a#--limit=}"; [[ "$limit" =~ ^[0-9]+$ ]] || die "--limit: seconds, not '$limit'" ;;
    --spoof=*) spoof="${a#--spoof=}"; [[ "$spoof" =~ ^[A-Za-z0-9.+-]+$ ]] || die "--spoof: a tag such as mp8-0.21, not '$spoof'" ;;
    --last=joined|--last=spectator|--last=refused:*) last="${a#--last=}" ;;
    --cast) cast=1 ;;
    --window=*) window="${a#--window=}"; [[ "$window" =~ ^[0-7]$ ]] || die "--window: a peer index 0-7, not '$window'" ;;
    --record=ddagrab:*.mkv|--record=movie:*/frame.png|--record=movie:*.avi) take="${a#--record=}" ;;
    --hold=*) hold_extra="${a#--hold=}"; [[ "$hold_extra" =~ ^[0-9]+$ ]] || die "--hold: seconds, not '$hold_extra'" ;;
    --dhold=*) dhold="${a#--dhold=}"; [[ "$dhold" =~ ^[0-9]+$ ]] || die "--dhold: seconds, not '$dhold'" ;;
    --restyle=*) r="${a#--restyle=}"; [[ "$r" =~ ^([0-7]):([a-z0-9_]*,[a-z0-9_]*,[a-z0-9_]+)@([0-9.]+)$ ]] || die "--restyle: <i>:<hat>,<glasses>,<suit>@<seconds>, not '$r'"; restyle[${BASH_REMATCH[1]}]="${BASH_REMATCH[2]}@${BASH_REMATCH[3]}" ;;
    --outfit=*) r="${a#--outfit=}"; [[ "$r" =~ ^([0-7]):([a-z0-9_]*,[a-z0-9_]*,[a-z0-9_]+)$ ]] || die "--outfit: <i>:<hat>,<glasses>,<suit>, not '$r'"; join_outfit[${BASH_REMATCH[1]}]="${BASH_REMATCH[2]}" ;;
    --all=*) IFS=, read -ra all <<< "${a#--all=}"; for e in "${all[@]}"; do [ -f "$e/mod.json" ] || die "--all: not a mod folder: '$e'"; done ;;
    --extra=*) IFS=, read -ra extra <<< "${a#--extra=}"; for e in "${extra[@]}"; do [ -f "$e/mod.json" ] || die "--extra: not a mod folder: '$e'"; done ;;
    --record=*) die "--record: ddagrab:<file.mkv>, movie:<dir>/frame.png or movie:<file.avi>, not '${a#--record=}'" ;;
    *) die "unknown option: $a" ;;
  esac
done

[ -z "$window" ] || [ "$window" -lt "${#roles[@]}" ] || die "--window=$window: there are only ${#roles[@]} peers"
[ -z "$take" ] || [ -n "$window" ] || die "--record needs --window: only the windowed peer is recorded"
[ ${#extra[@]} -eq 0 ] || [ -n "$window" ] || die "--extra needs --window: the mod goes to the windowed peer"
rec_kind="${take%%:*}"
rec_file="${take#*:}"
if [ -n "$take" ]; then
  # Absolute: the peer runs from its own folder, which the cleanup deletes.
  rec_file="$(cygpath -am "$rec_file")"
  [ ! -e "$rec_file" ] && [ ! -e "${rec_file%.mkv}.wav" ] || die "$rec_file (or its WAV) exists; a take is never overwritten"
  [ "$rec_kind" = movie ] && [ "${rec_file%.avi}" = "$rec_file" ] && [ -n "$(ls "$(dirname "$rec_file")" 2>/dev/null)" ] && die "$(dirname "$rec_file") is not empty; Movie Maker writes frame00000000.png onward into it"
  mkdir -p "$(dirname "$rec_file")" || die "could not make $(dirname "$rec_file")"
fi
# Physical pixels on the window's screen, the same for the window and ddagrab's crop.
WIN_X="${WIN_X:-64}"
WIN_Y="${WIN_Y:-64}"
# ddagrab's output index for the peer's screen, from DXGI's own list (two screens of one size can't be told
# apart by ddagrab's log): the primary is the output at 0, 0, the screen left of it ends at x 0.
if [ "$rec_kind" = ddagrab ]; then
  outputs="$(pwsh -NoProfile -File "$REPO/tools/dxgi_outputs.ps1" | tr -d '\r')" || die "tools/dxgi_outputs.ps1 failed"
  if [ "${MP_WINDOW_SCREEN:-}" = primary ]; then
    OUT_IDX="$(echo "$outputs" | awk '$2 == 0 && $3 == 0 {print $1; exit}')"
  else
    OUT_IDX="$(echo "$outputs" | awk '$4 == 0 && $3 < pb && $5 > 0 {print $1; exit}' pb="$(echo "$outputs" | awk '$2 == 0 && $3 == 0 {print $5}')")"
  fi
  [ -n "$OUT_IDX" ] || die "no DXGI output for the peer's screen; outputs: $outputs (MP_WINDOW_SCREEN=primary records on the primary)"
  # The game is DPI-aware at the primary's scale only: on a screen scaled otherwise Windows stretches its
  # window as a bitmap, so the take is neither 1:1 nor where the crop is, while every check still passes.
  dpi_of() { echo "$outputs" | awk -v i="$1" '$1 == i {print $6}'; }
  primary_idx="$(echo "$outputs" | awk '$2 == 0 && $3 == 0 {print $1; exit}')"
  [ "$(dpi_of "$OUT_IDX")" = "$(dpi_of "$primary_idx")" ] || die "ddagrab: output $OUT_IDX is at $(dpi_of "$OUT_IDX") dpi, the primary at $(dpi_of "$primary_idx"); a take there would be stretched. Record with --record=movie:<dir>/frame.png, or MP_WINDOW_SCREEN=primary for a ddagrab take on the primary"
fi

# Git Bash's python is often the Store's stub; the installer's copy is under LOCALAPPDATA.
find_python() {
  local p
  for p in "$LOCALAPPDATA"/Programs/Python/Python3*/python.exe; do [ -x "$p" ] && echo "$p" && return; done
  command -v py >/dev/null && echo py && return
  command -v python
}
# A WINDOW line from net_peer, against its screen's origin (Godot puts the desktop's top-left screen at 0, 0):
# the window must be 960x540 at (WIN_X, WIN_Y) on it, where ddagrab crops.
window_in_place() {
  [[ "$1" =~ at\ \(([-0-9]+),\ ([-0-9]+)\)\ pos=\(([-0-9]+),\ ([-0-9]+)\)\ size=\(960,\ 540\) ]] \
    && [ $((BASH_REMATCH[3] - BASH_REMATCH[1])) = "$WIN_X" ] && [ $((BASH_REMATCH[4] - BASH_REMATCH[2])) = "$WIN_Y" ]
}
names=() outfits=()
if [ -n "$cast" ]; then
  [ -f "$REPO/tools/trailer_cast/trailer.json" ] || die "--cast: tools/trailer_cast is not in this clone (the trailer's tools are not published)"
  # One "name|hat,glasses,suit" line a seat; the cast's "none" is the game's empty id.
  mapfile -t cast_rows < <("$(find_python)" -c 'import json,sys
for c in json.load(open(sys.argv[1]))["cast"]:
    g = "" if c["glasses"] == "none" else c["glasses"]
    print("%s|%s,%s,%s" % (c["long"], c["hat"], g, c["suit"]))' "$(cygpath -w "$REPO/tools/trailer_cast/trailer.json")" | tr -d '\r')
  [ "${#cast_rows[@]}" -ge "${#roles[@]}" ] || die "--cast: trailer.json has ${#cast_rows[@]} cast rows for ${#roles[@]} peers"
  for r in "${cast_rows[@]}"; do names+=("${r%%|*}"); outfits+=("${r#*|}"); done
  [ -f "$REPO/mods/more_cosmetics/mod.json" ] || die "--cast: mods/more_cosmetics not found"
fi

[ -f "$GAME/Machine Party.exe" ] || die "game not found at $GAME (set MP_GAME_DIR, or put MP_GAME_DIR=\"<folder>\" in tools/local.env)"
echo "game: $GAME"
game_running && die "Machine Party is running (or tasklist failed); not touching it. Close the game first." 3
record="$GAME/Machine Party.pck.modloader.json"
want="$(grep -o '"patched_size": *[0-9]*' "$record" 2>/dev/null | grep -o '[0-9]*$')"
have="$(stat -c %s "$GAME/Machine Party.pck")"
[ -n "$want" ] && [ "$have" = "$want" ] || die "Machine Party.pck is $have bytes, the loader's record says ${want:-nothing}: the loader isn't in the pck. Rerun MachinePartyModLoader.exe."
tag=""
for i in "${!restyle[@]}"; do [ "$i" -lt "${#roles[@]}" ] && [[ "${roles[$i]}" == *cl ]] || die "--restyle=$i: peer $i needs a cl or extcl role"; done
if [[ " ${roles[*]} " == *" ext"* ]]; then
  [ -n "$MP8" ] && [ -f "$MP8/mod.json" ] && [ -f "$MP8/mp8_support_overlay.zip" ] || die "ext peers: set MP_MP8_BUILD to a build (extended/dist/<build>/mp8_support)"
  tag="$(grep -o '"mod_tag": *"[^"]*"' "$MP8/BUILDINFO.json" | grep -o 'mp-extended-[0-9.]*')"
  [ -n "$tag" ] || die "no mod_tag in $MP8/BUILDINFO.json"
fi

# Only peers this runner started: matched by their folder, never by the image name the owner's game shares.
stop_peers() {
  pwsh -NoProfile -Command "Get-Process 'Machine Party' -ErrorAction SilentlyContinue | Where-Object { \$_.Path -like '$(cygpath -w "$PEERS")\\*' } | Stop-Process -Force" 2>/dev/null
}
remove_peers() {
  [ -d "$PEERS" ] && rm -rf "${PEERS:?}"
  for n in 1 2 3 4 5 6 7 8; do
    [ -d "$APPDATA/MachinePartyNetPeer$n" ] && rm -rf "${APPDATA:?}/MachinePartyNetPeer${n:?}"
  done
}
# A killed run's peers and user dirs are removed first (its processes would have failed game_running above).
[ -d "$PEERS" ] && echo "removing leftover peers in $PEERS"
remove_peers
run_id="$(date +%Y%m%d-%H%M%S)_${roles_arg//,/-}"
out="$LOGS/$run_id"
mkdir -p "$out" || die "could not make $out"
before="$(md5sum "$SAVES"/*.save "$SAVES"/*.json 2>/dev/null)"
[ -n "$before" ] || die "no saves found in $SAVES"

cleanup() {
  [ -n "$rec_pid" ] && { touch "$out/stop_rec"; wait "$rec_pid" 2>/dev/null; }
  rec_pid=""
  stop_peers
  remove_peers
}
rec_pid=""
trap cleanup EXIT

for i in "${!roles[@]}"; do
  d="$PEERS/p$i"
  mkdir -p "$d/mods" || die "could not make $d"
  for f in "${LINKED[@]}"; do ln "$GAME/$f" "$d/$f" || die "could not link $f into $d (same drive as the game?)"; done
  n=$((i + 1))
  printf '[application]\n\nconfig/use_custom_user_dir=true\nconfig/custom_user_dir_name="MachinePartyNetPeer%s"\n' "$n" > "$d/override.cfg"
  if [ "$i" = "$window" ]; then
    # Its fresh settings save says windowed, since the game's default is exclusive fullscreen over the whole
    # display (globals.gd load_settings, read key by key). The game still activates the window once at
    # startup, before any mod runs; no_focus keeps it from taking focus again once the owner clicks away.
    printf '\n[display]\n\nwindow/size/no_focus=true\nwindow/size/borderless=true\nwindow/size/always_on_top=true\n' >> "$d/override.cfg"
    mkdir -p "$APPDATA/MachinePartyNetPeer$n" && echo '{"fullscreen":false}' > "$APPDATA/MachinePartyNetPeer$n/machine_party_settings.save" \
      || die "could not write p$i's settings"
  fi
  # The user dir is fresh (remove_peers above): settings or a playlist saved by an earlier run would change this one.
  cp -r "$REPO/tools/selftest/net_peer" "$d/mods/" || die "could not install net_peer in $d"
  [[ "${roles[$i]}" == ext* ]] && { cp -r "$MP8" "$d/mods/$(basename "$MP8")" || die "could not install $MP8 in $d"; }
  [[ "${roles[$i]}" == *cl ]] && { cp -r "$REPO/mods/couch_lobby" "$d/mods/" || die "could not install couch_lobby in $d"; }
  [ -n "$cast" ] && { cp -r "$REPO/mods/more_cosmetics" "$d/mods/" || die "could not install more_cosmetics in $d"; }
  for e in "${all[@]}"; do cp -r "$e" "$d/mods/" || die "could not install $e in $d"; done
  if [ "$i" = "$window" ]; then
    for e in "${extra[@]}"; do cp -r "$e" "$d/mods/" || die "could not install $e in $d"; done
  fi
done
echo "peers: ${roles[*]} (host first) in $PEERS; playlist: $minigames; ${tag:+tag $tag; }${cast:+cast; }${window:+windowed p$window; }${take:+recording $take; }logs: $out"

seats=${#roles[@]}
hold=0
# A last joiner meant to be refused or seated as a spectator isn't waited for, but the lobby stays open
# long enough for it to try.
[ "$last" = joined ] || { seats=$((seats - 1)); hold=8; }
hold=$((hold + hold_extra))
read -r -a game_args <<< "${MP_GAME_ARGS:-}"
[ ${#game_args[@]} -gt 0 ] && echo "game args: ${game_args[*]}"
pids=()
for i in "${!roles[@]}"; do
  name="P$((i + 1))"
  [ -n "$cast" ] && name="${names[$i]}"
  if [ "$i" = 0 ]; then
    net="role=host;name=$name;seats=$seats;hold=$hold;minigames=$minigames;limit=$limit"
  else
    # Joiners go in seat order, a second and a half apart, so the last one really is last.
    net="role=join;name=$name;delay=$((3 + i * 3 / 2));limit=$limit"
  fi
  [ -n "$spoof" ] && [ "${roles[$i]}" = van ] && net="$net;spoof_tag=$spoof"
  [ -n "$cap" ] && net="$net;cap=$cap"
  [ -n "$dhold" ] && net="$net;dhold=$dhold"
  [ -n "$cast" ] && net="$net;outfit=${outfits[$i]}"
  [ -n "${join_outfit[$i]:-}" ] && net="$net;outfit=${join_outfit[$i]}"
  [ -n "${restyle[$i]:-}" ] && net="$net;restyle=${restyle[$i]}"
  args=(--headless)
  if [ "$i" = "$window" ]; then
    args=()
    net="$net;window=$WIN_X,$WIN_Y;mute_music"
    [ "$rec_kind" = ddagrab ] && net="$net;audio_rec=$(cygpath -m "${rec_file%.mkv}.wav")"
    [ "$rec_kind" = movie ] && args=(--write-movie "$(cygpath -m "$rec_file")" --fixed-fps 60)
    [ "$rec_kind" = movie ] && [ "${rec_file%.avi}" != "$rec_file" ] && args=(--write-movie "$(cygpath -m "$rec_file")" --fixed-fps 30)
  fi
  (cd "$PEERS/p$i" && MP_NET="$net" timeout $((limit + 60)) "./Machine Party.exe" "${args[@]}" "${game_args[@]}" > "$out/p${i}_stdout.txt" 2>&1) &
  pids+=($!)
done
if [ "$rec_kind" = ddagrab ]; then
  # ddagrab crops the desktop, so it records only while the peer's window is there: from the lobby's WINDOW
  # line, if it has the window in place, until the peer logs END (it waits a second before quitting), goes
  # back to the main menu, or is gone. ffmpeg quits cleanly on the loop's 'q'; timeout bounds it if this
  # runner is killed. Its start is logged against the peer's u= times, which align the WAV.
  res="$PEERS/p$window/mods/net_peer/result.txt"
  wpid="${pids[$window]}"
  for _ in $(seq 120); do [ "$(grep -c ' WINDOW ' "$res" 2>/dev/null)" -ge 2 ] && break; sleep 0.5; done
  if ! window_in_place "$(grep ' WINDOW ' "$res" 2>/dev/null | sed -n 2p)"; then
    echo "p$window's window was not in place in the lobby; not recording: $(grep ' WINDOW ' "$res" 2>/dev/null | sed -n 2p)" > "$out/ffmpeg.txt"
  else
    date +%s.%N > "$out/rec_start_unix.txt"
    { while [ ! -e "$out/stop_rec" ] && kill -0 "$wpid" 2>/dev/null && ! grep -qE ' (END |SCENE MainMenu)' "$res" 2>/dev/null; do sleep 0.2; done; echo q; } \
      | timeout $((limit + 90)) ffmpeg -hide_banner -loglevel warning \
      -f lavfi -i "ddagrab=output_idx=$OUT_IDX:draw_mouse=0:framerate=60:offset_x=$WIN_X:offset_y=$WIN_Y:video_size=960x540,hwdownload,format=bgra" \
      -c:v utvideo -pix_fmt gbrp "$rec_file" > "$out/ffmpeg.txt" 2>&1 &
    rec_pid=$!
  fi
fi
for p in "${pids[@]}"; do wait "$p" 2>/dev/null; done
if [ -n "$rec_pid" ]; then
  touch "$out/stop_rec"
  wait "$rec_pid" 2>/dev/null
  rec_pid=""
fi

fails=0
fail() { echo "FAIL $1"; fails=$((fails + 1)); }
if [ -n "$window" ]; then
  win_line="$(grep ' WINDOW ' "$PEERS/p$window/mods/net_peer/result.txt" 2>/dev/null | tail -1)"
  if window_in_place "$win_line"; then
    echo "PASS p$window's window at ($WIN_X, $WIN_Y) on its screen, 960x540${OUT_IDX:+, ddagrab output $OUT_IDX}"
  else
    fail "p$window's window was not at ($WIN_X, $WIN_Y) 960x540 on its screen: ${win_line:-no WINDOW line}${rec_kind:+ (nothing was recorded unless the lobby's line was in place; check the take's frames)}"
  fi
fi
if [ "$rec_kind" = ddagrab ]; then
  [ -s "$rec_file" ] && echo "PASS recorded $rec_file (ffmpeg's log: $out/ffmpeg.txt)" || { fail "ddagrab wrote no take; $out/ffmpeg.txt:"; cat "$out/ffmpeg.txt"; }
  [ -s "${rec_file%.mkv}.wav" ] && echo "PASS the peer's sound in ${rec_file%.mkv}.wav" || fail "no ${rec_file%.mkv}.wav from the peer"
elif [ "$rec_kind" = movie ] && [ "${rec_file%.avi}" != "$rec_file" ]; then
  [ -s "$rec_file" ] && echo "PASS Movie Maker's take in $rec_file" || fail "Movie Maker wrote no $rec_file"
elif [ "$rec_kind" = movie ]; then
  [ -s "$(dirname "$rec_file")/frame00000000.png" ] && echo "PASS Movie Maker's take in $(dirname "$rec_file") (pack it with tools/trailer_pack.sh)" || fail "Movie Maker wrote no frames in $(dirname "$rec_file")"
fi
joined=()
for i in "${!roles[@]}"; do
  r="$PEERS/p$i/mods/net_peer/result.txt"
  if [ -f "$r" ]; then cp "$r" "$out/p${i}_result.txt"; else fail "p$i (${roles[$i]}) wrote no result"; continue; fi
  if [ "$i" -gt 0 ]; then
    want_join=joined
    [ "$i" = $(( ${#roles[@]} - 1 )) ] && want_join="$last"
    if grep -q " JOINED SPECTATOR" "$r"; then saw=spectator
    elif grep -q " JOINED" "$r"; then saw=joined
    elif grep -q " REFUSED" "$r"; then saw="refused:$(grep -o ' REFUSED [A-Za-z0-9_]*' "$r" | head -1 | cut -d' ' -f3)"
    else saw=nothing; fi
    [ "$saw" = "$want_join" ] && echo "PASS p$i (${roles[$i]}) join: $saw" || fail "p$i (${roles[$i]}) join: $saw, expected $want_join"
  fi
  # The game's teardown logs errors of its own, so each log is cut at the first sign: the end, the host
  # leaving, this peer's refusal, or a peer leaving once a minigame has loaded (a refused joiner leaves
  # before any load, so the match after it is still checked). Refused and spectating peers are checked
  # too: a call sent before the refusal lands on the refused vanilla peer.
  log="$(awk '{ print } /\[NETPEER\].* LOAD / { loaded = 1 } /\[NETPEER\].* (SCENE MainMenu|END |HOST_GONE|REFUSED )/ { exit } loaded && /\[NETPEER\].* PEER- / { exit }' "$out/p${i}_stdout.txt")"
  errs="$( { echo "$log" | grep -A1 '^ERROR' | grep -B1 'modules/multiplayer/' | grep '^ERROR'; echo "$log" | grep '^ERROR: \[MP8\] relay'; } )"
  bad="$(echo "$errs" | grep -v '^$' | grep -vE "$KNOWN")"
  [ -z "$bad" ] && echo "PASS p$i no multiplayer errors beyond the known ones ($(echo "$errs" | grep -c '^ERROR') known)" \
    || { fail "p$i multiplayer errors:"; echo "$bad" | sort | uniq -c | sort -rn | head -20; }
  [ "$i" -gt 0 ] && [ "$saw" != joined ] && continue
  joined+=("$i")
  # Peers cap a moment apart, so a client may see the host leave first.
  end="$(grep -o ' END .*' "$r" | head -1)"
  case "$end" in
    " END session over") echo "PASS p$i reached the session's end" ;;
    " END capped "*) echo "PASS p$i ran to the cap (${end# END })" ;;
    # A host whose only joiner was meant to be refused has no match to play.
    " END alone") [ "$i" = 0 ] && [ "$last" != joined ] && [ "${#roles[@]}" = 2 ] && echo "PASS p0 left alone, as expected" || fail "p$i was left alone" ;;
    " END host gone") grep -q " END capped " "$out/p${joined[0]}_result.txt" 2>/dev/null && echo "PASS p$i ran until the host's cap" || fail "p$i: the host left" ;;
    *) fail "p$i did not reach the session's end or the cap (${end:- no END})" ;;
  esac
done
if [ "${#joined[@]}" -ge 2 ]; then
  h="${joined[0]}"
  loads_h="$(grep -o ' LOAD .*' "$out/p${h}_result.txt")"
  scores_h="$(grep -o ' SCORES .*' "$out/p${h}_result.txt")"
  [ -n "$loads_h" ] || fail "the host loaded no minigame"
  for i in "${joined[@]:1}"; do
    [ "$(grep -o ' LOAD .*' "$out/p${i}_result.txt")" = "$loads_h" ] && echo "PASS p$i loaded what the host loaded ($(echo "$loads_h" | grep -c LOAD))" || fail "p$i loads differ from the host's"
    [ "$(grep -o ' SCORES .*' "$out/p${i}_result.txt")" = "$scores_h" ] && echo "PASS p$i scores match the host's at every briefing ($(echo "$scores_h" | grep -c SCORES); the last minigame's are not compared)" || fail "p$i scores differ from the host's"
  done
  # Each peer changes its own copy of Firearm Factory's bench room (zz_mp8v_bench_room_rpc): every Extended peer
  # that joined logs the same, the host too: its own relay calls run inside a client's RPC.
  room="$(grep -ho '\[MP8\] Firearm Factory 8p: room for .*' "$out"/p*_stdout.txt | sort -u)"
  all_ext=1; for i in "${joined[@]}"; do [[ "${roles[$i]}" == ext* ]] || all_ext=0; done
  if [ -z "$room" ] && [ "$all_ext" = 1 ] && [ "${#joined[@]}" -ge 5 ] && grep -q ' LOAD ManufactureGun ' "$out/p${h}_result.txt"; then
    fail "Firearm Factory at ${#joined[@]} Extended peers, but no peer logged its room"
  fi
  if [ -n "$room" ]; then
    for i in "${joined[@]}"; do
      [[ "${roles[$i]}" == ext* ]] || continue
      [ "$(grep -o '\[MP8\] Firearm Factory 8p: room for .*' "$out/p${i}_stdout.txt" | sort -u)" = "$room" ] && echo "PASS p$i changed its own Firearm Factory room" || fail "p$i did not change its Firearm Factory room as the others did: $room"
    done
  fi
  # NP_JAM's staged glance in Table Manners: the first seat staged empties its plate in time, the second is shot.
  # A room with a peer on the game alone keeps the game's own code, so its rows are not compared.
  if [ "${NP_JAM:-}" = 1 ] && [ "$all_ext" = 1 ] && grep -q ' LOAD GreenPea ' "$out/p${h}_result.txt"; then
    tm_h="$(grep -o ' TM shows .*' "$out/p${h}_result.txt")"
    read -r jam shot < <(grep -o ' TM staged seats .*' "$out/p${h}_result.txt" | head -1 | grep -oE '[0-9]+' | tr '\n' ' '; echo)
    [ -n "$jam" ] && [ -n "$tm_h" ] || fail "the host staged no glance in Table Manners: $(grep -o ' TM .*' "$out/p${h}_result.txt" | tr '\n' '|')"
    if [ "${#joined[@]}" -ge 6 ] && [ -z "$shot" ]; then fail "only one player was staged at ${#joined[@]} players"; fi
    for i in "${joined[@]}"; do
      tm="$(grep -o ' TM shows .*' "$out/p${i}_result.txt")"
      [ -n "$tm" ] && [ "$tm" = "$tm_h" ] && echo "PASS p$i shows the staged glance as the host does:$tm" || fail "p$i shows '${tm:-nothing}' after the staged glance, the host '$tm_h'"
    done
    rows="$(echo "${tm_h# TM shows }" | sed 's/, /\n/g; s/ *$//' | sed 's/ *$//')"
    if [ -n "$jam" ]; then
      grep -qx "$jam:finished" <<< "$rows" && echo "PASS seat $jam finished in time and is alive, no blood" || fail "seat $jam should be finished, alive and clean:$tm_h"
    fi
    if [ -n "$shot" ]; then
      grep -qx "$shot:dead blood" <<< "$rows" && echo "PASS seat $shot was shot" || fail "seat $shot should be shot:$tm_h"
    fi
  fi
  # net_peer's PROBE lines: each Extended peer's own copy of the minigame after its start, the host's included.
  if [[ "${roles[$h]}" == ext* ]]; then
    probe_h="$(grep -o ' PROBE .*' "$out/p${h}_result.txt")"
    # A release build prints nothing for a script error, so a host with no PROBE line fails rather than passing unread.
    if [ -z "$probe_h" ] && grep -qE ' LOAD (ManufactureGun|SpineBreaker) ' "$out/p${h}_result.txt"; then
      fail "the host loaded Firearm Factory or Spine Breaker but logged no PROBE"
    fi
    for i in "${joined[@]:1}"; do
      [[ "${roles[$i]}" == ext* ]] && [ -n "$probe_h" ] || continue
      [ "$(grep -o ' PROBE .*' "$out/p${i}_result.txt")" = "$probe_h" ] && echo "PASS p$i's minigame state matches the host's ($(echo "$probe_h" | grep -c PROBE) probes)" || fail "p$i's minigame state differs from the host's: $(grep -o ' PROBE .*' "$out/p${i}_result.txt" | tr '\n' '|') host: $(echo "$probe_h" | tr '\n' '|')"
    done
    # Spine Breaker's devices: each spot the host logs placing one at is where its own device stands.
    while read -r spot; do
      [ -n "$spot" ] || continue
      echo "$probe_h" | grep -qF "$spot" && echo "PASS the host's Spine Breaker device stands where it was placed, $spot" || fail "the host placed a Spine Breaker device at $spot, but its device is not there: $(echo "$probe_h" | grep SpineBreaker | tr '\n' '|')"
    done < <(grep -o 'Spine Breaker: device [0-9]* placed at ([^)]*)' "$out/p${h}_stdout.txt" | grep -o '([^)]*)')
  fi
fi

# Better Couch Lobby's online outfits: who sent to whom, and what each peer's match wore.
declare -A role_of=()
for i in "${!roles[@]}"; do
  me="$(grep -o ' ME [0-9]*' "$out/p${i}_result.txt" 2>/dev/null | head -1 | cut -d' ' -f3)"
  [ -n "$me" ] && role_of[$me]="${roles[$i]}"
done
for i in "${!roles[@]}"; do
  while read -r to; do
    [ -n "$to" ] || continue
    [[ "${role_of[$to]:-?}" == *cl ]] && echo "PASS p$i sent its outfit to $to (${role_of[$to]})" || fail "p$i sent its outfit to $to, a ${role_of[$to]:-unknown} peer without couch_lobby"
  done < <(grep -o '\[CouchLobby\] outfit sent to [0-9]*' "$out/p${i}_stdout.txt" | grep -o '[0-9]*$')
  while read -r to; do
    [ -n "$to" ] || continue
    [ "$i" = 0 ] && [[ "${role_of[$to]:-?}" != *cl ]] && echo "PASS the host passed the room's outfits on to $to (${role_of[$to]:-unknown})" || fail "p$i passed the room's outfits on to $to (${role_of[$to]:-unknown}); only the host may, only to a peer without couch_lobby"
  done < <(grep -o '\[CouchLobby\] room outfits relayed to [0-9]*' "$out/p${i}_stdout.txt" | grep -o '[0-9]*$')
done
for i in "${!restyle[@]}"; do
  want="${restyle[$i]%@*}"
  grep -q " RESTYLE $want ok=true" "$out/p${i}_result.txt" 2>/dev/null || { fail "p$i did not pick $want in the lobby: $(grep -o ' RESTYLE .*' "$out/p${i}_result.txt" 2>/dev/null)"; continue; }
  id="$(grep -o ' ME [0-9]*' "$out/p${i}_result.txt" | head -1 | cut -d' ' -f3)"
  # The picker's first lobby line after its pick lists who was in the room then (joins are 1.5 s apart).
  at_pick="$(sed -n '/ RESTYLE /,$p' "$out/p${i}_result.txt" | grep ' OUTFITS lobby ' | head -1)"
  for j in "${joined[@]}"; do
    seen="$(grep -o ' OUTFITS match .*' "$out/p${j}_result.txt" | head -1 | tr ' ' '\n' | grep "^$id:" | cut -d: -f2)"
    jid="$(grep -o ' ME [0-9]*' "$out/p${j}_result.txt" | head -1 | cut -d' ' -f3)"
    if [[ "${roles[$j]}" == *cl ]]; then
      [ "$seen" = "$want" ] && echo "PASS p$j's match has p$i's picked outfit ($want)" || fail "p$j's match has p$i as '${seen:-nothing}', not the picked $want"
    elif [[ "${roles[0]}" == *cl ]]; then
      # A host with the mod passes picks on to a peer without it; one that joins after a joiner's pick gets the
      # host's view of the room in the game's own join data. The host picks only after the last join.
      how="passed on by the host"
      [ "$i" != 0 ] && [ -n "$at_pick" ] && [ -n "$jid" ] && ! grep -q " $jid:" <<< "$at_pick" && how="joining after the pick, from the host's join data"
      [ "$seen" = "$want" ] && echo "PASS p$j (${roles[$j]}) has p$i's pick at the match, $how ($want)" || fail "p$j (${roles[$j]}) has p$i as '${seen:-nothing}' at the match, not the pick $want ($how)"
      # Its lobby redrew the slot: the last lobby line has the pick, and the slot shows its hat.
      last_lobby="$(grep -o ' OUTFITS lobby .*' "$out/p${j}_result.txt" | tail -1)"
      grep -qF " $id:$want[${want%%,*}]" <<< "$last_lobby" && echo "PASS p$j (${roles[$j]})'s lobby slot shows p$i's pick ($want)" || fail "p$j (${roles[$j]})'s last lobby line doesn't show p$i's pick $want:$last_lobby"
    else
      [ -n "$seen" ] && [ "$seen" != "$want" ] && echo "PASS p$j (${roles[$j]}) keeps p$i's join outfit ($seen)" || fail "p$j (${roles[$j]}) has p$i as '${seen:-nothing}'; expected the join outfit"
    fi
  done
done
# A misspelt name or count would leave the burst out and the final pick's checks green without it.
if [ -n "${NP_RESTYLE_BURST:-}" ]; then
  bc="${NP_RESTYLE_BURST##*:}"
  [[ "$bc" =~ ^[1-9][0-9]*$ ]] && grep -qE " RESTYLE_BURST picked=$bc of $bc\r?$" "$out"/p*_result.txt 2>/dev/null \
    && echo "PASS ${NP_RESTYLE_BURST%%:*} made all $bc picks of the burst" \
    || fail "NP_RESTYLE_BURST=$NP_RESTYLE_BURST: no peer made every pick of it ($(grep -ho ' RESTYLE_BURST .*' "$out"/p*_result.txt 2>/dev/null | head -1))"
fi

after="$(md5sum "$SAVES"/*.save "$SAVES"/*.json 2>/dev/null)"
[ "$before" = "$after" ] || { fail "a save of the owner's changed:"; diff <(echo "$before") <(echo "$after"); }
echo "DONE fails=$fails  logs: $out"
[ "$fails" = 0 ]
