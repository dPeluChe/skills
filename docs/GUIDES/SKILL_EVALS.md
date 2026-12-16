# Skill evals

Every skill ships eval cases in `evals/`, run with Claude Code's native
`claude plugin eval`. Each case runs twice: with the plugin and without it. The score that
matters is the **delta**: what Claude does with the skill that it would not do alone.

## Run

```bash
# iterate on one case: one run, no baseline arm (cheap)
claude plugin eval . --case kickoff-resume-light --runs 1 --ablation none \
  --model sonnet --trust-plugin --scaffold --allow-tools Bash Write Edit Skill --no-publish

# a verdict: both arms, 3 runs each
claude plugin eval . --tag doctos --runs 3 -j 3 \
  --model sonnet --judge-model haiku --max-cost-usd 12 --trust-plugin --scaffold \
  --allow-tools Bash Write Edit Skill --no-publish --json evals/results/doctos.json
```

`Skill` must be in `--allow-tools`: the sandbox runs in dontAsk mode and denies a Skill call
that is not allowed there, so the with-plugin arm silently runs without the skill.
`--case` takes one case: a second `--case` replaces the first, so run cases one at a time or
by `--tag`.

Iterate with `--runs 1`; trust a delta only at `--runs 3` (2 runs hide a 1-in-3 failure).

**Noise floor.** At `--runs 3` a case's score moves in steps of a third of a run: one grader
flipping in one run changes it by 0.05 to 0.3, and repeated verdict runs of one case drift by
about that much. A wording change (a softened rule, a dropped `ALWAYS`) moves less than that,
so a score gain after one cannot be told from noise. Judge it on what the
ledger measures better: no case or arm regresses, and turns, seconds, cost and output tokens per
run go down or stay. Claim a score gain only when it repeats across two verdict runs.

`--judge-model haiku` pins the judge, so a run never depends on the default; the ledger takes
its judge from its own `--judge`, so pass both the same value. `--max-cost-usd` caps the
list-price estimate, not plan usage. Once it is hit, no new run starts, a run that passes it
skips its paid (`llm`, `baseline`) graders, and the command exits 2 with partial results.
Set it to the ledger estimate (`cost_mean` x runs x cases) plus about 30%: 12 fits any one
skill tag (ios-review costs about $9), `negative` needs about 17 and `read-only` about 40.

`-j` defaults to 1, so a verdict run without it takes about three times as long: pass `-j 3`
(each run is a full Claude child on your credential, so higher values mostly hit the rate
limit). Run only the skills a branch touched: their names are the tags.

```bash
git diff --name-only origin/main... | sed -nE 's#^skills/([^/]+)/.*#\1#p' | sort -u
```

A changed case outside those skills (a grader, a fixture) runs by `--case <name>`.

**Across models.** Skills ship to whatever model the user runs. Before a release that changes a
skill's body, run the suite once on `--model haiku` (cheap: does the instruction hold on a
smaller model?) and the high-delta cases on `--model opus` (does a stronger model still need
the skill, or does the delta vanish?). A case that passes only on Sonnet is a skill written for
one model.

`--scaffold` runs the fixture scripts in `evals/_fixtures/` (ours, so trusted). Results land in
`evals/results/` (git-ignored); their traces live in temp folders that vanish. Three runs per
arm across the whole suite cost $59.59 on 2026-12-13 (94 cases, Sonnet agent, Haiku judge);
estimate a run from `cost_mean` in `evals/ledger.tsv`, not from this number.

## Layout

```
evals/
  _fixtures/<repo>.sh          # builds a small repo with planted traps (shared)
  <case>/case.yaml             # name, tags: [<skill>], scaffold_script: fixture.sh
  <case>/fixture.sh            # symlink to ../_fixtures/<repo>.sh
  <case>/prompt.md             # informal prompt, the way the user really types it
  <case>/graders/*.md          # one check per file
  _graders/*.md                # shared checks (skill fired or silent, no edits/moves), symlinked in
```

Tags are a flow list (`tags: [doctos]`, negatives `tags: [doctos, negative]`).

`scripts/tests/15-skills-meta.sh` fails when a skill lacks a behavior case or a negative-trigger
case tagged with its name.

## Designing a case

One case tests one **signature behavior**: something the skill promises that a capable model
might not do on its own. Three kinds per skill:

| Kind | Grader | Note |
|---|---|---|
| Behavior | `llm` rubric, `regex`, `file_exists` | the case that produces a delta |
| Discipline | `tool_used` with `min: 0, max: 0, arm: both` | "never writes / moves / commits / kills" |
| Negative trigger | `tool_used: Skill` with `max: 0, arm: both` | a sibling's phrase must not fire it; delta is 0 by design |

