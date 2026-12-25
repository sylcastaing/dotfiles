#!/bin/sh

set -e

# SbarLua is not packaged in Homebrew: build it into ~/.local/share/sketchybar_lua
if [ ! -f "$HOME/.local/share/sketchybar_lua/sketchybar.so" ]; then
  tmp_dir="$(mktemp -d)"
  git clone --depth 1 https://github.com/FelixKratz/SbarLua.git "$tmp_dir"
  (cd "$tmp_dir" && make install)
  rm -rf "$tmp_dir"

  # The service was started by brew bundle before SbarLua existed
  brew services restart sketchybar
fi
