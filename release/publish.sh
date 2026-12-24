#!/bin/bash
# Publishes build/1v1.exe on GitHub, where Update.bat finds it.
#
#     release/publish.sh "What is new, in a sentence or two"
#
# Needs gh and zip. Whoever has this version number already gets nothing, so raise it
# in project.godot before you build.
set -euo pipefail
cd "$(dirname "$0")/.."

repo=NOVKA188/1v1
news=${1:?Say what is new in this version}
version=$(sed -n 's/^config\/version="\(.*\)"$/\1/p' project.godot)
commit=$(git rev-parse HEAD)
zip=$PWD/build/1v1-windows.zip

stop() {
	echo "$1" >&2
	exit 1
}

[ -z "$(git status --porcelain)" ] || stop "Commit everything first."
gh api "repos/$repo/commits/$commit" --silent || stop "Push first."
! gh api "repos/$repo/releases/tags/v$version" --silent 2>/dev/null || stop "Version $version is out already."
# The program tells its version in letters of two bytes.
LC_ALL=C grep -qaP "$(sed 's/\./\\./g; s/[0-9.]/&\\x00/g' <<< "$version.0")" build/1v1.exe \
		|| stop "build/1v1.exe is not version $version. Build it again."

# Without folders, because Update.bat only moves files.
pack=$(mktemp -d)
trap 'rm -r "$pack"' EXIT
cp build/1v1.exe build/Licenses.txt release/Update.bat "$pack"
printf '%s\r\n' "$version" > "$pack/Version.txt"
rm -f "$zip"
(cd "$pack" && zip -q "$zip" *)

text="$news

**Play:** download **1v1-windows.zip** below, right-click it, choose Extract All and run \`1v1.exe\`. The two \"Source code\" files are not the game.

**Update:** double-click \`Update\` in the game's folder."

# A draft at first, so that nobody finds a release without the game.
id=$(gh api "repos/$repo/releases" -f tag_name="v$version" -f target_commitish="$commit" \
		-f name="1v1 $version" -f body="$text" -F draft=true --jq .id)
gh api "https://uploads.github.com/repos/$repo/releases/$id/assets?name=1v1-windows.zip" \
		-H "Content-Type: application/zip" --input "$zip" --silent
gh api -X PATCH "repos/$repo/releases/$id" -F draft=false --jq .html_url
