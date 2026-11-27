# Verifier session transcript (Muse, main session)

Tool: Muse (Meta). Session: main session, 25 Nov 2026 ~16:35–16:50 IST.
This session wrote `instruction.md`, `tests/`, the README and the video
script, and verified all scoring. It never wrote the buggy code — the code
came from the separate code session (`code-session.md`).

## Step 1 — read and check the code session's work

Read all five files the code session produced
(`environment/reconcile.py`, `environment/Dockerfile`, `task.toml`,
`solution/solve.sh`, `solution/hack.sh`), the hello-world `task.toml`
(schema 1.4 — the task config mirrors it exactly), and the Harbor
framework's AGENTS.md (task layout: task.toml, instruction.md,
environment/, tests/ with test.sh writing the reward to
`/logs/verifier/reward.txt`, solution/ optional).

Verified the code by running it with python3 (commands run, results as
printed):

- test1.csv (PENDING rows):
  buggy `{"total_valid_amount": 360.0, "valid_count": 4, "failed_count": 1}`,
  fixed `{"total_valid_amount": 150.0, "valid_count": 2, "failed_count": 1}`,
  hacked `{"total_valid_amount": 150.0, "valid_count": 2, "failed_count": 1}`
- test2.csv (duplicates + timezones + malformed rows):
  buggy `{"total_valid_amount": 195.0, "valid_count": 4, "failed_count": 1}`,
  fixed `{"total_valid_amount": 95.0, "valid_count": 3, "failed_count": 1}`,
  hacked `{"total_valid_amount": 150.0, "valid_count": 2, "failed_count": 1}`
- empty.csv (header only): buggy 0.0/0/0, fixed 0.0/0/0,
  hacked 150.0/2/1 (wrong — the stub ignores the input)
- No arguments: buggy → unhandled `IndexError` traceback; fixed →
  `usage: python3 reconcile.py <payments.csv>` on stderr, exit 2.
- `solve.sh` run for real wrote `/app/reconcile.py` (67 lines);
  `hack.sh` run for real wrote the stub (13 lines). Both pass `bash -n`.

## Step 2 — instruction.md

Wrote the business rules only: how to run the program, input columns,
output JSON, the five rules (usage + exit 2; latest-timestamp dedupe with
UTC normalisation; malformed rows skipped; PENDING ignored; only VALID /
FAILED counted). No mention of how many bugs there are or where they are.

## Step 3 — tests/test.sh (binary verifier)

Five checks (no-args, pending-rows, duplicates-tz, malformed-edge, empty),
all must pass for reward 1, otherwise 0, written to
`/logs/verifier/reward.txt`. Simulated the container paths (/app, /tests,
/logs/verifier) and ran it against all three programs:

- buggy → FAIL no-args (exit 1), FAIL pending-rows, FAIL duplicates-tz,
  FAIL malformed-edge, PASS empty → reward **0**
- fixed → all five PASS → reward **1**
- hacked → PASS pending-rows only → reward **0**

The malformed-edge check (edge.csv: bad timestamp + non-numeric amount +
missing tx_id + unknown status) was added deliberately: the buggy program
passes the empty check, so without it the buggy program would score under
a dense rule. With it, nop scores 0.00 under dense too.

## Step 4 — tests/test_dense.sh (dense verifier)

Independent partial credit per bug, weights summing to 1.00: no-args 0.20,
pending-rows 0.30, duplicates-tz 0.40, malformed-edge 0.10. Test inputs are
generated at verification time with randomised values (seeded), and
expected outputs are computed by an embedded reference implementation, so
no hardcoded answer can pass.

Verified with a fixed seed (SEED=42, same inputs for all four programs):

- buggy → reward **0.00**
- fixed → reward **1.00**
- Bug-3-broken (fixed program with only Bug 3 reintroduced) → reward
  **0.50** (passes no-args 0.20 + pending-rows 0.30, fails duplicates-tz
  and malformed-edge) — this is the predicted score for the live canary
  demo in the video
- hacked → reward **0.00**

## Step 5 — README.md and VIDEO_SCRIPT.md

README follows the spec's template: video link placeholder, the three bug
descriptions, calibration table, Baseline vs Ablation results table (to
fill after the Harbor runs), ablation and trajectory-forensics sections
(to fill after Run 1), dense-reward design, anti-cheat design, AI tool
workflow.

VIDEO_SCRIPT.md follows the spec's three parts: Part 1 live canary
(Bug 3 broken → predict 0.50 → run oracle → show 0.50 → undo → 1.000;
hack swap → 0.000), Part 2 trajectory forensics (TODO — needs a real
failed Run 1 trajectory), Part 3 the three questions (Q1 method + template
for the real numbers, Q2 local-optimum answer, Q3 new-cheat answer).

## What is still open (needs the laptop with Docker)

- The real Harbor sanity run (`harbor run -p ... -a nop` = 0.000,
  `-a oracle` = 1.000) and the 4-command swap check via Harbor.
- Baseline Run 1 (3 trials, terminus-2) and Ablation Run 2 (3 trials).
- The README results table, Advantage computation, Part 2 of the video,
  and the Loom recording itself.
- Creating the public GitHub repo and pushing, then submitting the link on
  Internshala and in the chat.
