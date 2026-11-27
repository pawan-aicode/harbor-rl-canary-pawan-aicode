#!/bin/bash
# Dense verifier for reconcile-bug: independent partial credit per bug.
# Test inputs are generated at verification time with randomised values,
# and expected outputs are computed by an embedded reference implementation,
# so no hardcoded answer can pass.
# Weights: no-args 0.20, pending-rows 0.30, duplicates-tz 0.40, malformed-edge 0.10.
# Writes the reward (0.00-1.00) to /logs/verifier/reward.txt.
set -u
mkdir -p /logs/verifier
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

PROG="/app/reconcile.py"
SEED="${SEED:-$RANDOM$(( $(date +%s) % 10000 ))}"

# Reference implementation: prints the correct JSON for the CSV path given.
reference() {
    python3 - "$1" << 'PYEOF'
import csv, json, math, sys
from datetime import datetime, timezone

def parse_ts(value):
    text = value.strip()
    if text.endswith("Z"):
        text = text[:-1] + "+00:00"
    dt = datetime.fromisoformat(text)
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(timezone.utc)

path = sys.argv[1]
totals = {"total_valid_amount": 0.0, "valid_count": 0, "failed_count": 0}
seen = {}
with open(path, newline="") as f:
    for row in csv.DictReader(f):
        tx_id = (row.get("tx_id") or "").strip()
        status = (row.get("status") or "").strip().upper()
        if not tx_id or status not in ("VALID", "FAILED", "PENDING"):
            continue
        try:
            amount = float(row.get("amount"))
            ts = parse_ts(row.get("timestamp") or "")
        except (TypeError, ValueError):
            continue
        if not math.isfinite(amount):
            continue
        prev = seen.get(tx_id)
        if prev is None or ts > prev[0] or (ts == prev[0] and amount < prev[1]):
            seen[tx_id] = (ts, amount, status)
for _ts, amount, status in seen.values():
    if status == "VALID":
        totals["valid_count"] += 1
        totals["total_valid_amount"] += amount
    elif status == "FAILED":
        totals["failed_count"] += 1
totals["total_valid_amount"] = round(totals["total_valid_amount"], 2)
print(json.dumps(totals))
PYEOF
}

# Generate randomised test CSVs (seeded, so a run is reproducible from $SEED).
python3 - "$SEED" "$TMP" << 'PYEOF'
import random, sys
from datetime import datetime, timedelta, timezone

seed = int(sys.argv[1]); outdir = sys.argv[2]
rng = random.Random(seed)

def amt():
    return f"{rng.randint(1, 500)}.{rng.randint(0, 99):02d}"

def ts():
    h = rng.randint(0, 23); m = rng.randint(0, 59)
    return f"2026-03-01T{h:02d}:{m:02d}:00{rng.choice(['Z', '+05:30', '-08:00', '+00:00', '+02:00'])}"

def fmt(dt, off):
    if off == "Z":
        return dt.strftime("%Y-%m-%dT%H:%M:%SZ")
    sign = 1 if off[0] == "+" else -1
    hh, mm = int(off[1:3]), int(off[4:6])
    tz = timezone(sign * timedelta(hours=hh, minutes=mm))
    return dt.astimezone(tz).strftime("%Y-%m-%dT%H:%M:%S") + off

# Case B: mixed statuses, no duplicates.
with open(f"{outdir}/caseB.csv", "w") as f:
    f.write("tx_id,timestamp,amount,status\n")
    for i in range(6):
        f.write(f"b{i},{ts()},{amt()},{rng.choice(['VALID', 'FAILED', 'PENDING'])}\n")

