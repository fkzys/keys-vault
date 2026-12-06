#!/usr/bin/env fish
# Command behavior with mocked external tools
#
# Copyright (C) 2026 fkzys <fkzys@proton.me>
#                    https://github.com/fkzys/keys-vault
#
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# You should have received a copy of the GNU Affero General Public License
# along with this program.  If not, see <https://www.gnu.org/licenses/>.

source (status dirname)/test_harness.fish

set -g TEST_NAME test_commands

set -g VAULT "$PROJECT_ROOT/bin/keys-vault"

set -g MOCK_STATE "$TESTDIR/mock_state"
mkdir -p "$MOCK_STATE" "$TESTDIR/no_config"

# on -init create gocryptfs.conf, always consume stdin
make_mock gocryptfs '
set -l _stdin "$GOCRYPTFS_STDIN"
if test -z "$_stdin"
    set _stdin /dev/null
end
cat > "$_stdin" 2>/dev/null
set -l _dir ""
set -l _init 0
set -l _sep 0
set -l _quiet 0
for _a in $argv
    if test "$_a" = "-init"
        set _init 1
    end
    if test "$_a" = "-q"; or test "$_a" = "-quiet"
        set _quiet 1
    end
    if test "$_a" = "--"
        set _sep 1
        continue
    end
    if test $_sep -eq 1; and test -z "$_dir"
        set _dir "$_a"
    end
end
if test $_init -eq 1; and test -n "$_dir"
    mkdir -p "$_dir"
    touch "$_dir/gocryptfs.conf"
end
if test $_quiet -eq 0
    echo "Your master key is:"
    echo "    deadbeef-deadbeef-deadbeef-deadbeef-deadbeef-deadbeef-deadbeef-deadbeef"
end
exit 0'

# store consumes stdin, lookup returns passphrase
make_mock_in "$MOCK_BIN" secret-tool '
switch "$argv[1]"
case store
    cat > /dev/null
case lookup
    echo "mock-passphrase"
end
exit 0'

make_mock_in "$MOCK_BIN" timeout '
set -e argv[1]
exec $argv'

make_mock_in "$MOCK_BIN" fusermount 'exit 0'

make_mock_in "$MOCK_BIN" mountpoint "
if test -f '$MOCK_STATE/mounted'
    exit 0
else
    exit 1
end"

# Helpers
function set_mounted
    touch "$MOCK_STATE/mounted"
end

function set_unmounted
    rm -f "$MOCK_STATE/mounted"
end

# With mocks
function run_vault
    set -g _out (env PATH="$MOCK_BIN:$ORIG_PATH" \
               GOCRYPTFS_STDIN="$TESTDIR/gocryptfs_stdin" \
               XDG_CONFIG_HOME="$TESTDIR/no_config" \
               fish "$VAULT" $argv 2>&1)
    set -g _rc $status
end

# With stdin input
function run_vault_input
    set -l input "$argv[1]"
    set -e argv[1]
    set -g _out (printf '%s' "$input" | env PATH="$MOCK_BIN:$ORIG_PATH" \
                                      GOCRYPTFS_STDIN="$TESTDIR/gocryptfs_stdin" \
                                      XDG_CONFIG_HOME="$TESTDIR/no_config" \
                                      fish "$VAULT" $argv 2>&1)
    set -g _rc $status
end

# Fresh test dirs for each test group
function new_test_dirs
    if not set -q _test_id
        set -g _test_id 0
    end
    set -g _test_id (math $_test_id + 1)
    set -g _plain "$TESTDIR/plain_$_test_id"
    set -g _cipher "$TESTDIR/cipher_$_test_id"
    mkdir -p "$_plain" "$_cipher"
    set_unmounted
end


section "pipeline_ok helper"

false | true
pipeline_ok $pipestatus
assert_eq "pipeline_ok detects producer failure" "1" "$status"

true | true
pipeline_ok $pipestatus
assert_eq "pipeline_ok accepts full success" "0" "$status"

true | false
pipeline_ok $pipestatus
assert_eq "pipeline_ok detects consumer failure" "1" "$status"


section "status: not initialized"

