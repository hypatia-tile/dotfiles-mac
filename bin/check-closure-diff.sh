#!/usr/bin/env bash
# The closure of a lock PR moves only where its inputs moved (ADR 0040,
# decision 4; the rules are the owner's, #367). The same script is in
# hypatia-tile/nix-packages, where it was written; keep the two the same.
#
# It reads `nix store diff-closures BASE HEAD` on stdin and judges each line:
#
#   name: 1.0 → 1.1, 12.3 KiB    a version change: passes
#   name: -1.2 MiB               a size change alone: passes
#   name: ∅ → 1.0                an addition: holds the PR
#   name: 1.0 → ∅                a removal: holds the PR
#
# An addition and a removal whose names differ only by a trailing commit hash
# are a rename, and pass: Neovim nightly and its tree-sitter parsers do that
# every week. A hash is 7 to 40 lowercase hex digits, optionally after a `g`
# (git describe's form), as the last dash-separated part of the name. Nix
# splits a store name into name and version at the first dash followed by a
# character that is not a letter, so a hash that starts with a digit lands in
# the version (`neovim-unwrapped: 27ee55c → ∅`) and one that starts with a
# letter in the name (`neovim-unwrapped-ca37970: ∅ → ε`). Both sides are
# therefore read as name plus their one version, if they have exactly one; at
# least one side must carry a hash, and each removal pairs with one addition.
#
# Size changes never hold the PR. They are listed, with their net total, as
# information; Nix prints a size only when it moved by 8 KiB or more, so the
# total is of the listed changes. A size is in KiB, MiB, GiB or TiB, with a
# `-` when it shrank and no sign when it grew (measured on the first lock PR
# of 2026-12-06, which an earlier version, expecting `+… KiB` only, held). The report is Markdown on stdout, for
# $GITHUB_STEP_SUMMARY. ∅ means no version of that name on one side, ε an
# empty version; colour codes are stripped.
#
# Outside the file contract of bin/lib/check.sh, like check-lock.sh: it reads
# a diff, not changed files. bin/check-closure-diff-cases.sh is its test. It
# needs only bash (3.2 will do), sed and a POSIX awk, so it runs on any runner
# and can be copied as it is.
#
# Usage: nix store diff-closures BASE HEAD | bin/check-closure-diff.sh
# Exit:  0 nothing was added or removed but renames; 1 something was;
#        2 usage error, or a line it cannot read
set -uo pipefail

