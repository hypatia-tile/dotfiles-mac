#!/usr/bin/env bash
# Exercise bin/check-closure-diff.sh against diff-closures output it must pass
# and output it must hold (ADR 0040, #367).
#
# The lines are written as `nix store diff-closures` prints them, colour codes
# included; the hash renames are the shapes Neovim nightly and its tree-sitter
# parsers produced in this store (measured on Nix 2.3x, 2026-12-05).
#
# Usage: bin/check-closure-diff-cases.sh [--applies] [FILE...]
#        (the contract is in bin/lib/check.sh; any in-scope FILE runs every
#        case)
# Exit:  0 every case decided as expected; 1 otherwise
set -euo pipefail
# shellcheck source=lib/check.sh source-path=SCRIPTDIR
. "$(dirname "$0")/lib/check.sh"

scope bin/check-closure-diff.sh
check_gate "$@"

script="$PWD/bin/check-closure-diff.sh"
fail=0
total=0

red=$'\033[31;1m'
green=$'\033[32;1m'
off=$'\033[0m'

# expect <exit status> <label> <diff text> [text the report must contain]
expect() {
  local want=$1 label=$2 diff=$3 must=${4-} out got=0
  total=$((total + 1))
  out=$(printf '%s' "$diff" | "$script" 2>&1) || got=$?
  if [[ $got != "$want" ]]; then
    echo "FAIL  want exit $want, got $got: $label" >&2
    printf '%s\n' "$out" | sed 's/^/      /' >&2
    fail=1
  elif [[ -n $must && $out != *"$must"* ]]; then
    echo "FAIL  report lacks '$must': $label" >&2
    printf '%s\n' "$out" | sed 's/^/      /' >&2
    fail=1
  fi
}

# --- must pass ----------------------------------------------------------------
expect 0 "empty diff" "" "Nothing added or removed"
expect 0 "version change" "libuv: 1.52.1 → 1.53.0"$'\n' "libuv: 1.52.1 → 1.53.0"
expect 0 "version change with size" \
  "bash: 5.3p15 → 5.3p16, ${red}+12.3 KiB${off}"$'\n' "+12.3 KiB"
expect 0 "several versions on a side" "python3: 3.13.9, 3.14.8 → 3.14.9"$'\n'
expect 0 "empty version to a version" "foo: ε → 1.0"$'\n'
expect 0 "size change alone" "git: ${green}-24.0 KiB${off}"$'\n' "git: -24.0 KiB"
expect 0 "net total of the listed sizes" \
  "a: ${red}+1024.0 KiB${off}"$'\n'"b: 1 → 2, ${green}-512.0 KiB${off}"$'\n' \
  "Net of the listed changes: +512.0 KiB (+0.5 MiB)"
expect 0 "hash rename, both hashes in the name" \
  "neovim-unwrapped-ca37970: ε → ∅, ${green}-27849.9 KiB${off}"$'\n'"neovim-unwrapped-cb48904: ∅ → ε, ${red}+27849.6 KiB${off}"$'\n' \
  "\`neovim-unwrapped-ca37970\` → \`neovim-unwrapped-cb48904\`"
expect 0 "hash rename, the old hash in the version" \
  "tree-sitter-c-neovim: 27ee55c → ∅, ${green}-650.8 KiB${off}"$'\n'"tree-sitter-c-neovim-ca37970: ∅ → ε, ${red}+662.4 KiB${off}"$'\n' \
  "Renames: a trailing commit hash changed (1)"
expect 0 "hash rename, the new hash in the version" \
  "neovim-unwrapped-ca37970: ε → ∅"$'\n'"neovim-unwrapped: ∅ → 27ee55c"$'\n'
expect 0 "hash rename, git describe form" \
  "foo-g1a2b3c4: ε → ∅"$'\n'"foo-g9f8e7d6c5: ∅ → ε"$'\n'
expect 0 "hash rename, a full 40-digit hash" \
  "foo-0123456789abcdef0123456789abcdef01234567: ε → ∅"$'\n'"foo-abcdef0: ∅ → ε"$'\n'
expect 0 "release to nightly: the hash appears" \
  "neovim-unwrapped: 0.12.4 → ∅"$'\n'"neovim-unwrapped-ca37970: ∅ → ε"$'\n'