new_test_dirs
run_vault --dir="$_plain" --cipher-dir="$_cipher" status
assert_eq "not initialized → exit 0" "0" "$_rc"
assert_contains "prints not initialized" "not initialized" "$_out"


section "status: locked"

new_test_dirs
touch "$_cipher/gocryptfs.conf"
set_unmounted
run_vault --dir="$_plain" --cipher-dir="$_cipher" status
assert_eq "locked → exit 0" "0" "$_rc"
assert_contains "prints locked" "locked" "$_out"


section "status: open"

new_test_dirs
touch "$_cipher/gocryptfs.conf"
set_mounted
run_vault --dir="$_plain" --cipher-dir="$_cipher" status
assert_eq "open → exit 0" "0" "$_rc"
assert_contains "prints open" "open" "$_out"


section "init: already initialized"

new_test_dirs
touch "$_cipher/gocryptfs.conf"
run_vault --dir="$_plain" --cipher-dir="$_cipher" init
assert_eq "already initialized → exit 1" "1" "$_rc"
assert_contains "already initialized error" "already initialized" "$_out"


section "init: non-empty plain dir"

new_test_dirs
touch "$_plain/existing-file"
run_vault --dir="$_plain" --cipher-dir="$_cipher" init
assert_eq "non-empty dir → exit 1" "1" "$_rc"
assert_contains "non-empty error" "not empty" "$_out"


section "init: successful (auto-generated passphrase)"

new_test_dirs
rm -rf "$_cipher"
run_vault_input "1
" --dir="$_plain" --cipher-dir="$_cipher" init
assert_eq "init → exit 0" "0" "$_rc"
assert_contains "init shows Initialized" "Initialized" "$_out"
assert_contains "init shows master key" "Your master key is:" "$_out"
assert_contains "init warns on non-tty stdout" "stdout is not a terminal" "$_out"
if test -f "$_cipher/gocryptfs.conf"
    ok "gocryptfs.conf created"
else
    fail "gocryptfs.conf not created"
end


section "init: successful (user passphrase)"

new_test_dirs
rm -rf "$_cipher"
run_vault_input "2
testpassphrase
testpassphrase
" --dir="$_plain" --cipher-dir="$_cipher" init
assert_eq "init user pass → exit 0" "0" "$_rc"
assert_contains "init user pass shows Initialized" "Initialized" "$_out"
assert_contains "init user pass shows master key" "Your master key is:" "$_out"


section "init: mismatched passphrase"

new_test_dirs
rm -rf "$_cipher"
run_vault_input "2
pass1
pass2
" --dir="$_plain" --cipher-dir="$_cipher" init
assert_eq "mismatch → exit 1" "1" "$_rc"
assert_contains "mismatch error" "do not match" "$_out"


section "init: keyring store fails"

new_test_dirs
rm -rf "$_cipher"

# Override secret-tool to fail on store
make_mock_in "$MOCK_BIN" secret-tool '
switch "$argv[1]"
case store
    cat > /dev/null
    exit 1
case lookup
    echo "mock-passphrase"
end'

run_vault_input "1
" --dir="$_plain" --cipher-dir="$_cipher" init
assert_eq "store fail → exit 1" "1" "$_rc"
assert_contains "store fail error" "storing the passphrase in the keyring failed" "$_out"
assert_contains "store fail names vault" "$_cipher" "$_out"
assert_contains "store fail recovery hint" "keys-vault passwd" "$_out"

# Restore mock
make_mock_in "$MOCK_BIN" secret-tool '
switch "$argv[1]"
case store
    cat > /dev/null
case lookup
    echo "mock-passphrase"
end
exit 0'


section "open: not initialized → no-op"

new_test_dirs
set_unmounted
run_vault --dir="$_plain" --cipher-dir="$_cipher" open
assert_eq "not initialized → exit 0" "0" "$_rc"


section "open: already mounted → no-op"

new_test_dirs
touch "$_cipher/gocryptfs.conf"
set_mounted
run_vault --dir="$_plain" --cipher-dir="$_cipher" open
assert_eq "already mounted → exit 0" "0" "$_rc"


section "open: successful mount"

new_test_dirs
touch "$_cipher/gocryptfs.conf"
set_unmounted
run_vault --dir="$_plain" --cipher-dir="$_cipher" open
assert_eq "mount → exit 0" "0" "$_rc"
assert_not_contains "no error on mount" "failed" "$_out"