if [[ $# -ne 0 ]]; then
  echo "usage: nix store diff-closures BASE HEAD | $(basename "$0")" >&2
  exit 2
fi

esc=$(printf '\033')
sed "s/${esc}\[[0-9;]*m//g" | LC_ALL=C awk -v ARROW=' → ' -v NONE='∅' -v EPS='ε' '
# hashless(S): S without a trailing commit hash; sets HASHED.
function hashless(s,   i, j, suf) {
  HASHED = 0
  i = 0
  for (j = 1; j <= length(s); j++) if (substr(s, j, 1) == "-") i = j
  if (i < 2) return s
  suf = substr(s, i + 1)
  if (substr(suf, 1, 1) == "g") suf = substr(suf, 2)
  if (length(suf) < 7 || length(suf) > 40 || suf !~ /^[0-9a-f]+$/) return s
  HASHED = 1
  return substr(s, 1, i - 1)
}

# key(NAME, VERSIONS): what a rename keeps; sets HASHED.
function key(name, vers,   k) {
  if (vers != EPS && index(vers, ", ") == 0) {
    k = hashless(name "-" vers)
    if (HASHED) return k
  }
  return hashless(name)
}

function kib(x) { return sprintf("%+.1f KiB", x) }

# tokib(SIZE): a printed size, such as "-1.2 MiB", in KiB.
function tokib(sz,   n, u) {
  n = sz
  sub(/ .*/, "", n)
  u = sz
  sub(/.* /, "", u)
  n += 0
  if (u == "MiB") return n * 1024
  if (u == "GiB") return n * 1048576
  if (u == "TiB") return n * 1073741824
  return n
}

{
  line = $0
  sub(/^[ \t]+/, "", line)
  sub(/[ \t]+$/, "", line)
  if (line == "") next
  c = index(line, ": ")
  if (c < 2) { bad[++nbad] = line; next }
  name = substr(line, 1, c - 1)
  rest = substr(line, c + 2)

  size = ""
  if (rest ~ /^[+-]?[0-9]+(\.[0-9]+)? [KMGT]iB$/) {
    size = rest
    rest = ""
  } else if (match(rest, /, [+-]?[0-9]+(\.[0-9]+)? [KMGT]iB$/)) {
    size = substr(rest, RSTART + 2)
    rest = substr(rest, 1, RSTART - 1)
  }
  if (size != "") {
    sizes[++nsize] = name ": " size
    total += tokib(size)
  }
  if (rest == "") next

  a = index(rest, ARROW)
  if (a == 0) { bad[++nbad] = line; next }
  from = substr(rest, 1, a - 1)
  to = substr(rest, a + length(ARROW))
  if (from == "" || to == "" || (from == NONE && to == NONE)) { bad[++nbad] = line; next }

  if (from == NONE) {
    n = ++nadd
    add_line[n] = name ": " from ARROW to
    add_name[n] = name
    add_key[n] = key(name, to)
    add_hashed[n] = HASHED
  } else if (to == NONE) {
    n = ++nrem
    rem_line[n] = name ": " from ARROW to
    rem_name[n] = name
    rem_key[n] = key(name, from)
    rem_hashed[n] = HASHED
  } else {
    versions[++nver] = name ": " from ARROW to
  }
}

END {
  if (nbad) {
    for (i = 1; i <= nbad; i++) print "check-closure-diff: cannot read: " bad[i] > "/dev/stderr"
    exit 2
  }

  for (i = 1; i <= nadd; i++) {
    for (j = 1; j <= nrem; j++) {
      if (paired[j] || rem_key[j] != add_key[i]) continue
      if (!add_hashed[i] && !rem_hashed[j]) continue
      paired[j] = i
      renamed[i] = j
      break
    }
  }

  held = 0
  for (i = 1; i <= nadd; i++) if (!renamed[i]) held++
  for (j = 1; j <= nrem; j++) if (!paired[j]) held++

  print "## Closure diff"
  print ""
  if (held) {
    print "**Held:** " held " addition(s) or removal(s) that no input move explains."
    print ""
    for (i = 1; i <= nadd; i++) if (!renamed[i]) print "- added: `" add_line[i] "`"
    for (j = 1; j <= nrem; j++) if (!paired[j]) print "- removed: `" rem_line[j] "`"
  } else {
    print "Nothing added or removed, apart from renames."
  }

  nren = 0
  for (i = 1; i <= nadd; i++) if (renamed[i]) nren++
  if (nren) {
    print ""
    print "### Renames: a trailing commit hash changed (" nren ")"
    print ""
    for (i = 1; i <= nadd; i++)
      if (renamed[i]) print "- `" rem_name[renamed[i]] "` → `" add_name[i] "`"
  }

  print ""
  print "### Version changes (" nver + 0 ")"
  if (nver) {
    print ""
    print "<details><summary>List</summary>"
    print ""
    for (i = 1; i <= nver; i++) print "- `" versions[i] "`"
    print ""
    print "</details>"
  }

  print ""
  print "### Size changes (" nsize + 0 ")"
  print ""
  print "Net of the listed changes: " kib(total) " (" sprintf("%+.1f MiB", total / 1024) ")."
  if (nsize) {
    print ""
    print "<details><summary>List</summary>"
    print ""
    for (i = 1; i <= nsize; i++) print "- `" sizes[i] "`"
    print ""
    print "</details>"
  }

  exit held ? 1 : 0
}'
