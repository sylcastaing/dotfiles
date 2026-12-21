# Inside a nvim terminal running in tmux, unset TMUX/TMUX_PANE so the CLI does not attach to the outer tmux session
function vibe
    if set -q NVIM
        env -u TMUX -u TMUX_PANE command vibe $argv
    else
        command vibe $argv
    end
end
