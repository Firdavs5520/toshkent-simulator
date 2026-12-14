#!/usr/bin/env bash
# Fetch third-party repos from manifest.tsv at their pinned commit into tools/thirdparty/vendor/
# (git-ignored; tools/ has .gdignore, so Godot never imports or exports them).
# Usage: fetch.sh owner/repo [...] | --kind KIND | --owner THREAD | --list
# Nothing is copied into res://addons: the owning thread integrates an addon by hand and tests it.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
man="$here/manifest.tsv"; dest="$here/vendor"; mkdir -p "$dest"
pick() { awk -F'\t' -v c="$1" -v v="$2" '!/^#/ && $c ~ v {print $2}' "$man"; }
case "${1:-}" in
  ""|-h|--help) sed -n 2,5p "$0"; exit 0;;
  --list) awk -F'\t' '!/^#/{printf "%-4s %-45s %-13s %-10s %s\n",$1,$2,$6,$7,$8}' "$man"; exit 0;;
  --kind) repos=$(pick 6 "^$2\$");;
  --owner) repos=$(pick 8 "$2");;
  *) repos="$*";;
esac
for r in $repos; do
  line=$(awk -F'\t' -v r="$r" '$2==r' "$man")
  [ -z "$line" ] && { echo "not in manifest: $r" >&2; continue; }
  sha=$(cut -f3 <<<"$line"); st=$(cut -f7 <<<"$line"); note=$(cut -f10 <<<"$line")
  [ "$st" = skip ] && { echo "skip $r: $note"; continue; }
  d="$dest/${r/\//__}"
  if [ -d "$d/.git" ] && [ "$(git -C "$d" rev-parse HEAD)" = "$sha" ]; then echo "ok   $r"; continue; fi
  rm -rf "$d"; git init -q "$d"
  git -C "$d" fetch -q --depth 1 "https://github.com/$r" "$sha"
  git -C "$d" -c advice.detachedHead=false checkout -q FETCH_HEAD
  echo "got  $r @ ${sha:0:10} ($st)"
done
