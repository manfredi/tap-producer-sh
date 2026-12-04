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
