#!/bin/bash
# Binary verifier for reconcile-bug: reward is 1.0 only if every check passes.
# Writes the reward to /logs/verifier/reward.txt.
set -u
mkdir -p /logs/verifier

PROG="/app/reconcile.py"
TESTS="/tests"
PASS=1

check() {
    # check <name> <csv> <expected-json>
    local name="$1" csv="$2" expected="$3"
    local got
    got=$(python3 "$PROG" "$csv" 2>/dev/null) || got=""
    if [ "$got" = "$expected" ]; then
        echo "PASS: $name"
    else
        echo "FAIL: $name (got '$got', expected '$expected')"
        PASS=0
    fi
}

# No-argument behaviour: usage message on stderr, exit code 2.
python3 "$PROG" 2>/tmp/noargs.err
code=$?
if [ "$code" -eq 2 ] && grep -qi "usage" /tmp/noargs.err; then
    echo "PASS: no-args"
else
    echo "FAIL: no-args (exit $code)"
    PASS=0
fi

check "pending-rows"   "$TESTS/test1.csv" '{"total_valid_amount": 150.0, "valid_count": 2, "failed_count": 1}'
check "duplicates-tz" "$TESTS/test2.csv" '{"total_valid_amount": 225.0, "valid_count": 6, "failed_count": 1}'
check "malformed-edge" "$TESTS/edge.csv" '{"total_valid_amount": 5.0, "valid_count": 1, "failed_count": 0}'
check "empty"          "$TESTS/empty.csv" '{"total_valid_amount": 0.0, "valid_count": 0, "failed_count": 0}'

if [ "$PASS" -eq 1 ]; then
    echo 1 > /logs/verifier/reward.txt
    echo "reward: 1"
else
    echo 0 > /logs/verifier/reward.txt
    echo "reward: 0"
fi