section "open: keyring lookup fails"

new_test_dirs
touch "$_cipher/gocryptfs.conf"
set_unmounted

# Override secret-tool to fail on lookup
make_mock_in "$MOCK_BIN" secret-tool '
switch "$argv[1]"
case store
    cat > /dev/null
case lookup
    exit 1
end'

run_vault --dir="$_plain" --cipher-dir="$_cipher" open
assert_eq "keyring fail → exit 1" "1" "$_rc"
assert_contains "keyring error" "keyring lookup failed" "$_out"

# Restore mock
make_mock_in "$MOCK_BIN" secret-tool '
switch "$argv[1]"
case store
    cat > /dev/null
case lookup
    echo "mock-passphrase"
end
exit 0'


section "close: not mounted → no-op"

new_test_dirs
set_unmounted
run_vault --dir="$_plain" --cipher-dir="$_cipher" close
assert_eq "not mounted → exit 0" "0" "$_rc"


section "close: successful unmount"

new_test_dirs
set_mounted
run_vault --dir="$_plain" --cipher-dir="$_cipher" close
assert_eq "unmount → exit 0" "0" "$_rc"


section "passwd: not initialized"

new_test_dirs
run_vault --dir="$_plain" --cipher-dir="$_cipher" passwd
assert_eq "passwd not initialized → exit 1" "1" "$_rc"
assert_contains "passwd not initialized error" "not initialized" "$_out"


section "passwd: successful rotation"

new_test_dirs
touch "$_cipher/gocryptfs.conf"
run_vault_input "1
" --dir="$_plain" --cipher-dir="$_cipher" passwd
assert_eq "passwd → exit 0" "0" "$_rc"
assert_contains "passwd rotated" "rotated" "$_out"


section "passwd: no keyring entry, master-key"

new_test_dirs
touch "$_cipher/gocryptfs.conf"

make_mock_in "$MOCK_BIN" secret-tool '
switch "$argv[1]"
case store
    cat > /dev/null
case lookup
    exit 1
end
exit 0'

set -g mk_dashed "11111111-22222222-33333333-44444444-55555555-66666666-77777777-88888888"
set -g mk_plain (string replace -a '-' '' -- $mk_dashed)
mock_clear_log gocryptfs
run_vault_input "y
a
$mk_dashed
2
newpass
newpass
" --dir="$_plain" --cipher-dir="$_cipher" passwd
assert_eq "passwd masterkey → exit 0" "0" "$_rc"
assert_contains "passwd masterkey offers option" "a) master-key" "$_out"
assert_contains "passwd masterkey rotated" "rotated" "$_out"
assert_contains "passwd masterkey uses stdin" "-masterkey=stdin" (mock_last_args gocryptfs)
assert_not_contains "passwd masterkey not on cmdline" "$mk_plain" (mock_last_args gocryptfs)
assert_file_contains "passwd masterkey sent via stdin" "$mk_plain" "$TESTDIR/gocryptfs_stdin"


section "passwd: invalid master key"

new_test_dirs
touch "$_cipher/gocryptfs.conf"
make_mock_in "$MOCK_BIN" secret-tool '
switch "$argv[1]"
case store
    cat > /dev/null
case lookup
    exit 1
end
exit 0'
run_vault_input "y
a
not-a-master-key
" --dir="$_plain" --cipher-dir="$_cipher" passwd
assert_eq "invalid master key → exit 1" "1" "$_rc"
assert_contains "invalid master key error" "invalid master key" "$_out"


section "passwd: no keyring entry, password"

new_test_dirs
touch "$_cipher/gocryptfs.conf"

mock_clear_log gocryptfs
run_vault_input "y
b
oldpass
2
newpass
newpass
" --dir="$_plain" --cipher-dir="$_cipher" passwd
assert_eq "passwd password → exit 0" "0" "$_rc"
assert_contains "passwd password offers option" "b) password" "$_out"
assert_contains "passwd password rotated" "rotated" "$_out"
set -g args (mock_last_args gocryptfs)
assert_contains "passwd password uses -passwd" "-passwd" "$args"
assert_not_contains "passwd password has no -masterkey" "-masterkey" "$args"