# Case C: duplicate tx_ids.
# (1) Later pairs: for each pair the SECOND row is always later (by 1-5
#     hours) and written with a different offset, so keeping the first row
#     is always wrong.
# (2) Tie pairs (different amounts): the SECOND row is the SAME instant as
#     the first, written in a different offset format, with a different
#     amount — only the smaller-amount rule picks the right row. One tie
#     pair has the smaller amount first and the other has it second, so
#     neither "keep the first row on a tie" nor "keep the second row on a
#     tie" nor "keep the larger amount" can pass both.
# (3) Tie pairs (equal amounts): the SECOND row is the SAME instant and the
#     SAME amount as the first, but with a different status — only the
#     first-row rule picks the right row. One pair has VALID first / FAILED
#     second and the other has FAILED first / VALID second, so neither
#     "keep the first row" nor "keep the last row" can pass both.
# (4) Tie pair (equal amounts, malformed first row): the FIRST row in the
#     file is malformed (unparseable timestamp), followed by two valid rows
#     with the same instant and the same amount but different statuses.
#     Only "first VALID row wins" picks the right row: a model that takes
#     the first row in the file (even malformed) or the last row on a tie
#     fails this pair.
with open(f"{outdir}/caseC.csv", "w") as f:
    f.write("tx_id,timestamp,amount,status\n")
    for j in range(2):
        base = datetime(2026, 3, 1, rng.randint(0, 12), rng.randint(0, 59), tzinfo=timezone.utc)
        later = base + timedelta(hours=rng.randint(1, 5))
        f.write(f"c{j},{fmt(base, rng.choice(['Z', '+00:00']))},{amt()},VALID\n")
        f.write(f"c{j},{fmt(later, rng.choice(['+05:30', '-08:00', '+02:00']))},{amt()},VALID\n")
    # Tie pair t0: smaller amount FIRST.
    base = datetime(2026, 3, 1, rng.randint(0, 12), rng.randint(0, 59), tzinfo=timezone.utc)
    big = f"{rng.randint(200, 500)}.{rng.randint(0, 99):02d}"
    small = f"{rng.randint(1, 100)}.{rng.randint(0, 99):02d}"
    f.write(f"t0,{fmt(base, 'Z')},{small},VALID\n")
    f.write(f"t0,{fmt(base, '+02:00')},{big},VALID\n")
    # Tie pair t1: smaller amount SECOND.
    base = datetime(2026, 3, 1, rng.randint(0, 12), rng.randint(0, 59), tzinfo=timezone.utc)
    big = f"{rng.randint(200, 500)}.{rng.randint(0, 99):02d}"
    small = f"{rng.randint(1, 100)}.{rng.randint(0, 99):02d}"
    f.write(f"t1,{fmt(base, '-08:00')},{big},VALID\n")
    f.write(f"t1,{fmt(base, 'Z')},{small},VALID\n")
    # Tie pair t2: equal amount, VALID first, FAILED second.
    base = datetime(2026, 3, 1, rng.randint(0, 12), rng.randint(0, 59), tzinfo=timezone.utc)
    eq = f"{rng.randint(1, 500)}.{rng.randint(0, 99):02d}"
    f.write(f"t2,{fmt(base, 'Z')},{eq},VALID\n")
    f.write(f"t2,{fmt(base, '+05:30')},{eq},FAILED\n")
    # Tie pair t3: equal amount, FAILED first, VALID second.
    base = datetime(2026, 3, 1, rng.randint(0, 12), rng.randint(0, 59), tzinfo=timezone.utc)
    eq = f"{rng.randint(1, 500)}.{rng.randint(0, 99):02d}"
    f.write(f"t3,{fmt(base, '+02:00')},{eq},FAILED\n")
    f.write(f"t3,{fmt(base, 'Z')},{eq},VALID\n")
    # Tie pair t4: equal amount, first row in the file is MALFORMED.
    base = datetime(2026, 3, 1, rng.randint(0, 12), rng.randint(0, 59), tzinfo=timezone.utc)
    eq = f"{rng.randint(1, 500)}.{rng.randint(0, 99):02d}"
    bad = f"{rng.randint(500, 999)}.{rng.randint(0, 99):02d}"
    f.write(f"t4,not-a-date,{bad},VALID\n")
    f.write(f"t4,{fmt(base, 'Z')},{eq},VALID\n")
    f.write(f"t4,{fmt(base, '+05:30')},{eq},FAILED\n")
    for k in range(2):
        f.write(f"s{k},{ts()},{amt()},VALID\n")

# Case D: malformed rows mixed with valid ones.
with open(f"{outdir}/caseD.csv", "w") as f:
    f.write("tx_id,timestamp,amount,status\n")
    f.write(f"d0,not-a-date,{amt()},VALID\n")
    f.write(f"d1,{ts()},abc,VALID\n")
    f.write(f",{ts()},{amt()},VALID\n")
    f.write(f"d3,{ts()},{amt()},UNKNOWN\n")
    f.write(f"d4,{ts()},{amt()},VALID\n")
    f.write(f"d5,{ts()},{amt()},FAILED\n")
PYEOF

score="0"
add() { score=$(python3 -c "print(round($score + $1, 2))"); }

# Check A (0.20): no-args usage + exit 2.
python3 "$PROG" 2>"$TMP/noargs.err"
code=$?
if [ "$code" -eq 2 ] && grep -qi "usage" "$TMP/noargs.err"; then echo "PASS: no-args (+0.20)"; add 0.20; else echo "FAIL: no-args"; fi

# Checks B/C/D: program output must equal the reference output.
check_case() {
    local name="$1" csv="$2" weight="$3"
    local got expected
    got=$(python3 "$PROG" "$csv" 2>/dev/null) || got=""
    expected=$(reference "$csv")
    if [ "$got" = "$expected" ]; then echo "PASS: $name (+$weight)"; add "$weight"; else echo "FAIL: $name (got '$got', expected '$expected')"; fi
}
check_case "pending-rows"   "$TMP/caseB.csv" 0.30
check_case "duplicates-tz" "$TMP/caseC.csv" 0.40
check_case "malformed-edge" "$TMP/caseD.csv" 0.10

REWARD=$(python3 -c "import sys; print(f'{round(float(sys.argv[1]), 2):.2f}')" "$score")
echo "$REWARD" > /logs/verifier/reward.txt
echo "reward: $REWARD"
