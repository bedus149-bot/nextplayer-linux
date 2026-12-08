#!/bin/sh
# -P keeps the current folder off Python's import path.
PYTHONPATH=/usr/lib/nextplayer exec /usr/bin/python3 -P -m nextplayer "$@"
