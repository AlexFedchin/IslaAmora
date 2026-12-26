#!/usr/bin/env bash
# Check every script, then run the game hidden with these arguments. Nothing is shown or heard.
cd "$(dirname "$0")/.."
if [ "$1" != "-q" ]; then
	c=$(bash dev/check.sh); if echo "$c" | grep -q "ERROR\|BAD"; then echo "$c"; exit 1; fi
else shift; fi
python dev/hidden.py "$@"
grep -E "ERROR|WARNING|   at:|ms|^\[" dev/hidden.log | grep -vE "leaked|ObjectDB|still in use|convex|tm.is_null|Index array not|surface_tool|generate_lods|Index amount|draw_list_draw|requires tangents|_geometry_instance_add" | awk '!s[$0]++' | head -${LINES_MAX:-90}
