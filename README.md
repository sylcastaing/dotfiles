# dotfiles

## Install on a new Mac

```sh
sh -c "$(curl -fsLS get.chezmoi.io)" -- init --apply --use-builtin-git true sylcastaing
```

`--use-builtin-git true`: on a fresh Mac, `/usr/bin/git` is only a stub that
asks to install the Xcode Command Line Tools.

## Config

Config `~/.config/chezmoi/chezmoi.toml`

```toml
[data]
  type = "work"

  git.personal.email =
  git.personal.signingkey =

  git.work.dir =
  git.work.email =
  git.work.signingkey =
````

