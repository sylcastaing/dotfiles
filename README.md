# dotfiles

## Install on a new Mac

### 1. Run chezmoi

```sh
sh -c "$(curl -fsLS get.chezmoi.io)" -- init --apply --use-builtin-git true sylcastaing
```

`--use-builtin-git true`: on a fresh Mac, `/usr/bin/git` is only a stub that
asks to install the Xcode Command Line Tools.

It asks for the machine type, the emails and the signing keys: leave the signing
keys empty, they do not exist yet. It then installs Homebrew and the `Brewfile`,
writes the config files, and sets fish, tmux, sketchybar, mise and macOS up. The
Mac password is asked along the way.

Log out and back in at the end, to apply all the macOS settings.

### 2. Create the keys

1. [SSH](#ssh), to push and pull
2. [GPG](#gpg), to sign commits: they fail until then

The repo was cloned over HTTPS. Once the SSH key works:

```sh
chezmoi git -- remote set-url origin git@github.com:sylcastaing/dotfiles.git
```

### 3. Finish by hand

- `~/.config/fish/local.fish`: tokens and machine-specific variables, never synced
- AeroSpace: allow it in System Settings > Privacy & Security > Accessibility
- Openbar: open it and enable the Claude Code and Vibe integrations, it writes
  their hooks itself
- Raycast: set its hotkey to cmd+space, Spotlight no longer uses it
- `colima start`, then `docker login <registry>`
- `claude` and `vibe`: log in
- `nvim`: the first start installs the plugins and language servers

## Day to day

```sh
chezmoi status                 # what differs between the Mac and the repo
chezmoi diff                   # the same, in detail
chezmoi re-add <file>          # Mac to repo, after editing a config file
chezmoi add <file>             # start tracking a file
chezmoi apply                  # repo to Mac
chezmoi update                 # pull, then apply
```

`re-add` does not work on these, edit them in the repo:

- `modify_*` (Claude Code settings, docker): only the listed keys are synced, the
  app owns the rest of the file
- `*.tmpl`: templates
- `create_*` (vibe): written once if missing, never updated after

## Config

Answers given to `chezmoi init`, in `~/.config/chezmoi/chezmoi.toml`. Change them
with `chezmoi edit-config`, then `chezmoi apply`.

```toml
[data]
  type = "work" # or "personal"

  git.personal.email =
  git.personal.signingkey =

  # Work identity, used for the repositories under this directory
  git.work.dir = # with a trailing slash, like ~/Dev/work/
  git.work.email =
  git.work.signingkey =
```

## SSH

One key per Mac, never copied nor synced: a lost Mac is then revoked alone. The
same key serves GitHub and GitLab. chezmoi only writes `~/.ssh/config`.

```sh
ssh-keygen -t ed25519 -C "$(scutil --get ComputerName)"   # default path, with a passphrase
ssh-add --apple-use-keychain ~/.ssh/id_ed25519            # keep the passphrase in the keychain
pbcopy < ~/.ssh/id_ed25519.pub
```

Paste the public key in the SSH keys settings of GitHub and GitLab, then test:

```sh
ssh -T git@github.com
ssh -T git@gitlab.com
```

The first connection shows the server fingerprint: compare it with the one
published by [GitHub](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/githubs-ssh-key-fingerprints)
or [GitLab](https://docs.gitlab.com/user/gitlab_com/#ssh-host-keys-fingerprints).

To add or change the passphrase of an existing key:

```sh
ssh-keygen -p -f ~/.ssh/id_ed25519
ssh-add --apple-use-keychain ~/.ssh/id_ed25519
```

## GPG

Commits and tags are signed. chezmoi sets up git and `gpg-agent`, but the keys
themselves never go in this repo. On a work machine there are two keys, one per
email: personal, and work for the repositories under `git.work.dir`.

On a new Mac, create or import the keys, then set their IDs as below.

### Create a key

```sh
gpg --quick-generate-key "Name <email>" ed25519 sign 2y
gpg --list-secret-keys --keyid-format=long
```

- Choose a strong passphrase and store it in the password manager.
- The email must be the git one, verified on GitHub or GitLab.
- The key ID is the part after `ed25519/` on the `sec` line.

Copy the public key, then add it in the GPG keys settings of GitHub or GitLab:

```sh
gpg --armor --export <key-id> | pbcopy
```

Put the key ID in `git.personal.signingkey` or `git.work.signingkey`:

```sh
chezmoi edit-config
chezmoi apply ~/.gitconfig ~/.gitconfig.work
```

### Back up a key, or move it to another Mac

On the old Mac:

```sh
gpg --armor --export-secret-keys <key-id> > key.asc
```

Keep `key.asc` in the password manager, with the revocation certificate
`~/.gnupg/openpgp-revocs.d/<fingerprint>.rev`, then delete the file.

On the new Mac:

```sh
gpg --import key.asc
echo "<fingerprint>:6:" | gpg --import-ownertrust
rm key.asc
```

### Renew a key

```sh
gpg --quick-set-expire <fingerprint> 2y
```

Then export the public key again and replace it on GitHub or GitLab.

### Passphrase

`pinentry-mac` asks for it in a macOS window at the first signature after a
restart, then at least every 12 hours. It is never saved in the keychain.

```sh
gpgconf --kill gpg-agent                      # forget the passphrase now
echo test | gpg --clearsign -u <key-id>       # test a signature
git log -1 --show-signature                   # check the last commit
```

If signing fails with `gpg failed to sign the data`, run the test above to see
the real error. After a change in `gpg-agent.conf`, kill the agent as above.
