#!/usr/bin/env bash
# A nonzero exit, timeout, or Godot script/engine error is a failing check.
set -euo pipefail

: "${GODOT:?Set GODOT to the Godot 4.7.2 executable}"
logs="${RUNNER_TEMP:-/tmp}/polygon-relay-test-logs"
mkdir -p "$logs"
run_checked() {
    local name="$1" seconds="$2"
    shift 2
    local log="$logs/$name.log" code=0
    echo "::group::$name"
    timeout --kill-after=10s "${seconds}s" "$GODOT" --headless --path . "$@" >"$log" 2>&1 || code=$?
    cat "$log"
    echo "::endgroup::"
    if (( code != 0 )); then
        echo "::error::$name failed (exit $code)"
        return 1
    fi
    if grep -Eq '(^|[[:space:]])(SCRIPT ERROR:|Parse Error:|ERROR:)' "$log"; then
        echo "::error::$name emitted an engine or script error"
        return 1
    fi
}
run_checked import 180 --editor --import
run_checked startup 60 --quit-after 3
shopt -s nullglob
tests=(tests/*/*.gd)
if (( ${#tests[@]} == 0 )); then
    echo "::error::No regression scripts found"
    exit 1
fi
failed=0
passed=0
for test in "${tests[@]}"; do
    name="${test#tests/}"
    name="${name//\//-}"
    if run_checked "${name%.gd}" 180 --fixed-fps 60 --script "res://$test"; then
        passed=$((passed + 1))
    else
        failed=$((failed + 1))
    fi
done
printf 'Godot regression: %d passed, %d failed, %d total\n' "$passed" "$failed" "${#tests[@]}" | tee "$logs/summary.txt"
if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
    printf '### Godot regression\n\n- Passed: %s\n- Failed: %s\n- Total: %s\n' "$passed" "$failed" "${#tests[@]}" >> "$GITHUB_STEP_SUMMARY"
fi
(( failed == 0 ))
