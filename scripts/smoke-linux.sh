#!/usr/bin/env bash
# Play test: boots the built game under Xvfb with the software Vulkan driver (lavapipe),
# drives it on the runtime's control pipe like a person (A taps, the pointer, button
# presses), photographs every screen, and writes the fps/frame-time report.
# The runtime recreates its control pipe itself (unlink + mkfifo), so the writer connects
# only after the pipe appears.
set -uo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$HERE"
ID=$(python3 -c 'import json; print(json.load(open("game.json"))["id"])')
[ -x "$HERE/play/wii-recomp" ] || { echo "Build play/ first (scripts/setup-linux.sh)"; exit 1; }

mkdir -p smoke
rm -f smoke/shot-*.ppm smoke/shot-*.png smoke/run.log smoke/control smoke/route.txt

export DISPLAY=:99
Xvfb :99 -screen 0 1280x720x24 > smoke/xvfb.log 2>&1 &
XVFB_PID=$!
trap 'kill "${GAME_PID:-}" "$XVFB_PID" "${WRITER_PID:-}" 2>/dev/null || true' EXIT
# Wait for the display to take connections: the game's window system setup (glfwInit)
# fails at once ("stop: no window system") if it runs before Xvfb is listening.
python3 - <<'EOF'
import socket, sys, time
for _ in range(150):
    try:
        s = socket.socket(socket.AF_UNIX)
        s.connect('/tmp/.X11-unix/X99')
        s.close()
        sys.exit(0)
    except OSError:
        time.sleep(0.2)
sys.exit(1)
EOF
[ $? -eq 0 ] || { echo "FAIL: Xvfb did not start (see smoke/xvfb.log)"; exit 1; }

ICD=$(ls /usr/share/vulkan/icd.d/lvp_icd*.json 2>/dev/null | head -1 || true)
[ -n "$ICD" ] && export VK_ICD_FILENAMES="$ICD"

export WII_RECOMP_MUTE=1
export WII_RECOMP_SCALE=1
# Let every picture through and show it as soon as it is drawn: on the software Vulkan
# driver the game's 60 Hz pacing otherwise holds the whole game in slow motion.
export WII_RECOMP_FRAMES_UNHELD=1
export WII_RECOMP_SHOW_AT_ONCE=1
export WII_RECOMP_FPS_LOG=1
export WII_RECOMP_FRAME_LOG=1
export WII_RECOMP_ACTIVITY=1
PIPE_PATH="$HERE/smoke/control"
export WII_RECOMP_CONTROL="$PIPE_PATH"

CAP=${SMOKE_CAP:-1500}

# A placeholder with a valid Dolphin-style pack name: the HD loader counts it when the
# first texture is decoded, proving the hook is in the built runtime. Made before the
# game starts so it exists by the first texture.
mkdir -p play/mods/textures
: > "play/mods/textures/tex1_128x128_0123456789abcdef_14.png"

timeout -k 10 "${CAP}s" bash -c 'cd play && exec ./wii-recomp "games/'"$ID"'.wrd"' > smoke/run.log 2>&1 &
GAME_PID=$!

route() { echo "$(date +%s) $*" >> smoke/route.txt; }

