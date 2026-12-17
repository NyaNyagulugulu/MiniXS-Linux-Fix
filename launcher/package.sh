#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${RUNTIME:?Set RUNTIME to the type-2 x86_64 AppImage runtime}"
: "${ARIA_SOURCE:?Set ARIA_SOURCE to the directory containing matching aria2 source archives}"
: "${ENGINE_BUNDLE:?Set ENGINE_BUNDLE to the directory containing minixs/, engine.sha256 and minixs-source.tar.gz}"
: "${ARIA_BIN:=/usr/bin/aria2c}" "${ARIA_LIB:=/usr/lib/x86_64-linux-gnu/libaria2.so.0}"
: "${ARIA_LICENSE:=/usr/share/doc/aria2/copyright}" "${SQUASH:=mksquashfs}"
ENGINE_BUNDLE=$(realpath "$ENGINE_BUNDLE")
[[ -f $ENGINE_BUNDLE/minixs/MiniXS.exe && -s $ENGINE_BUNDLE/engine.sha256 && -s $ENGINE_BUNDLE/minixs-source.tar.gz ]] || {
  echo "Incomplete ENGINE_BUNDLE: $ENGINE_BUNDLE" >&2
  exit 2
}
(cd "$ENGINE_BUNDLE/minixs" && sha256sum -c --quiet ../engine.sha256)
name=MiniXS-Hub-x86_64.AppImage
out=${DIST_DIR:-$PWD/dist};mkdir -p "$out"
export CARGO_TARGET_DIR=${CARGO_TARGET_DIR:-$PWD/target}
cargo build --release --locked
stage=$(mktemp -d);trap 'rm -rf -- "$stage"' EXIT
app=$stage/AppDir
mkdir -p "$app/usr/"{bin,lib,share/licenses,share/src}
cp "$CARGO_TARGET_DIR/release/minixs-hub" "$app/usr/bin/"
install -m 755 engine-cache.sh "$app/usr/bin/engine-cache"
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
mkdir -p "$app/usr/share/minixs"
cp -a "$ENGINE_BUNDLE/minixs/." "$app/usr/share/minixs/"
cp "$ENGINE_BUNDLE/engine.sha256" "$app/usr/share/engine.sha256"
cp "$ENGINE_BUNDLE/minixs-source.tar.gz" "$app/usr/share/src/minixs-source.tar.gz"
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
if [ "${1:-}" = --check ];then
  (cd "$base/usr/share/minixs" && sha256sum -c --quiet "$base/usr/share/engine.sha256")
  echo 'MiniXS runtime verified'
  LD_LIBRARY_PATH="$HUB_ARIA_LIB" "$HUB_ARIA" -v | head -1
  if ldd "$base/usr/bin/minixs-hub" | grep 'not found';then exit 1;fi
  LD_LIBRARY_PATH="$HUB_ARIA_LIB" "$HUB_ARIA" -v >/dev/null
  exit 0
fi
HUB_ENGINE=$("$base/usr/bin/engine-cache" "$base/usr/share")
export HUB_ENGINE
exec "$base/usr/bin/minixs-hub" "$@"
SCRIPT
chmod +x "$app/AppRun"
"$app/AppRun" --check
"$SQUASH" "$app" "$stage/app.sfs" -noappend -all-root -comp zstd -no-progress -quiet
cat "$RUNTIME" "$stage/app.sfs" >"$out/$name.tmp"
chmod 755 "$out/$name.tmp";mv "$out/$name.tmp" "$out/$name"
(cd "$out";sha256sum "$name" |tee "$name.sha256")
