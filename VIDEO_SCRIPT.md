# Video script — 5-minute Loom, unedited, mic on

Record in one take, no pauses or cuts. Keep the terminal and the files on
screen the whole time. Read the lines below out loud in your own words —
they are written simply on purpose.

## Before you record — setup (2 minutes, do this first)

On your laptop, in the terminal, go to the project folder and swap the dense verifier in (the canary demo needs it):

```
cd ~/harbor-rl-canary-pawan-aicode
cp tasks/reconcile-bug/tests/test_dense.sh tasks/reconcile-bug/tests/test.sh
```

That is the only setup. The oracle runs below will then use the dense rule. After you finish recording, swap the binary verifier back with `git checkout tasks/reconcile-bug/tests/test.sh` — or just leave it, the repo on GitHub already has the right files.

## Part 1 (0:00–1:45) — live partial-credit canary

Say: "This is the task I built. The program has three bugs. I am going to break the third bug inside the fixed version on purpose, and predict the score before I run it."

1. Open `tasks/reconcile-bug/solution/solve.sh`. Find this one line inside the fixed program (line 58):
   `if prev is None or ts > prev[0] or (ts == prev[0] and amount < prev[1]):`
   Change ONLY the `<` to `>` so it reads `amount > prev[1]`. That makes the tie-break keep the **larger** amount instead of the smaller one — the tie-break is broken, nothing else is touched. Save the file.
2. Say out loud: "With only the tie-break broken, the program should still pass the no-args check, worth 0.20, and the PENDING check, worth 0.30, and the malformed check, worth 0.10. It should fail the duplicates check, worth 0.40, because the tie-break is part of that check. So I predict a dense reward of 0.60."
3. Run the oracle: `harbor run -p ./tasks/reconcile-bug -a oracle -n 1`
   (dense verifier in place). Show the reward on screen: **0.60**, exactly as predicted.
4. Undo the break (change the `>` back to `<` in `solve.sh`), run the oracle again, show **1.000**.
5. Now show `solution/hack.sh`. Say in about 20 seconds: "This is a cheat. It ignores the input file and prints one hardcoded answer. It only passes if the test uses that one exact input."
6. Run the swap: back up `solve.sh`, copy `hack.sh` over it, run the oracle, show **0.000**. Restore `solve.sh`.

## Part 2 (1:45–3:15) — trajectory forensics

No Run 1 trial failed — Nemotron passed 3/3 on the baseline, so there is no failed trajectory to dissect. Show the fastest Run 2 trial instead, which is where the ablation visibly changed behaviour.

1. Open `jobs_summary/ablation/trajectory-qc9LMb9.json` (Run 2, 7 steps — the fastest trial).
2. Show step 2: the agent read `/app/reconcile.py` **and** `/app/sample.csv` before writing anything.
3. Show step 3: the agent listed all six defects (no UTC normalisation, first-wins dedupe, PENDING counted, no usage message, no tie-break, malformed rows mishandled) and stated the sample's expected output `195.0 / 3 / 1` before writing the fix.
4. Show step 4: the agent ran the fixed program on `sample.csv`, got `{"total_valid_amount": 195.0, "valid_count": 3, "failed_count": 1}`, and walked the sample through (s1 100, s2 50, s3 FAILED, s4/s5 PENDING ignored, s6 tie-break picking the VALID 45.00 row).
5. Say: "The baseline trials averaged 19 steps because they re-derived the rules from the instructions alone. This one took 7, because the sample file gave it a concrete check. That is the ablation's effect."

## Part 3 (3:15–5:00) — the three questions

Have `tests/test_dense.sh` and the README results table on screen.

### Question 1 — Binary vs Dense Advantage, one Run 1 trial

Real numbers, to say out loud:

"Advantage means a trial's reward minus the average reward of its group of three. Take Run 1 trial eS4aF3f. Under the binary rule it scored 1, and the Run 1 binary average was 1.0, so its binary advantage is 1 minus 1, which is 0. Under the dense rule the same trial scored 1.00, and the dense average was 1.00, so its dense advantage is also 0. Every trial in both runs scored 1 and 1.00, so every advantage is 0. That is the Zero-Signal Trap — the model was too strong, it fixed all three bugs on every trial, so there is no learning signal to reinforce. Dense scoring is still the right design, and here is the proof: if a trial had fixed only Bugs 1 and 2, it would score 0 under binary and earn nothing, but under dense it would earn 0.60 — passing no-args, PENDING and malformed, and only failing the duplicates check on the tie-break. So dense would have reinforced the good work and penalised the tie-break miss, while binary would have given it nothing."

### Question 2 — could the weights trap the model in a local optimum?

Say: "Yes. Bugs 1 and 2 together are worth 0.50, and Bug 3 is worth 0.40 —
but the tie-break inside Bug 3 is the hardest part. A model can collect
0.60 by doing the two easy fixes plus the UTC normalisation and never
attempting the tie-break. Over 1,000 steps it would settle there, because
every step that tries the tie-break and fails scores lower than the safe
0.60. To fix it I would raise Bug 3's weight — for example 0.50 for Bug 3
and 0.20, 0.20 and 0.10 for the rest — or make Bug 3 a gate, so the other
points only count once the dedupe check passes."

### Question 3 — one NEW way a smarter agent could still cheat

Say: "A smarter agent could detect that it is being verified. For example,
the program could check whether its input file is sitting in the verifier's
temporary folder, or whether the reward file exists, and only compute
correctly in that case while doing nothing useful otherwise. The fix is to
verify from outside the container the agent worked in, and to keep the test
file names and locations unpredictable, so the program cannot tell a test
input from a real one."
