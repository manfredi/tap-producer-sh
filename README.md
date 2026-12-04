# Learn TAP — a minimal TAP producer for bash

A Hack Week 26 project: learn the [Test Anything Protocol](https://testanything.org/)
by implementing it, not just consuming it. The concrete result in this
repository is **`tap-producer.sh`**, a single-file, dependency-free bash library
that emits TAP in the style of Perl's
[`Test::Simple`](https://metacpan.org/pod/Test::Simple), so ordinary shell
scripts can be run by any TAP harness.

Project page: <https://hackweek.opensuse.org/26/projects/learn-tap-the-test-anything-protocol>

```bash
source tap-producer.sh
tap_plan 2
ok "$(( 1 + 1 == 2 ))" "arithmetic works"
ok ""                   "this one fails"
```

```console
TAP version 14
1..2
ok 1 - arithmetic works
not ok 2 - this one fails
# Failed test 'this one fails'
# Looks like you failed 1 test of 2.
```

---

## The Hack Week project

TAP is deliberately tiny: a producer prints a few lines, and a harness or
consumer turns them into a report. That simplicity makes it a good subject for
Hack Week — small enough to understand completely, yet used by test suites
across many languages.

The goals of the project are:

* **Understand TAP from the inside out** — the producer / harness / consumer
  split, the plan, test points, directives, diagnostics and exit status
  conventions, and what the [TAP 14 specification](https://testanything.org/tap-version-14-specification.html)
  actually requires.
* **Put the theory into practice** — implement a real TAP producer instead of
  only reading about one.
* **Port the smallest useful piece of Perl's `Test::Simple` to bash** — start
  with `ok()`, keep the Perl semantics that matter, and add only the lifecycle
  needed to produce a valid TAP stream.
* **Produce output that real tools accept** — the result must work with
  `prove` and other existing TAP consumers, and behave sensibly in shell test
  suites (`set -e`, `set -u`, existing `EXIT` traps).
* **Document the format and the port** so the next person can learn from it.

The authoritative description, participants and updates live on the
[project page](https://hackweek.opensuse.org/26/projects/learn-tap-the-test-anything-protocol).
This repository contains the code and documentation produced for it.

---

## What is TAP?

TAP — the Test Anything Protocol — is a text interface between a program that
runs tests (the **producer**) and a program that reads and reports the results
(the **consumer** or **harness**). The producer does not care how results are
displayed, and the consumer does not care what language the tests are written
in.

A minimal TAP stream looks like this:

```tap
TAP version 14
1..3
ok 1 - stderr is empty
ok 2
ok 3 - foo was added
```

* `1..3` is the **plan**: three test points follow.
* `ok N` / `not ok N` is a **test point**, optionally followed by ` - name`.
* Lines starting with `#` are **comments / diagnostics**.
* The producer's exit status tells the harness whether the run succeeded.

That is enough to get useful reporting out of a pile of shell scripts, which is
exactly what this project uses it for.

---

## What is in this repository

| File | Purpose |
|------|---------|
| `tap-producer.sh` | The library. Source it from a bash test script. |
| `tap-producer.md` | Full documentation: API, semantics, conformance, caveats. |
| `t/hello.t.sh` | The quick-start example: four test points, all passing. |
| `t/example.t.sh` | Broader demo: commented toggles for `TAP_VERSION` / `tap_plan`, passing and failing points, exits 1 by design. |
| `t/t01.t` | The equivalent Perl `Test::Simple` script the port is modelled on. |

The library has no dependencies beyond bash itself and is small enough to copy
into a project instead of packaging it.

---

## Quick start

The repository ships this as `t/hello.t.sh`; copy it next to your own tests and
adjust the path. The content is:

```bash
#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/../tap-producer.sh"

tap_plan 4

ok 1 "the script runs"
ok "$(( 2 + 2 == 4 ))" "bash arithmetic agrees with Perl"
ok "$([[ -r /etc/passwd ]] && echo 1)" "/etc/passwd is readable"

if grep -q '^root:' /etc/passwd; then
    ok 1 "/etc/passwd contains a root entry"
else
    ok 0 "/etc/passwd contains a root entry"
fi
```

Run it directly:

```console
$ bash t/hello.t.sh
TAP version 14
1..4
ok 1 - the script runs
ok 2 - bash arithmetic agrees with Perl
ok 3 - /etc/passwd is readable
ok 4 - /etc/passwd contains a root entry
$ echo $?
0
```

Or hand it to a harness — Perl's `prove` is the reference consumer and is
usually already installed:

```console
$ prove t/hello.t.sh
t/hello.t.sh .. ok
All tests successful.
Files=1, Tests=4,  0 wallclock secs
Result: PASS
```

A failure changes the test point to `not ok`, adds a diagnostic on stderr, and
makes the exit status non-zero. `t/example.t.sh` contains one intentionally
failing test to demonstrate exactly that:

```console
$ bash t/example.t.sh
TAP version 14
ok 1 - the script runs
ok 2 - bash arithmetic agrees with Perl
ok 3 - /etc/passwd is readable
not ok 4 - os-release-old exists
# Failed test 'os-release-old exists'
ok 5 - /etc/passwd contains a root entry
ok 6 - root exists in /etc/passwd
ok 7 - os-release exists
1..7
# Looks like you failed 1 test of 7.
$ echo $?
1
```

---

## Running the bundled tests

| Command | What it does |
|---------|--------------|
| `bash t/hello.t.sh` | Four test points, all pass, exit 0. |
| `bash t/example.t.sh` | Seven test points, one intentional failure, exit 1. |
| `prove t/hello.t.sh` | The same four tests through Perl's harness: `Result: PASS`. |
| `prove t/t01.t` | The Perl `Test::Simple` reference: two tests, `Result: PASS`. |

Shell test files use the `.sh.t` suffix on purpose, so a bare `prove t/` only
discovers the Perl reference (`t/t01.t`) and reports `Result: PASS`. Pass the
bash tests explicitly — for example
`prove t/hello.t.sh t/t01.t` — when you want a green run, and run
`t/example.t.sh` directly when you want to see how failures are rendered.

---

## API at a glance

The assertion API is intentionally just `ok`. Two lifecycle helpers manage the
plan and the exit status; everything else is internal.

### `ok RESULT [DESCRIPTION]`

Emit one test point.

| `RESULT` | Outcome |
|----------|---------|
| `1`, `true`, `yes`, `x`, any non-empty non-zero value | `ok` |
| `0`, empty, `false`, `no`, `off` | `not ok` |

Note the deliberate Perl-style convention: **`0` means failure**, while any
non-zero value means success — the opposite of a shell exit status. Convert
commands explicitly:

```bash
if grep -q '^root:' /etc/passwd; then
    ok 1 "root exists in /etc/passwd"
else
    ok 0 "root exists in /etc/passwd"
fi
```

`ok` always returns `0`, so a failing assertion does not abort a `set -e`
script before the remaining tests run.

### `tap_plan COUNT [REASON]`

Declare the number of test points, like `use Test::Simple tests => COUNT;`.
The plan is printed before the first test point, or at the end if declared
late. A mismatch with the number of `ok` calls is reported and makes the run
fail.

### `tap_finish`

Print the plan if needed, validate it, and return the intended exit status
(`0`, the number of failed tests capped at 255, or `1` for a plan mismatch).
It is idempotent and never exits the shell itself.

Most scripts do not call it: an `EXIT` trap installed when the library is
sourced does the same work automatically and preserves any `EXIT` trap that
existed before.

### Environment variables

| Variable | Default | Effect |
|----------|---------|--------|
| `TAP_VERSION` | `14` | Protocol version line; set `13` for older harnesses, or empty to omit it. |
| `TAP_DIAG` | `1` | `0` silences the `#` diagnostics written to stderr. |
| `TAP_PRODUCER_NO_EXIT_TRAP` | `0` | `1` disables the automatic `EXIT` trap. |

Full details, including escaping, exit-status rules and limitations, are in
[`tap-producer.md`](tap-producer.md).

---

## Design notes

* **`0` is false, like Perl.** This is the one place where the port cannot
  follow shell conventions, because `Test::Simple`'s `ok($result, $name)`
  treats the argument as a boolean. The cost is the explicit
  `$(( $? == 0 ))` idiom when testing commands.
* **The plan is buffered, not printed eagerly.** That keeps `TAP version 14`
  as the first protocol line even if the test script prints something first.
* **All TAP output is built with the `printf` builtin.** No `echo`, no
  `sed`, no dependencies — the library works in minimal containers and on
  read-only filesystems.
* **Diagnostics go to stderr.** stdout carries only protocol lines, which is
  what strict parsers expect.
* **Descriptions are escaped** (`\` → `\\`, `#` → `\#`) so they cannot be
  mistaken for directives, per TAP 14.
* **The exit trap chains, it does not clobber.** A cleanup trap set before
  sourcing still runs.

Known limitations (documented in detail in `tap-producer.md`):

* No `SKIP`/`TODO` directives, `diag`, `note`, `BAIL_OUT`, subtests or YAML
  diagnostics — this is a `Test::Simple` port, not `Test::More`.
* Test points emitted in a subshell or in a pipeline are counted in the child
  and are invisible to the parent; keep `ok` calls in the current shell.
* Installing your own `EXIT` trap *after* sourcing replaces the TAP trap; call
  `tap_finish` explicitly in that case.

---

## Status and next steps

Working and tested during Hack Week 26 (30 November – 5 December 2026):

* [x] `ok` with `Test::Simple` truthiness and optional descriptions
* [x] `tap_plan` / `tap_finish`, including plan validation
* [x] TAP 14 output with lazy version line and escaping
* [x] Automatic finish and exit status, preserving pre-existing `EXIT` traps
* [x] Compatibility with `set -euo pipefail`, re-sourcing, `prove`
* [x] Documentation and runnable examples (`t/hello.t.sh`, `t/example.t.sh`, `t/t01.t`)

Ideas for follow-up work:

* [ ] `TODO` and `SKIP` directives (`ok ... # TODO reason`)
* [ ] `diag` / `note` helpers and YAML failure diagnostics
* [ ] `done_testing`-style API and per-file plans
* [ ] Subtests, or at least a documented way to nest test files
* [ ] A small bash TAP consumer, to close the producer/consumer loop
* [ ] Package for distribution and submit the library to the
      [TAP producers catalogue](https://testanything.org/producers.html#shell)

Contributions, corrections and other ports are welcome — the point of the
project is learning TAP by building it, in any language.

---

## Related work

* [TAP producers catalogue](https://testanything.org/producers.html) — other
  shell implementations such as [tap.sh](https://github.com/dnmfarrell/tap.sh),
  [Shmore](https://github.com/magisterquis/shmore) and
  [bash-tap-functions](https://github.com/goozbach/bash-tap-functions)
* [Bats](https://github.com/bats-core/bats-core) — a full bash test framework
  with TAP output
* [Perl Maven: Testing with Perl](https://perlmaven.com/testing)
* [Perl Maven: TAP, the Test Anything Protocol](https://perlmaven.com/tap-test-anything-protocol)
* [TAP 14 specification](https://testanything.org/tap-version-14-specification.html)
* [`Test::Simple`](https://metacpan.org/pod/Test::Simple) and
  [`TAP::Harness`](https://metacpan.org/pod/TAP::Harness) / `prove`

---

## License

Released under the [Artistic License 2.0](https://opensource.org/license/artistic-2-0),
the same license used by Perl's test tooling and the TAP specification.
