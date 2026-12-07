# keys-vault

[![CI](https://github.com/fkzys/keys-vault/actions/workflows/ci.yml/badge.svg)](https://github.com/fkzys/keys-vault/actions/workflows/ci.yml)
![License](https://img.shields.io/github/license/fkzys/keys-vault)
[![Spec](https://img.shields.io/endpoint?url=https://raw.githubusercontent.com/fkzys/specs/refs/heads/main/version.json&maxAge=300)](https://github.com/fkzys/specs)

File-based encryption for sensitive directories via [gocryptfs](https://github.com/rfjakob/gocryptfs) + gnome Keyring.

Encrypted ciphertext is stored in a hidden directory; plaintext is mounted via FUSE. The passphrase is stored in gnome Keyring for automatic unlock.

## Docs

- **[usage](docs/usage.md)**
    - [Configuration](docs/usage.md#configuration)
        - [Variables](docs/usage.md#variables)
        - [Custom directory](docs/usage.md#custom-directory)
    - [Commands](docs/usage.md#commands)
    - [Options](docs/usage.md#options)
    - [Master key recovery](docs/usage.md#master-key-recovery)
    - [Systemd integration](docs/usage.md#systemd-integration)
- **[notes](docs/notes.md)**
    - [Keyring](docs/notes.md#keyring)
    - [Vault states](docs/notes.md#vault-states)
    - [Stale mount recovery](docs/notes.md#stale-mount-recovery)

## Installation

### AUR

```bash
yay -S keys-vault
```

### [gitpkg](https://github.com/fkzys/gitpkg)
```bash
gitpkg install keys-vault
```

### Manual

```bash
git clone https://github.com/fkzys/keys-vault.git
cd keys-vault
sudo make install
```

## Usage

```bash
keys-vault init
keys-vault open     # mount
keys-vault status
keys-vault close    # unmount
```

`init` prints the gocryptfs master key once. It's the only way to recover the vault if `gocryptfs.conf` is damaged or the passphrase is lost.
See [master key recovery](docs/usage.md#master-key-recovery).

## Dependencies

- [fish](https://fishshell.com/)
- [gocryptfs](https://github.com/rfjakob/gocryptfs)
- `libsecret` (`secret-tool`)
- `fuse-common` (`fusermount`)
- `gnome-keyring`

## License

AGPL-3.0-or-later
