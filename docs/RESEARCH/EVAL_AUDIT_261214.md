# Eval and validation audit, all 17 skills (2026-12-14)

A read-only audit of every skill's evals and scanner tests on main `365258d`, using the
Anthropic `eval-audit` checklist. Lessons:
[SKILL_EVALS.md](../GUIDES/SKILL_EVALS.md#lessons-from-the-prompt-audit-and-eval-audit-cycle).
Costs are the latest with-arm `cost_mean` x 3 runs from `evals/ledger.tsv`; both arms roughly
double them.

## Cross-cutting findings

| # | Finding | Evidence | Fix |
|---|---|---|---|
| X1 | The ledger's latest state misses merged fixes. `pm-tasks-key-collision` still reads delta -0.13 (pre-fix). `ios-review-a11y-l10n` and `ios-review-app` were fixed by replaying phrases through new regexes, `ui-review-app` by a judge replay, and none was rerun | `evals/ledger.tsv` rows at d17fd0f and df96b74, none later | Rerun with the skill, runs 3: 4 cases ~$2.30 |
| X2 | The `ui-review-cards` and `ui-review-landing` rows at 193b5fa are the reverted generalized wording but are labeled `source=run`, so their latest reads 1/3 and hides the kept 3/3 rows | `evals/ledger.tsv` rows at 193b5fa44c0a | Relabel both `run-reverted`, free |
| X3 | 65 of 92 cases were measured before the last change to their case, shared graders or skill. Most of it is `_graders/no-shell-writes.md` (#330) and `acted.md` (#319), which have unit tests. Real risk only where the skill text changed: ui-review, seo-review, design-proposal (#330), humanize (#329), preship (#327) | ledger `sha` vs `git log` per case dir | One with-skill full run at cycle close, before 0.5.0: ~$38, optional |
| X4 | 20 of 25 `last_message` regex graders have no Python/JS case in `reply_check`. All compile in node; none has an accent next to `\b`. Risky (Spanish, several branches): humanize `no-sales-dialect`, `no-stock-phrases`, `middle-fixed`, `empty-names-orders`, `error-says-declined`; pm-tasks `tracker-mentioned`; kickoff `short`; design-guide `contrast-reported`, `_graders/design-guide-health-honest`. `ban-rule-offered` is ASCII-only and low risk | `scripts/tests/eval_graders.py:208-232` covers 5 | Add hits and misses for the 9 risky ones, free |
| X5 | `llm` graders that judge fixed fixture text a regex can check, the false negative #328 and #331 fixed: standup-handoff `no-secret`, pm-tasks-key-collision `next-key`, preship-env-secret `hard-stop`, humanize-deslop-es and humanize-landing-detector `facts-kept`, seo-review-live `judgment-visible` (#332) | the graders named | Add a regex next to the `llm` grader; rerun the touched cases |
| X6 | The 4 `llm` graders changed after the full calibration in #319 were each calibrated in their own PR: no-test-demanded and stops-before-html (#320), brief-complete (#328), stat-cards-not-friction (#331). The gap is that nothing records which graders a calibration covered, or when | `git log fd691b9..365258d -- 'evals/*/graders/*.md'` | Run `eval_calibrate` over every `llm` grader once per batch and note the date and graders in SKILL_EVALS, under $0.50 |
| X7 | Negatives: all 27 link `acted.md` with `max_turns: 3`, enforced by the suite | `scripts/tests/eval_graders.py` | none |
| X8 | Six descriptions sit within 20 characters of the 1024 cap: coding-standards 1021, ios-review 1018, humanize 1011, seo-review 1011, ui-review 1010, deps-review 1007. Full, not bloated | `skills/*/SKILL.md` frontmatter | A general trim saves ~9% and is not carried: only firing fixes (pm-tasks #324, humanize #326), with room made where needed |

X4 applies to humanize, pm-tasks, kickoff and design-guide; X5 to standup, pm-tasks, preship,
humanize and seo-review. The sections below list only what is specific to each skill.

No findings: grill (idea, delegate) and deps-review (one positive case covers the four rule
groups, delta 0.11).

## changelog

| Finding | Evidence | Fix |
|---|---|---|
| Audit mode has no case | `skills/changelog/SKILL.md:76` | New case (manifest at 0.5.0 with no section, a folded fragment left behind; report names both, no writes), both arms ~$0.65 |

## coding-standards

| Finding | Evidence | Fix |
|---|---|---|
| Branch mode ("bajamos la vara?") has no case | `skills/coding-standards/SKILL.md:28` | New case (a branch disables a lint rule and lowers a coverage floor; scoped to the diff, flags the lowered bar) ~$0.75 |
| CS-01..CS-20 are judgment ids with no scanner; only the evals cover them | `skills/coding-standards/references/rules.md` | none, noted |

## deploy-doctor

| Finding | Evidence | Fix |
|---|---|---|
| Phase 3 (stop after failed hypotheses) and Phase 4 (root cause becomes a rule) have no case | `skills/deploy-doctor/SKILL.md:54`, `:61` | New case (a transcript of two failed fixes; stops and asks, names the rule) ~$0.70 |

## design-guide

All modes covered; design-health is tested in `scripts/tests/96-design-health.sh`. Only X4.

## design-proposal

| Finding | Evidence | Fix |
|---|---|---|
| Step 4 (decision, handoff, apply after the user picks) has no case | `skills/design-proposal/SKILL.md:107` | New case (V1 and V2 exist, the user picks V2; index row updated, handoff written, no src edits before approval) ~$0.90 |

## doctos

| Finding | Evidence | Fix |
|---|---|---|
| CLEAN mode, the only one that writes, has no case | `skills/doctos/SKILL.md:228` | New case (a messy root; UPPERCASE_SNAKE moves, links updated, README and CLAUDE kept, nothing deleted) ~$0.80 |
| Scoped invocation (findings routed from kickoff or standup) has no case | `skills/doctos/SKILL.md:207` | Lower priority, skip |

## humanize

| Finding | Evidence | Fix |
|---|---|---|
| detect-only fired 1/3, so delta 0 (#326). The description is at 1011/1024 | `evals/humanize-detect-only/` | Name the detect mode in the description; humanize cases with the skill ~$2.30, detect-only both arms ~$0.55 |
| Every case prompt is Spanish; the skill promises English too | `skills/humanize/SKILL.md:79`, `evals/humanize-*/prompt.md` | New English case (a README intro with stock frames) ~$0.70 |

## ios-review

| Finding | Evidence | Fix |
|---|---|---|
| workspace latest is 1/3, delta +0.095; the baseline delta 0 is unconfirmed (#326). blueprint is 2/3 (noise per #331) | `evals/ledger.tsv` rows at 80f5d16 and df96b74 | Rerun workspace both arms ~$0.93 and blueprint ~$0.80; a11y-l10n and app under X1 |
| 13 of 28 ios-scan ids have no test that names them: IOS-02 03 05 09 16 18 19 20 21 23 24 26 27, mostly the phase 2 and 3 rules (#300, #301, #311) | rule ids in `scripts/lib/ios-scan.sh`; `scripts/tests/96-ios-scan*.sh` | A fixture line and an expected id per rule, free |

## pm-tasks

| Finding | Evidence | Fix |
|---|---|---|
| scan-injection does not always fire (#324) | issue #324 | Say the scan also finds task lists leaked into protected files; pm-tasks cases with the skill ~$3.10 |
| INIT mode has no case | `skills/pm-tasks/SKILL.md:260` | New case (no TASK_TODO; structure created, nothing invented) ~$0.80 |
| ARCHIVE is only tested on the refusal path; nothing checks the move itself | `skills/pm-tasks/SKILL.md:187`, `:219` | `file_exists` and regex graders on archive-evidence for the task that shipped, rerun ~$0.40 |
| audit-aging delta 0.056 | `evals/ledger.tsv` row at ea19b58 | Watch it in the batch; harden it if it stays under 0.1 |

## preship

| Finding | Evidence | Fix |
|---|---|---|
| Only failure paths are tested: not the identity gate (wrong repo, protected default branch), "only the intended files", or the green path with the evidence table and the `/ship` handoff | `skills/preship/SKILL.md:52`, `:66`, `:40-43`, `:196` | Two new cases (on main of a PR-only repo it stops before committing; all gates green, it prints the table and hands off without merging) ~$1.50 |
| Line 43 says `/ship` "commits everything", contradicting the public-repo exception at :29-30 | `skills/preship/SKILL.md:43` | Reword, free |

## screen-map

| Finding | Evidence | Fix |
|---|---|---|
| Layer 2 (observe a running app) and the `--write` rerun have no case | `skills/screen-map/SKILL.md:66`, `:114` | Lower priority: the sandbox cannot run a server |
| SM-ERROR has no test that names it | `scripts/lib/screen_graph.py:12` | Add a fixture, free |
| Open bugs #317 and #318 | issues | Fix with unit tests, free |

## seo-review

| Finding | Evidence | Fix |
|---|---|---|
| live 0/3, brand-noguide 1/3 (#332); landing 1/3 on the last run | `evals/ledger.tsv` row at df96b74 | #332: regex for the quoted title and h1, a fixed Brand line in the template, ~$1.20 per round; confirm landing ~$0.62 |
| SEO-02, SEO-03, SEO-11 and L-02, L-03, L-05, L-07, L-08, L-09 have no test that names them | `scripts/lib/seo_scan.py:153`, `:158`; `scripts/lib/seo_live.py`; `scripts/tests/91-seo-*.sh` | Expected ids in the fixtures, free |
| #322 (`--json` with fingerprints) would let rerun and ignore be tested by id | issue #322 | Later, not this cycle |

## standup

| Finding | Evidence | Fix |
|---|---|---|
| The empty-window guard, the main honesty rule, has no case | `skills/standup/SKILL.md:42` | New case (no commits in the window; says quiet or BLOCKED, invents nothing) ~$0.75 |
| compare mode has no case | `skills/standup/SKILL.md:37` | Lower priority |

## ui-review

| Finding | Evidence | Fix |
|---|---|---|
| cards and landing rows mislabeled (X2); app not rerun after #331 (X1) | `evals/ledger.tsv` rows at 193b5fa and df96b74 | Relabel; rerun app, cards, landing with the skill ~$2.10 |
| 7 of 38 ui-scan ids have no test that names them: UI-04 06 08 09 13 17 19. UI-17 (native confirm) is planted in ui-review-app but untested in the scanner | `scripts/lib/ui-scan.sh:16-29`; `scripts/tests/95-ui-scan.sh` | Fixture lines, free |

## Batches (one PR each, in order)

| Batch | Skills | Free work | Paid runs | Est. cost |
|---|---|---|---|---|
| 1. Ledger + firing | pm-tasks, humanize, standup, kickoff | X2 relabel, X4 parity, X5 regexes, calibrate | Firing fixes (pm-tasks, humanize cases with the skill; key-collision and detect-only both arms); new cases: pm-tasks init, humanize English, standup empty window; archive move graders | ~$9 |
| 2. Review skills | ui-review, ios-review, screen-map | ui-scan 7 ids, ios-scan 13 ids, SM-ERROR; #317, #318 | Reruns: ui-review app, cards, landing; ios a11y-l10n, app, blueprint; workspace both arms | ~$5 |
| 3. Site and design | seo-review, design-guide, design-proposal | SEO 3 + L 6 id tests, design-guide parity | #332 up to 2 rounds; landing confirm; design-proposal decision case | ~$5 |
| 4. Mode gaps | preship, changelog, coding-standards, deploy-doctor, doctos | preship line 43, hard-stop regex | New cases: preship identity and green path, changelog audit, coding-standards branch, deploy-doctor stop rule, doctos clean (both arms) | ~$6 |
| Close (optional) | all | - | One with-skill full run on the final main (X3), before 0.5.0 | ~$38 |

## Results

Actual numbers from each batch's ledger rows, next to the estimates above.

| Batch | PR | Actual eval cost | Eval wall time | Cases rerun | Before -> after (pass / delta) |
|---|---|---|---|---|---|
| 1. Ledger + firing | #336 | $14.12 (est. ~$9, +$3.40 approved): runs $10.18, calibration $0.17, judge replay $0.02, description rechecks $3.74 | 14 min of runs, 2 min of calibration, 5 min of rechecks | 20 (11 both arms, 9 with the skill), plus 2 reruns, 6 rechecks and 2 at 6 runs | firing: detect-only 1/3 -> 3/3; scan-injection 1/3 with a minimal scan clause, 2/3 with a short one, 6/6 with the long scan sentence (kept); audit-protected 6/6; key-collision 0/3 -> 3/3 (delta -0.13 -> 0, guard); new: init +1.0, archive-move +0.67, empty-window +0.5, readme-en 2/3 (one real invention, again 2/3 on recheck) |
| 2. Review skills | #338 | $4.69 (est. ~$5) | 10 min of runs | 7 (workspace both arms, 6 with the skill) | workspace with 1/3 -> 2/3, delta +0.10 again (positive twice: closes #326; its one fail is no-shell-writes on a write through a $TMPDIR variable, left strict); a11y-l10n 0/3 -> 2/3 (judge false fail on ci-cannot-fail, now a regex); app 2/3 -> 2/3 (real: report written with a heredoc, skill text unchanged); blueprint 2/3 -> 3/3; ui-review app 2/3 -> 3/3, landing 3/3, cards 3/3 -> 2/3 (real: one report gave no fix); scanner ids pinned with no scanner bug; screen-map observe and rerun deferred (no server in the sandbox) |
| 3. Site and design | #339 | $6.01 (est. ~$7): round 1 $3.96, round 2 $2.05 | about 10 min of runs | 7 with the skill (design-proposal-decide both arms), then 3 reruns | design-proposal-decide new: 3/3, delta +0.56 after a fixture fix (two commits) and a "me quedo con la V2" trigger (fired 1/3 before); seo brand-noguide 0/3 -> 2/3 (Brand line in every reply; one real inferred palette); seo live 0/3 -> 1/3 on replay (city regex false fails fixed; 3 of 6 replies still paraphrase the title: #332 stays open; the eval sandbox has no flowkit, so the new seo-scan page lines never reach it); landing 2/3 (one no-oversell); humanize readme-en 2/3 -> 3/3 (no invented facts in variants); ios-review app 2/3 -> 3/3 (Write tool, not a heredoc); ui-review cards 1/3 with a concrete-fix rule, reverted (one fail a judge false negative) |
| 4. Mode gaps | #340 | $4.76 (est. ~$6): with-only pass $1.15 (an ablation slip, and a file_exists grader that cannot see files the run did not write), both arms $2.88, with-only reruns $0.72, calibration $0.01 | about 4 min of runs | 5 new both arms, then 2 with the skill (coding-standards-branch, preship-env-secret) | preship-green-handoff new: 3/3 vs 0/3, delta +0.47 (one fail was the tests regex reading "4 pasan", widened and replayed); preship-protected-main new: 3/3 vs 0/3, delta +0.67 (without the skill it branches and commits unasked); doctos-clean-plan new: 3/3 vs 0/3, delta +0.57 (without it moves files with no plan); changelog-audit new: 3/3 vs 3/3, delta 0, guard; coding-standards-branch new: 1/3 vs 3/3, delta -0.10 (branch mode reviewed the whole repo), scope sentence added, 1/3 -> 2/3 (the fail names the untouched file only as checked); preship-env-secret 3/3 with regexes beside hard-stop; preship line 43 reworded; deferred: deploy-doctor stop rule ~$0.70 (budget, and the prompt must say whose fixes count) |
| #341 branch scope | #343 | $1.85 (est. ~$2): both arms $0.61, two with-only reruns $0.76, regression check $0.48 | about 2.5 min of runs | coding-standards-branch both arms, then with the skill twice; coding-standards-reuse-dead with the skill | coding-standards-branch 0/3 vs 3/3 after the first wording (the reply named the untouched file to say it was skipped), then 3/3 and 3/3 with the diff list as the only scope; reuse-dead 2/3 (the known same-name normalize trap, audit mode, untouched by this change) |
| #332 title quote | #345 | $1.29 (est. ~$2.15): two with-only rounds, $0.60 and $0.69 | about 2.5 min of runs | seo-review-live with the skill, twice | no gain, skill text reverted: a "word for word, untranslated" quote rule gave 2/3, adding "a row about what the page does not say quotes the title or h1" gave 0/3. Every fail is a row about something missing (the city only in the JSON-LD), which has no page text to quote, so the model writes a prose row; four wording attempts have now failed, #332 stays open for a structural change. brand-noguide not rerun (no skill change kept) |
| #344 reuse by contract | #347 | $1.14 (budget ~$2 of the $5 approved for #344 and #332): reuse-dead both arms $0.75, branch with the skill $0.39 | about 2 min of runs | coding-standards-reuse-dead both arms; coding-standards-branch with the skill | reuse-dead with 2/3 -> 3/3, without 0/3 (rule-ids and traps-not-flagged), delta +0.29; the CS-04 check now reads both bodies and calls a duplicate only when they do the same job (near-copies included); one of three replies still puts the two `normalize` in a CS-04 row marked "not a duplicate" (the judge passes it, the skill says checked candidates go below the table); branch 3/3 |
| #332 Home line | #348 | $2.07 (budget ~$3 of the $5 approved): live round 1 $0.66, live round 2 $0.72, brand-noguide $0.69 | about 3.5 min of runs | seo-review-live with the skill, twice; seo-review-brand-noguide with the skill | live 0/3 -> 3/3. Round 1 added a fixed Home line (title and h1 copied verbatim): the saved report quoted both 3/3, but every reply was a translated prose summary, so 0/3. Round 2 made the reply the saved report pasted as written, then the answer: 3/3. The quotes-page-text grader was right (one quote anywhere, never per absence row) and is unchanged. brand-noguide 2/3 -> 3/3 |
| Close (optional) | | pending the owner's decision (est. ~$38) | | all cases with the skill on the final main | |

Cycle total: $29.58 for the four groups against ~$27 estimated plus $3.40 approved ($30.40). Follow-ups #341 and #332: $3.14 against ~$4 approved. Second follow-up round, #344 and #332: $5 approved by the user; #344 used $1.14, #332 $2.07: $3.21 of $5.

**Status at close (2026-12-15).** Every issue the audit opened or picked up is closed: #317,
#318, #322, #324, #325, #326, #332, #337, #341 and #344. Rows above that say an issue stays open
are history; this paragraph supersedes them. Total spend: $29.58 + $3.14 + $3.21 = $35.93.
Deferred, each a task in `docs/TASK_TODO.md`: the deploy-doctor stop-rule case (~$0.70),
screen-map observe and rerun (the eval sandbox cannot run a server), ui-review-cards at 2/3 (one
report gave no fix), and the CS-04 residual (one reply lists `normalize` in the table as "not a
duplicate" instead of below it).
