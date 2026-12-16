#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
t=$(mktemp -d); trap 'rm -rf -- "$t"' EXIT
mkdir -p "$t/launcher" "$t/server"; cp start.sh "$t/"
printf '{"version":"1.2.3"}\n' > "$t/launcher/tauri.conf.json"
export XDG_CACHE_HOME="$t/cache" FIXTURES="$t/server" PATH="$t:$PATH"
name=MiniXS-Hub-x86_64.AppImage
printf '#!/bin/bash\n[[ $1 == --appimage-extract-and-run && $2 == --check ]]\n' >"$FIXTURES/$name"
(cd "$FIXTURES"; sha256sum "$name" >"$name.sha256")
cat >"$t/curl" <<'MOCK'
#!/bin/bash
set -eu
url=${!#}
[[ $url == */download/v1.2.3/* ]]
while [[ $1 != --output ]]; do shift; done
cp "$FIXTURES/${url##*/}" "$2"
MOCK
chmod +x "$t/curl"
"$t/start.sh" --check
mv "$FIXTURES" "$t/offline"
"$t/start.sh" --check
mv "$t/offline" "$FIXTURES"
echo corrupt >"$FIXTURES/$name"
rm "$XDG_CACHE_HOME/minixs-hub/v1.2.3/$name"
if "$t/start.sh" --check 2>"$t/error"; then exit 1; fi
grep -q 'SHA-256 mismatch' "$t/error"
