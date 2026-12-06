#!/usr/bin/env fish
# Shared test harness for keys-vault unit tests.
# Sourced by individual test files.
#
# Copyright (C) 2026 fkzys <fkzys@proton.me>
#                    https://github.com/fkzys/keys-vault
#
# SPDX-License-Identifier: AGPL-3.0-or-later
#
# You should have received a copy of the GNU Affero General Public License
# along with this program.  If not, see <https://www.gnu.org/licenses/>.

set -g PASS 0
set -g FAIL 0
set -g TESTS 0

# Helpers
function ok
    set -g PASS (math $PASS + 1)
    set -g TESTS (math $TESTS + 1)
    echo "  ✓ $argv[1]"
end

function fail
    set -g FAIL (math $FAIL + 1)
    set -g TESTS (math $TESTS + 1)
    echo "  ✗ $argv[1]"
end

function assert_eq
    set -l desc $argv[1]
    set -l expected $argv[2]
    set -l actual $argv[3]
    if test "$expected" = "$actual"
        ok "$desc"
    else
        fail "$desc (expected='$expected', got='$actual')"
    end
end

function assert_match
    set -l desc $argv[1]
    set -l pattern $argv[2]
    set -l actual $argv[3]
    if string match -qr -- "$pattern" "$actual"
        ok "$desc"
    else
        fail "$desc (pattern='$pattern' not found in '$actual')"
    end
end

function assert_contains
    set -l desc $argv[1]
    set -l needle $argv[2]
    set -l haystack $argv[3]
    if string match -q -- "*$needle*" "$haystack"
        ok "$desc"
    else
        fail "$desc (needle='$needle' not in output)"
    end
end

function assert_not_contains
    set -l desc $argv[1]
    set -l needle $argv[2]
    set -l haystack $argv[3]
    if not string match -q -- "*$needle*" "$haystack"
        ok "$desc"
    else
        fail "$desc (needle='$needle' unexpectedly found)"
    end
end

function assert_file_exists
    set -l desc $argv[1]
    set -l path $argv[2]
    if test -e "$path"
        ok "$desc"
    else
        fail "$desc (missing: $path)"
    end
end

function assert_file_not_exists
    set -l desc $argv[1]
    set -l path $argv[2]
    if not test -e "$path"
        ok "$desc"
    else
        fail "$desc (unexpected: $path)"
    end
end

function assert_file_contains
    set -l desc $argv[1]
    set -l needle $argv[2]
    set -l file $argv[3]
    if grep -qF -- "$needle" "$file" 2>/dev/null
        ok "$desc"
    else
        fail "$desc (needle='$needle' not in $file)"
    end
end

# Sets globals: _rc, _out
function run_cmd
    set -l cmd $argv[1]
    set -l rest $argv[2..-1]
    set -g _out ($cmd $rest 2>&1)
    set -g _rc $status
end

function assert_rc
    set -l desc $argv[1]
    set -l expected $argv[2]
    set -l cmd $argv[3]
    set -l rest $argv[4..-1]
    set -l rc 0
    $cmd $rest >/dev/null 2>&1
    or set rc $status
    assert_eq "$desc" "$expected" "$rc"
end

function section
    echo ""
    echo "── $argv[1] ──"
end


function mock_call_count
    set -l name $argv[1]
    set -l log "$TESTDIR/mock_calls_$name.log"
    if test -f "$log"
        wc -l < "$log" | string trim
    else
        echo "0"
    end
end

function mock_last_args
    set -l name $argv[1]
    set -l log "$TESTDIR/mock_calls_$name.log"
    if test -f "$log"
        tail -1 "$log"
    else
        echo ""
    end
end

function mock_clear_log
    set -l name $argv[1]
    set -l log "$TESTDIR/mock_calls_$name.log"
    printf '' > "$log"
end


set -g TESTDIR (mktemp -d)
function __kv_cleanup --on-event fish_exit
    rm -rf "$TESTDIR"
end

set -g MOCK_BIN "$TESTDIR/mock_bin"
mkdir -p "$MOCK_BIN"

set -g ORIG_PATH (string join ':' -- $PATH)

# Write a mock script into MOCK_BIN.
# Args: name [body]
# The body receives all original arguments in $argv (and $argv[1] etc).
# Automatically logs all calls for mock_call_count / mock_last_args.
function make_mock
    set -l name $argv[1]
    set -l body "exit 0"
    if set -q argv[2]
        set body $argv[2]
    end
    set -l log_file "$TESTDIR/mock_calls_$name.log"
    printf '' > "$log_file"
    set -l logq (string escape -- "$log_file")
    printf '%s\n' '#!/usr/bin/env fish' "printf '%s\n' (string join ' ' -- \$argv) >> $logq" "$body" > "$MOCK_BIN/$name"
    chmod +x "$MOCK_BIN/$name"
end

# Does not track calls, used for isolated PATH tests.
function make_mock_in
    set -l dir $argv[1]
    set -l name $argv[2]
    set -l body "exit 0"
    if set -q argv[3]
        set body $argv[3]
    end
    mkdir -p "$dir"
    printf '%s\n' '#!/usr/bin/env fish' "$body" > "$dir/$name"
    chmod +x "$dir/$name"
end

set -gx PATH "$MOCK_BIN" $PATH


set -g _HARNESS_DIR (realpath (status dirname))
set -g PROJECT_ROOT (realpath "$_HARNESS_DIR/..")

set -gu _KEYS_VAULT_NO_MAIN 1

source "$PROJECT_ROOT/bin/keys-vault"


function summary
    set -l name "keys-vault tests"
    if set -q TEST_NAME
        set name "$TEST_NAME"
    end
    echo ""
    echo "════════════════════════════════════"
    echo " $name: $PASS passed, $FAIL failed (total: $TESTS)"
    echo "════════════════════════════════════"

    if test $FAIL -ne 0
        exit 1
    end
    exit 0
end
