#!/usr/bin/env bash
# Export all desktop targets from one pinned Linux editor; smoke-test Linux.
set -euo pipefail
: "${GODOT:?Set GODOT to the Godot 4.7.2 executable}"
logs="${RUNNER_TEMP:-/tmp}/polygon-relay-export-logs"
mkdir -p "$logs" build/release build/windows build/linux

run_checked() {
    local name="$1" seconds="$2"
    shift 2
    local log="$logs/$name.log" code=0
    timeout --kill-after=10s "${seconds}s" "$@" >"$log" 2>&1 || code=$?
    cat "$log"
    if (( code != 0 )); then
        echo "::error::$name failed (exit $code)"
        return 1
    fi
    if grep -Eq '(^|[[:space:]])(SCRIPT ERROR:|Parse Error:|ERROR:)' "$log"; then
        echo "::error::$name emitted an engine or script error"
        return 1
    fi
}
run_checked import 180 "$GODOT" --headless --path . --editor --import
run_checked linux-export 300 "$GODOT" --headless --path . --export-release "Linux x86_64" build/linux/PolygonRelay.x86_64
run_checked windows-export 300 "$GODOT" --headless --path . --export-release "Windows x86_64" build/windows/PolygonRelay.exe
run_checked macos-export 300 "$GODOT" --headless --path . --export-release "macOS Universal" build/release/PolygonRelay-macOS-universal.zip

test -x build/linux/PolygonRelay.x86_64
test -s build/linux/PolygonRelay.pck
test -s build/windows/PolygonRelay.exe
test -s build/windows/PolygonRelay.pck
test -s build/release/PolygonRelay-macOS-universal.zip
file build/linux/PolygonRelay.x86_64 build/windows/PolygonRelay.exe
run_checked linux-export-startup 60 "$PWD/build/linux/PolygonRelay.x86_64" --headless --quit-after 3

cp LICENSE build/linux/
cp LICENSE build/windows/
tar -czf build/release/PolygonRelay-Linux-x86_64.tar.gz -C build/linux .
(cd build/windows && zip -q ../release/PolygonRelay-Windows-x86_64.zip PolygonRelay.exe PolygonRelay.pck LICENSE)
zip -q -j build/release/PolygonRelay-macOS-universal.zip LICENSE
unzip -tq build/release/PolygonRelay-Windows-x86_64.zip
unzip -tq build/release/PolygonRelay-macOS-universal.zip
python3 - <<'PY'
import zipfile
with zipfile.ZipFile("build/release/PolygonRelay-macOS-universal.zip") as archive:
    names = archive.namelist()
    assert any(n.endswith(".app/Contents/Info.plist") for n in names), "Missing macOS Info.plist"
    assert any(".app/Contents/MacOS/" in n and not n.endswith("/") for n in names), "Missing macOS executable"
    assert any(n.endswith(".pck") for n in names), "Missing macOS project pack"
PY
tar -tzf build/release/PolygonRelay-Linux-x86_64.tar.gz
# Bundle the exact tracked source tree used to build these GPLv3 binaries.
# Never include untracked files, local credentials, editor caches, or generated build output.
git archive --format=tar.gz --prefix=PolygonRelay-Source/ \
    -o build/release/PolygonRelay-Source.tar.gz HEAD
git rev-parse HEAD > build/release/PolygonRelay-Source-commit.txt
tar -tzf build/release/PolygonRelay-Source.tar.gz > "$logs/source-archive-files.txt"
for path in LICENSE README.md project.godot game/main.gd scripts/ci/export-release.sh; do
    grep -Fx "PolygonRelay-Source/$path" "$logs/source-archive-files.txt"
done
(cd build/release && sha256sum PolygonRelay-* > SHA256SUMS.txt && sha256sum --check SHA256SUMS.txt)
