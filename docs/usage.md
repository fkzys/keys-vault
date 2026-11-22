# keys-vault

## Configuration

Defaults live in `/etc/keys-vault.conf`.
User overrides go to `$XDG_CONFIG_HOME/keys-vault.conf` (default: `~/.config/keys-vault.conf`).
CLI flags override both.

Create the user config only when you need non-default paths:

```ini
# ~/.config/keys-vault.conf
PLAIN_DIR = $HOME/secure/credentials
# CIPHER_DIR = $HOME/secure/.credentials.enc
```

The file uses one `KEY = VALUE` pair per line.
Paths may use `$HOME`, `${HOME}` or `~`.

### Variables

| Variable | Default | Description |
|---|---|---|
| `PLAIN_DIR` | `~/keys` | Plaintext mount point |
| `CIPHER_DIR` | Hidden `.enc` directory next to `PLAIN_DIR` | Encrypted ciphertext directory |

`CIPHER_DIR` is optional.
When it is not set, it is derived from `PLAIN_DIR`:

- `~/keys` → `~/.keys.enc`
- `~/secure/vault` → `~/secure/.vault.enc`

### Custom directory

Override the default location with `--dir` for that invocation:

```bash
keys-vault --dir=~/secure/credentials init
```

Or set `PLAIN_DIR` in the config and run `keys-vault init` without flags.

## Commands

| Command | Description |
|---|---|
| `init` | Create encrypted volume, print master key, store passphrase in keyring |
| `open` | Mount vault; recovers stale mounts; no-op if already mounted or not initialized |
| `close` | Unmount vault; handles stale mounts; no-op if not mounted |
| `status` | Print state: `open` / `locked` / `stale` / `not initialized` |
| `passwd` | Rotate gocryptfs passphrase and update keyring |

`init` creates the encrypted volume and asks for a passphrase: either generated or entered manually.
It fails if the vault already exists or if the mount point already contains files.

`open` mounts the vault using the passphrase stored in GNOME Keyring.
It does nothing if the vault is already mounted or was never initialized.
It recovers a stale mount before mounting.

`close` unmounts the vault, including a stale mount.
It does nothing if nothing is mounted.

`status` prints `open`, `locked`, `stale` or `not initialized`.

`passwd` rotates the passphrase and updates the keyring.
If the keyring has no entry, it can decrypt the vault with the master key or the current passphrase.

## Options

| Option | Description |
|---|---|
| `--dir PATH`, `--dir=PATH` | Plaintext mount point (default: `~/keys`) |
| `--cipher-dir PATH`, `--cipher-dir=PATH` | Encrypted ciphertext directory (default: derived from `--dir`) |
| `-h`, `--help` | Show usage information |
| `--version` | Show version |

## Master key recovery

`init` prints the gocryptfs master key once when run from a terminal.
Save it somewhere safe, for example in KeePassXC.
It is the only way to recover the vault if `gocryptfs.conf` is damaged or the passphrase is lost.
gocryptfs cannot show it again.

When output is not a terminal, gocryptfs suppresses the master key.
Run `init` interactively to see it.

`passwd` also accepts the master key when the keyring entry is missing.
That lets you set a new passphrase without the old one.

## Systemd integration

A user service is included for automatic mount on login:

```bash
systemctl --user enable --now keys-vault.service
```

The service starts the mount after GNOME Keyring is ready and unmounts the vault on stop.
It reads `~/.config/keys-vault.conf` automatically.

To pass extra flags, add a systemd drop-in:

```bash
systemctl --user edit keys-vault.service
```

```ini
[Service]
ExecStart=
ExecStart=/usr/bin/keys-vault --dir=%h/secure/credentials open
ExecStop=
ExecStop=/usr/bin/keys-vault --dir=%h/secure/credentials close
```
