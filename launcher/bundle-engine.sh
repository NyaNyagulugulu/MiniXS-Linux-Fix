#!/usr/bin/env bash
# Build-time allowlist. Never copy a working game folder or its user configuration.
set -euo pipefail
: "${LAUNCHER_TORRENT:?Supply a local seed for the full build}"
: "${ENGINE_SOURCE:?Set ENGINE_SOURCE to the matching MiniXS source tree}"
: "${ENGINE_EXE:?Set ENGINE_EXE to the MiniXS executable}"
: "${ENGINE_LIBS:?Set ENGINE_LIBS to the prepared Wine runtime directory}"
app=$1
dst="$app/usr/share/minixs"
mkdir -p "$dst" "$app/usr/share/src"
install -m 755 "$ENGINE_EXE" "$dst/MiniXS.exe"
for file in d3d12.dll d3d12core.dll d3dcompiler_47.dll dxcompiler.dll dxgi.dll \
    libgcc_s_seh-1.dll libstdc++-6.dll libwinpthread-1.dll libvkd3d{,-shader,-utils}-1.dll \
    D3D12/{D3D12Core,d3d12SDKLayers}.dll dlss/{nvngx_dlss,nvngx_dlssg,sl.common,sl.dlss,sl.dlss_g,sl.interposer,sl.pcl,sl.reflex}.dll \
    fsr/{amd-fidelityfx-license.md,amd_fidelityfx_framegeneration_dx12.dll,amd_fidelityfx_loader_dx12.dll}; do
  install -Dm644 "$ENGINE_LIBS/$file" "$dst/$file"
done
cp "$ENGINE_SOURCE/NOTICE" "$ENGINE_SOURCE/LICENSE" "$dst/"
tar -C "$ENGINE_SOURCE" --exclude=.git --exclude=target --exclude='*.torrent' -czf "$app/usr/share/src/minixs-source.tar.gz" \
  Cargo.toml Cargo.lock LICENSE NOTICE README.md rust-toolchain.toml .cargo apps crates locales shaders xtask
(cd "$dst"; find . -type f -print0 | LC_ALL=C sort -z | xargs -0 sha256sum) > "$app/usr/share/engine.sha256"
cp engine-cache.sh "$app/usr/bin/engine-cache"
