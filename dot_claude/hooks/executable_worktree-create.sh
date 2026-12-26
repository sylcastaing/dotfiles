#!/usr/bin/env bash
set -euo pipefail
input=$(cat)
name=$(jq -r .name <<<"$input")
cwd=$(jq -r .cwd <<<"$input")
repo_root=$(git -C "$cwd" rev-parse --show-toplevel)
repo=$(basename "$repo_root")
# `feat/foo` would otherwise create a nested `repo-feat/foo` folder
dir="$(dirname "$repo_root")/$repo-${name//\//-}"

git -C "$repo_root" worktree add -b "worktree-$name" "$dir" HEAD >&2

# Ignored .env* files (any depth, outside node_modules)
(cd "$repo_root" && git ls-files --others --ignored --exclude-standard -z \
  | tr '\0' '\n' | grep -E '(^|/)\.env[^/]*$' | grep -v node_modules/ || true) \
  | while IFS= read -r f; do
      mkdir -p "$dir/$(dirname "$f")"
      cp "$repo_root/$f" "$dir/$f"
    done

# node_modules: APFS clone (copy-on-write, near-instant, no extra disk)
(cd "$repo_root" && find . -maxdepth 4 -name node_modules -type d -prune) \
  | while IFS= read -r nm; do
      mkdir -p "$dir/$(dirname "$nm")"
      cp -cR "$repo_root/$nm" "$dir/$nm" >&2 || cp -R "$repo_root/$nm" "$dir/$nm" >&2
    done
[ -f "$repo_root/.yarn/install-state.gz" ] && mkdir -p "$dir/.yarn" && cp "$repo_root/.yarn/install-state.gz" "$dir/.yarn/"

echo "$dir"
