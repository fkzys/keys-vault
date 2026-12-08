complete -c keys-vault -f

complete -c keys-vault -l dir -r -d 'Plaintext mount point' \
    -a '(__fish_complete_directories)'
complete -c keys-vault -l cipher-dir -r -d 'Encrypted ciphertext directory' \
    -a '(__fish_complete_directories)'
complete -c keys-vault -s h -l help -d 'Show help'
complete -c keys-vault -l version -d 'Show version'

complete -c keys-vault -f -n 'not __fish_seen_subcommand_from init open close status passwd' \
    -a init -d 'Create encrypted volume, store passphrase in keyring'
complete -c keys-vault -f -n 'not __fish_seen_subcommand_from init open close status passwd' \
    -a open -d 'Mount vault (passphrase from keyring)'
complete -c keys-vault -f -n 'not __fish_seen_subcommand_from init open close status passwd' \
    -a close -d 'Unmount vault'
complete -c keys-vault -f -n 'not __fish_seen_subcommand_from init open close status passwd' \
    -a status -d 'Print vault state'
complete -c keys-vault -f -n 'not __fish_seen_subcommand_from init open close status passwd' \
    -a passwd -d 'Rotate passphrase'
