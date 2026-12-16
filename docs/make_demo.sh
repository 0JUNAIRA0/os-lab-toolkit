#!/usr/bin/env bash
# Record a demo of the toolkit for the README.
#   docs/make_demo.sh            -> docs/demo.cast (if asciinema is installed)
#                                   otherwise docs/demo_session.txt (plain text)
cd "$(dirname "$0")/.." || exit 1
if command -v asciinema >/dev/null 2>&1; then
    asciinema rec docs/demo.cast --overwrite -c "OSLAB_NO_PAUSE=1 ./demo.sh"
    echo "Saved docs/demo.cast.  Play it with: asciinema play docs/demo.cast"
    echo "Share it with: asciinema upload docs/demo.cast"
else
    OSLAB_NO_PAUSE=1 ./demo.sh --no-color > docs/demo_session.txt 2>&1
    echo "asciinema not found: saved plain text to docs/demo_session.txt"
    echo "Install it with: sudo apt install asciinema"
fi
