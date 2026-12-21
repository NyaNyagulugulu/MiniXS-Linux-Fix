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
grep -q 'LARP_FRAME_RATE=60' "$t/command"
grep -q 'LARP_FRAME_GENERATION=2x' "$t/command"
grep -q 'LARP_FRAME_GENERATOR=mvfg' "$t/command"
grep -q 'LARP_FG_BACKEND=ngx' "$t/command"
grep -q 'LARP_FG_MIDFRAME=0' "$t/command"
grep -q 'LARP_D3D12_DRED=1' "$t/command"
grep -q 'LARP_FG_HUDLESS=0' "$t/command"
grep -q 'LARP_AMBIENT_ONCE=' run.sh
grep -q 'LARP_AMBIENT_SPECULAR=' run.sh
grep -q 'LARP_AMBIENT_AIR=' run.sh
grep -q 'LARP_AMBIENT_ALPHA=' run.sh
grep -q 'LARP_AMBIENT_ROOM_CAP=' run.sh
grep -q 'LARP_STREAM_BUDGET_MB=' run.sh
grep -q 'LARP_QUAD_VARIANT_WAIT=' run.sh
grep -q 'LARP_PIPELINE_CACHE_MAX_GB=' run.sh
grep -q 'LARP_SHADER_CACHE_MAX_GB=' run.sh
grep -q 'LARP_TEXTURE_DETAIL=1' "$t/command"
grep -q 'LARP_MAX_TEX_DIM=1024' "$t/command"
! grep -q 'LARP_COMPILE_ASYNC=1' "$t/command" || exit 1
! grep -q 'LARP_PIPELINE_WAIT_MS=8' "$t/command" || exit 1
! grep -q 'LARP_DRAWN_PIPELINE_LIMIT=0' "$t/command" || exit 1
! grep -q 'LARP_LATE_LIST_LIMIT=64' "$t/command" || exit 1
! grep -q 'LARP_ONE_QUEUE=1' "$t/command" || exit 1
grep -q 'VKD3D_CONFIG' run.sh
grep -q "LARP_DATA_DIR='C:\\\\users\\\\steamuser" run.sh || true
! grep -q LARP_PIPELINE_ON_DEMAND "$t/command" || exit 1
FG=off GENERATOR=mvfg ./run.sh --dry-run | grep -q LARP_FRAME_GENERATION=off
PIPELINES=patched ./run.sh --dry-run | grep -q LARP_PIPELINE_ON_DEMAND=1
bash tests/bootstrap.sh
echo 'Smoke tests passed'
