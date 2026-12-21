#!/usr/bin/env bash
set -euo pipefail
umask 077
: "${MINIXS_EXE:?Set MINIXS_EXE to your MiniXS executable}" "${GAME_EXE:?Set GAME_EXE to your title executable}"
export WINEPREFIX=${WINEPREFIX:-$HOME/.wine}
if [[ -d $WINEPREFIX/drive_c/users/steamuser/AppData/Local/victory/data ]]; then
  export LARP_DATA_DIR='C:\users\steamuser\AppData\Local\victory\data'
  export VICTORY_DATA_DIR="$LARP_DATA_DIR"
  export VICTORY_HOME='C:\users\steamuser\AppData\Local\victory-minixs'
  export LARP_CACHE_DIR='C:\users\steamuser\AppData\Local\victory-minixs\cache'
fi
wine=${WINE_BIN:-wine}
[[ -f $MINIXS_EXE && -f $GAME_EXE && $WINEPREFIX = /* ]] || { echo 'Check executable paths and absolute Wine prefix' >&2; exit 2; }
exe=$(realpath "$MINIXS_EXE"); game=$(realpath "$GAME_EXE")
winpath() { printf 'Z:%s' "${1//\//\\}"; }
export LARP_GAME_DIR="$(winpath "$(dirname "$game")")"
export WINEDEBUG=${WINEDEBUG:--all}
export WINEDLLOVERRIDES=${WINEDLLOVERRIDES:-'dxgi,nvapi64=n;d3d12,d3d12core,d3dcompiler_47=n,b'}
export VKD3D_CONFIG=${VKD3D_CONFIG:-descriptor_heap}
# Keep the 60 FPS baseline and retain frame generation, but use MiniXS's
# internal MVFG path instead of NVIDIA DLSS-G/Streamline. On this NVIDIA + Wine
# setup the driver remains at its 512 MiB shader-heap default; the prior
# DLSS-G path repeatedly ended in DXGI_ERROR_DEVICE_REMOVED (0x887A0005).
export LARP_FG_BACKEND=${LARP_FG_BACKEND:-ngx}
export LARP_FG_MIDFRAME=${LARP_FG_MIDFRAME:-0}
# Keep the HUD-less capture pass disabled in the safe profile.
export LARP_FG_HUDLESS=${LARP_FG_HUDLESS:-0}
# Keep synchronous pipeline waits: async/budgeted waits intentionally skip
# in-world draws while new shaders compile, which makes geometry disappear
# during scene and cinematic transitions.
# Hardware ray tracing is off for Wine stability, so MiniXS uses its ambient
# fallback. Keep it single-bounce to avoid overexposure feedback, and replace
# all unresolved reflection rays with the room estimate (zero sky radiance).
# The default 0.6,0.25 leaves part of the title's indoor RayMiss sky light,
# which is far brighter than indoor surfaces and washes out the view.
# Also clamp the volumetric air and 32x16 alpha/smoke radiance to a small share
# of room ambient; without RT their ray misses otherwise light nightclub fog
# and particles with sky radiance as huge white/pink blocks.
export LARP_AMBIENT_ONCE=${LARP_AMBIENT_ONCE:-1}
export LARP_AMBIENT_SPECULAR=${LARP_AMBIENT_SPECULAR:-1,0}
export LARP_AMBIENT_AIR=${LARP_AMBIENT_AIR:-0.15}
export LARP_AMBIENT_ALPHA=${LARP_AMBIENT_ALPHA:-0.15}
# Clamp volumetric/alpha volumes to the stable room mean instead of the
# centre of the screen, which otherwise feeds the glowing volume back into
# its own cap. Keep shipping runs from reusing stale pipeline surfaces.
export LARP_AMBIENT_ROOM_CAP=${LARP_AMBIENT_ROOM_CAP:-1}
# The 1800 MB auto stream pool hits the floor on this 8 GB card and thins or
# refuses large texture sets ("flat/untextured" models and texture flicker).
# Give streaming a little more room and wait for quad-mask variants instead
# of drawing without them when they are still being made.
export LARP_STREAM_BUDGET_MB=${LARP_STREAM_BUDGET_MB:-2400}
export LARP_QUAD_VARIANT_WAIT=${LARP_QUAD_VARIANT_WAIT:-1}
# Keep the warm pipeline blobs instead of evicting the entries every launch.
export LARP_PIPELINE_CACHE_MAX_GB=${LARP_PIPELINE_CACHE_MAX_GB:-16}
export LARP_SHADER_CACHE_MAX_GB=${LARP_SHADER_CACHE_MAX_GB:-8}
export VKD3D_DISABLE_EXTENSIONS=${VKD3D_DISABLE_EXTENSIONS:-VK_NV_raw_access_chains}
export DXVK_CONFIG=${DXVK_CONFIG:-'dxgi.hideNvidiaGpu = False'}
export DXVK_ENABLE_NVAPI=1 PROTON_ENABLE_NVAPI=1 LARP_LANGUAGE=${LARP_LANGUAGE:-zh-CN}
export __GL_SHADER_DISK_CACHE=1 __GL_SHADER_DISK_CACHE_SIZE=4294967296
args=("$(winpath "$exe")" play "$(winpath "$game")" --series-s --card-budget "${CARD_BUDGET:-6000}")
add() { local x; for x; do args+=(--set "$x"); done; }
frame_generation=${FG:-2x}
generator=${GENERATOR:-mvfg}
add LARP_WINE_NO_SPARSE=1 LARP_CORES_BG=0 "LARP_FRAME_RATE=${FPS:-60}" \
    LARP_CONTROLS=auto LARP_PROMPTS=xbox LARP_MAP_MOUSE=0 \
    'LARP_TEXTURE_DETAIL=1 level down' LARP_UPSCALER=dlss "LARP_FRAME_GENERATION=${frame_generation}" \
    "LARP_FRAME_GENERATOR=${generator}" "LARP_FG_BACKEND=${LARP_FG_BACKEND}" "LARP_FG_MIDFRAME=${LARP_FG_MIDFRAME}" "LARP_FG_HUDLESS=${LARP_FG_HUDLESS}" \
    LARP_D3D12_DRED=1 LARP_DYNAMIC_VRAM=1 LARP_HW_RT=0 LARP_MAX_TEX_DIM=1024 LARP_COPY_ENHANCED_BARRIER=0 LARP_SKIP_INTRO=1
case ${PIPELINES:-default} in
  default) ;;
  async) add LARP_COMPILE_ASYNC=1 LARP_PIPELINE_WAIT_MS=8 ;;
  patched) add LARP_SKIP_PIPELINE_WARMUP=1 LARP_PIPELINE_ON_DEMAND=1 ;;
  *) echo 'PIPELINES: default, async or patched' >&2; exit 2 ;;
esac
if [[ ${1:-} == --dry-run ]]; then printf '%q ' "$wine" "${args[@]}"; echo; exit; fi
state=${XDG_STATE_HOME:-$HOME/.local/state}/minixs-linux-fix
mkdir -p "$state"
exec 9>"$state/run.lock"
flock -n 9 || { echo 'Another launcher instance is running' >&2; exit 73; }
log=$(mktemp "$state/run-$(date +%Y%m%d-%H%M%S)-XXXXXX.log")
echo "Log: $log"
printf 'hub: profile=%s fps=%s fg=%s generator=%s backend=%s midframe=%s hudless=%s VKD3D_CONFIG=%s card_budget=%s\n' "${PIPELINES:-default}" "${FPS:-60}" "$frame_generation" "$generator" "$LARP_FG_BACKEND" "$LARP_FG_MIDFRAME" "$LARP_FG_HUDLESS" "$VKD3D_CONFIG" "${CARD_BUDGET:-6000}" >>"$log"
cd "$(dirname "$exe")"
exec "$wine" "${args[@]}" >>"$log" 2>&1
