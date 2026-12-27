#!/bin/bash
# Used by the tests of the vis plugins: vis_cases.sh FOLDER
# Starts a real vis in an invisible tmux window with FOLDER/visrc.lua, which
# types the test cases and checks the result (see vis_cases.lua).
# Test another version of the plugins: VIS_DIR=/path/to/vis bash pencil_test.sh

here=$(cd "$(dirname "$0")" && pwd)
VIS_DIR=${VIS_DIR:-$here/../vis/.config/vis}
WORK=$(mktemp -d) || exit 1        # small, stays in /tmp until the next boot
socket=vis-test-$$

tmux -L "$socket" -f /dev/null new-session -d -x 100 -y 30 \
    "VIS_PATH='$here/$1' VIS_DIR='$VIS_DIR' TESTS='$here' WORK='$WORK' vis" || exit 1

# wait for the result, at most 15 seconds
for _ in {1..150}; do
    [ -e "$WORK/done" ] && break
    sleep 0.1
done
[ -e "$WORK/done" ] || { echo 'FAILED: vis did not finish. Its screen:'; tmux -L "$socket" capture-pane -p; }
tmux -L "$socket" kill-server 2>/dev/null

[ -e "$WORK/result" ] && cat "$WORK/result"
[ -e "$WORK/done" ] && ! grep -q '^FAILED' "$WORK/result"
