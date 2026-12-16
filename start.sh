#!/usr/bin/env bash
# Bootstrap a pinned public build. No root, package manager or compiler required.
set -euo pipefail
umask 077
[[ $(uname -sm) == 'Linux x86_64' ]] || { echo 'Requires Linux x86_64.' >&2; exit 2; }
name=MiniXS-Hub-x86_64.AppImage
root=$(dirname "$(realpath "$0")")
version=$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["version"])' "$root/launcher/tauri.conf.json")
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 2
url="https://github.com/NyaNyagulugulu/MiniXS-Linux-Fix/releases/download/v$version/$name"
cache="${XDG_CACHE_HOME:-$HOME/.cache}/minixs-hub/v$version"
mkdir -p "$cache"
fetch() { curl --proto '=https' --proto-redir '=https' --fail --location --retry 2 --output "$2" "$1"; }
if [[ $version == 0.1.0 ]]; then
  # Pin the original manually published build.
  sha='c765ee245f27d522b10e99a52f3e53b11b04510a4aa16e6adfe45057093cbd55'
else
  digest="$cache/$name.sha256"
  if [[ ! -s $digest ]]; then
    tmp=$(mktemp "$cache/.digest-XXXXXXXX"); trap 'rm -f -- "$tmp"' EXIT
    fetch "$url.sha256" "$tmp"
    grep -Eq '^[a-f0-9]{64}  MiniXS-Hub-x86_64\.AppImage$' "$tmp" || exit 1
    mv -fT "$tmp" "$digest"; trap - EXIT
  fi
  read -r sha file <"$digest"
  [[ $sha =~ ^[a-f0-9]{64}$ && $file == "$name" ]] || exit 1
fi
path="$cache/$name"
verify() { [[ -f $1 && ! -L $1 && $(sha256sum <"$1" | cut -d' ' -f1) == "$sha" ]]; }
if ! verify "$path"; then
  tmp=$(mktemp "$cache/.download-XXXXXXXX"); trap 'rm -f -- "$tmp"' EXIT
  local_app="$root/$name"
  if verify "$local_app"; then cp -- "$local_app" "$tmp"
  else fetch "$url" "$tmp"; fi
  verify "$tmp" || { echo 'SHA-256 mismatch; refusing to launch.' >&2; exit 1; }
  chmod 700 "$tmp"; mv -fT "$tmp" "$path";trap - EXIT
fi
exec "$path" --appimage-extract-and-run "$@"
