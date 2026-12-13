#!/usr/bin/env bash
set -euo pipefail
umask 077

coreutils_bin=$1
source_dir=$2
source_key=$HOME/.config/ai901/site-key.json
target_dir=$HOME/.pi/agent/extensions/sub2api-pi-codex
target_key=$target_dir/site-key.json

if [[ -L $target_dir || -L $target_key ]]; then
  printf 'Refusing to replace symlink: %s\n' "${target_key}" >&2
  exit 1
fi

"$coreutils_bin/mkdir" -p "$target_dir"

# The component resolves site-key.json next to index.ts, so these files must be
# real copies rather than links into the read-only Nix Store.
for file in index.ts package.json README.md; do
  if [[ -L $target_dir/$file ]]; then
    "$coreutils_bin/rm" -f "$target_dir/$file"
  fi
  "$coreutils_bin/cp" "$source_dir/$file" "$target_dir/$file"
  "$coreutils_bin/chmod" 644 "$target_dir/$file"
done

if [[ ! -f $source_key ]]; then
  if [[ -f $target_key ]]; then
    printf 'AI901 site key source missing; keeping existing %s\n' "$target_key" >&2
  else
    printf 'AI901 site key missing: write it to %s\n' "$source_key" >&2
  fi
  exit 0
fi

temp_file=$("$coreutils_bin/mktemp" "$target_dir/.site-key.json.XXXXXX")
trap '"$coreutils_bin/rm" -f "$temp_file"' EXIT
"$coreutils_bin/cp" "$source_key" "$temp_file"
"$coreutils_bin/chmod" 600 "$temp_file"
"$coreutils_bin/mv" -f "$temp_file" "$target_key"
trap - EXIT
