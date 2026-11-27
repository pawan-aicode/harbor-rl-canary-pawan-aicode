#!/bin/bash
# Overwrite the buggy reconciler with the corrected implementation.
set -e
cat > /app/reconcile.py << 'PYEOF'
#!/usr/bin/env python3
"""Reconcile a payments CSV and report totals as JSON.

Usage: python3 reconcile.py <payments.csv>

Input columns: tx_id,timestamp,amount,status
Output (stdout): {"total_valid_amount": ..., "valid_count": ..., "failed_count": ...}

Rules: for a repeated tx_id only the row with the latest timestamp counts
(timestamps are ISO 8601 and may carry different offsets, so they are
normalised to UTC before comparing). If two rows for the same tx_id have
the same timestamp once converted to UTC, the row with the smaller amount
counts; if the amounts are also equal, the first VALID row counts — a
malformed row never counts as the first row, even if it appears first in
the file. Malformed rows are skipped. PENDING rows are ignored.
"""
import csv
import json
import math
import sys
from datetime import datetime, timezone


def parse_ts(value):
    text = value.strip()
    if text.endswith("Z"):
        text = text[:-1] + "+00:00"
    dt = datetime.fromisoformat(text)
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(timezone.utc)


def main(argv):
    if len(argv) != 2:
        print("usage: python3 reconcile.py <payments.csv>", file=sys.stderr)
        return 2
    path = argv[1]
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
            # Malformed rows were skipped above, so `seen` only ever holds
            # valid rows: on an amount tie the stored row is the first VALID
            # row, which is what the rule keeps.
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
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
PYEOF
chmod +x /app/reconcile.py
echo "Done!"
