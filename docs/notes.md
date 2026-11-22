# keys-vault

## Keyring

The passphrase is stored in GNOME Keyring, one entry per vault.
The entry is tied to `PLAIN_DIR`.
Changing the path means the old entry is not found.

`open` does not prompt for a passphrase.
If the keyring is locked or unavailable, the mount fails.

If the entry is missing, `passwd` offers to set a new passphrase.
It can decrypt the vault with the master key or the current passphrase, so a keyring reset does not lock you out.

If saving the passphrase fails, the vault is still created or rotated and the command exits with an error.
Run `keys-vault passwd` again to store it.

## Vault states

`status` prints one of:

- `not initialized` — no vault exists yet
- `locked` — vault exists but is not mounted
- `open` — vault is mounted
- `stale` — the mount is dead and needs recovery

## Stale mount recovery

If the gocryptfs process dies, the mountpoint can stay behind in a broken state.
Accessing it fails with "Transport endpoint is not connected".

`open` and `close` detect this and force-unmount the stale mountpoint.
`status` reports it as `stale`.
