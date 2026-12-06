#!/usr/bin/env fish
# Load_config, finalize_dirs, kr_attr, gen_pass
#
# Copyright (C) 2026 fkzys <fkzys@proton.me>
#                    https://github.com/fkzys/keys-vault
#
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# You should have received a copy of the GNU Affero General Public License
# along with this program.  If not, see <https://www.gnu.org/licenses/>.

source (status dirname)/test_harness.fish

set -g TEST_NAME test_config


section "load_config: basic key=value"

printf '%s\n' 'PLAIN_DIR = /mnt/vault' > "$TESTDIR/basic.conf"

set -g PLAIN_DIR "$HOME/keys"
load_config "$TESTDIR/basic.conf"
assert_eq "basic key=value" "/mnt/vault" "$PLAIN_DIR"


printf '%s\n' 'PLAIN_DIR=/mnt/vault' > "$TESTDIR/nospace.conf"

set -g PLAIN_DIR "$HOME/keys"
load_config "$TESTDIR/nospace.conf"
assert_eq "no spaces around =" "/mnt/vault" "$PLAIN_DIR"


section "load_config: quoted values"

printf '%s\n' 'PLAIN_DIR = "/mnt/vault"' > "$TESTDIR/dquote.conf"

set -g PLAIN_DIR "$HOME/keys"
load_config "$TESTDIR/dquote.conf"
assert_eq "double-quoted value" "/mnt/vault" "$PLAIN_DIR"

printf '%s\n' "PLAIN_DIR = '/mnt/vault'" > "$TESTDIR/squote.conf"

set -g PLAIN_DIR "$HOME/keys"
load_config "$TESTDIR/squote.conf"
assert_eq "single-quoted value" "/mnt/vault" "$PLAIN_DIR"


section "load_config: comments and blank lines"

printf '%s\n' '# This is a comment' 'PLAIN_DIR = /mnt/vault' '' '# Another comment' > "$TESTDIR/comments.conf"

set -g PLAIN_DIR "$HOME/keys"
load_config "$TESTDIR/comments.conf"
assert_eq "comments and blanks skipped" "/mnt/vault" "$PLAIN_DIR"


section "load_config: inline comments"

printf '%s\n' 'PLAIN_DIR = /mnt/vault # this is an inline comment' > "$TESTDIR/inline.conf"

set -g PLAIN_DIR "$HOME/keys"
load_config "$TESTDIR/inline.conf"
assert_eq "inline comment stripped" "/mnt/vault" "$PLAIN_DIR"


section "load_config: whitespace trimming"

printf '%s\n' '  PLAIN_DIR   =   /mnt/vault' > "$TESTDIR/ws.conf"

set -g PLAIN_DIR "$HOME/keys"
load_config "$TESTDIR/ws.conf"
assert_eq "whitespace trimmed" "/mnt/vault" "$PLAIN_DIR"


section "load_config: unknown key warning"

printf '%s\n' 'UNKNOWN_KEY = value' 'PLAIN_DIR = /mnt/vault' > "$TESTDIR/unknown.conf"

set -g PLAIN_DIR "$HOME/keys"
load_config "$TESTDIR/unknown.conf" 2>"$TESTDIR/unknown_stderr"
set _out (cat "$TESTDIR/unknown_stderr")
assert_contains "unknown key warns" "unknown config key" "$_out"
assert_eq "known key still set" "/mnt/vault" "$PLAIN_DIR"


section "load_config: missing file"

set -g PLAIN_DIR "$HOME/keys"
run_cmd load_config "$TESTDIR/nonexistent.conf"
assert_eq "missing file → rc 0" "0" "$_rc"
assert_eq "PLAIN_DIR unchanged" "$HOME/keys" "$PLAIN_DIR"


section "load_config: both variables"

printf '%s\n' 'PLAIN_DIR = /mnt/plain' 'CIPHER_DIR = /mnt/cipher' > "$TESTDIR/both.conf"

set -g PLAIN_DIR "$HOME/keys"
set -g CIPHER_DIR ""
load_config "$TESTDIR/both.conf"
assert_eq "PLAIN_DIR set" "/mnt/plain" "$PLAIN_DIR"
assert_eq "CIPHER_DIR set" "/mnt/cipher" "$CIPHER_DIR"


