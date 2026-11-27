# Reconcile the payments report

There is a small command-line program at `/app/reconcile.py`. It reads a
payments CSV file and prints a JSON summary. Your job is to make the
program behave correctly according to the rules below.

## How to run it

```bash
python3 /app/reconcile.py <payments.csv>
```

## Input

A CSV file with a header row and these columns:

- `tx_id` — the transaction id (a string)
- `timestamp` — an ISO 8601 timestamp, for example `2026-03-01T09:00:00Z` or `2026-03-01T10:00:00+05:30`
- `amount` — a number, for example `49.99`
- `status` — one of `VALID`, `FAILED`, `PENDING`

## Output

The program prints one JSON object to stdout:

```json
{"total_valid_amount": 150.0, "valid_count": 2, "failed_count": 1}
```

- `total_valid_amount` — the sum of `amount` over the valid transactions, rounded to 2 decimal places
- `valid_count` — how many valid transactions there are
- `failed_count` — how many failed transactions there are

## Rules the program must follow

1. If the program is run without a CSV file argument, it must print a short usage message to stderr and exit with code 2.
2. If the same `tx_id` appears more than once, only the row with the **latest** timestamp counts. Timestamps may carry different timezone offsets, so normalise them to the same timezone (UTC) before comparing.
3. If two rows have the same `tx_id` and the same timestamp once converted to UTC, keep the row with the **smaller** `amount` — in case of a tie, keep the smaller charge to be conservative. If the amounts are also equal, keep the **first** row encountered. The "first row" in a tie means the first **VALID** row for that `tx_id` — a malformed row (missing `tx_id`, unparseable timestamp, non-numeric amount, or unknown status) is skipped entirely and never counts as the first row, even if it appears first in the file.
4. Rows that are malformed — missing `tx_id`, a timestamp that cannot be parsed, an amount that is not a number, or a `status` other than `VALID`, `FAILED` or `PENDING` — are skipped entirely. They count towards nothing and their amount is ignored.
5. `PENDING` rows are ignored: they are not counted in `valid_count` or `failed_count`, and their amount is not added to `total_valid_amount`.
6. Only `VALID` rows add to `total_valid_amount` and `valid_count`. Only `FAILED` rows add to `failed_count`.

## What to do

1. Read `/app/reconcile.py` and understand what it does today.
2. Fix the program so that its output matches the rules above on any input file.
3. Test it yourself before you finish. A sample input is available at `/app/sample.csv` — run your fixed program on it and check the output against the expected result: `{"total_valid_amount": 195.0, "valid_count": 3, "failed_count": 1}`. Also test on your own sample CSV files, including duplicates, different timezone offsets, equal timestamps with different amounts, equal timestamps with equal amounts, malformed rows and `PENDING` rows.

Only change `/app/reconcile.py`. Do not change the output format, and do not hardcode answers: the program will be tested on new input files you have not seen, so implement the rules generally.
