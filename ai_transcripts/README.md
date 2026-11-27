# AI transcripts

## Which AI tool was used

The code for this task was built with **Muse** (Meta's personal AI agent),
not with Claude Code, Codex, Gemini CLI or the other tools listed in the
take-home spec. Muse sessions have no public shareable chat link, so the
full session records are included here as files instead — that is the
equivalent of the exported chat history the spec asks for. Once this repo
is public, these files are browsable at the repo link itself.

## How the spec's anti-leakage rule was followed

The spec says: do not paste the whole task into one AI chat, and use one AI
session for the environment/ + solution/ code, while the RL maths, verifier
design and trajectory reading are done separately.

- `code-session.md` — the session that wrote ONLY `environment/` and
  `solution/` (the buggy program, the fixed program, the cheat, the
  Dockerfile, task.toml). It never saw `instruction.md` or `tests/`.
- `verifier-session.md` — the separate session that wrote `instruction.md`,
  `tests/test.sh`, `tests/test_dense.sh`, the README and the video script,
  and verified all the scoring. It never wrote the buggy code.
- `v3-hardening-session.md` — the session that hardened Bug 3 a third time
  (three-level tie-break: smaller amount, then first row) after Nemotron
  passed 3/3 on the v2 task, with local verification numbers.
- `v4-hardening-session.md` — the session that hardened Bug 3 a fourth time
  (first *valid* row wins a tie) after Nemotron passed 3/3 on the v3 task,
  with local verification numbers.
- The RL maths (advantage computation, dense weights) and the verifier
  design were done by hand in the second session.

## What these files are — and are not

These files are the AI coding tool's own session logs: the briefs, the
code, the commands run and the results. They are NOT a transcript of the
candidate's personal chat with his assistant — no personal messages appear
in them.

The candidate's own work is separate and is his: the Harbor runs on his
laptop, reading the failed trajectory, the advantage calculations, and the
video. Those are recorded in `jobs_summary/` and in the video itself.

No API keys, credentials, `.env` files or personal data appear in any
transcript.
