#!/usr/bin/env fish

function generate-completions --description "Generate fish completions for specified commands"
    switch $argv[1]
        case docker
            docker completion fish >~/.config/fish/completions/docker.fish
            echo "Docker completions generated and saved to ~/.config/fish/completions/docker.fish"
        case '*'
            echo "Unknown command: $argv[1]"
            echo "Usage: fish <docker>"
    end
end
