#!/usr/bin/env bash
# Wine needs a persistent, writable runtime directory after the AppImage unmounts.
set -euo pipefail
umask 077
share=$1
key=$(sha256sum < "$share/engine.sha256" | cut -d' ' -f1)
cache="${XDG_CACHE_HOME:-$HOME/.cache}/minixs-hub/engines"
mkdir -p "$cache"
exec 8>"$cache/.install.lock"; flock 8
check(){ (cd "$1" && sha256sum --check --quiet "$share/engine.sha256" >/dev/null 2>&1); }
if [[ ! -d $cache/$key ]] || ! check "$cache/$key"; then
  tmp=$(mktemp -d "$cache/.install-XXXXXXXX")
  trap 'rm -rf -- "$tmp"' EXIT
  cp -R "$share/minixs/." "$tmp/"
  chmod -R u+rwX "$tmp"
  check "$tmp" || { echo 'MiniXS runtime checksum mismatch' >&2; exit 1; }
  if [[ -e $cache/$key ]]; then mv -T "$cache/$key" "$cache/$key.old-$$"; fi
  mv -T "$tmp" "$cache/$key"; trap - EXIT
fi
printf '%s\n' "$cache/$key/MiniXS.exe"
