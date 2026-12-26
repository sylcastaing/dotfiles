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
```

## GPG

Commits and tags are signed. chezmoi sets up git and `gpg-agent`, but the keys
themselves never go in this repo. On a work machine there are two keys, one per
email: personal, and work for the repositories under `git.work.dir`.

On a new Mac, leave the signing keys empty when `chezmoi init` asks for them,
then create or import the keys and set them as below. Commits fail until then.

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
