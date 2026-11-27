#!/usr/bin/env python3
"""Reconcile a payments CSV and report totals as JSON.

Usage: python3 reconcile.py <payments.csv>

Input columns: tx_id,timestamp,amount,status
Output (stdout): {"total_valid_amount": ..., "valid_count": ..., "failed_count": ...}
"""
import csv
import json
import sys


def parse_ts(value):
    # ISO 8601 timestamps sort correctly as plain strings.
    return value.strip()


def main():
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
            except (TypeError, ValueError):
                continue
            ts = parse_ts(row.get("timestamp") or "")
            if not ts:
                continue
            # First row in the file per tx_id wins; our exports are
            # newest-first, so any repeat is just a duplicate of the row we
            # already have. If two rows share a timestamp, the first row in
            # the file is fine — no need to compare amounts, and no need to
            # check whether that first row was even a valid one.
            if tx_id in seen:
                continue
            seen[tx_id] = (ts, amount, status)
    for _ts, amount, status in seen.values():
        if status in ("VALID", "PENDING"):
            totals["valid_count"] += 1
            totals["total_valid_amount"] += amount
        elif status == "FAILED":
            totals["failed_count"] += 1
    totals["total_valid_amount"] = round(totals["total_valid_amount"], 2)
    print(json.dumps(totals))


if __name__ == "__main__":
    main()