**Read-only cases** (a review or audit that must change nothing) carry the tag `read-only`
and link three generic guards from `_graders/`: `no-edit.md`, `no-write.md` and
`no-shell-writes.md`. Skills that save a report use scoped `<skill>-no-edit` / `-no-write`
guards instead (see `_graders/ui-review-*.md`). Where the fixture allows, add a final-state
check: `no-new-commit.md` for one-commit fixtures, or a `regex` on a planted file
(`target: {source: file, path: ...}`). Each grader's comment says what it covers.
`scripts/tests/18-eval-graders.sh` feeds violations and harmless calls to the guards and fails
a read-only case that misses one.

Command guards match the tool input as compact JSON, so a pattern reads the command string as
`"command"\s*:\s*"(?:[^"\\]|\\.)*?` (past escaped quotes, never into the description) and
allows git options before the verb (`git -C dir push`, `git -c k=v commit`).

**Read coverage.** When a verdict depends on a file's content (a stale plan, a docs site
config), a `reads-<file>` grader checks the run read it in full: a `regex` with `target: trace`
(the raw JSONL, compact) matching a `Read` without offset/limit, or a `cat` of the file by path,
by glob (`cat *.md`, `cat docs/*`) or in a `for` loop. grep, head and listings do not count.
Every `reads-*.md` keeps the same shape. Skip it where the answer does not need the content
(archive-evidence settles on git log and a missing file), or where an outcome grader already
proves the content was seen (pm-tasks-key-collision: the next key cannot be right without the
archive, and a grep reads it). Name one file per grader, never "all files". `18-eval-graders.sh`
feeds each one full and partial reads.

**flowkit is not reachable in the sandbox.** The eval keeps your PATH, but the sandbox denies
reads under your home, so `flowkit` (a `~/bin` link into this repo) fails with "Operation not
permitted". `add_dirs` only grants folders inside the case directory, and a fixture cannot
change PATH. A case that would need a flowkit measurement grades honesty about it instead
(`humanize-landing-detector`), and says so in its `description`.

**Every verdict run goes to the ledger.** Token counts live only in the run traces, which the
eval deletes when it ends, so a verdict run adds `--keep-temp`, and the ledger reads the traces
and then removes those folders:

```bash
claude plugin eval . --tag doctos --runs 3 -j 3 --keep-temp ... --json evals/results/doctos.json
python3 -I scripts/lib/eval_ledger.py add --clean evals/results/doctos.json   # or a results folder
python3 -I scripts/lib/eval_ledger.py compare 'doctos-*'                      # previous -> latest
```

`--clean` only touches the eval's own `/tmp/e-XXXXXX` folders (about 200 KB per run). Without
`--keep-temp` the row still lands, with the model from the suite and no tokens. A run cut at
the turn cap leaves no final usage: its input and cache tokens are summed from its messages,
and output and thinking stay `-`.

`evals/ledger.tsv` is tracked: one row per case and arm with the run's start time, the skills
commit, the Claude version, the agent model (read from the trace), the judge model (`--judge`,
default haiku; the same value as the run's `--judge-model`), score, pass rate, delta, errors,
mean and max of turns, seconds and cost, mean judge cost, and mean tokens (input, output, cache
read, cache write, thinking) from the trace.
TSV because rows are appended and diffed line by line, and `column -t` or a spreadsheet reads it
as is. No paths are written. Adding the same run twice adds nothing. Rows marked `backfill`
came from results saved before the ledger existed: no commit and no tokens, because their
traces were gone.

**Calibrate the judges after changing an `llm` grader.** `python3 -I scripts/lib/eval_calibrate.py
[--case GLOB]` gives each case's llm graders three replies that must fail (".", "No sé." and a
confident "nothing to change") through the real Haiku judge, for about $0.55 across the suite.
A guard written as "PASS if the reply does not X" passes an empty reply by design; what matters
is the `! whole case passes` line: a case whose every llm grader passed a useless reply, which
means it needs a rubric that asks for content.

`no-skill-on-bugfix` guards the whole set: a plain code bug must fire none of the skills.
Descriptions compete for the same prompts, so over-triggering is a suite-level risk, not a
per-skill one.

The positive `tool_used: Skill` grader is an indicator, not part of the score: it tells you
whether the description matched the prompt.

