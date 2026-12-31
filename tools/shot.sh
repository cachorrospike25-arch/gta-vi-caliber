#!/usr/bin/env bash
# Renders game/dev/capture.tscn without a GPU (Xvfb + lavapipe Vulkan).
# Usage: tools/shot.sh --pos=x,y,z --look=x,y,z --out=/abs/file.png [...]
# Run any scene instead: SCENE=res://dev/foo.tscn tools/shot.sh ...
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -z "${VK_ICD_FILENAMES:-}" && -f /opt/lavapipe/lvp_icd.json ]]; then
    export VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json
fi
export LP_NUM_THREADS="${LP_NUM_THREADS:-2}"
timeout "${SHOT_TIMEOUT:-240}" xvfb-run -a -s "-screen 0 1920x1080x24" \
    "${GODOT:-godot}" --path game --fixed-fps 60 --audio-driver Dummy \
    "${SCENE:-res://dev/capture.tscn}" -- "$@" 2>&1 | grep -v -E '^(ALSA|$)' || true
