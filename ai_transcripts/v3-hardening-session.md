# Bug 3 hardening v3 — session log (27 Nov 2026)

## Context
Nemotron had passed 3/3 on the v2 task (job `2026-11-27__16-05-03`), so Bug 3 was hardened a third time. Tool: Muse (a subagent briefed by the main Muse session). No API keys or credentials were used — pure local Python simulation for verification.

## The change
The tie-break rule became three levels (instruction.md rule 3): same `tx_id` + same UTC timestamp → keep the **smaller** amount; if the amounts are also equal → keep the **first** row encountered. The fixed program implements it as `ts > prev[0] or (ts == prev[0] and amount < prev[1])` (on an amount tie the `<` is false, so the first row is kept). The buggy program was unchanged in logic (first-wins + raw timestamp strings).

New test case in `tests/test2.csv`: pair `i9` — same instant, same amount 60.00, first VALID then FAILED — so only "first row wins" gives the right answer. Expected `test2.csv` output became `180.0/5/1` (was `175.0/4/1`).

## Verification (local simulation, no Harbor/API calls)
| Program | Binary | Dense |
|---|---|---|
| buggy | 0 | 0.00 |
| fixed | 1 | 1.00 (also at SEED 7, 123, 999) |
| Bug-3-broken FULL | 0 | 0.50 |
| Bug-3-broken TIE-ONLY (keeps larger + last on amount tie) | 0 | **0.60** |
| hack | 0 | 0.00 |

Dense canary prediction for the video: **0.60** (break only the tie-break by keeping the larger amount and the last row on an amount tie).

## Outcome
The v3 Nemotron baseline (job `2026-11-27__16-23-05`) still went 3/3 pass, so Bug 3 was hardened a fourth time (see `v4-hardening-session.md`).
