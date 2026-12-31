#!/usr/bin/env bash
# The local gate: the same checks as CI. Exit 0 only when all pass.
# Usage: tools/check.sh [--fix]     (--fix formats the code first)
# Prints one line per check and the useful lines of a failure; the complete
# logs stay in build/check/. Set GODOT if `godot` is not in the PATH.
set -uo pipefail
cd "$(dirname "$0")/.."

GODOT_BIN="${GODOT_BIN:-${GODOT:-godot}}"
MAC_GODOT="/Applications/Godot.app/Contents/MacOS/Godot"
command -v "$GODOT_BIN" >/dev/null 2>&1 || [[ ! -x "$MAC_GODOT" ]] || GODOT_BIN="$MAC_GODOT"
LOGS="$PWD/build/check"
GD_DIRS=(game/audio game/characters game/dev game/economy game/environment game/interface game/inventory game/missions game/npcs game/police game/systems game/tests game/vehicles game/weapons game/world)
CHECKS=()
rm -rf "$LOGS" && mkdir -p "$LOGS"

for tool in gdformat gdlint "$GODOT_BIN"; do
    command -v "$tool" >/dev/null 2>&1 || {
        echo "error: '$tool' not found (gdformat and gdlint: pipx install 'gdtoolkit==4.*')" >&2
        exit 1
    }
done
[[ "${1:-}" == "--fix" ]] && gdformat "${GD_DIRS[@]}" | tail -1

# run <name> <command...>: keeps the output and the exit code of one check.
run() {
    local name="$1" start=$SECONDS code
    shift
    # Each check gets its own user folder, so parallel runs never share saves.
    XDG_DATA_HOME="$LOGS/user/$name" timeout 400 "$@" >"$LOGS/$name.log" 2>&1
    code=$?
    echo "$code $((SECONDS - start))" >"$LOGS/$name.result"
}
# Linux runs the checks at the same time; elsewhere user:// is shared.
start() {
    CHECKS+=("$1")
    if [[ "$(uname)" == Linux ]]; then run "$@" & else run "$@"; fi
}
script() { # name, test file, extra options ("-- x" after them goes to the test)
    local name="$1" file="$2" engine=()
    shift 2
    while [[ $# -gt 0 && "$1" != "--" ]]; do engine+=("$1"); shift; done
    start "$name" "$GODOT_BIN" --headless "${engine[@]}" --audio-driver Dummy --path game --script "res://tests/$file" "$@"
}

start format gdformat --check "${GD_DIRS[@]}"
start lint gdlint "${GD_DIRS[@]}"
# Everything below needs the imported project.
run import "$GODOT_BIN" --headless --path game --import
CHECKS+=(import)
script compile compile_test.gd
script smoke smoke_test.gd
script unit run_tests.gd
script session session_test.gd
script playtest gameplay_playtest.gd --fixed-fps 60
wait
# Every mission from start to finish, once per set of story choices.
script story_a story_test.gd --fixed-fps 60 -- 0
script story_b story_test.gd --fixed-fps 60 -- 1
wait

failed=0
for name in "${CHECKS[@]}"; do
    read -r code seconds <"$LOGS/$name.result"
    if [[ "$code" == 0 ]]; then
        note="$(grep -hE '^(compile|smoke|session) test: OK|^unit tests:|playtest:.* passed|^story test' "$LOGS/$name.log" | tail -1)"
        printf 'ok    %-9s %3ss  %s\n' "$name" "$seconds" "$note"
    else
        failed=1
        printf 'FAIL  %-9s %3ss  exit %s\n' "$name" "$seconds" "$code"
        grep -hE 'ERROR|FAIL|Error:|would reformat|would be reformatted|test:' "$LOGS/$name.log" |
            sort | uniq -c | sort -rn | cut -c1-240 | head -12
    fi
done
[[ "$failed" == 0 ]] && echo "All checks passed ✔"
exit "$failed"
