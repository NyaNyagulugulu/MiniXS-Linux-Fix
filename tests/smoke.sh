#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
t=$(mktemp -d); trap 'rm -rf -- "$t"' EXIT
bash -n run.sh
bash -n tools/watch-vram.sh
node --check tools/save.cjs
node --check tools/undo-tourist.cjs
if ALLOW_SEQUENCE_EXPERIMENT=0 node tools/save.cjs reset-sequence missing "$t/out" 2>"$t/warning"; then exit 1; fi
grep -q 'Disabled by default' "$t/warning"
test ! -e "$t/out"
mkdir "$t/source"
echo fixture >"$t/source/0"
python3 tools/snapshot.py "$t/source" "$t/copy"
cmp "$t/source/0" "$t/copy/0"
if python3 tools/snapshot.py "$t/source" "$t/copy" 2>/dev/null; then exit 1; fi
printf '%s\n' 'MXS-202' 'Xid (PCI:0000:01:00): 109' 'times between presents longest 154.3;' | python3 tools/diagnose.py - >"$t/report"
grep -qx 'Xid 109 1' "$t/report"; grep -q '154.3' "$t/report"
export MINIXS_EXE="$t/Test App.exe" GAME_EXE="$t/Title.exe"
touch "$MINIXS_EXE" "$GAME_EXE"
./run.sh --dry-run >"$t/command"
! grep -q LARP_PIPELINE_ON_DEMAND "$t/command" || exit 1
PIPELINES=patched ./run.sh --dry-run | grep -q LARP_PIPELINE_ON_DEMAND=1
PIPELINES=safe FPS=144 FG=2x ./run.sh --dry-run >"$t/safe"
for param in LARP_FRAME_RATE=30 LARP_FRAME_GENERATION=off; do
  grep -qw "$param" "$t/safe"
done
for bad in LARP_PRESENT_WAIT LARP_NVIDIA_SHADOW_REPLACE LARP_LATE_LIST_LIMIT; do
  ! grep -Eq -- "--set '?$bad=" "$t/safe" || exit 1
  ! grep -Eq -- "--set '?$bad=" "$t/command" || exit 1
done
bash tests/bootstrap.sh
echo 'Smoke tests passed'
