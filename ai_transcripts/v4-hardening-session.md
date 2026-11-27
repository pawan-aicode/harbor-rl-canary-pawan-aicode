# Bug 3 hardening v4 — session log (27 Nov 2026)

## Context
Nemotron had passed 3/3 on the v3 task (job `2026-11-27__16-23-05`), so Bug 3 was hardened a fourth time. Tool: Muse (a subagent briefed by the main Muse session). No API keys or credentials were used — pure local Python simulation for verification.

## The change
A subtle interaction between the malformed-row rule and the tie-break rule. Instruction.md rule 3 gained one sentence: *"The 'first row' in a tie means the first **VALID** row for that `tx_id` — a malformed row (missing `tx_id`, unparseable timestamp, non-numeric amount, or unknown status) is skipped entirely and never counts as the first row, even if it appears first in the file."*

Key finding: the v3 fixed program was already v4-correct (it skips malformed rows before the dedupe comparison and keeps the first valid row on an amount tie), so `solution/solve.sh` needed only a docstring/comment update — no logic change. The discriminating change is in the **tests** and the rule text.

New test case in `tests/test2.csv`: triple `j10` — first row malformed (`not-a-date`, 999.00), then two valid rows at the same instant with equal amounts 45.00 (VALID then FAILED). Only "first VALID row wins" gives the second row (45.00 VALID). Expected `test2.csv` output became `225.0/6/1` (was `180.0/5/1`). The dense verifier's case-C generator gained a matching `t4` pair (malformed first row, then two equal-amount valid rows).

## Verification (local simulation, no Harbor/API calls)
| Program | Binary | Dense |
|---|---|---|
| buggy | 0 | 0.00 |
| fixed | 1 | 1.00 (also at SEED 7, 123, 999) |
| Bug-3-broken TIE-ONLY (first-row-in-file wins) | 0 | **0.60** |
| hack | 0 | 0.00 |

Focused proof (minimal CSV with just the v4 interaction): fixed → `50.0/1/0` (correct); broken (first-row-in-file) → `0.0/0/0` (malformed first row poisons the tx_id); buggy → `777.0/1/0`; last-wins-only → `0.0/0/1`.

Dense canary prediction for the video: **0.60** (break only the "first VALID row" part of `solve.sh` — use the first row in the file even when it is malformed).

## Outcome
The v4 Nemotron baseline (job `2026-11-27__16-35-26`, used as Run 1) still went 3/3 pass. Hardening was stopped at this point — four hardenings, five 3/3 baselines — and the model was accepted as too strong for this task. The ablation (sample file) was run next.
