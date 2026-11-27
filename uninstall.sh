#!/bin/bash
# Removes SnowDesk from your Mac.
killall SnowDesk 2>/dev/null || true
rm -rf "$HOME/Applications/SnowDesk.app" "$HOME/Library/Application Support/SnowDesk"
echo "SnowDesk removed."
