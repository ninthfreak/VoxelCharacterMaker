#!/usr/bin/env bash
# The checks: Godot (tests/run_tests.gd) and the low-poly Python (lowpoly/check.py).
#
# Usage:  tests/run.sh [path-to-godot]
# Set GODOT, or pass the binary as the first argument, if `godot` is not on PATH.
set -euo pipefail

cd "$(dirname "$0")/.."

GODOT_BIN="${1:-${GODOT:-godot}}"

if ! command -v "$GODOT_BIN" >/dev/null 2>&1 && [ ! -x "$GODOT_BIN" ]; then
  echo "Godot not found: $GODOT_BIN" >&2
  echo "Install Godot 4.7+, or: tests/run.sh /path/to/godot" >&2
  exit 127
fi

# Global class names (class_name) live in .godot/global_script_class_cache.cfg,
# which only an import pass writes. A fresh clone has no .godot at all, and
# adding a script with a new class_name leaves the cache stale.
#
# Both cases are worth avoiding automatically, because neither fails in a way
# that points at the cause: a missing cache reports "Identifier not declared"
# for every class in the suite, which reads as broken code, and a stale one
# makes Godot HANG on --script rather than report anything.
CACHE=.godot/global_script_class_cache.cfg
NEEDS_IMPORT=0
if [ ! -f "$CACHE" ]; then
  NEEDS_IMPORT=1
elif [ -n "$(find . -name '*.gd' -newer "$CACHE" -print -quit 2>/dev/null)" ]; then
  NEEDS_IMPORT=1
fi
if [ "$NEEDS_IMPORT" = "1" ]; then
  echo "== importing the project (script cache is missing or stale) =="
  "$GODOT_BIN" --headless --path . --import >/dev/null 2>&1 || true
  # Godot only rewrites the cache when the class list changes. After an edit
  # that adds no class, the file keeps its old time, stays "older than a
  # script", and every later run would import again. Mark it current.
  [ -f "$CACHE" ] && touch "$CACHE"
fi

# A part that fails does not stop the ones after it: the run fails at the end (until 2027-01 one number in the Python
# check kept every Godot check from running).
EARLIER=0

# The low-poly bodies, heads and clothing (lowpoly/) are rebuilt and checked too, where numpy is installed to build
# them. Without it this step is skipped, not failed. It runs after the import above because its clothing checks
# ask Godot for the game's starter game file and test poses, which needs the script cache.
if command -v python3 >/dev/null 2>&1 && python3 -c "import numpy" >/dev/null 2>&1; then
  echo "== checking the low-poly bodies, heads and clothing =="
  GODOT="$GODOT_BIN" python3 lowpoly/check.py || EARLIER=1
else
  echo "== low-poly: skipped (python3 with numpy not found) =="
fi

# The bridge Claude Desktop starts (tools/mcp_bridge.py): plain Python, nothing to install.
if command -v python3 >/dev/null 2>&1; then
  echo "== checking the Claude bridge =="
  python3 tests/test_mcp_bridge.py || EARLIER=1
fi

echo
echo "== Godot checks =="
# A script error does not fail a check: it stops the suite it happens in, and
# every check after it silently does not run -- the tally can still say "0
# failed". So a script error anywhere in the output fails the run.
LOG="$(mktemp)"
set +e
"$GODOT_BIN" --headless --path . --script res://tests/run_tests.gd 2>&1 | tee "$LOG"
STATUS=${PIPESTATUS[0]}
set -e
if [ "$EARLIER" != "0" ]; then STATUS=1; fi
if grep -q "SCRIPT ERROR" "$LOG"; then
  echo >&2
  echo "FAILED: a script error stopped part of the suite; the checks after it did not run." >&2
  STATUS=1
fi
rm -f "$LOG"

# What the game copies (core/ and runtime/) must compile on its own, without editor/: copied into an empty project,
# imported, and every script loaded (tests/game_copy_compiles.gd).
echo
echo "== the game's copy compiles on its own =="
COPY="$(mktemp -d)"
cp -r core runtime "$COPY"/
cp tests/game_copy_compiles.gd "$COPY"/
printf 'config_version=5\n\n[application]\nconfig/name="game copy"\n' > "$COPY/project.godot"
set +e
"$GODOT_BIN" --headless --path "$COPY" --import >/dev/null 2>&1
"$GODOT_BIN" --headless --path "$COPY" --script res://game_copy_compiles.gd 2>&1 | grep -E "compile|Parse Error|not declared"
CSTATUS=${PIPESTATUS[0]}
set -e
if [ "$CSTATUS" != "0" ]; then STATUS=1; fi
rm -rf "$COPY"

# Vehicles stand and drive on Godot's physics, which the suite above, all in one go, does not run (tests/test_vehicle_drive.gd).
echo
echo "== vehicles, driven =="
DLOG="$(mktemp)"
set +e
"$GODOT_BIN" --headless --path . --script res://tests/test_vehicle_drive.gd >"$DLOG" 2>&1
DSTATUS=$?
set -e
grep -E "^   (ok|FAIL)|failed|SCRIPT ERROR" "$DLOG" || true
if [ "$DSTATUS" != "0" ] || grep -q "SCRIPT ERROR" "$DLOG"; then STATUS=1; fi
rm -f "$DLOG"

# The portraits' painting needs a renderer, which a headless run has none of: it runs on its own under xvfb-run where
# that is installed (with the software Vulkan driver in a container: README, "Looking at it"), and is skipped otherwise.
if command -v xvfb-run >/dev/null 2>&1; then
  echo
  echo "== portrait painting (under xvfb-run) =="
  PLOG="$(mktemp)"
  set +e
  xvfb-run -a "$GODOT_BIN" --path . --script res://tests/test_portrait_paint.gd >"$PLOG" 2>&1
  PSTATUS=$?
  set -e
  grep -E "^   (ok|FAIL)|passed|SCRIPT ERROR" "$PLOG" || true
  if [ "$PSTATUS" != "0" ] || grep -q "SCRIPT ERROR" "$PLOG"; then STATUS=1; fi
  rm -f "$PLOG"
else
  echo "== portrait painting: skipped (xvfb-run not found) =="
fi
exit "$STATUS"
