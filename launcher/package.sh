#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RUNTIME:?Set RUNTIME to the type-2 x86_64 AppImage runtime}"
: "${ARIA_SOURCE:?Set ARIA_SOURCE to the directory containing matching aria2 source archives}"
: "${ARIA_BIN:=/usr/bin/aria2c}" "${ARIA_LIB:=/usr/lib/x86_64-linux-gnu/libaria2.so.0}"
: "${ARIA_LICENSE:=/usr/share/doc/aria2/copyright}" "${SQUASH:=mksquashfs}"
if [[ ${HUB_RELEASE:-0} == 1 ]];then
  : "${LAUNCHER_TORRENT:?Release builds require a seed}"
  [[ -s $LAUNCHER_TORRENT && -z ${ENGINE_EXE:-} ]] || exit 2
  name=MiniXS-Hub-x86_64.AppImage
elif [[ -n ${ENGINE_EXE:-} ]];then
  name=MiniXS-Hub-All-in-One-x86_64.AppImage
elif [[ -n ${LAUNCHER_TORRENT:-} ]];then
  name=MiniXS-Hub-Local-x86_64.AppImage
else
  name=MiniXS-Hub-x86_64.AppImage
fi
out=${DIST_DIR:-$PWD/dist};mkdir -p "$out"
export CARGO_TARGET_DIR=${CARGO_TARGET_DIR:-$PWD/target}
cargo build --release --locked
stage=$(mktemp -d);trap 'rm -rf -- "$stage"' EXIT
app=$stage/AppDir
mkdir -p "$app/usr/"{bin,lib,share/licenses,share/src}
cp "$CARGO_TARGET_DIR/release/minixs-hub" "$app/usr/bin/"
cp -L "$ARIA_BIN" "$app/usr/bin/aria2c"
cp -L "$ARIA_LIB" "$app/usr/lib/libaria2.so.0"
# Ubuntu 24.04 and 26.04 ship different libxml2/ICU ABIs. Only aria2
# sees these libraries; do not override the system WebKit's dependencies.
ldd "$ARIA_LIB" >"$stage/libs"
while read -r soname file; do
  cp -L "$file" "$app/usr/lib/$soname"
  case $soname in
    libxml2.so.16) pkg=libxml2-16 ;;
    libxml2.so.2) pkg=libxml2 ;;
    libicu*) pkg=libicu${soname##*.} ;;
  esac
  cp -L "/usr/share/doc/$pkg/copyright" "$app/usr/share/licenses/$pkg"
done < <(awk '$1 ~ /^lib(xml2|icu[a-z]+)\.so\.[0-9]+$/ && $2=="=>" {print $1, $3}' "$stage/libs")
cp "$ARIA_LICENSE" "$app/usr/share/licenses/aria2"
cp /usr/share/common-licenses/GPL-2 ../LICENSE "$app/usr/share/licenses/"
cp "$ARIA_SOURCE"/aria2_*.orig.tar.* "$ARIA_SOURCE"/aria2_*.debian.tar.* "$app/usr/share/src/"
if [[ -n ${ENGINE_EXE:-} ]]; then ./bundle-engine.sh "$app"; fi
cp icons/icon.png "$app/minixs-hub.png"
ln -s minixs-hub.png "$app/.DirIcon"
cat >"$app/minixs-hub.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=MiniXS Hub
Exec=minixs-hub
Icon=minixs-hub
Terminal=false
Categories=Game;Utility;
DESKTOP
cat >"$app/AppRun" <<'SCRIPT'
#!/bin/sh
set -eu
base=$(dirname "$(readlink -f "$0")")
export HUB_ARIA="$base/usr/bin/aria2c" HUB_ARIA_LIB="$base/usr/lib"
export WEBKIT_DISABLE_DMABUF_RENDERER=${WEBKIT_DISABLE_DMABUF_RENDERER:-1}
unset HUB_ENGINE
if [ -f "$base/usr/share/engine.sha256" ];then
  if [ "${1:-}" = --check ];then
    (cd "$base/usr/share/minixs" && sha256sum -c --quiet "$base/usr/share/engine.sha256")
    echo 'MiniXS runtime verified'
  else
    HUB_ENGINE=$("$base/usr/bin/engine-cache" "$base/usr/share")
    export HUB_ENGINE
  fi
fi
if [ "${1:-}" = --check ];then
  LD_LIBRARY_PATH="$HUB_ARIA_LIB" "$HUB_ARIA" -v | head -1
  if ldd "$base/usr/bin/minixs-hub" | grep 'not found';then exit 1;fi
  LD_LIBRARY_PATH="$HUB_ARIA_LIB" "$HUB_ARIA" -v >/dev/null
  exit 0
fi
exec "$base/usr/bin/minixs-hub" "$@"
SCRIPT
chmod +x "$app/AppRun"
"$app/AppRun" --check
"$SQUASH" "$app" "$stage/app.sfs" -noappend -all-root -comp zstd -no-progress -quiet
cat "$RUNTIME" "$stage/app.sfs" >"$out/$name.tmp"
chmod 755 "$out/$name.tmp";mv "$out/$name.tmp" "$out/$name"
(cd "$out";sha256sum "$name" |tee "$name.sha256")
