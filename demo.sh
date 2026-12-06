#!/usr/bin/env bash
# Non-interactive demo: replays tests/inputs/demo_all_modules.txt through the
# real menu so every module (including the advanced ones) is shown once.
#   ./demo.sh            -> prints to the terminal
#   ./demo.sh > out.txt  -> saves the whole session
cd "$(dirname "$0")" || exit 1
OSLAB_NO_PAUSE=1 ./main.sh "$@" < tests/inputs/demo_all_modules.txt