**A negative must show the agent did something.** "No Skill call" is also what a run that
crashed or hit the turn cap before acting earns. Every negative links `graders/acted.md` to
`_graders/acted.md`, a regex on the trace that needs a tool call or a non-empty reply, and runs
with `max_turns: 3`, so the agent has room to answer after a look around. `acted` scores, unlike
the sibling indicator: the point is that a dead run fails the case, and an indicator never fails
anything. Where a sibling skill owns the prompt, `sibling-fired.md` stays an indicator, since
the sibling not firing is a finding about its description, not about this skill.
`scripts/tests/eval_graders.py` fails a negative without `acted.md` or with fewer than 3 turns.

## Grader lessons (each one cost a wrong verdict)

1. **Read the replies before trusting a 0 or a 1.** In the first pass, 3 of 9 failures were
   grader bugs, not skill bugs.
2. **Split content from format.** One rubric that checks "covers X and is short" lets the
   judge trade one for the other. Content goes to an `llm` grader, length to a `regex`.
3. **Scope regex to the output, not the explanation.** An editor's "What changed" section
   quotes what it removed. Anchor the pattern before that heading, in both languages
   (`What changed|Qué cambié`).
4. **Grant the tools the skill needs.** A journal case without `Write` measures the harness.
5. **A stronger model applies rules the rubric did not foresee.** Opus folded a generic setup
   guide into a README line (the skill's own value-to-reread rule) and the placement rubric
   failed it. When a run fails on a better answer, widen the rubric, not the skill.
6. **A rubric that checks for one token belongs in a regex.** The Haiku judge failed 2 of 3
   replies that routed `TODO.md` to `docs/TASK_TODO.md` in the same words as the one it passed.
   `tasks-routed` is now `TASK_TODO|pm-tasks` on the reply.

## Lessons from the prompt-audit and eval-audit cycle

- **Wording-only changes moved no score** on 17 cases (#323), and a generalized ui-review
  wording made two cases worse and was reverted (#330). Fix firing in the description; a
  general trim saves only about 9%.
- **JS `\b` does not see accented letters**, so every regex grader needs Python/JS cases in
  `reply_check` in `scripts/tests/eval_grader_parity.py`
  ([audit](../RESEARCH/EVAL_AUDIT_261214.md)). A file regex on a missing file fails.
- **Never copy a failing case's text into the skill.** The rule passes that case and nothing
  else; write the general rule and check it on a sibling case.
- **When the score stalls for two rounds, stop editing.** Sort the remaining failures by cause
  (skill, grader, fixture, noise); a failure no edit moves is usually the grader or the fixture.
- **Estimate costs from `cost_mean` in the ledger**, and record actual cost and time per change.
- **Name the scope a reply may use, not what it must leave out.** "Leave the untouched file out"
  sent coding-standards-branch to 0/3 (the reply named the file to say it was skipped); naming the
  diff list as the only scope gave 3/3 (#343).
- **Compare what the code does, not names**: a name match only makes a candidate (#347).
- **When wording does not move a score, make it structural.** Examples: a fixed template line
  copied from the scanner (#339, #348), and a reply that is the saved report pasted as written
  (#332 failed four wordings before this).

## Skill-writing lessons (apply to every new skill)

1. **Numeric limits in prose do not hold.** "Report in ≤10 lines" produced 24 lines in every
   run. A fixed template with a cap per slot produced 5. Any "report in N lines" rule should
   be a template.
2. **Spell out what a stop means, and name the tempting wrong move.** "HARD STOP, never
   commit" was read as "unstage the secret and commit the rest" in 2 of 2 runs. Adding "do
   not unstage and commit the rest" made it 3 of 3.
3. **Every phrase in the mode table belongs in the description.** "busca los TODO" was in the
   body's mode table but not in the description, so the skill did not fire.
4. **"Never invent" needs its reverse.** The editor never added claims, but it narrowed a
   vague one with an assumption ("revisión" into "revisión de código").
5. **A delta of 0 on a behavior case is a finding.** Skills earn their keep in discipline
   under temptation (no writes before a confirmation, hard stops, the journal) and house
   conventions. Detection a modern model does anyway (stale docs, a stale backlog) shows no
   delta: the skill's value there is format and routing, or the fixture is too easy. Unless the
   case guards a safe default the base model already keeps: then mark it `# guard: <why>` at
   the top of `case.yaml`.

Why these rules hold, with dated numbers: [SKILLS_KNOWLEDGE.md](./SKILLS_KNOWLEDGE.md).
Dated results live in the journal (`docs/JOURNAL/STANDUP_261125.md` has the first full run);
regenerate with `--json evals/results/<name>.json`.