(
  for i in $(seq 1 120); do [ -p "$PIPE_PATH" ] && break; sleep 1; done
  # Read-write, so this end never blocks or SIGPIPEs if the game stops reading.
  exec 9<>"$PIPE_PATH"
  route "pipe open"
  n=1
  shot() { printf 'shot %s/smoke/shot-%02d.ppm\n' "$HERE" "$n" >&9; route "shot $n ($1)"; n=$((n + 1)); }
  key() { echo "press $1" >&9; route "press $1"; sleep "${2:-4}"; }
  pointer() { echo "pointer $1 $2" >&9; route "pointer $1 $2"; sleep 2; }
  # The title screen is drawn in 3D: the runtime's per-second line ("second N: D draws,
  # C copies, S to screen") has thousands of draws a picture there. The strap notice and
  # the menus before it are a handful.
  title_up() {
    awk '/^second [0-9]+: / { n=$2+0; d=$3+0; s=$7+0; if (n >= 16 && s >= 5 && d / s >= 1000) hit=1 } END { exit !hit }' smoke/run.log 2>/dev/null
  }

  # 1. Power-on: the strap notice clears itself, and the title screen is the first 3D scene
  #    the run draws (thousands of draws a picture in the runtime's per-second line). Take
  #    the notice's picture, then wait for the title instead of guessing its time.
  sleep 12
  shot "boot"
  waited=0
  while [ "$waited" -lt 80 ] && ! title_up; do sleep 2; waited=$((waited + 2)); done
  route "title scene after $((12 + waited)) s"
  shot "title"
  sleep 2
  shot "title-2"

  # 2. The title screen asks for A and B held together. Its 3D scene compiles shaders for
  #    a couple of seconds after it first draws, so press the chord once it has settled.
  sleep 2
  echo "hold a" >&9; echo "hold b" >&9
  route "hold a + b (title)"
  sleep 1
  echo "release a" >&9; echo "release b" >&9
  sleep 6
  shot "after-ab-1"
  sleep 8
  shot "after-ab-2"

  # 3. File select: six planet slots. Point at slot 1 (the front-left planet; the hand sits
  #    at the middle of the screen for pointer 0 0 and reaches the planet at -0.22 0.15).
  #    A opens "Create a game file on this planet?"; Yes is the right-hand button.
  pointer -0.22 0.15
  shot "file-slot-1"
  key a 6
  pointer 0.00 0.00
  shot "dialog"
  pointer 0.18 0.50
  shot "dialog-yes"
  key a 5
  sleep 4
  shot "after-yes"

  # 4. "Select an icon." has four faces (Mario, Luigi, Toad, Peach) and a Mii button: point
  #    at Mario's (the first face, near (166, 135) of the 640x456 picture; the hand sits at
  #    (326, 289) for pointer 0 0) and press A. The game asks "Do you want to use this
  #    icon?": Yes is the right-hand button.
  pointer -0.45 -0.71
  shot "icon-hover"
  key a 5
  pointer 0.22 0.31
  shot "icon-yes"
  key a 5
  sleep 4
  shot "after-icon"

  # 5. Back on the file select, select the new file (planet 1) and then point at "Play with
  #    this File" in the bottom-right corner (a few spots across the button; a press off
  #    the button does nothing).
  pointer -0.22 0.15
  shot "file-again"
  key a 5
  shot "panel"
  for spot in "0.35 0.55" "0.45 0.58" "0.55 0.60" "0.45 0.68" "0.55 0.70" "0.35 0.68"; do
    set -- $spot
    pointer "$1" "$2"
    shot "play-hover-$1-$2"
    key a 5
    shot "play-click-$1-$2"
  done

  # 6. The prologue: A taps with a picture each, so every scene is on the record.
  for step in $(seq 1 14); do
    key a 8
    shot "opening-$step"
  done

  # 7. In play: A jumps, the stick walks, B shoots Star Bits at the pointer and a shake spins.
  pointer 0.00 0.00
  echo "hold a" >&9; route "hold a (jump)"; sleep 7; shot "play-jump-1"; sleep 7; shot "play-jump-2"; echo "release a" >&9
  echo "nunchuk stick 0 1" >&9; route "nunchuk stick forward"; sleep 5; shot "play-walk-1"; sleep 5; shot "play-walk-2"; echo "nunchuk stick 0 0" >&9
  pointer 0.35 0.00
  key b 3
  shot "play-starbits"
  echo "shake" >&9; route "shake (spin)"; sleep 3; shot "play-spin"

  # 8. More A taps in case a dialog or a scene change is still in the way.
  for step in $(seq 1 8); do
    key a 9
    shot "more-$step"
  done

  echo "power" >&9
  route "power"
) &
WRITER_PID=$!

