#!/usr/bin/env fish

mkdir -p "$HOME/.config/fish/completions"

docker completion fish >"$HOME/.config/fish/completions/docker.fish"
mise completion fish >"$HOME/.config/fish/completions/mise.fish"
