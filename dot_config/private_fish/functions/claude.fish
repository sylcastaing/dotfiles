# Inside a nvim terminal running in tmux, unset TMUX so the CLI does not attach to the outer tmux session
function claude
    if set -q NVIM
        env -u TMUX command claude $argv
    else
        command claude $argv
    end
end
