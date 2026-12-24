#!/bin/bash
# Builds the game and packs the files that players load. They get the new version once
# these files are on GitHub.
#
#     release/build.sh
#
# Needs zip, and Godot 4.8 with its export templates. Set GODOT if you start it by
# another name. Raise config/version in project.godot before, because whoever has that
# version already gets nothing.
set -euo pipefail
cd "$(dirname "$0")/.."

godot=${GODOT:-godot}
version=$(sed -n 's/^config\/version="\(.*\)"$/\1/p' project.godot)

mkdir -p build
rm -f build/1v1.exe build/1v1.pck build/Licenses.txt
"$godot" --headless --export-release Windows build/1v1.exe
"$godot" --headless -s tools/write_licenses.gd -- build/Licenses.txt

# No folders in there, because Update.bat only moves files.
files=$(mktemp -d)
trap 'rm -r "$files"' EXIT
pack() {
	rm -f "release/$1"
	(cd "$files" && zip -q -9 "$OLDPWD/release/$1" ./*)
}
echo "$version $(stat -c %s build/1v1.exe)" > release/Version.txt
cp release/Version.txt release/Update.bat build/Licenses.txt build/1v1.pck "$files"
pack 1v1-update.zip

# Nearly all of the download is the program itself, which only changes along with
# Godot. So this one stays as it is until then, and Update.bat adds the rest.
if ! unzip -p release/1v1-windows.zip 1v1.exe 2>/dev/null | cmp -s - build/1v1.exe; then
	cp build/1v1.exe "$files"
	pack 1v1-windows.zip
fi
