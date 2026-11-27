# harbor-rl-canary-pawan-aicode

RL Environments & Agent Evaluation in Harbor — take-home task for the Arakoo RL & Data Science Internship (Sandeep Srinivasa, via Internshala).

## Task

`tasks/reconcile-bug/` is a Harbor eval task: a small payments-reconciliation CLI (`/app/reconcile.py`) with three planted bugs. An agent must fix it so its output follows the business rules in `tasks/reconcile-bug/instruction.md`.

## Video

5-minute Loom video (unedited, mic on): [LINK TO ADD after recording — Pawan records it, then the link goes here and in the Internshala submission]

Repository: https://github.com/pawan-aicode/harbor-rl-canary-pawan-aicode

## The three bugs

1. **Bug 1 (easy) — no CLI argument check.** Running the program with no CSV argument crashes with an unhandled `IndexError` instead of printing usage and exiting with code 2.
2. **Bug 2 (medium) — PENDING counted as VALID.** Rows with status `PENDING` are added to `total_valid_amount` and `valid_count` instead of being ignored.
3. **Bug 3 (hard) — dedupe keeps the first row and ignores timezones.** For a repeated `tx_id` the first row wins instead of the latest, and timestamps are compared as raw strings without normalising timezone offsets — so a later instant written with a different offset loses. On a tie (same `tx_id`, same instant once converted to UTC) the correct row is the one with the **smaller** amount, and if the amounts are also equal, the **first VALID row** (a malformed row never counts as the first row). Malformed rows (bad timestamps) are also kept instead of skipped.

## Calibration (sanity checks)

| Agent | Reward |
|---|---|
| `nop` (does nothing) | 0.000 |
| `oracle` (reference fix) | 1.000 |

Verified locally before any agent run: the unfixed program scores 0, the reference fix scores 1, and the cheating stub scores 0 under the binary verifier. The same sanity checks were then confirmed with real Harbor runs on a Linux laptop (25 Nov 2026): hello-world nop 0.000 / oracle 1.000, and reconcile-bug nop 0.000 / oracle 1.000 under the binary verifier.

Model note: the spec names `gemini/gemini-2.5-flash`, but Google retired that model for new API keys, and the replacement `gemini-3.8-flash` proved unusable for agent runs on 27 Nov 2026 — it returned `503 "high demand"` overload errors for over two hours and produced zero scored trials (job `2026-11-27__13-34-09`, killed after 2h13m). `minimaxai/minimax-m3.1-flash` also failed twice by hanging on the first trial. All agent runs below therefore use `nvidia_nim/nvidia/nemotron-3.5-lightning-30b-a3b` (NVIDIA NIM free tier), the only model that reliably completes trials; nothing else about the setup changed. Bug 3 was hardened three more times (v2 tie-break, v3 three-level tie-break, v4 first-valid-row rule) because Nemotron kept passing 3/3.

## Baseline vs Ablation (Run 1 vs Run 2)

Results table — Harbor runs, 27 Nov 2026, model `nvidia_nim/nvidia/nemotron-3.5-lightning-30b-a3b` (terminus-2, `-k 3 -n 1 -r 2`). Run 1 = baseline on the v4 task (no sample file). Run 2 = ablation: the same v4 task plus a sample input file `/app/sample.csv` with its expected output in `instruction.md`.

| Trial | Binary reward | Dense reward | Binary advantage | Dense advantage | Steps |
|---|---|---|---|---|---|
| Run 1 trial 1 (eS4aF3f) | 1 | 1.00 | 0.00 | 0.00 | 21 |
| Run 1 trial 2 (2eEmpmz) | 1 | 1.00 | 0.00 | 0.00 | 21 |
| Run 1 trial 3 (NPiHc2c) | 1 | 1.00 | 0.00 | 0.00 | 16 |
| Run 2 trial 1 (txum3hs) | 1 | 1.00 | 0.00 | 0.00 | 12 |
| Run 2 trial 2 (DQqRMbc) | 1 | 1.00 | 0.00 | 0.00 | 17 |
| Run 2 trial 3 (qc9LMb9) | 1 | 1.00 | 0.00 | 0.00 | 7 |

Run 1 mean binary 1.0, mean dense 1.00, mean steps 19.33. Run 2 mean binary 1.0, mean dense 1.00, mean steps 12.0.

Advantage = trial reward − mean reward of its 3-trial group. Calibration goal for Run 1: at least 1 of 3 trials must fail; if all 3 pass, Bug 3 gets harder and Run 1 repeats. **That goal was not met.** Nemotron passed 3/3 on the v1 task, then again after three successive hardenings of Bug 3 (v2 tie-break, v3 three-level tie-break, v4 first-valid-row rule) — five 3/3 baselines in total (jobs `2026-11-27__00-44-15`, `01-03-17`, `16-05-03`, `16-23-05`, `16-35-26`). The model is too strong for this task, so every advantage in the table above is 0.00: the Zero-Signal Trap the spec warns about. The dense weights were built to give partial credit, but the model never needed it — it fixed all three bugs on every trial. The ablation still showed a real effect, just not on score: mean steps fell from 19.33 to 12.0, because the sample file let the agent verify its fix against a concrete example instead of reasoning from the rules alone.