expect 0 "a size that grew has no sign" "cursor-cli: 0-unstable-2026-11-19 → 0-unstable-2026-11-22, ${red}935.6 KiB${off}"$'\n' \
  "cursor-cli: 935.6 KiB"
expect 0 "sizes in MiB and GiB count toward the net total" \
  "a: ${red}1.0 GiB${off}"$'\n'"b: ${green}-512.0 MiB${off}"$'\n'"c: ${red}512.0 KiB${off}"$'\n' \
  "Net of the listed changes: +524800.0 KiB (+512.5 MiB)"
# The first lock PR the check judged (hypatia-tile/nix-packages#34,
# 2026-12-06), which the version that knew only `+… KiB` held: a MiB size
# hid the removal that pairs with each addition.
expect 0 "hash renames with MiB sizes (nix-packages#34)" \
  "cursor-cli: 0-unstable-2026-11-19 → 0-unstable-2026-11-22, ${red}935.6 KiB${off}"$'\n'"darwin-system: 26.11, 26.11.594c680 → 27.05, 27.05.6372151"$'\n'"neovim-unwrapped: ∅ → 9ac77ca, ${red}27.2 MiB${off}"$'\n'"neovim-unwrapped-ca37970: ε → ∅, ${green}-27.2 MiB${off}"$'\n'"tree-sitter-c-neovim: ∅ → 9ac77ca, ${red}662.4 KiB${off}"$'\n'"tree-sitter-c-neovim-ca37970: ε → ∅, ${green}-662.4 KiB${off}"$'\n'"tree-sitter-vim-neovim: ∅ → 9ac77ca, ${red}1.2 MiB${off}"$'\n'"tree-sitter-vim-neovim-ca37970: ε → ∅, ${green}-1.2 MiB${off}"$'\n' \
  "Renames: a trailing commit hash changed (3)"
expect 0 "leading indentation and blank lines" $'\n'"  libuv: 1.52.1 → 1.53.0"$'\n\n'

# --- must hold ----------------------------------------------------------------
expect 1 "addition" "ripgrep: ∅ → 15.0.0, ${red}+5120.0 KiB${off}"$'\n' \
  "added: \`ripgrep: ∅ → 15.0.0\`"
expect 1 "removal" "bash: 5.3p15 → ∅, ${green}-2908.4 KiB${off}"$'\n' \
  "removed: \`bash: 5.3p15 → ∅\`"
expect 1 "removal of an empty version" "tree-sitter: ε → ∅"$'\n'
expect 1 "a second version added beside the first" "openssl: ∅ → 3.6.0"$'\n'
expect 1 "renamed package, no hash involved" \
  "tree-sitter: ε → ∅"$'\n'"tree-sitter-bundled: ∅ → ε"$'\n' \
  "**Held:** 2"
expect 1 "a hash too short to be one" "foo-abc12: ε → ∅"$'\n'"foo-def34: ∅ → ε"$'\n'
expect 1 "uppercase hex is not a hash" "foo-ABCDEF0: ε → ∅"$'\n'"foo-1234567: ∅ → ε"$'\n'
expect 1 "different bases with hashes" \
  "foo-ca37970: ε → ∅"$'\n'"bar-cb48904: ∅ → ε"$'\n'
expect 1 "one removal pairs with one addition only" \
  "foo-ca37970: ε → ∅"$'\n'"foo-cb48904: ∅ → ε"$'\n'"foo-d714648: ∅ → ε"$'\n' \
  "**Held:** 1"
expect 1 "an addition with a MiB size" "ripgrep: ∅ → 15.0.0, ${red}5.0 MiB${off}"$'\n' \
  "added: \`ripgrep: ∅ → 15.0.0\`"
expect 1 "a hold among passing lines" \
  "libuv: 1.52.1 → 1.53.0"$'\n'"git: +24.0 KiB"$'\n'"jq: ∅ → 1.8.1"$'\n'

# --- must refuse to judge -----------------------------------------------------
expect 2 "a line it cannot read" "something unexpected"$'\n'
expect 2 "a change with no arrow" "foo: 1.0 2.0"$'\n'

total=$((total + 1))
if "$script" extra </dev/null >/dev/null 2>&1; then
  echo "FAIL  an argument is not refused" >&2
  fail=1
fi

if [[ $fail -ne 0 ]]; then
  exit 1
fi
echo "check-closure-diff-cases: $total cases decided as expected"
