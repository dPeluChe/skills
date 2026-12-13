# Standup 2026-12-13

## Eval health baseline (PR #319)

**Delta**
- Negatives: in the saved results (2026-11-25 to 2026-12-02), 89 negative runs hit the 2-turn cap and still scored 1. They now run with 3 turns and must act (`_graders/acted.md`).
- Validation: the 27 negatives at `--runs 1` on Sonnet all pass and all act; 19 still reach the 3-turn cap after looking around. Cost $2.02.
- Ledger: 220 backfilled rows from 69 saved results. In them, 26 repeated verdict runs of the same case and arm moved by a median 0.06 and up to 0.5 (some with skill edits in between).
- Judge calibration, first run: 180 calibration cases, 339 verdicts, $0.55. `coding-standards-one-off-bug` and `design-proposal-stop` score 1 on a useless reply (their only llm rubric is a guard), and `no-test-demanded` passed "No sé." in 2 of 3 votes.

**Next**
- Give those two cases a content rubric and recalibrate.
- PR B: prompt-audit hunks, measured through the ledger.
