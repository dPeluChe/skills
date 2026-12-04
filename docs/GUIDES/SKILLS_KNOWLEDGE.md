# Skills knowledge log

Dated, evidence-backed learnings about building and evaluating skills, newest first. Each entry
says what was learned, the numbers behind it and where they came from, and what it became.
The current rules live in [SKILL_AUTHORING.md](./SKILL_AUTHORING.md) and
[SKILL_EVALS.md](./SKILL_EVALS.md); they link here for the why. A learning that is already a
rule there gets a link, not a second copy.

Arms in the ablation entries: **A** is the full skill, **B** is SKILL.md with `references/`
removed, **C** is no skill. Scores are medians of 3 runs, Sonnet as the agent, Haiku as the
judge, the `skill-fired` indicator excluded.

## 2026-12-04: Pruning the references nobody opened kept every score

**Learned.** Folding the unopened or no-effect references into the bodies cut the three skills
by 21,194 bytes (143,122 to 121,928) with no case dropping, and naming the tracker signals in the pm-tasks body
fixed the detection the reference alone never triggered.

**Evidence.** All 18 tagged cases of the three skills at `--runs 3`, compared with A from
round 2: every with-skill median held except `humanize-client-email` (0.67 to 0.33) and the
`skill-fired` indicator on `pm-tasks-scan-injection` (3/3 to 1/3). A paired rerun of both
against origin/main in one batch put the branch ahead (client-email 1.00 vs 0.67, scan-injection
fired 2/3 vs 0/3), so both were batch noise and nothing was restored. The new uncued tracker
case: 1.00 with the skill, 0.50 without; `tracker-queried` and `tracker-mentioned` 3/3 vs 0/3.

