#!/bin/bash
# Copies the bar widget into an Omarchy plugins folder. Only for installs made
# from a clone: with `omarchy plugin add` the plugin folder is the clone itself.
# Used by `make install-plugin` and by install.sh.
#
# Usage: copy-plugin.sh [--status] DEST
#
# A folder that is already at DEST is never deleted:
#   - a git checkout, a symlink, or a folder that is not this plugin: nothing
#     is touched, and the copy is refused
#   - the same files as this version: left as it is
#   - anything else (an older version, or a copy you changed): moved to a
#     hidden backup next to it, .<name>.bak.<date>, before the new copy takes
#     its place. Omarchy does not load hidden folders.
#
# --status changes nothing and prints which case applies: new, same, changed,
# git or foreign.

set -euo pipefail

# What the bar widget is made of.
FILES=(manifest.json Panel.qml hosts i18n LICENSE)

die() { printf 'copy-plugin.sh: %s\n' "$*" >&2; exit 1; }

status_only=0
case "${1:-}" in
  -h | --help) sed -n '2,/^$/s/^# \{0,1\}//p' "$0"; exit 0 ;;
  --status) status_only=1; shift ;;
esac
(($# == 1)) && [[ -n $1 ]] || die "usage: copy-plugin.sh [--status] DEST"
dest=${1%/}
[[ $dest == /* ]] || dest="$PWD/$dest"
cd "$(dirname "$(readlink -f "$0")")"

manifest_id() { # manifest.json -> its plugin id; read without jq, like install.sh
  sed -n 's/^[[:space:]]*"id"[[:space:]]*:[[:space:]]*"\([A-Za-z0-9._-]*\)".*/\1/p' "$1" 2>/dev/null | head -n1
}

# Whether DEST holds exactly the files of this version, and nothing more.
same_files() {
  local f
  for f in "${FILES[@]}"; do
    diff -rq -- "$f" "$dest/$f" >/dev/null 2>&1 || return 1
  done
  [[ $(find "$dest" -mindepth 1 -maxdepth 1 -printf '%f\n' | sort) == "$(printf '%s\n' "${FILES[@]}" | sort)" ]]
}

id=$(manifest_id manifest.json)
[[ -n $id ]] || die "could not read the plugin id from manifest.json"

# Sets state, and why when the copy has to be refused.
why=""
if [[ -L $dest ]]; then
  state=foreign why="$dest is a symlink; not replacing it"
elif [[ ! -e $dest ]]; then
  state=new
elif [[ $(readlink -f "$dest") == "$(readlink -f "$PWD")" ]]; then
  state=foreign why="$dest is this folder; there is nothing to copy"
elif [[ -e $dest/.git ]]; then
  state=git why="$dest is a git checkout; not replacing it (update it with: omarchy plugin update $id)"
elif [[ ! -d $dest || $(manifest_id "$dest/manifest.json") != "$id" ]]; then
  state=foreign why="$dest is not the $id plugin; not replacing it (move it away first)"
elif same_files; then
  state=same
else
  state=changed
fi

if ((status_only)); then
  echo "$state"
  exit 0
fi

case "$state" in
  same) echo "$dest is already this version; left as it is"; exit 0 ;;
  git | foreign) die "$why" ;;
esac

parent=$(dirname "$dest")
name=$(basename "$dest")
mkdir -p "$parent"

# Build the new copy next to DEST first, so DEST is only ever swapped for a
# complete folder. Hidden, so the shell does not load it half-made.
stage=$(mktemp -d "$parent/.$name.new.XXXXXX")
trap 'rm -rf -- "$stage"' EXIT # only the folder made on the line above
cp -r -- "${FILES[@]}" "$stage/"
chmod "$(printf '%o' $((0777 & ~$(umask))))" "$stage" # mktemp made it private

backup=""
if [[ $state == changed ]]; then
  # Same naming as the backups `omarchy plugin remove` leaves.
  base="$parent/.$name.bak.$(date -u +%Y%m%d%H%M%S)"
  backup=$base
  n=1
  while [[ -e $backup || -L $backup ]]; do
    backup="$base-$n"
    n=$((n + 1))
  done
  mv -T -- "$dest" "$backup" || die "could not move $dest to $backup; nothing was changed"
fi

if ! mv -T -- "$stage" "$dest"; then
  [[ -z $backup ]] || mv -T -- "$backup" "$dest" || true
  die "could not put the new copy at $dest"
fi
trap - EXIT

echo "Bar widget copied to $dest"
[[ -z $backup ]] || echo "The copy that was there is kept in $backup"
