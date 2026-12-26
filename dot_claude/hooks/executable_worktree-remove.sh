#!/usr/bin/env bash
set -euo pipefail
path=$(jq -er .worktree_path)
branch=$(git -C "$path" branch --show-current)
common=$(git -C "$path" rev-parse --path-format=absolute --git-common-dir)

if [ -n "$(git -C "$path" status --porcelain --untracked-files=normal)" ]; then
  echo "Kept $path: uncommitted changes" >&2
  exit 1
fi

# Commits that no other branch, local or remote, contains
unmerged=$(git -C "$path" rev-list --count HEAD --not --exclude="$branch" --branches --remotes)
if [ -z "$branch" ] && [ "$unmerged" -gt 0 ]; then
  echo "Kept $path: detached HEAD with $unmerged commit(s) on no branch" >&2
  exit 1
fi

# Ignored files (node_modules, .env) make `worktree remove` refuse without --force
git -C "$path" worktree remove --force "$path"

if [ "$unmerged" -gt 0 ]; then
  echo "Kept branch $branch: $unmerged commit(s) on no other branch" >&2
elif [ -n "$branch" ]; then
  git --git-dir="$common" branch -D "$branch" >/dev/null
fi
