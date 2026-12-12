#!/usr/bin/env bash
# SIGKILL: play from source.
#
#   scripts/play.sh                  the game, from the boot screen
#   scripts/play.sh -- --demo        launch options after --, as with `godot --path .` (see the README)
#
# A fresh clone has no import cache yet, so the first run imports the project once, headless, then
# launches. Nothing is installed or changed outside the project: Godot keeps its cache in .godot/,
# which git ignores.

set -u -o pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd) || exit 2
command -v godot >/dev/null || { echo "Godot 4 is not on PATH: sudo pacman -S --needed godot" >&2; exit 2; }
godot_ver=$(godot --version 2>/dev/null || true)
if [ -n "$godot_ver" ] && [[ "$godot_ver" != 4.* ]]; then
	echo "Godot 4 is required (found: $godot_ver)" >&2
	exit 2
fi

cache="$root/.godot/global_script_class_cache.cfg"
need_import=0
import_msg=""
if [ ! -f "$cache" ]; then
	need_import=1
	import_msg="First run: importing the project once (headless, about a minute)..."
else
	stale=""
	if [ -f "$root/project.godot" ] && [ "$root/project.godot" -nt "$cache" ]; then
		stale="$root/project.godot"
	fi
	if [ -z "$stale" ]; then
		gd_dirs=()
		for d in "$root/scripts" "$root/relay"; do
			[ -d "$d" ] && gd_dirs+=("$d")
		done
		if [ "${#gd_dirs[@]}" -gt 0 ]; then
			stale=$(find "${gd_dirs[@]}" -name '*.gd' -newer "$cache" -print -quit 2>/dev/null || true)
		fi
	fi
	if [ -z "$stale" ]; then
		res_dirs=()
		for d in "$root/scenes" "$root/resources"; do
			[ -d "$d" ] && res_dirs+=("$d")
		done
		if [ "${#res_dirs[@]}" -gt 0 ]; then
			stale=$(find "${res_dirs[@]}" \( -name '*.tscn' -o -name '*.tres' \) -newer "$cache" -print -quit 2>/dev/null || true)
		fi
	fi
	if [ -n "$stale" ]; then
		need_import=1
		import_msg="Project files changed since last import: refreshing import cache (headless)..."
	fi
fi

if [ "$need_import" -eq 1 ]; then
	echo "$import_msg"
	import_out=""
	if ! import_out=$(godot --headless --path "$root" --import 2>&1); then
		echo "the import failed; run: godot --headless --path \"$root\" --import" >&2
		if [ -n "$import_out" ]; then
			printf '%s\n' "$import_out" | tail -n 30 >&2
		fi
		exit 1
	fi
	[ -f "$cache" ] && touch "$cache"
fi
exec godot --path "$root" "$@"