section "load_config: user overrides system"

printf '%s\n' 'PLAIN_DIR = /sys/path' 'CIPHER_DIR = /sys/cipher' > "$TESTDIR/sys.conf"

printf '%s\n' 'PLAIN_DIR = /user/path' > "$TESTDIR/user.conf"

set -g PLAIN_DIR "$HOME/keys"
set -g CIPHER_DIR ""
load_config "$TESTDIR/sys.conf"
load_config "$TESTDIR/user.conf"
assert_eq "user overrides PLAIN_DIR" "/user/path" "$PLAIN_DIR"
assert_eq "system CIPHER_DIR preserved" "/sys/cipher" "$CIPHER_DIR"


section "load_config: \$HOME as literal string"

printf '%s\n' 'PLAIN_DIR = $HOME/vault' > "$TESTDIR/home_var.conf"

set -g PLAIN_DIR ""
load_config "$TESTDIR/home_var.conf"
# Parser stores literal $HOME — expansion happens in finalize_dirs
assert_eq "\$HOME stored literally" '$HOME/vault' "$PLAIN_DIR"


section "finalize_dirs: \$HOME expansion"

set -g PLAIN_DIR '$HOME/vault'
set -g CIPHER_DIR ""
finalize_dirs
assert_eq "\$HOME expanded in PLAIN_DIR" "$HOME/vault" "$PLAIN_DIR"


section "finalize_dirs: \${HOME} expansion"

set -g PLAIN_DIR '${HOME}/vault'
set -g CIPHER_DIR ""
finalize_dirs
assert_eq "\${HOME} expanded in PLAIN_DIR" "$HOME/vault" "$PLAIN_DIR"


section "finalize_dirs: tilde expansion"

set -g PLAIN_DIR "~/vault"
set -g CIPHER_DIR ""
finalize_dirs
assert_eq "~ expanded in PLAIN_DIR" "$HOME/vault" "$PLAIN_DIR"


section "finalize_dirs: default CIPHER_DIR derivation"

set -g PLAIN_DIR "$HOME/keys"
set -g CIPHER_DIR ""
finalize_dirs
assert_eq "~/keys → ~/.keys.enc" "$HOME/.keys.enc" "$CIPHER_DIR"

set -g PLAIN_DIR "$HOME/secure/vault"
set -g CIPHER_DIR ""
finalize_dirs
assert_eq "nested → parent/.base.enc" "$HOME/secure/.vault.enc" "$CIPHER_DIR"


section "finalize_dirs: explicit CIPHER_DIR"

set -g PLAIN_DIR "$HOME/keys"
set -g CIPHER_DIR "/custom/cipher"
finalize_dirs
assert_eq "explicit CIPHER_DIR preserved" "/custom/cipher" "$CIPHER_DIR"

set -g PLAIN_DIR "$HOME/keys"
set -g CIPHER_DIR '$HOME/.custom.enc'
finalize_dirs
assert_eq "CIPHER_DIR \$HOME expanded" "$HOME/.custom.enc" "$CIPHER_DIR"

set -g PLAIN_DIR "$HOME/keys"
set -g CIPHER_DIR '${HOME}/.custom.enc'
finalize_dirs
assert_eq "CIPHER_DIR \${HOME} expanded" "$HOME/.custom.enc" "$CIPHER_DIR"


section "kr_attr"

set -g PLAIN_DIR "/home/user/keys"
assert_eq "kr_attr format" "keys-vault:/home/user/keys" (kr_attr)

set -g PLAIN_DIR "/home/user/other"
assert_eq "kr_attr changes with path" "keys-vault:/home/user/other" (kr_attr)


section "gen_pass"

set _pass (gen_pass)
assert_match "gen_pass base64 output" '^[A-Za-z0-9+/=]+$' "$_pass"
assert_eq "gen_pass length (32 bytes → 44 base64 chars)" "44" (string length -- "$_pass")

set _pass2 (gen_pass)
if test "$_pass" != "$_pass2"
    ok "gen_pass produces unique output"
else
    fail "gen_pass returned same value twice"
end


summary
