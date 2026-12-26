#!/usr/bin/env bash
# Parse every script (headless, silent).
cd "$(dirname "$0")/.."
G=$(ls engine/Godot_*console.exe | head -1)
timeout 500 "$G" --headless --path game --import > logs/import.log 2>&1
grep -E "ERROR: (glTF|Error importing|Failed loading)" logs/import.log | sort | uniq | sed 's/^/IMPORT /'
timeout 120 "$G" --headless --path game res://dev/check.tscn > logs/check.log 2>&1
grep -E "ERROR|at:|checked" logs/check.log | awk '!s[$0]++' | head -${1:-40}
