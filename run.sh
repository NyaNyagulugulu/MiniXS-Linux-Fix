#!/usr/bin/env bash
set -euo pipefail
umask 077
: "${MINIXS_EXE:?Set MINIXS_EXE to your MiniXS executable}" "${GAME_EXE:?Set GAME_EXE to your title executable}"
export WINEPREFIX=${WINEPREFIX:-$HOME/.wine}
wine=${WINE_BIN:-wine}
[[ -f $MINIXS_EXE && -f $GAME_EXE && $WINEPREFIX = /* ]] || { echo 'Check executable paths and absolute Wine prefix' >&2; exit 2; }
exe=$(realpath "$MINIXS_EXE"); game=$(realpath "$GAME_EXE")
winpath() { printf 'Z:%s' "${1//\//\\}"; }
export LARP_GAME_DIR="$(winpath "$(dirname "$game")")"
export WINEDEBUG=${WINEDEBUG:--all}
export WINEDLLOVERRIDES=${WINEDLLOVERRIDES:-'dxgi,nvapi64=n;d3d12,d3d12core,d3dcompiler_47=n,b'}
export VKD3D_CONFIG=${VKD3D_CONFIG:-descriptor_heap}
# Restore the conservative baseline: no forced present-wait, no fallback shadow shader.
if [[ ${PIPELINES:-default} == safe ]]; then
  FPS=30 FG=off
fi
export VKD3D_DISABLE_EXTENSIONS=${VKD3D_DISABLE_EXTENSIONS:-VK_NV_raw_access_chains}
export DXVK_CONFIG=${DXVK_CONFIG:-'dxgi.hideNvidiaGpu = False'}
export DXVK_ENABLE_NVAPI=1 PROTON_ENABLE_NVAPI=1 LARP_LANGUAGE=${LARP_LANGUAGE:-zh-CN}
export __GL_SHADER_DISK_CACHE=1 __GL_SHADER_DISK_CACHE_SIZE=4294967296
args=("$(winpath "$exe")" play "$(winpath "$game")" --series-s --card-budget "${CARD_BUDGET:-7800}")
add() { local x; for x; do args+=(--set "$x"); done; }
add LARP_WINE_NO_SPARSE=1 LARP_CORES_BG=0 "LARP_FRAME_RATE=${FPS:-30}" \
    LARP_CONTROLS=auto LARP_PROMPTS=xbox LARP_MAP_MOUSE=0 \
    'LARP_TEXTURE_DETAIL=2 levels down' LARP_UPSCALER=dlss "LARP_FRAME_GENERATION=${FG:-off}" \
    "LARP_FRAME_GENERATOR=${GENERATOR:-dlss}" LARP_DYNAMIC_VRAM=1 LARP_HW_RT=0 \
    LARP_MAX_TEX_DIM=512 LARP_COPY_ENHANCED_BARRIER=0 LARP_SKIP_INTRO=1
case ${PIPELINES:-default} in
  default) ;;
  safe) ;;
  async) add LARP_COMPILE_ASYNC=1 LARP_PIPELINE_WAIT_MS=8 ;;
  patched) add LARP_SKIP_PIPELINE_WARMUP=1 LARP_PIPELINE_ON_DEMAND=1 ;;
  *) echo 'PIPELINES: safe, default, async or patched' >&2; exit 2 ;;
esac
if [[ ${1:-} == --dry-run ]]; then printf '%q ' "$wine" "${args[@]}"; echo; exit; fi
state=${XDG_STATE_HOME:-$HOME/.local/state}/minixs-linux-fix
mkdir -p "$state"
exec 9>"$state/run.lock"
flock -n 9 || { echo 'Another launcher instance is running' >&2; exit 73; }
log=$(mktemp "$state/run-$(date +%Y%m%d-%H%M%S)-XXXXXX.log")
echo "Log: $log"
if [[ ${PIPELINES:-default} == safe ]]; then
  # Safe mode also clears values left behind by in-game toggles on the next launch.
  shopt -s nullglob
  for ini in "$WINEPREFIX"/drive_c/users/*/AppData/Local/victory/data/*/settings.ini; do
    [[ -f $ini ]] || continue
    sed -i -E 's/^frame_generation = .*/frame_generation = off/; s/^frame_rate = .*/frame_rate = 30/' "$ini"
  done
fi
printf 'hub: profile=%s fps=%s fg=%s VKD3D_CONFIG=%s\n' "${PIPELINES:-default}" "${FPS:-30}" "${FG:-off}" "$VKD3D_CONFIG" >>"$log"
cd "$(dirname "$exe")"
exec "$wine" "${args[@]}" >>"$log" 2>&1