wait "$WRITER_PID" 2>/dev/null || true
for i in $(seq 1 20); do kill -0 "$GAME_PID" 2>/dev/null || break; sleep 1; done
kill "$GAME_PID" 2>/dev/null || true
wait "$GAME_PID" || true

echo "--- run log highlights:"
grep -aE "drive:|title |running from|vi:|panic|fatal|crash|stop:" smoke/run.log | head -30 || true
echo "--- last lines:"
tail -n 8 smoke/run.log || true
for ppm in smoke/shot-*.ppm; do
  [ -f "$ppm" ] && python3 scripts/ppm2png.py "$ppm"
done
{
  grep -a '^fps ' smoke/run.log | awk '{ v=$2+0; s+=v; n++; if (n==1 || v<min) min=v; if (v>max) max=v } END { if (n) printf "frames per second (FPS_LOG, %d s): avg %.1f, min %.1f, max %.1f\n", n, s/n, min, max; else print "fps: no FPS_LOG lines in the log" }'
  grep -a '^frame ' smoke/run.log | awk '{ print $2+0 }' | sort -n > smoke/frame-times.txt
  awk 'NR==1 { min=$1 } { a[NR]=$1; s+=$1 } END { if (NR) { p95=a[int(NR*0.95)]; if (p95=="") p95=a[NR]; printf "frame time (FRAME_LOG, %d frames): avg %.2f ms, p95 %.2f ms, max %.2f ms\n", NR, s/NR, p95, a[NR] } else print "frame time: no FRAME_LOG lines in the log" }' smoke/frame-times.txt
  printf 'slow frames over 20 ms: %s\n' "$(grep -ac '^slow frame ' smoke/run.log || true)"
  grep -a '^second ' smoke/run.log | awk '{ d=$3; s=$7; if (s > 0) r=d/s; else r=0; n++; sum+=r; if (n==1 || r>peak) peak=r; if (r >= 1000) busy++ } END { if (n) printf "draws per displayed frame (ACTIVITY): avg %.0f, peak %.0f; seconds at 1000+: %d\n", sum/n, peak, busy+0 }'
  grep -a '^second ' smoke/run.log | awk '{ d=$3+0; s=$7+0; if (s >= 5 && d / s >= 12000) n++ } END { printf "in-game seconds (>=12000 draws a displayed frame): %d\n", n+0 }'
} | tee smoke/fps.txt
if grep -aqE "game panic|game fatal error" smoke/run.log; then
  echo "FAIL: the game reported an error (see smoke/run.log)"
  exit 1
fi
grep -q '^frames per second' smoke/fps.txt || { echo "FAIL: no fps report was written"; exit 1; }
grep -q 'textures: 1 replacement(s) in mods/textures' smoke/run.log || { echo "FAIL: the HD texture loader was not called"; exit 1; }
# The save file on planet 1 was written by the new-file route.
grep -aq 'ios open /title/00010000/524d4745/data/GameData.bin -> ok' smoke/run.log || { echo "FAIL: the new save file was not written (see smoke/run.log)"; exit 1; }
# In game: the Star Festival world draws far more a picture than the menus do (the six-planet
# file select is 2,500-9,000 draws a displayed frame, the world 25,000-40,000), so a run
# that never left the menus fails here.
INGAME=$(grep -a '^second ' smoke/run.log | awk '{ d=$3+0; s=$7+0; if (s >= 5 && d / s >= 12000) n++ } END { print n+0 }')
[ "$INGAME" -ge 20 ] || { echo "FAIL: the play test never got into the game ($INGAME in-game seconds)"; exit 1; }
SHOTS=$(ls smoke/shot-*.png 2>/dev/null | wc -l)
echo "Screenshots written: $SHOTS"
[ "$SHOTS" -gt 0 ] || exit 1
