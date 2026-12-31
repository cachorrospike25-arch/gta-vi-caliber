#!/usr/bin/env bash
# Exports playable release builds and boots the Linux one as a test.
# Usage: tools/export.sh [linux|windows|all] [output dir, default build/]
# Needs the export templates of the same Godot version (Editor > Manage
# Export Templates). The preset lives in tools/export_presets.cfg because
# game/export_presets.cfg may hold signing keys and is never committed.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT_BIN="${GODOT_BIN:-godot}"
TARGET="${1:-all}"
OUT="$(mkdir -p "${2:-build}" && cd "${2:-build}" && pwd)"
NAME="MareDeFerro"

[[ -f game/export_presets.cfg ]] || cp tools/export_presets.cfg game/export_presets.cfg
"$GODOT_BIN" --headless --path game --import >/dev/null

build() { # preset, folder, file
    local log="$OUT/$2.log"
    rm -rf "${OUT:?}/$2" && mkdir -p "$OUT/$2"
    "$GODOT_BIN" --headless --path game --export-release "$1" "$OUT/$2/$3" >"$log" 2>&1 || true
    if [[ ! -s "$OUT/$2/$3" ]] || grep -qE '^(ERROR|SCRIPT ERROR)' "$log"; then
        grep -E 'ERROR' -A2 "$log" | head -40
        echo "export $1: FAILED (log: $log)" && return 1
    fi
    echo "export $1: OK ($(du -sh "$OUT/$2" | cut -f1))"
}

if [[ "$TARGET" == linux || "$TARGET" == all ]]; then
    build Linux linux "$NAME.x86_64"
    # Boots the exported game into a new session: an export can miss files
    # that the editor finds.
    boot="$OUT/linux-boot.log"
    XDG_DATA_HOME="$OUT/boot-user" timeout 180 "$OUT/linux/$NAME.x86_64" --headless --audio-driver Dummy \
        -- --autostart --report >"$boot" 2>&1 && code=0 || code=$?
    if [[ "$code" != 0 ]] || grep -q 'SCRIPT ERROR' "$boot" || ! grep -q 'session: closed' "$boot"; then
        echo "exit code $code" && grep -E 'ERROR|corrupt' -A2 "$boot" | head -40
        echo "exported build: FAILED to reach a session (log: $boot)" && exit 1
    fi
    echo "exported build: starts a session, plays and closes cleanly"
fi
if [[ "$TARGET" == windows || "$TARGET" == all ]]; then
    build Windows windows "$NAME.exe"
fi
