#!/usr/bin/env bash
# Bootstrap a pinned public build. No root, package manager or compiler required.
set -euo pipefail
umask 077
[[ $(uname -sm) == 'Linux x86_64' ]] || { echo 'Requires Linux x86_64.' >&2; exit 2; }
name=MiniXS-Hub-x86_64.AppImage
url="https://github.com/NyaNyagulugulu/MiniXS-Linux-Fix/releases/download/v0.1.0/$name"
sha='c765ee245f27d522b10e99a52f3e53b11b04510a4aa16e6adfe45057093cbd55'
cache="${XDG_CACHE_HOME:-$HOME/.cache}/minixs-hub/v0.1.0"
mkdir -p "$cache"
path="$cache/$name"
verify() { [[ -f $1 && ! -L $1 && $(sha256sum <"$1" | cut -d' ' -f1) == "$sha" ]]; }
if ! verify "$path"; then
  tmp=$(mktemp "$cache/.download-XXXXXXXX"); trap 'rm -f -- "$tmp"' EXIT
  local_app="$(dirname "$(realpath "$0")")/$name"
  if verify "$local_app"; then cp -- "$local_app" "$tmp"
  else curl --proto '=https' --proto-redir '=https' --fail --location --retry 2 --output "$tmp" "$url";fi
  verify "$tmp" || { echo 'SHA-256 mismatch; refusing to launch.' >&2; exit 1; }
  chmod 700 "$tmp"; mv -fT "$tmp" "$path";trap - EXIT
fi
exec "$path" --appimage-extract-and-run "$@"
