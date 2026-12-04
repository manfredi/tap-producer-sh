#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/../tap-producer.sh"

# TAP_VERSION=''

tap_plan 9
# tap_plan 9 "comments for test plan"

ok 1 "the script runs"
ok "$(( 1 + 1 == 2 ))" "bash arithmetic agrees with Perl"
ok "$([[ -r /etc/passwd ]] && echo 1)" "/etc/passwd is readable"

set +e
[[ -f /etc/os-release-old ]]; ok "$(( $? == 0 ))" "os-release-old exists"
set -e

if grep -q '^root:' /etc/passwd; then
    ok 1 "/etc/passwd contains a root entry"
else
    ok 0 "/etc/passwd contains a root entry"
fi

ok "" "this one is expected to fail"
ok "false" "this one (false) is expected to fail"

grep -q '^root:' /etc/passwd
ok "$(( $? == 0 ))" "root exists in /etc/passwd"


[[ -f /etc/os-release ]]; ok "$(( $? == 0 ))" "os-release exists"

tap_finish
