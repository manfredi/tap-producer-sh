# tap-producer.sh — a Test::Simple-style TAP producer for bash

A small, dependency-free bash library that turns a shell script into a
[TAP](https://testanything.org/) *producer*: it prints test points to stdout
in the same shape as Perl's [`Test::Simple`](https://metacpan.org/pod/Test::Simple),
so that any TAP harness (`prove`, `bats`-adjacent tooling, CI parsers,
`tap-junit`, ...) can consume the results.

The library is meant to be **sourced**, not executed:

```bash
source tap-producer.sh
```

Everything the caller needs is one assertion function, `ok`, plus the two
lifecycle helpers `tap_plan` and `tap_finish`. That is deliberate: the goal is
a light port of `Test::Simple`, not a reimplementation of `Test::More`.

| File | Purpose |
|------|---------|
| `tap-producer.sh` | The library. Source it from a bash test script. |
| `tap-producer.md` | This document. |

---

## Requirements

* bash 4.0 or newer (`${var,,}` is used for case-insensitive comparisons).
* No external commands at all — output is produced with the `printf`
  builtin, so the library also works in minimal containers.
* Works under `set -e`, `set -u` and `set -o pipefail`.

---

## Quick start

`t/example.t.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/../tap-producer.sh"

tap_plan 5

ok 1 "the script runs"
ok "$(( 1 + 1 == 2 ))" "bash arithmetic agrees with Perl"
ok "$([[ -r /etc/passwd ]] && echo 1)" "/etc/passwd is readable"

if grep -q '^root:' /etc/passwd; then
    ok 1 "/etc/passwd contains a root entry"
else
    ok 0 "/etc/passwd contains a root entry"
fi

ok "" "this one is expected to fail"
```

Running it directly gives:

```console
$ bash t/example.t.sh
TAP version 14
1..5
ok 1 - the script runs
ok 2 - bash arithmetic agrees with Perl
ok 3 - /etc/passwd is readable
ok 4 - /etc/passwd contains a root entry
not ok 5 - this one is expected to fail
# Failed test 'this one is expected to fail'
# Looks like you failed 1 test of 5.
$ echo $?
1
```

The `# ...` lines are diagnostics and go to **stderr**; stdout carries only
protocol lines, which is what a harness parses.

---

## API

### `ok RESULT [DESCRIPTION]`

Emit one test point.

```bash
ok 1                          # ok 1
ok 1 "name of the test"       # ok 1 - name of the test
ok 0                          # not ok 2
ok 0 "name of the test"       # not ok 2 - name of the test
```

`RESULT` is interpreted with Perl-like truthiness:

| Value of `RESULT`                             | Result   |
|-----------------------------------------------|----------|
| empty string                                  | fail     |
| `0`                                           | fail     |
| `false`, `no`, `off` (any case)               | fail     |
| anything else (`1`, `-1`, `true`, `yes`, `x`)  | pass     |

Note the deliberate difference from shell exit codes: **`0` means failure**,
exactly as in `Test::Simple`, while *any non-zero value means success*.
Section [Testing commands](#testing-commands) shows the one-line idiom that
converts a command's exit status into this convention.

`ok` always returns `0`, even when the test fails. This keeps `set -e`
scripts running to the end of the test file; the script's exit status is set
by `tap_finish` (or by the automatic exit trap, see below).

### `tap_plan COUNT [REASON]`

Declare the expected number of test points — the equivalent of
`use Test::Simple tests => COUNT;`.

```bash
tap_plan 5
tap_plan 5 "smoke tests for the web stack"   # 1..5 # smoke tests ...
```

The plan is buffered and printed, together with the `TAP version` line, just
before the first test point. If you declare it only after some tests have
already run, it is printed after the last test point instead (both positions
are valid TAP).

If the declared count does not match the number of `ok` calls, a diagnostic
is printed and the mismatch makes `tap_finish` return a non-zero status (see
[Exit status](#exit-status-and-automatic-finish)):

```console
TAP version 14
ok 1 - a
ok 2 - b
1..3
# Planned 3 tests but ran 2.
```

`tap_plan` accepts only a non-negative decimal integer (leading zeros are
fine, so `08` is eight, not an invalid octal) and returns non-zero on invalid
input.

### `tap_finish`

Print the plan if it has not been printed yet, check it against the number of
test points actually emitted, and return the intended exit status.

```bash
tap_finish
exit $?
```

It is idempotent and **never exits the shell itself**, so it is safe in a
sourced library. Most scripts do not need to call it: an `EXIT` trap does the
same work automatically (see [Exit status and automatic finish](#exit-status-and-automatic-finish)).

### Environment variables

| Variable | Default | Meaning |
|----------|---------|---------|
| `TAP_VERSION` | `14` | Protocol version line. Set to `13` for older harnesses, or to the empty string to omit the line entirely (TAP 12 style). |
| `TAP_DIAG` | `1` | `0` silences the `#` diagnostics that `ok`/`tap_finish` write to stderr. |
| `TAP_PRODUCER_NO_EXIT_TRAP` | `0` | `1` disables the automatic `EXIT` trap; call `tap_finish` yourself instead. |

Example:

```bash
TAP_VERSION=13 TAP_DIAG=0 bash t/example.t.sh
```

---

## Testing commands

A shell command reports success through its exit status, where `0` means
success — the opposite of Perl's booleans. Convert it explicitly. Without
`set -e` the shortest form is:

```bash
grep -q '^root:' /etc/passwd
ok "$(( $? == 0 ))" "root exists in /etc/passwd"
```

With `set -e` a failing command would abort the script before `ok` runs, so
test it in a condition instead:

```bash
if grep -q '^root:' /etc/passwd; then
    ok 1 "root exists in /etc/passwd"
else
    ok 0 "root exists in /etc/passwd"
fi
```

Or wrap the pattern once in your own tiny helper:

```bash
ok_cmd() {
    local desc=$1
    shift
    if "$@"; then
        ok 1 "$desc"
    else
        ok 0 "$desc"
    fi
}

ok_cmd "nginx config is valid" nginx -t
ok_cmd "the site answers" curl -fsS -o /dev/null http://127.0.0.1/
```

Other common patterns:

```bash
# strings (use if/else or a helper under set -e, as above)
[[ $name == "geeko" ]]; ok "$(( $? == 0 ))" "name is geeko"

# numbers
(( count >= 3 )); ok "$(( $? == 0 ))" "at least three results"

# files
[[ -f /etc/os-release ]]; ok "$(( $? == 0 ))" "os-release exists"

# command output
out=$(date +%Y)
ok "$([[ $out =~ ^[0-9]{4}$ ]] && echo 1)" "date prints a year"
```

---

## Output and TAP conformance

The library aims at the
[TAP 14 specification](https://testanything.org/tap-version-14-specification.html):

* **Version line** — `TAP version 14` is emitted once, lazily, immediately
  before the first protocol line, so it cannot appear after a plan or a test
  point even if the script printed something before its first `ok`.
* **Plan** — exactly one `1..N` line, before the first test point when
  `tap_plan` was called early enough, otherwise after the last one.
* **Test points** — `ok N` / `not ok N`, with the optional description
  introduced by the spec's `" - "` separator.
* **Escaping** — a literal `\` in a description becomes `\\` and a literal
  `#` becomes `\#`, so a description can never be mistaken for a directive.
  Newlines are folded to spaces to keep one test point on one line.
* **Diagnostics** — every `definitely-not-TAP` message (failure notes, plan
  mismatches) is a `#`-prefixed comment on stderr and therefore invisible to
  strict stdout parsers.

Example with escaping:

```bash
ok 1 'fix the C:\path and the #1 bug'
# ok 1 - fix the C:\\path and the \#1 bug
```

---

## Exit status and automatic finish

Like `Test::Simple`, the library arranges for the plan to be printed and the
failure count to become the exit status even if the test script forgets to
call `tap_finish`. This is done with an `EXIT` trap installed at source time:

* if the plan was never printed, it is printed at the end (`1..N`);
* if the script ran zero tests and declared no plan, `1..0 # No tests run!`
  is printed;
* a summary diagnostic is written to stderr:
  `# Looks like you failed 1 test of 5.`;
* the exit status is `0` on success, otherwise the number of failed tests
  (capped at 255); a plan mismatch with no literal failing test point yields
  `1`; if the script itself exited non-zero, the script's own status is
  preserved.

A pre-existing `EXIT` trap is preserved and runs after the TAP bookkeeping:

```bash
trap 'echo "user trap ran" >&2' EXIT
source tap-producer.sh
tap_plan 1
ok 1 "with a backslash \\ and a hash # here"
```

```console
$ bash t-trap.sh
TAP version 14
1..1
ok 1 - with a backslash \\ and a hash \# here
user trap ran
```

Caveats:

* Set the trap **before** sourcing the library; if you install your own
  `EXIT` trap afterwards, it replaces the TAP trap and you should call
  `tap_finish` explicitly (or set `TAP_PRODUCER_NO_EXIT_TRAP=1` and always
  call it).
* A test point emitted inside a subshell — `( ok 1 ... )` or the left side of
  a pipe — increments a copy of the counters and is invisible to the parent
  shell. Keep `ok` calls in the current shell.
* Sourcing twice is harmless: the second source is a no-op and does not reset
  counters.

---

## Relation to Test::Simple

Ported:

* `ok($result, $name)` → `ok RESULT DESCRIPTION`
* `use Test::Simple tests => N` → `tap_plan N`
* the `END`-block behaviour (plan at the end, failure count as exit status)

Not ported (by design, it would stop being `Test::Simple`):

* `skip`, `todo`, `diag`, `note`, `explain`, `BAIL_OUT`, subtests
* `done_testing`, `cmp_ok`, `is`, `like`, `is_deeply`, ... — those belong to
  `Test::More`
* structured (YAML) failure diagnostics

Because the output is plain TAP, a test script written with this library can
later be migrated to `Test::More` — or to another language's TAP producer —
without changing the consumer side.

---

## Self-test

Executed (not sourced) without arguments, the library runs its own demo, which
also serves as a smoke test:

```console
$ bash tap-producer.sh
TAP version 14
1..3
ok 1 - a true value passes
not ok 2 - a false value fails
# Failed test 'a false value fails'
ok 3 - arithmetic expansion works
# Looks like you failed 1 test of 3.
$ echo $?
1
```

With Perl's `prove` installed, a test file using the library can be run
directly:

```console
$ prove -v t/example.t.sh
t/example.t.sh ..
TAP version 14
1..5
ok 1 - the script runs
ok 2 - bash arithmetic agrees with Perl
ok 3 - /etc/passwd is readable
ok 4 - /etc/passwd contains a root entry
not ok 5 - this one is expected to fail
Dubious, test returned 1 (wstat 256, 0x100)
Failed 1/5 subtests
...
Result: FAIL
```

---

## References

* TAP producers catalogue — <https://testanything.org/producers.html>
* TAP 14 specification — <https://testanything.org/tap-version-14-specification.html>
* Perl Maven, "TAP - Test Anything Protocol" — <https://perlmaven.com/tap-test-anything-protocol>
* `Test::Simple` — <https://metacpan.org/pod/Test::Simple>
