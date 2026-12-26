#!/bin/bash
# Gets what working on the game needs onto a fresh Linux PC: Godot 4.8, its export templates
# for Windows, and what draws without a graphics card.
#
#     tools/set_up.sh
#
# Takes a minute or two, because all templates come in one file of more than 1 GB.
set -euo pipefail
cd "$(dirname "$0")/.."

version=4.8
from=https://github.com/godotengine/godot/releases/download/$version-stable
files=$(mktemp -d)
trap 'rm -r "$files"' EXIT

if [ "$(id -u)" = 0 ] && command -v apt-get > /dev/null; then
	# Lists that cannot be loaded do not matter, as long as these four are found.
	apt-get update -qq > /dev/null 2>&1 || true
	apt-get install -y -qq zip unzip xvfb mesa-vulkan-drivers > /dev/null
fi

if ! command -v godot > /dev/null; then
	folder=/usr/local/bin
	[ -w $folder ] || folder=$HOME/.local/bin
	mkdir -p "$folder"
	curl -sSL --fail --retry 3 -o "$files/godot.zip" "$from/Godot_v$version-stable_linux.x86_64.zip"
	unzip -q "$files/godot.zip" -d "$files"
	install "$files/Godot_v$version-stable_linux.x86_64" "$folder/godot"
	PATH=$folder:$PATH
fi

templates=$HOME/.local/share/godot/export_templates/$version.stable
if [ ! -f "$templates/windows_release_x86_64.exe" ]; then
	mkdir -p "$templates"
	curl -sSL --fail --retry 3 -o "$files/templates.zip" "$from/Godot_v$version-stable_export_templates.tpz"
	unzip -qoj "$files/templates.zip" 'templates/windows_*_x86_64.exe' templates/version.txt -d "$templates"
fi

# The first time, it complains about everything that it has not made yet. What it still says
# after that is really wrong.
godot --headless --import > /dev/null 2>&1 || true
godot --headless --import 2>&1 | grep -E 'ERROR|rror:' || true
echo "Ready: $(command -v godot) is $(godot --version)"
