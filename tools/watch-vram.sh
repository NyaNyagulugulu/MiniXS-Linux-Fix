#!/usr/bin/env bash
# Alert only. Never signal Wine or guess a process by its executable name.
set -eu
pid=${1:?Usage: watch-vram.sh GAME_PID [MIB]}
limit=${2:-7800}
[[ $pid =~ ^[1-9][0-9]*$ && $limit =~ ^[1-9][0-9]*$ ]] || exit 2
command -v nvidia-smi >/dev/null
strikes=0
while kill -0 "$pid" 2>/dev/null; do
  rows=$(nvidia-smi --query-compute-apps=pid,used_gpu_memory --format=csv,noheader,nounits)
  used=$(awk -F', *' -v p="$pid" '$1 == p && $2 ~ /^[0-9]+$/ {print $2; exit}' <<<"$rows")
  if [[ -z $used ]]; then echo 'No VRAM reading for this PID' >&2; exit 1; fi
  if (( used >= limit )); then
    strikes=$((strikes+1))
    if (( strikes == 2 )); then echo "VRAM warning: $used MiB >= $limit MiB" >&2; fi
  else strikes=0; fi
  sleep 3
done