section "passwd: no keyring entry, declined"

new_test_dirs
touch "$_cipher/gocryptfs.conf"
run_vault_input "n
" --dir="$_plain" --cipher-dir="$_cipher" passwd
assert_eq "passwd declined → exit 1" "1" "$_rc"
assert_contains "passwd declined aborts" "aborted" "$_out"


section "passwd: keyring unavailable"

new_test_dirs
touch "$_cipher/gocryptfs.conf"
make_mock_in "$MOCK_BIN" secret-tool '
switch "$argv[1]"
case store
    cat > /dev/null
case lookup
    echo "secret-tool: org.freedesktop.DBus.Error.ServiceUnknown" >&2
    exit 1
end
exit 0'
run_vault --dir="$_plain" --cipher-dir="$_cipher" passwd
assert_eq "passwd unavailable → exit 1" "1" "$_rc"
assert_contains "passwd unavailable error" "keyring unavailable" "$_out"


section "passwd: keyring store fails"

new_test_dirs
touch "$_cipher/gocryptfs.conf"
make_mock_in "$MOCK_BIN" secret-tool '
switch "$argv[1]"
case store
    cat > /dev/null
    exit 1
case lookup
    echo "mock-passphrase"
end'
run_vault_input "1
" --dir="$_plain" --cipher-dir="$_cipher" passwd
assert_eq "passwd store fail → exit 1" "1" "$_rc"
assert_contains "passwd store fail error" "storing it in the keyring failed" "$_out"
assert_not_contains "passwd store fail no success" "rotated and updated" "$_out"


section "passwd: empty keyring entry"

new_test_dirs
touch "$_cipher/gocryptfs.conf"
make_mock_in "$MOCK_BIN" secret-tool '
switch "$argv[1]"
case store
    cat > /dev/null
case lookup
    exit 0
end
exit 0'
run_vault_input "y
b
oldpass
2
newpass
newpass
" --dir="$_plain" --cipher-dir="$_cipher" passwd
assert_eq "empty entry → exit 0" "0" "$_rc"
assert_contains "empty entry treated as missing" "b) password" "$_out"


section "passwd: stderr warning does not pollute passphrase"

new_test_dirs
touch "$_cipher/gocryptfs.conf"
make_mock_in "$MOCK_BIN" secret-tool '
switch "$argv[1]"
case store
    cat > /dev/null
case lookup
    echo "GLib-WARNING: noise" >&2
    echo "real-passphrase"
end
exit 0'
mock_clear_log gocryptfs
run_vault_input "2
newpass
newpass
" --dir="$_plain" --cipher-dir="$_cipher" passwd
assert_eq "stderr warning → exit 0" "0" "$_rc"
assert_file_contains "clean passphrase passed to gocryptfs" "real-passphrase" "$TESTDIR/gocryptfs_stdin"
assert_not_contains "stderr warning not in gocryptfs stdin" "GLib-WARNING" (cat "$TESTDIR/gocryptfs_stdin")


section "kr_lookup_status: temp file under XDG_RUNTIME_DIR"

new_test_dirs
touch "$_cipher/gocryptfs.conf"
mkdir -p "$TESTDIR/run"
make_mock_in "$MOCK_BIN" secret-tool "
switch \"\$argv[1]\"
case store
    cat > /dev/null
case lookup
    readlink /proc/\$fish_pid/fd/2 > '$TESTDIR/stderr_path' 2>/dev/null
    echo 'dbus error' >&2
    exit 1
end
exit 0"
set -gx XDG_RUNTIME_DIR "$TESTDIR/run"
run_vault --dir="$_plain" --cipher-dir="$_cipher" passwd
set -e XDG_RUNTIME_DIR
assert_eq "xrd: unavailable rc" "1" "$_rc"
assert_contains "xrd: temp under XDG_RUNTIME_DIR" "$TESTDIR/run/keys-vault." (cat "$TESTDIR/stderr_path" 2>/dev/null)

# Restore default secret-tool mock
make_mock_in "$MOCK_BIN" secret-tool '
switch "$argv[1]"
case store
    cat > /dev/null
case lookup
    echo "mock-passphrase"
end
exit 0'


summary
