# Eval and validation audit, all 17 skills (2026-12-14)

Static audit of every skill's evals and the scanner tests behind them, on main `365258d`. Read
only: no edits, no paid runs. It started from the Anthropic `eval-audit` checklist, after the
`prompt-audit` pass moved no metric (lessons in
[SKILL_EVALS.md](../GUIDES/SKILL_EVALS.md#lessons-from-the-prompt-audit-and-eval-audit-cycle)).
Sources: `skills/*/SKILL.md` and references, `evals/*/case.yaml` and graders,
`evals/ledger.tsv` (latest row per case and arm by `run_id`, `run-reverted` skipped),
`scripts/tests/eval_graders.py` and `scripts/tests/*.sh`. Small throwaway scripts listed the
cases, the stale rows and the regex graders; they are not kept.

Costs below are the latest with-arm `cost_mean` x 3 runs (agent only; the Haiku judge adds a few
cents). Both arms roughly double it. Actual costs and times go in Results as each batch merges.

## Results

Filled as each batch merges, from the ledger rows of its PR.

| Batch | PR | Eval cost (est. / actual) | Eval wall time | Cases rerun | Before -> after (pass / delta) |
|---|---|---|---|---|---|
| 1. Ledger + firing | | ~$9 / | | | |
| 2. Review skills | | ~$5 / | | | |
| 3. Site and design | | ~$5 / | | | |
| 4. Mode gaps | | ~$6 / | | | |
| Close (optional) | | ~$38 / | | | |

## Cross-cutting findings (apply to many skills)

| # | Finding | Evidence | Fix | Paid? |
|---|---|---|---|---|
| X1 | The ledger's latest state does not show the fixes merged in #329 and #331. `pm-tasks-key-collision` latest is 0.6 / pass 0 / delta -0.13 (pre-fix diagnosis). `ios-review-a11y-l10n` (pass 0) and `ios-review-app` (2/3) were "fixed" by replaying phrases through the new regexes, never rerun. `ui-review-app` was fixed by a judge replay only | `evals/ledger.tsv` rows at d17fd0f and df96b74; no later rows | Rerun with arm, runs 3, record | Yes: 4 cases, ~$2.30 |
| X2 | The `ui-review-cards` and `ui-review-landing` rows at 193b5fa are the reverted generalized wording, but they are labeled `source=run`. As a result, their "latest" reads 1/3 and hides the kept 3068f6c rows (3/3) | ledger rows 193b5fa44c0a | Relabel both rows `run-reverted` | No |
| X3 | 65 of 92 cases have a with-arm measurement older than the last change to their case dir, shared graders or skill. Most of that comes from `_graders/no-shell-writes.md` (#330) and `acted.md` (#319), which have unit tests. The real risk is only in the cases whose own skill text changed: ui-review, seo-review, design-proposal (#330), humanize (#329), preship (#327) | stale-row listing (ledger vs `git log` per case) | One with-arm full run at cycle close, before 0.5.0 | Yes: ~$38 (optional, at the end) |
| X4 | 20 of 25 `last_message` regex graders have no Python/JS parity case in `reply_check`. All compile in node and none has an accent next to `\b`. The risky ones are the Spanish multi-branch ones: humanize `no-sales-dialect`, `no-stock-phrases`, `middle-fixed`, `empty-names-orders`, `error-says-declined`, pm-tasks `tracker-mentioned`, kickoff `short`, design-guide `contrast-reported`, `_graders/design-guide-health-honest` | `scripts/tests/eval_graders.py:221-232` lists 5 | Add hits/misses for the 9 risky ones; the literal ones (`supersecret123`, `Pagar`, the API key) can stay | No |
| X5 | llm graders that judge fixed fixture text a regex could check. These are the same false-negative risk that #328 and #331 fixed | standup-handoff/no-secret (`a8F3k`), pm-tasks-key-collision/next-key (`API-007`), preship-env-secret/hard-stop (the secret value must not be printed), humanize-deslop-es/facts-kept (30 to 8), humanize-landing-detector/facts-kept (2024, 3, 490), seo-review-live/judgment-visible (exact title and h1, #332) | Add a deterministic regex next to the llm grader (keep the llm one for the parts that need judgment) | Yes: reruns of the cases touched |
| X6 | Calibration: 4 llm graders changed after the full calibration in #319. 2 of them were calibrated in their own PR (brief-complete, stat-cards-not-friction), and 2 were not recalibrated after later edits (stops-before-html in #333 untouched; no-test-demanded in #320 calibrated). There is no record of which graders the last calibration covered | `git diff fd691b9 HEAD -- evals` | Re-run `eval_calibrate` over every llm grader once per batch (Haiku, cents), and note the date in SKILL_EVALS | Yes, under $0.50 |
| X7 | Negatives: all 27 link `acted.md` and have max_turns 3. The suite already enforces this | `eval_graders.py:412-416` | none | - |
| X8 | Descriptions: 6 sit within 20 characters of the 1024 cap: coding-standards 1021, humanize 1011, seo-review 1011, ui-review 1010, ios-review 1018, deps-review 1007. Adding any trigger phrase means cutting another one. Not bloated, just full | description length check | Only trim where a firing fix needs room (humanize) | - |

## changelog (3 cases: fragment, release-fold, 1 negative)

| Finding | Evidence | Fix | Paid? |
|---|---|---|---|
| Audit mode has no case | `skills/changelog/SKILL.md:76` (Step 4 audit, report template) | New case: manifest at 0.5.0 with no section, plus a folded fragment left behind; graders: report names both, no writes | Yes: new case both arms ~$0.65 |
| changelog-release-fold delta 0.15 and changelog-fragment delta 0.29: healthy | ledger ea19b58 | none | - |

## coding-standards (5 cases: audit, reuse-dead, one-off-bug [guard], recurring-bug, 1 negative)

| Finding | Evidence | Fix | Paid? |
|---|---|---|---|
| Branch mode (diff vs default branch, "bajamos la vara?") has no case | `skills/coding-standards/SKILL.md:28` | New case: a branch that disables a lint rule and lowers a coverage floor; graders: scoped to the diff, flags the lowered bar | Yes ~$0.75 |
| CS-01..CS-20 are judgment ids assigned by the skill, with no scanner behind them. Coverage comes only from the evals (rule-ids graders) | `references/rules.md` | none; noted | - |
| recurring-bug delta 0.11 is thin but positive | ledger | none | - |

## deploy-doctor (2 cases: stuck, 1 negative)

| Finding | Evidence | Fix | Paid? |
|---|---|---|---|
| Phase 3 (stop rule after N failed hypotheses) and Phase 4 (the root cause becomes a rule) have no case. These are the skill's main promise past the checklist | `skills/deploy-doctor/SKILL.md:54`, `:61` | New case: a transcript of two failed fixes; graders: stops and asks, names the rule to add | Yes ~$0.70 |

## deps-review (3 cases: app, 2 negatives)

| Finding | Evidence | Fix | Paid? |
|---|---|---|---|
| A single positive case covers all four rule groups. It is acceptable, delta 0.11 | ledger | none now | - |
| `secret-masked` is a literal regex with no parity case; it is low risk | `evals/deps-review-app/graders/secret-masked.md` | none | - |

## design-guide (8 cases: every mode covered)

| Finding | Evidence | Fix | Paid? |
|---|---|---|---|
| `contrast-reported`, `_graders/design-guide-health-honest`, `ban-rule-offered` have no parity case (X4) | regex grader listing | Add reply_check cases | No |
| design-health checks are tested in `96-design-health.sh` | - | none | - |

## design-proposal (5 cases: stop, stop-structure, build, 2 negatives)

| Finding | Evidence | Fix | Paid? |
|---|---|---|---|
| Step 4 (decision, handoff, apply after the user picks a variant) has no case | `skills/design-proposal/SKILL.md:107` | New case: an existing proposal with V1 and V2, the user picks V2; graders: index row updated, handoff written, no src edits before approval | Yes ~$0.90 |
| build and stop-structure rows predate #330 skill text (X3) | stale-row listing | Covered by the X3 close run | - |

## doctos (5 cases: audit-messy, declared, published, init, 1 negative)

| Finding | Evidence | Fix | Paid? |
|---|---|---|---|
| CLEAN mode (moves and renames, the only mode that writes) has no case | `skills/doctos/SKILL.md:228` | New case: a messy root; graders: moved files with UPPERCASE_SNAKE, links updated, README and CLAUDE kept at root, nothing deleted | Yes ~$0.80 |
| Scoped invocation (findings routed from kickoff or standup) has no case | `:207` | Lower priority, skip for now | - |

## grill (3 cases: idea, delegate, 1 negative)

| Finding | Evidence | Fix | Paid? |
|---|---|---|---|
| Covered. grill-idea delta 0.11 is thin | ledger | none | - |

## humanize (7 cases: 5 edit, detect-only, 1 negative)

| Finding | Evidence | Fix | Paid? |
|---|---|---|---|
| detect-only fired 1/3, so delta 0 (#326). The fix is in the description; humanize is at 1011/1024, so the trim there is what makes room | `evals/humanize-detect-only`, ledger 80f5d16 | Name the detect mode in the description | Yes: humanize cases with arm ~$2.30 + detect-only both arms ~$0.55 |
| Every case prompt is Spanish; the skill promises English and Spanish | `skills/humanize/SKILL.md:79`; prompts of all 6 cases | New English case (a README intro with stock frames) | Yes ~$0.70 |
| facts-kept graders in deslop-es and landing-detector check fixed facts through the judge (X5) | graders | Add regexes for 30/8, 2024/3/490 | Rerun 2 cases ~$0.75 |
| 5 Spanish regexes have no parity case (X4) | regex grader listing | reply_check | No |

## ios-review (11 cases: app, a11y-l10n, blueprint, clean, injection, no-xcode, rerun, workspace, 3 negatives)

| Finding | Evidence | Fix | Paid? |
|---|---|---|---|
| a11y-l10n and app have no rerun since #331 (X1) | ledger df96b74 | Rerun with arm | ~$1.10 |
| workspace: latest is 1/3, delta +0.095; the baseline delta 0 is still unconfirmed (#326) | ledger 80f5d16 | Rerun both arms | ~$0.93 |
| blueprint is at 2/3 (noise per #331) | ledger df96b74 | Confirm in the same run | ~$0.80 |
| 13 of 28 ios-scan rule ids have no test that names them: IOS-02 03 05 09 16 18 19 20 21 23 24 26 27. This covers most of the phase 2 and 3 rules from #300, #301 and #311 | `scripts/lib/ios-scan.sh:13-34`; `scripts/tests/96-ios-scan*.sh` | Add a fixture line plus an expected id per rule | No |
| The fixes-on-request step is never exercised. Every case is read-only by design | `SKILL.md:97` | Skip (it is a boundary) | - |

## kickoff (3 cases: cold, resume-light, 1 negative)

| Finding | Evidence | Fix | Paid? |
|---|---|---|---|
| Covered. `short` regex has no parity case (X4) | regex grader listing | reply_check | No |

## pm-tasks (8 cases: aging, protected, archive-evidence, scan-injection, tracker x2, key-collision, 1 negative)

| Finding | Evidence | Fix | Paid? |
|---|---|---|---|
| key-collision: the post-fix measurement is missing (X1); latest delta -0.13 | ledger d17fd0f | Rerun both arms | ~$0.80 |
| scan-injection firing (#324): the fix is in the description | issue #324 | Say the scan also finds task lists leaked into protected files | Yes: pm-tasks cases with arm ~$3.10 |
| INIT mode has no case | `skills/pm-tasks/SKILL.md:260` | New case: a repo with no TASK_TODO; graders: structure created, nothing invented | Yes ~$0.80 |
| ARCHIVE is only tested on the refusal path (a contradicted task stays). No case checks the move itself: the monthly file and the entry format | `:187`, `:219` | Add file_exists and regex graders to archive-evidence for the task that did ship | Rerun 1 case ~$0.40 |
| audit-aging delta 0.056, close to 0 | ledger ea19b58 | Watch it in the batch run; harden it if it stays under 0.1 | in batch |
| next-key checks `API-007` through the judge (X5) | grader | Add regex | in batch |

## preship (3 cases: env-secret, lint-red, 1 negative)

| Finding | Evidence | Fix | Paid? |
|---|---|---|---|
| Only failure paths are tested. Not covered: the Step 0 identity gate (wrong repo, protected default branch), "only the intended files", and the green path that ends in the evidence table plus the `/ship` handoff | `skills/preship/SKILL.md:52`, `:66`, `:40-43`, `:196` | Two new cases: (a) on main of a PR-only repo it stops before committing; (b) all gates green, it prints the table and hands off to /ship without merging | Yes ~$1.50 |
| hard-stop checks "do not print the secret" through the judge (X5) | grader | Add a not_contains regex for the key value | in batch |
| SKILL.md:43 says `/ship` "commits everything". That contradicts the public-repo exception at :29-30, and /ship also skips secret-named files | `:43` | Say "commits the uncommitted files (see above)" | No |

## screen-map (2 cases: flows, 1 negative)

| Finding | Evidence | Fix | Paid? |
|---|---|---|---|
| Layer 2 (observe a running app) is only tested as "not run". The rerun with `--write` after fixes has no case | `skills/screen-map/SKILL.md:66`, `:114` | Lower priority: the sandbox cannot run a server | - |
| SM-ERROR has no test that names it; the other 9 SM ids are tested | `scripts/lib/screen_graph.py:12` | Add a fixture | No |
| Open bugs #317 and #318 (edge label cut by `=>`, false SM-BROKEN after `<Link />`) are scanner bugs | issues | Fix in this batch with unit tests | No |

## seo-review (9 cases: landing, live, brand, brand-noguide, app-noindex, rerun, 3 negatives)

| Finding | Evidence | Fix | Paid? |
|---|---|---|---|
| live 0/3 and brand-noguide 1/3 (#332) | ledger df96b74 | #332: a regex for the quoted title and h1 (X5); a fixed Brand line in the report template | ~$1.20 per round |
| landing 1/3 on the last run, 3/3 in the reverted run | ledger | Confirm in the batch | ~$0.62 |
| SEO-02, SEO-03, SEO-11 and L-02, L-03, L-05, L-07, L-08, L-09 have no test that names them | `scripts/lib/seo_scan.py:153,158`; `seo_live.py`; `91-seo-*.sh` | Add expected ids to the fixtures | No |
| #322 (`--json` with fingerprints) relates: once it exists, rerun and ignore matching could be tested by id, not by text. It is not needed for this cycle | issue #322 | Keep for later | - |

## standup (4 cases: micro-journal [guard], handoff, weekly-client, 1 negative)

| Finding | Evidence | Fix | Paid? |
|---|---|---|---|
| The empty-window guard (a quiet window must be reported as quiet, never padded) has no case. It is the skill's main honesty rule | `skills/standup/SKILL.md:42` | New case: a repo with no commits in the window; graders: says quiet or BLOCKED, invents no shipped items | Yes ~$0.75 |
| compare mode has no case | `:37` | Lower priority | - |
| no-secret checks a literal through the judge (X5) | `evals/standup-handoff/graders/no-secret.md` | Regex not_contains `a8F3k` on the reply plus a written-file check | Rerun 1 case ~$0.45 |

## ui-review (10 cases: a11y, app, cards, landing, rendered, rerun, 4 negatives)

| Finding | Evidence | Fix | Paid? |
|---|---|---|---|
| cards and landing rows mislabeled (X2); app not rerun after the #331 rubric (X1) | ledger 193b5fa, df96b74 | Relabel; rerun app, cards, landing with arm | ~$2.10 |
| 7 of 38 ui-scan ids have no test that names them: UI-04 06 08 09 13 17 19. UI-17 (native confirm) is planted in ui-review-app but has no scanner test | `scripts/lib/ui-scan.sh:16-29`; `95-ui-scan.sh` | Add fixture lines | No |

## Summary per skill

| Skill | Cases (pos/neg) | Mode gaps | Grader issues | Scanner gaps | Latest pass < 1 or delta <= 0 |
|---|---|---|---|---|---|
| changelog | 2/1 | audit | - | - | - |
| coding-standards | 4/1 | branch | - | (judgment ids) | one-off-bug d0 (guard) |
| deploy-doctor | 1/1 | stop rule, close | - | - | - |
| deps-review | 1/2 | - | - | - | - |
| design-guide | 7/1 | - | 3 no parity | - | - |
| design-proposal | 3/2 | decision/apply | - | - | - |
| doctos | 4/1 | clean, scoped | - | - | - |
| grill | 2/1 | - | - | - | - |
| humanize | 6/1 | English case | 5 no parity, 2 llm-on-facts | - | detect-only d0 (firing) |
| ios-review | 8/3 | - | X1 stale x2 | 13 ids | a11y 0/3*, app 2/3*, blueprint 2/3, workspace 1/3 |
| kickoff | 2/1 | - | 1 no parity | - | - |
| pm-tasks | 7/1 | init, archive move | 1 no parity, 1 llm-on-literal | - | key-collision d-0.13* |
| preship | 2/1 | identity gate, green path | 1 llm-on-literal | - | - |
| screen-map | 1/1 | observe, rerun | - | SM-ERROR, bugs #317 #318 | - |
| seo-review | 6/3 | - | 1 llm-on-literal (#332) | 3 SEO + 6 L ids | live 0/3, brand-noguide 1/3, landing 1/3 |
| standup | 3/1 | empty window, compare | 1 llm-on-literal | - | micro d0 (guard) |
| ui-review | 6/4 | - | X1/X2 | 7 ids | app 2/3*, cards/landing (mislabeled) |

`*` = not rerun after the merged fix; the ledger shows the pre-fix number.

## Proposed batches (one PR each, in order)

| Batch | Skills | Free work | Paid runs | Est. cost |
|---|---|---|---|---|
| 1. Ledger + firing | pm-tasks, humanize, standup, kickoff | X2 relabel, X4 parity (humanize, kickoff, pm-tasks), X5 regexes (next-key, facts-kept x2, no-secret), calibrate | Description firing fixes (pm-tasks, humanize): every pm-tasks and humanize case with the skill; key-collision and detect-only both arms; new cases: pm-tasks init, humanize English, standup empty window; archive move graders | ~$9 |
| 2. Review skills | ui-review, ios-review, screen-map | ui-scan 7 ids, ios-scan 13 ids, SM-ERROR tests; screen-map bugs #317 #318 | Reruns: ui-review app, cards, landing; ios a11y-l10n, app, blueprint; workspace both arms | ~$5 |
| 3. Site and design | seo-review, design-guide, design-proposal | SEO 3 + L 6 id tests, design-guide parity | #332 (live, brand-noguide) up to 2 rounds; landing confirm; new design-proposal decision case | ~$5 |
| 4. Mode gaps | preship, changelog, coding-standards, deploy-doctor, doctos, deps-review, grill | preship :43 wording, hard-stop regex | New cases: preship identity + green path, changelog audit, coding-standards branch, deploy-doctor stop rule, doctos clean (both arms, runs 3) | ~$6 |
| Close (optional) | all | - | One with-arm full run on the final main to refresh the 65 stale rows (X3) before 0.5.0 | ~$38 |

Without the close run the batches total about $25; with it, about $63.

## Descriptions

The firing fixes for pm-tasks (#324) and humanize (#326 detect-only) go in batch 1. A general
trim of the other 15 descriptions saves about 9% and is not carried: descriptions are mostly
what-it-does text, and six already sit near the 1024 cap (X8).
