#!/usr/bin/env bash
# Play one Quick Race without a window on Linux and capture the menus, battle, result and replay.
# The button timings are for the US disc (SLUS-20189, NTSC). Other editions need their own.
set -euo pipefail

fail() { printf '%s\n' "$*" >&2; exit 1; }
if [[ $# -lt 2 || $# -gt 3 ]]; then
    cat >&2 <<'HELP'
Test-QuickRace.sh DISC DATA_DIR [OUTPUT_DIR]

DATA_DIR is the folder used with AppRun --data-dir. Run AppRun --prepare with the same disc first.
Set CXX if clang++ is not on PATH. OUTPUT_DIR must be new or empty.
HELP
    exit 2
fi
[[ -f $1 && -r $1 ]] || fail 'Choose a readable disc image.'
disc=$(realpath -- "$1")
data=$(realpath -- "$2")
output=${3:-"$data/qa/quick-race-$(date +%Y%m%d-%H%M%S)"}
# Select the build the way AppRun does: its pinned revisions, the slot of this disc, then the ready marker.
support=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
runner_revision=$(sed -n 's/^runner_revision=//p' "$support/AppRun")
[[ -n $runner_revision ]] || fail 'Unable to read the revisions in AppRun.'
# Use the checkout's patch fingerprint, the same backend name as AppRun.
key=$(python3 -B -I -c 'import runpy,sys; print(runpy.run_path(sys.argv[1])["backend_name"]())' \
    "$support/Run-PreparedWindows.py")
[[ $key =~ ^backend-[0-9a-f]{12}$ ]] || fail 'Unable to identify the patched backend.'
backend="$data/cache/setup/linux-$key"
prepare='Run --prepare with this disc and the AppRun of the same version first.'
[[ -f $backend/scripts/disc.py ]] || fail "No matching build in $data. $prepare"
identity=$(python3 -B -I "$support/Inspect-Disc.py" "$backend" "$disc")
read -r serial slot < <(python3 -c 'import json,sys; v=json.load(sys.stdin); print(v["serial"], v["runner_slot"])' <<<"$identity")
[[ $serial == SLUS-20189 ]] || fail "This route needs the US disc (SLUS-20189). This one is $serial."
runner="$backend/build/native-$slot/ps2run"
ready="$backend/build/native-$slot/.txrz-ready"
[[ -x $runner && -f $ready && $(<"$ready") == "$runner_revision" ]] || fail "The build for $serial is not ready. $prepare"
compiler=${CXX:-$(command -v clang++ || true)}
[[ -n $compiler ]] || fail 'Set CXX to a clang++ compiler.'
mkdir -p -- "$output"
output=$(realpath -- "$output")
contents=$(ls -A -- "$output")
[[ -z $contents ]] || fail "$output is not empty."

presses=(
    # Skip the opening, continue without a formatted card and pass the title.
    600:start:8 900:cross:8 1200:cross:8 1800:cross:8 2000:left:8 2150:cross:8 2700:start:8
    # Class A, TYPE-ST205, name, number plate, buy.
    2800:cross:8 3100:cross:8 3400:cross:8 3550:start:8 3700:cross:8 4000:start:8 4150:cross:8
    # Mode Select to Quick Race, then the default course, direction and shift assist.
    4450:right:8 4500:cross:8 4650:cross:8 4800:cross:8 4950:cross:8 5100:cross:8 5250:cross:8
    5400:cross:8 5550:cross:8
    # Accelerate without steering. The battle ends in a draw. Then choose Replay.
    5800:cross:1200 7500:down:8 7650:cross:8
)
captures=(4480 4650 4860 5100 5850 6000 6300 6600 6900 7050 7400 7600 7900 8200 8500 9000)
limit=$((captures[-1] + 30))
args=(--disc "$disc" --game-dir "$output" --no-record --ntsc --rtc 1700000000
    --memcard "$output/test-card.ps2" --frames "$limit" --frames-dir "$output/frames" --frame-every 0)
for press in "${presses[@]}"; do args+=(--press "$press"); done
for frame in "${captures[@]}"; do args+=(--frame-at "$frame"); done

mkdir -p -- "$output/frames"
# Start from a clean environment so that a player's PS2_ switches cannot change the run.
while IFS= read -r name; do unset "$name"; done < <(compgen -e | grep '^PS2_' || true)
export PS2_THREADS=0 PS2_LANGUAGE=1 PS2_EE_LIVE="$output/ee" PS2_VU_LIVE="$output/vu"
export PS2_EE_LIVE_REPEATED_INTERPRET=1 PS2_VU_LIVE_DRAIN=1
export PS2_EE_CXX="$compiler" PS2_VU_CXX="$compiler"
cd -- "$output"
"$runner" "${args[@]}" >"$output/runner.log" 2>&1 || fail "The runner failed. See $output/runner.log."
grep -qF "stopped after $limit frames" "$output/runner.log" || fail 'The guest did not reach the requested frame limit.'
for frame in "${captures[@]}"; do
    printf -v file '%s/frames/frame_%05d.ppm' "$output" "$frame"
    [[ -f $file && $(stat -c %s -- "$file") -gt 16 ]] || fail "Missing or incomplete capture at frame $frame."
done
echo "Capture complete. Review the battle, result and replay in $output/frames."
