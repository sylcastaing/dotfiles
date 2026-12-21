#!/usr/bin/env fish

set -l fish_path (command -v fish)

if not grep -qx "$fish_path" /etc/shells
    echo "$fish_path" | sudo tee -a /etc/shells
end

if test "$SHELL" != "$fish_path"
    chsh -s "$fish_path"
end
