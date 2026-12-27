#!/bin/sh
# Run all tests: sh ~/.config/gnustow/.tests/run.sh
# The folder starts with a dot so that "stow *" does not link it.

cd "$(dirname "$0")" || exit 1
failed=0
for test in *_test.sh; do
    printf '\n== %s\n' "$test"
    bash "$test" || failed=1
done
echo
if [ "$failed" -eq 0 ]; then echo 'All tests passed'; else echo 'SOME TESTS FAILED'; fi
exit "$failed"