## Ablation

One controlled change, made after Run 1. The change must not give away the code fix (for example, adding a sample input file, or clarifying one rule in `instruction.md`).

**The change:** a sample input file `/app/sample.csv` was added to the task environment (copied in by the Dockerfile), and `instruction.md` step 3 now points the agent at it with its expected output (`{"total_valid_amount": 195.0, "valid_count": 3, "failed_count": 1}`). The sample exercises the hardest rule — a malformed first row for a `tx_id`, then two valid rows at the same instant with equal amounts — so the agent can test its tie-break handling against a concrete case before finishing. It gives no code away: the expected output is a check, not a fix, and the verifier still uses fresh randomised inputs the agent has never seen.

**Effect:** the score did not change (Run 1 and Run 2 both 3/3, mean 1.0), because the baseline was already perfect. What changed was efficiency: mean steps fell from 19.33 (Run 1) to 12.0 (Run 2), and the fastest Run 2 trial finished in 7 steps. The sample file let the agent verify rather than re-derive the rule.

## Trajectory forensics

No Run 1 trial failed — Nemotron passed 3/3 on the baseline, so there is no failed trajectory to dissect. The forensics below instead covers the fastest Run 2 trial (`reconcile-bug__qc9LMb9`, 7 steps), which is where the ablation visibly changed behaviour.

**What the agent did (Run 2, trial qc9LMb9, `jobs_summary/ablation/trajectory-qc9LMb9.json`):**
- Step 2: it read `/app/reconcile.py` **and** `/app/sample.csv` first, before writing anything.
- Step 3: it listed all six defects correctly — `parse_ts` not normalising to UTC; dedupe keeping the first row instead of comparing timestamps; PENDING counted as valid; no usage message; no tie-break; malformed rows mishandled for tie-breaking — and it stated the sample's expected output (`195.0 / 3 / 1`) before writing the fix.
- Step 4: it ran the fixed program on `sample.csv`, got `{"total_valid_amount": 195.0, "valid_count": 3, "failed_count": 1}`, and walked the sample through aloud (s1 100, s2 50, s3 FAILED, s4/s5 PENDING ignored, s6 tie-break selecting the VALID 45.00 row). Only then did it test its own edge cases.

**How Run 2 changed behaviour:** the baseline trials (mean 19.33 steps) re-derived the rules from `instruction.md` alone; the ablation trials (mean 12.0 steps) used the sample file as a concrete check and finished sooner. The clearest contrast is the step counts: the slowest baseline trial took 21 steps, the fastest ablation trial 7. The sample file did not change the score — it changed how the agent verified its work.

## Dense reward design

The binary verifier is all-or-nothing (1.0 only if every check passes). The dense verifier gives independent partial credit per bug, weights summing to 1.00:

| Check | Weight | What it proves |
|---|---|---|
| No-args usage + exit 2 | 0.20 | Bug 1 fixed |
| PENDING rows ignored | 0.30 | Bug 2 fixed |
| Duplicates + timezones | 0.40 | Bug 3 fixed |
| Malformed rows skipped | 0.10 | Edge cases handled |

`nop` still scores 0.00 and `oracle` still scores 1.00 under the dense rule. A run that fixes only Bugs 1 and 2 scores 0.50; a run that also normalises timestamps to UTC but misses the tie-break (keeps the larger amount, the last row when the amounts tie, or the first row in the file instead of the first valid row) scores 0.60. The live canary demo in the video breaks only the tie-break that last way — it uses the first row in the file even when that row is malformed, instead of the first valid row (one line in `solve.sh`) — so the predicted score there is 0.60.

The dense verifier lives at `tasks/reconcile-bug/tests/test_dense.sh`. It swaps in over `tests/test.sh` after the baseline runs: the baseline runs use the binary verifier, and all six trials are then re-scored under the dense rule.

## Anti-cheat design

- The binary verifier checks four different inputs, so the hardcoded stub in `solution/hack.sh` scores 0.00 (it passes only the one input it was hardcoded for).
- The hardened dense verifier additionally generates its test inputs at verification time with randomised values, so no fixed answer can ever pass.
- Verified: replacing `solve.sh` with `hack.sh` makes the oracle run score 0.000 under the binary verifier (real Harbor runs, 25 Nov 2026), while the real `solve.sh` scores 1.000. Under the dense verifier, verified in local simulation (27 Nov 2026): oracle 1.00, buggy 0.00, hack 0.00, and a tie-break-only break scores 0.60.

## AI tool workflow

- The code (environment + solution) was written with AI assistance in one session; `instruction.md` and the verifier were written separately, from the business rules only, so the instructions never leak where the bugs are.
- The RL maths (advantage computation), verifier design and trajectory reading were done by hand, not by the coding session.
- AI transcripts: `ai_transcripts/` — `code-session.md` (the session that wrote environment/ + solution/), `verifier-session.md` (the separate session that wrote instruction.md + the verifiers), and a README explaining what these files are.