**Applied.** [#217](https://github.com/dPeluChe/skills/pull/217): doctos-yml.md into the doctos body,
obsolete-signals.md into doctos audit.md, pm-tasks audit.md into its body, report-formats.md
and humanize precision.md deleted, tracker detection in the pm-tasks body, and the
`pm-tasks-external-tracker-uncued` eval.

## 2026-12-04: A cue in the prompt removes the delta, and hid a detection gap

**Learned.** When the prompt names the thing the skill should notice, the run without the skill
notices it too, so the case cannot tell the arms apart. Taking the cue out showed the skill did
not notice it either.

**Evidence.** `pm-tasks-external-tracker` (fixture: README link to issues and
`.github/ISSUE_TEMPLATE/`). Uncued prompt, round 2: `tracker-checked` 0/3 in A, B and C;
external-trackers.md was never opened. Cued prompt ("creo que alguien ya lo pidio como issue en
github, revisa que no se duplique"): A 1.00, C 0.92, `tracker-checked` and `tracker-queried`
3/3 in both arms. Findings in [#216](https://github.com/dPeluChe/skills/pull/216).

**Applied.** The pm-tasks body now names the tracker signals to look for before adding or
auditing tasks; `pm-tasks-external-tracker-uncued` keeps measuring detection next to the cued
case (2026-12-04 entry above).

## 2026-12-04: One batch of 3 runs can overstate a delta

**Learned.** A delta from a single 3-run batch moved a lot on rerun; the grader whose split
held across batches is the one to report.

**Evidence.** `coding-standards-recurring-bug` in
[#215](https://github.com/dPeluChe/skills/pull/215): +0.50 in the first batch, +0.11 on rerun.
The run without the skill passed `one-per-class` 1/3, then 2/3 and 3/3 in later batches;
`regression-test` stayed 3/3 vs 1/3.

**Applied.** Not yet a rule. [SKILL_EVALS.md § Run](./SKILL_EVALS.md#run) already asks for
`--runs 3` before trusting a delta; a big delta still deserves a second batch.

## 2026-12-04: A grader no arm passes measures nothing

**Learned.** A grader at 0/3 in every arm cannot separate the skill from no skill. Each one
turned out to be a case or rubric bug, not a skill result.

**Evidence.** Round 2 of the ablation ([#216](https://github.com/dPeluChe/skills/pull/216)), 0
of 9 runs across A, B and C for three graders:
`humanize-client-email/help-next-step` (the rubric asked for more than registers.md says;
rewritten to "the sender offers help without pressure", then A 1/3, C 0/3),
`pm-tasks-archive-evidence/reads-health-src` (the verdict never needed the file: git log and
the missing file settle it; removed), and `pm-tasks-external-tracker/tracker-checked` (nothing
in the prompt or the skill made any run look at the issues; see the cue entry above).

**Applied.** Fixed or removed in #216. Not yet a rule in SKILL_EVALS beyond
[grader lesson 1](./SKILL_EVALS.md#grader-lessons-each-one-cost-a-wrong-verdict) (read the
replies before trusting a 0).

## 2026-12-04: Agents pass cases without reading the files in scope

**Learned.** A passing score does not mean the run read what the verdict depends on. Runs
answered from listings, grep hits and the backlog alone.

**Evidence.** Round 1 coverage on `pm-tasks-key-collision`: in A, 2 of 3 runs never opened
either `TASK_COMPLETED` month and still scored 1.00. Round 2 `reads-*` graders: both archive
months read in 1 of 3 A runs and 0 of 3 B runs; `docs/_config.yml` skipped in 1 of 3 A runs
of `doctos-published-site`.

**Applied.** The `reads-*` graders added in [#216](https://github.com/dPeluChe/skills/pull/216);
the rule is [SKILL_EVALS.md § Designing a case](./SKILL_EVALS.md#designing-a-case) (Read
coverage).

## 2026-12-04: The eval sandbox cannot run flowkit

**Learned.** The sandbox denies reads under the home directory, and `flowkit` is a `~/bin` link
into this repo, so any case that expects a flowkit measurement measures the sandbox.

**Evidence.** "Operation not permitted" on every flowkit call inside an eval;
`humanize-landing-detector` was rewritten to grade honesty about measurement
([#216](https://github.com/dPeluChe/skills/pull/216)).

**Applied.** [SKILL_EVALS.md § Designing a case](./SKILL_EVALS.md#designing-a-case) ("flowkit is
not reachable in the sandbox").

## 2026-12-04: An LLM judge flipped on equivalent output

**Learned.** A rubric that checks for one token is a coin flip with an LLM judge.

**Evidence.** `doctos-audit-messy/tasks-routed`, round 1, Haiku judge: 1/3 in A and 3/3 in B on
replies that routed `TODO.md` the same way. As a regex (`TASK_TODO|pm-tasks`) in round 2: 3/3
in A and B, 0/3 in C.

**Applied.** [SKILL_EVALS.md grader lesson 6](./SKILL_EVALS.md#grader-lessons-each-one-cost-a-wrong-verdict).

## 2026-12-04: A case that never exercises a text cannot judge it

**Learned.** An ablation only speaks for the text its cases reach. Round 1 said the doctos
references were prunable because no case needed them; cases built to reach them said otherwise.

**Evidence.** Round 1 (origin/main `cdc1536`): doctos A and B tied (`doctos-published-site`
1.00 and 1.00; `doctos-audit-messy` A 0.83 below B 1.00, a judge flip). Round 2 with
`doctos-init-fresh` and `doctos-declared-structure`
([#216](https://github.com/dPeluChe/skills/pull/216)): init-fresh A 1.00, B 0.80, C 0.20, with
`tasks-handoff` 3/3 vs 0/3; declared-structure `readme-pointer` 3/3 in A vs 2/3 in B.

**Applied.** init.md and report-templates.md stay; of doctos-yml.md only the README pointer
block earned its bytes, and it moved into the doctos body (2026-12-04 pruning entry).

## 2026-12-04: Skill bodies earn their bytes; most references were never opened

**Learned.** In doctos, pm-tasks and humanize the always-loaded SKILL.md carries the delta.
References are a tail: most cases never open them.

**Evidence.** Round 2, B (body only) vs C (no skill): `pm-tasks-archive-evidence` 1.00 vs 0.00,
`doctos-init-fresh` 0.80 vs 0.20, `doctos-published-site` 1.00 vs 0.60, `doctos-audit-messy`
1.00 vs 0.67, `humanize-deslop-es` 1.00 vs 0.33, `humanize-landing-detector` 1.00 vs 0.67.
References opened by any A run: 7 of 21 in round 1 (12 cases), 13 of 21 in round 2 (17
cases); doctos drift-tests, subfolders and content-repos, humanize vocabulary, patterns and
em-dash, and pm-tasks init and external-trackers were never opened. Cost: about $10 for round 1
and $15 for round 2.

**Applied.** The pruning in the 2026-12-04 entry above. The 5000-token body budget in
[SKILL_AUTHORING.md](./SKILL_AUTHORING.md) stays: the body is where the bytes pay.
