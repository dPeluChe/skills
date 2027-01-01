# Changelog

What changes for the people who install these skills, flowkit and the hooks. Newest first.
Releases are tagged `vX.Y.Z`; hook pins use their own `hooks-vX.Y.Z` tags
([docs/GUIDES/RELEASE.md](./docs/GUIDES/RELEASE.md)).

## [0.5.10] - 2027-01-01

No hooks change: the pin stays `hooks-v0.4.6`.

### Skills

- New skill, project-review: reviews a whole project, app, backend, SDK and infra together. Commits are pinned, docs are checked against the code, every finding is proved with file and line, and each one becomes an issue draft. Security findings stay out of public repos. (#413)
- project-review checks the toolchain before it blames the project, counts skipped tests, compares the contract between two repos, and has a recipe to review a linter, a gate or a scanner by planting known defects. (#440, #449)
- project-review has lists for published libraries, MCP servers, Convex backends, containers, and what sits between the code and the browser. (#440, #449)
- deps-review starts by naming the kind of repo, tells runtime advisories from build ones, and covers Go and Node without a scanner. (#435)
- coding-standards says what to do when a tool is missing. (#435)
- ui-review can work from the source alone, and seo-review covers apps with a few public pages. (#439)

### flowkit

- `flowkit deps-scan` finds downloads piped to a shell or never checked, a lockfile made optional, and test tools in `requirements.txt`. A checksum counts only when it can stop the build: one that is printed, that runs before the download or in another job, or whose failure is ignored does not. A repo with only a Dockerfile is read. (#449, #451)
- `flowkit deps-scan` reads `pnpm-lock.yaml`, knows that one `Cargo.lock` covers a whole Cargo workspace, and says "incomplete" when it could not read a lockfile. (#435)
- `flowkit lint-health` reads Biome, versions 1 and 2. (#435, #451)
- `flowkit loc-health` leaves out data files, fixtures, icons and generated code; `--warn 400` and `--comments` list what is close to the limit and the long comment blocks. (#435)
- `flowkit ui-scan` matches focus styles and scroll areas across the whole stylesheet, and a focus style that paints nothing no longer counts as one. Fixtures and generated files are left out, and `--no-git` scans a folder that is not a repo. (#439, #451)
- `flowkit ui-scan` has new signs: content shown only on hover, Next.js routes with no title, tabs and radios without arrow keys, drag with no other way, silenced accessibility rules, and color variables under WCAG contrast. (#439, #451)
- `flowkit screen-map --out <dir>` writes outside the repo. (#439)
- `flowkit docs-health` reports code in `docs/AGENTS.md` as a note, since it can be a page about agents. (#440)

## [0.5.9] - 2026-12-29

No hooks change: the pin stays `hooks-v0.4.6`.

### Skills

- preship, coding-standards, kickoff and doctos use [repokit](https://github.com/dPeluChe/repokit) when it is installed: the checks in `.repokit.yml`, `repokit gate` as evidence, `repokit janitor` for old branches, broken links and unused files. Without it they work as before. (#398, #399, #400)
- ios-review finds credentials written to `UserDefaults`, App Transport Security turned off for every domain and mocks that a Release build uses, and holds each extension to its own privacy manifest. It follows what a view runs on each render, so a read in a `.task` or a button action is no longer a finding. (#411)
- ios-review reads two new guides when the app needs them: credentials and requests that fail, and camera, audio and models. (#411)
- coding-standards looks for hidden uses (dynamic imports, scripts, CI, history) before it calls code dead, and reports a `catch` that returns an empty list or `false` as a swallowed error. (#410)
- preship asks a new agent to compare the code before and after a refactor that is not trivial, and lists every difference for you to decide. (#410)
- doctos reports two agent files that give opposite orders, and a `CLAUDE.md` or `AGENTS.md` over 200 lines with what to move. (#399, #410)

### flowkit

- `flowkit loc-health`, `flowkit lint-health --canary` and `flowkit ios-compare` exit 2 when they could not check something, and name it. They used to say ok. (#410, #411)
- `flowkit ios-compare` takes `docs/X.md` and `docs/GUIDES/X.md` as one document and knows four more conventions. (#411)
- `flowkit seo-live` no longer counts the `http` to `https` redirect before a change of host, and `flowkit seo-scan` accepts Tailwind's `absolute` on an image. (#410)
- `flowkit janitor` could list a deploy branch such as `prod` as safe to delete: use `repokit janitor`. (#400)

## [0.5.8] - 2026-12-21

No hooks change: the pin stays `hooks-v0.4.6`.

### flowkit

- `flowkit upgrade --repin --all --apply` keeps the old pin's scripts: `main` still uses them until the PR merges, and without them an offline commit, or several at once, ran no hooks and passed. (#395)
- A repo checked out on a work branch gets its own PR from the default branch, made in a temporary worktree; the branch and its uncommitted work are not touched. It used to commit there, even when that branch's PR was already merged. (#395)
- `flowkit hooks --team`: worktrees now get the personal `lefthook.yml` (they ran no hooks), and `--verify` names a worktree without it. (#395)
- `flowkit floor-guard` reads new files before `git add` and always covers the whole branch; it used to count new files and still say ok. (#395)
- `flowkit screen-map --observe`: a screen that redirected (a login, most often) counts as not visited; it could read as `clean`. (#396)
- `flowkit ui-scan <folder>` scans only that folder; it used to report the whole repo. (#396)

### Skills

- pm-tasks appends to the month's archive instead of rewriting it, and its scan leaves the journal, archived docs, `.github/` templates and errand checklists alone. (#396)
- preship waits for the PR's CI before an `auto` merge, reruns the gates when the quality pass changed code, and names what `flowkit gate` does not cover. `simplify: 0` means every PR. (#396)
- coding-standards branch mode includes uncommitted and new files. (#396)
- seo-review reads a build script before running it and asks if it deploys. (#396)
- The secret scans in deps-review and preship name the file and never print the secret; deploy-doctor lists env names, not values. (#396)
- doctos keeps translated READMEs, agent instruction files and folders other skills write where they are. (#396)
- humanize takes a deadline that only rushes the reader out of client emails and says so, so you can put a real cutoff back. (#396)
- kickoff's resume fetches first, so it shows what others merged; standup records a session with work but no commits. (#396)

## [0.5.7] - 2026-12-19

### Hooks (new pin `hooks-v0.4.6`)

A repo gets this after `flowkit upgrade --repin` (or `--repin --all`) moves it to `hooks-v0.4.6`. Move it: every earlier pin has holes the first items close.

- A force push over commits never fetched is scanned again; before, the invalid range passed with a secret in it. (#394)
- Lint and typecheck run for the branch being pushed. Pushing a branch that was not checked out could skip them; now they run, with a warning that they check the working tree. (#394)
- One Latin-1 byte in CLAUDE.md no longer hides the `## preship config` block, which let the push through unchecked. Two yaml fences in that section are both read. (#394)
- The lint coverage warning sees files with non-ASCII names, and a Latin-1 byte in the diff no longer silences it. (#394)
- A `.env` inside a folder with accents or other non-ASCII characters is blocked. (#394)
- The commit-msg cleanup only removes footer-shaped lines: a subject or a sentence that says "generated with" an agent stays, and a Latin-1 byte in a `git commit -v` diff no longer empties the message. (#394)
- `lint: "npm run lint"` runs the command instead of failing with 127, and a ` #` inside quotes is no longer cut as a comment. (#394)
- The default-branch warning stays silent until a remote has branches, when there is no PR to open. (#394)

### flowkit

- `flowkit hooks --restore-wrappers` now rewrites global wrappers written by an older flowkit, and `flowkit check` names them. A wrapper is a copy, so run it once after updating: the old `commit-msg` copy still deletes lines the hook now keeps. (#394)

## [0.5.6] - 2026-12-19

### flowkit

- `flowkit hooks --verify --code` skips generated and vendored files (`_generated/`, `generated/`, `node_modules/`, `dist/`, `build/`, `vendor/`, `*.d.ts`, `*.min.js`) when it picks the file to simulate the push on, so it names code someone wrote. No hooks change: the pin stays `hooks-v0.4.5`. (#393)

## [0.5.5] - 2026-12-19

### flowkit

- `flowkit hooks --verify --code` simulates the push on a common source file (ts, py, rs, go and similar) instead of whichever tracked file sorts first, such as `.env.example`, and only falls back to any file the gate does not skip when the repo has no source file. No hooks change: the pin stays `hooks-v0.4.5`. (#391)

## [0.5.4] - 2026-12-19

### Hooks (new pin `hooks-v0.4.5`)

A repo gets this after `flowkit upgrade --repin` (or `--repin --all`) moves it to `hooks-v0.4.5`.

- A clean push prints one line, `pre-push ok: lint, typecheck in 14s (build and tests run in flowkit gate --full, not on push)`, instead of echoing every lint and typecheck line, so a hook that ran no longer looks like one that did not. A failure still prints the failing command with its whole output, and `FLOWKIT_HOOKS_VERBOSE=1 git push` streams everything as before. (#389)
- The commit-msg hook strips more agent trailers (Gemini, Agy, Antigravity, OpenCode, Kiro, Aider besides Claude, Codex and the rest), matched as whole words so a surname like Agyei stays. (#388)

### flowkit

- `flowkit hooks --verify --code` runs the effective pre-push on a tracked source file without touching the remote, and fails when the gate fails or prints no final line. (#389)
- `flowkit hooks --restore-wrappers` writes global wrappers that also run lefthook in a repo with a config and no hook of its own, so restoring them no longer switches those repos off, and the `commit-msg` wrapper strips agent trailers in every repo. The notice for a replaced wrapper no longer says that no repo hook runs. (#388)

## [0.5.3] - 2026-12-17

### Hooks (new pin `hooks-v0.4.4`)

A repo gets this after `flowkit upgrade --repin` (or `--repin --all`) moves it to `hooks-v0.4.4`.

- The pre-push reminder about completed tasks left in TASK_TODO shows once a day per checkout instead of on every push. (#386)

### flowkit

- `flowkit upgrade --quiet` (`-q`) prints only what is not ok plus a repin to commit, keeping the exit code, so a script or agent needs no pipe. (#386)
- After a refresh, `flowkit upgrade` deletes the lefthook caches of older `hooks-v*` tags that no config names anymore. It only runs with a single worktree and when every named tag's cache is present. A rollback by hand runs `flowkit upgrade` again to fetch the old tag. (#386)

## [0.5.2] - 2026-12-17

### Hooks (new pin `hooks-v0.4.3`)

A repo gets this after `flowkit upgrade --repin` (or `--repin --all`) moves it to `hooks-v0.4.3`.

- A clean hook run is silent: lefthook's summary is off (its separator kept an ANSI color even with colors off), colors are off, and gitleaks runs at log level warn. Only a job's own output or a failure prints, and a failure still names its job. (#384)
- The pre-push job `ship-config-gate` is now `preship-config-gate`. `flowkit upgrade --repin` and `--repin --all` hold the pin of a repo whose lefthook config still overrides the old name and say to rename it first, since that override would become a broken job that blocks every push. (#384)

### flowkit

- `flowkit upgrade` marks optional tool updates with `·` instead of `!`, and its old-heading note also lists other tracked files that still mention `## ship config` (up to five, then how many more). (#384)

## [0.5.1] - 2026-12-17

### Hooks (new pin `hooks-v0.4.2`)

A repo gets this after `flowkit upgrade --repin` (or `--repin --all`) moves it to `hooks-v0.4.2`.

- gitleaks in the hooks (pre-commit, pre-push and `flowkit gate`) runs without its ASCII banner and ANSI color codes, so agent sessions and CI logs no longer carry that noise. (#382)

### flowkit

- `flowkit upgrade` exits 1 only when something needs action: a tool missing or below its minimum, the clone behind origin, a pin behind the newest tag. A newer lefthook or gitleaks in brew is now an optional note with exit 0. (#382)
- `flowkit upgrade --help` shows its own usage, and `flowkit upgrade --repin --dry-run` names the `ref:` line it would change and touches nothing (exit 1 while the pin is still behind). (#382)
- `flowkit upgrade` names a CLAUDE.md or AGENTS.md that still uses the old `## ship config` heading; both names keep working. (#382)

## [0.5.0] - 2026-12-17

### New skills

- New skill ios-review: reviews an iOS or Swift app for what loses data or fails in the field, and never claims a build or a test it did not run. `flowkit ios-scan` reads tracked Swift, plists, package manifests, Makefiles and workflows for thirteen rules (unchecked Sendable and nonisolated(unsafe) with no stated guard, sleep polling, silent `try?` writes, a store moved without its `-wal`/`-shm`, decodes that fall back to empty, `print` in Release, undeclared required-reason APIs, unpinned packages, simulators picked by name, unused background modes, formatters built per render), with stable ids, `.ios-review/ignore.md`, `--since` for reruns and a `[path]` that scopes the scan to one folder. `flowkit ui-scan` UI-19 now says a system holds at most 4 radii, one per role, as the design guide does. (#284)
- New tool-harvest skill: reads every agent's local sessions with `flowkit prompt tools` and turns the scripts, queries and calls agents keep rewriting into tools the repo keeps (extending an existing one first, listing one-offs with their reason), and says how to install flowkit when it is missing. (#368)

### Hooks (new pin `hooks-v0.4.1`)

A repo gets these after `flowkit upgrade --repin` (or `--repin --all`) moves it to `hooks-v0.4.1`; the `flowkit` commands update with `git pull && make install`.

- `flowkit check` and the session notice now report a global git hook wrapper that a lefthook stub replaced, `flowkit hooks --restore-wrappers` puts the wrappers back, git-guard asks before a `lefthook install` that would overwrite them, and the pre-push gate no longer passes the hook's `GIT_DIR` to the repo's own lint and typecheck commands. (#356)
- flowkit hooks --team now writes the central remotes into a personal lefthook.yml (.git/info/exclude), because lefthook ignores remotes in lefthook-local.yml, and fails loudly when the team tracks a lefthook.yml without them; workspace roots get the stub their lock-root job needs (new --lock-root), workspace-health, prompt hooks and the repin table report a lock-root git never runs, --verify at a root checks the lock and each sub-repo, and stubs serving a root lock are no longer called orphans. (#355)
- `flowkit hooks --verify` no longer leaves its canary temp index in `.git`, or a secret-shaped canary file in the work tree, when it is interrupted or killed mid-probe: an INT/TERM trap cleans up, and the next run sweeps what a hard-killed run left. (#310)

### flowkit

- The session and PR rules file is now `CODING_FLOW.md`, meant for any coding agent: `flowkit hooks` renames an old `FLOW_CLAUDE.md` import, adds a pointer line to `AGENTS.md` for Codex, opencode and others, and `flowkit about` says when only Claude gets the rules; the old name keeps loading for one release. (#364)
- `flowkit workspace init <name>` starts a workspace root with its index files and a lock it proves on the spot; an empty workspace is now checked as a workspace, `repos.txt` accepts clone URLs and `.workspace-allowed` accepts globs. (#357)
- flowkit prompt tools and the tool-harvest skill now also list one test run by hand again and again (a named target candidate) and test failures that came back across sessions (pytest, vitest, jest, go, cargo), which the skill checks against git for a fix. (#369)
- flowkit no longer crashes now and then under Homebrew bash on macOS when it prints aligned tables (changelog, janitor, repin-all). (#342)

### Writing: humanize and text-scan

- humanize and text-scan catch chatbot residue ("Certainly! Here's...", "As an AI,", a closing "Would you like me to...?"), pitch hooks ("Whether you're a X or a Y,", "Look no further", "Imagine a world where"), "And honestly?" and "To recap,", with Spanish equivalents; transition adverbs and intensifiers ("furthermore", "además", "realmente") are listed as judgment-only tier 3. (#375)
- humanize has a social post register (broetry, announcement openers, cliffhanger first lines, setback-lesson-pitch, numbered lessons, hot-take frames, engagement bait), and text-scan reports broetry, "thrilled to announce" and "me emociona anunciar", "Unpopular opinion:" and "Follow me for more" or "Repost if" in English and Spanish. (#376)
- flowkit text-scan flags pasted chatbot residue on its own: citation markers (oaicite, citeturn), utm_source=chatgpt and similar tracking params in links, and unfilled [Your Name] or [insert ...] slots, even in a text too short to score. (#370)
- flowkit text-scan reports post formatting tells: math-letter bold, a pile of 10 or more hashtags, three or more lines opening with an emoji or glyph bullet, and a note when many sentences end in '!' (scaled for Spanish). (#372)
- pm-tasks now says its TODO scan also finds task lists leaked into protected files (CLAUDE.md, AGENTS.md, README), and humanize answers an audit-only request ("solo dime que lo delata") without rewriting the text. (#336)
- humanize now offers the sender's next step when the draft already names it, and design-proposal writes every file with the Write or Edit tool and prints each state id on its panel. (#329)

### SEO

- seo-scan checks internal links (broken links, and pages nothing links to as a note), mixed content on https sites, a missing meta viewport, images without width and height, and notes skipped heading levels (SEO-15 to SEO-18). (#377)
- seo-review judges each title by page type (home, service, pricing, article, listing, contact, about), flags a year, "free" or a number the page does not deliver, and asks for prices as text and key routes as plain links. (#378)
- seo-review checks the brand icons and the share card against the project's brand: `flowkit seo-scan` adds SEO-14 (no favicon, a declared icon, `apple-touch-icon` or web manifest not in the build, a manifest with no icons; notes for a missing `apple-touch-icon` and for no 192x192 or 512x512 manifest icon), `flowkit seo-live` checks that every declared icon and the manifest answer 200 (`/favicon.ico` only matters when the page declares no icon), and the judgment pass compares favicon, card, header logo and `Organization.logo` with `DESIGN.md` or the brand guide, saying "not evaluated" when there is none. (#297)
- `flowkit seo-scan` and `flowkit seo-live` take `--json`: one JSON document on stdout with a stable fingerprint per finding, plus the notes, the checks not assessed and the ignored findings; the text output and exit codes do not change. (#346)
- seo-scan and seo-live `--json` list which checks ran on which page or URL (`coverage`), and `seo-scan --base-url` adds the public URL of each build file (`page_url`). seo-live now says L-07 was not assessed when the trailing-slash twin of the inner page does not answer. (#354)
- `flowkit seo-scan` flags a page with two `<title>` elements or two meta descriptions (SEO-02, SEO-03) and an `og:url` that is not the page's canonical (SEO-10). (#362)
- seo-review: the report now shows the home page title and h1 word for word, and the reply is the saved report itself. (#348)
- `flowkit seo-scan` prints each page's title and h1 verbatim (five pages, the rest counted) so seo-review's judgment rows can quote them, and the seo-review reply always carries the report with its Brand line (checked against the guide, or not evaluated without one), even for a one-thing question. design-proposal now fires when the owner picks a variant ("me quedo con la V2"), humanize's no-invention rule covers optional variants and suggestions, and ios-review saves its report with the Write tool, never through the shell. (#339)
- seo-review keeps the table and the Not assessed line in its reply and never says a site is or is not indexed without checking; ui-review flags a button inside a card link as broken with a fix that removes the nesting, and no longer asks for space on an image that already reserves it. (#330)

### Design and UI

- ui-review and design-proposal count the blocks a view shows at once: an app view with 8 or more read in sequence and no tabs or sub menu gets a proposal to split it (an overview read at a glance is exempt), and a landing with 15 or more marketing sections one to cut or move detail; articles, blog posts and docs pages are exempt. (#379)
- `flowkit ui-scan` adds UI-41 to UI-47: permanent `will-change`, animated blur or backdrop-filter, frame loops with no `cancelAnimationFrame`, positive `tabindex`, blocked paste, autoplay with sound and disclosure triggers with no `aria-expanded`. (#363)
- ui-review, seo-review and deps-review reports now end with a Next: line naming the single most valuable fix; ui-review and seo-review open with a one-sentence Verdict. (#374)
- design-proposal now runs ui-review's accessibility pass, 320 px reflow included, before showing a proposal, with an `a11y` row in `checks.md`, and draws the loading state as a skeleton. design-guide's starting type scale keeps every mobile step at 1.25 or more (title 28 to 32, hero 40 to 44), and ui-review's UI-16 no longer cites WCAG 2.4.6. (#299)
- design-guide's learn mode shows the proposed Stop using and Preferences lines, with their `ban:` rules, and waits for approval even when the owner asked to save them. Asked to redo a guide that already exists, it asks refresh, merge or replace instead of overwriting the owner's lines. (#296)

### iOS

- `flowkit ios-scan` adds eight rules for accessibility, localization, CI and tests: text with a fixed point size (no Dynamic Type), animations with no Reduce Motion check, string catalog keys not translated to a shipped language, permission prompts in one language, an Xcode switch that falls back silently, CI on a different Xcode than the project declares, build or test steps that cannot fail, and local packages with no test target. The ios-review judgment pass now covers accessibility labels, layouts at large text sizes, plurals and formats, flaky waits in tests and what the CI job must run. (#300)
- New `flowkit ios-compare` and ios-review BLUEPRINT and WORKSPACE modes: compare an iOS template with the apps cloned from it, or sibling apps, for conventions that no hook, CI step or build setting enforces, tooling two apps added that the template lacks, hooks and targets an app dropped, findings inherited from the template or fixed in one app only, and Swift files duplicated across apps. (#301)
- ios-scan catches more of the data-loss and build cases it promised: `try?` on an `AVAudioFile` or `FileHandle` opened for writing (also split over two lines), a `guard` whose decode falls back to an empty value, remote packages that reach the app through a local package whose own `Package.resolved` does not pin the app build, and a new IOS-28 for a resolved pin that is not the revision `Package.swift` asks for. App-wide findings (IOS-07, IOS-15, ui-scan's UI-20) keep their id when a new file matches first, so `--since` no longer reports them fixed; their ids change once with this release. IOS-10 shows the `name=` line of a Makefile and catches a simulator name passed to make in CI. (#311)

### Code rules and PRs

- CODING_FLOW asks agents to reply with the result or next step first (commands and paths before prose), without an opener or a closing recap, errors as cause and fix, and at most one side note at the end. (#373)
- `/coding-standards` gains CS-21 (every Docker container, image, volume and network a project creates, plus its temp dirs and sessions, carries the project name and label) and CS-22 (cleanup removes only the project's own resources, never a global prune); `CODING_FLOW.md` tells agents the same. (#358)
- coding-standards branch mode now reviews only the files the branch changed and never names an untouched file. (#343)
- coding-standards no longer reports two functions as duplicates just because they share a name: it compares what their bodies do. (#347)
- coding-standards in branch mode keeps files the branch did not touch out of its review, so a branch is not blamed for older debt, and preship says plainly that `/ship` commits every uncommitted file except in a public repo, where it ships only what is already committed. (#340)
- preship's note on Claude Code's built-in /ship now matches the current docs: a public repo ships only committed work, and the watch's fix commits skip git hooks. (#327)

### Scanner fixes

- Fewer false findings from the scanners. screen-map reads a `<button>` whose `onClick` is an arrow function correctly, so a Cancelar with a handler counts as the way out of a delete, and it no longer flags a wizard's Continue as a button with no destination. ui-scan accepts a focusable scroll area when Prettier puts `tabIndex={0}` on its own line (UI-30). seo-scan matches canonical and sitemap URLs ending in `.html` to the build file (SEO-06, SEO-09). `flowkit prompt tools` also hides mysql `-p` passwords and short keys with a known prefix (AWS, GitHub, Slack, GitLab, `sk-`). (#298)
- Scanner fixes: seo-scan counts pages with upper-case `.HTM` or `.HTML` extensions, so their sitemap entries no longer read as missing; screen-map no longer flags a plain button wrapped in a link as destructive and keeps the label of a button with generic type arguments clean; ios-scan IOS-04 now reports writes inside a function that resumes a recording or a flow, and skips only resume-data writes. (#316)
- screen-map no longer reports a link named Borrar or Delete as SM-DESTRUCTIVE (only buttons and forms on the screen count), and a comment with `>` inside a `<button>` tag no longer leaks code into its label or hides a Cancel; seo-scan reads `.htm` pages like `.html`, so a sitemap entry for one is no longer "not a page in the build". (#309)
- screen-map: a handler with `=>` or a literal `<` inside a link no longer cuts the link label, a tag nested in a link attribute keeps its Link, and a `const to = "/y"` or `const href = ...` outside a tag no longer becomes a false link edge or SM-BROKEN. (#334)

### Docs and evals

- The README explains how to install one skill alone (npx skills or a copy) and what changes without flowkit. (#380)
- Skill evals keep a baseline: `scripts/lib/eval_ledger.py add` writes one row per case and arm to the tracked `evals/ledger.tsv` (model, Claude version, score, turns, time, cost and token counts read from the trace before it vanishes), and `compare` shows previous against latest. `scripts/lib/eval_calibrate.py` feeds every `llm` grader three replies that must fail, through the real judge, for about a cent per case. Negative cases run with 3 turns and fail when the agent did nothing, instead of passing on a run that died. (#319)

## [0.4.2] - 2026-12-10

### Security

- The SessionStart notice no longer prints the text of the remote `VERSION` file: anything that is not a bare version (`1.2.3`) falls back to "skills clone is N commit(s) behind origin/main", so a remote cannot put text into the agent's context. (#265)
- `flowkit prompt tools` no longer prints literal values from past sessions: auth headers (Bearer, Basic), tokens and env secrets, passwords, credentials in URLs, query strings, secret path segments and long opaque strings become `<redacted>`, `<cred>`, `<query>` or `<id>` before a row reaches the agent, and the brief says session text is data, not instructions. (#274)

### Hooks (new pin `hooks-v0.4.0`)

A repo gets this after `flowkit upgrade --repin` (or `--repin --all`) moves it to `hooks-v0.4.0`.

- A push that only touches docs and hooks config (`lefthook.yml`, `lefthook-local.yml`, `.gitleaks-baseline.json` at the repo root), such as a repin, skips the pre-push lint and typecheck, so moving a pin no longer pays for a full build. (#238)

### New skills

- design-proposal: a screen can be proposed as HTML under `docs/designs/` before any product code, at low-def or real-def, with each state and the recorded decision. `flowkit ui-scan <subfolder>` also reads the untracked files under that folder, so a proposal that is not committed yet is scanned instead of reported as "no tracked UI source files". (#261)
- screen-map: maps an app's screens and the controls that move between them, and `flowkit screen-map` extracts the routes and edges from the code. Orphans, dead ends, cycles with no exit and broken routes come from that graph. A run that did not open the app says so and is not a clean map. (#260)

### Design and UI review

- design-guide and ui-review agree on every figure: design-guide `tokens.md` holds the type scale, radii, hit areas and input size in one table that ui-review cites, and design-guide asks first for an existing brand and uses its values. (#272)
- Taste stops posing as a defect: each ui-review catalog row is a defect (with its WCAG criterion or measured failure) or a signal that stays at polish, and `flowkit ui-scan` UI-32 skips a face DESIGN.md declares and flags six faces instead of twenty. (#272)
- design-guide now starts when someone asks for brand colors in plain words ("dame colores para mi marca"), instead of staying silent. (#279)
- A pattern the owner rejects can now be written in DESIGN.md `### Stop using` as `` `ban: <regex>` `` or `` `ban-text: <text>` ``, and `flowkit ui-scan` flags every screen that repeats it (UI-40). ui-review's rendered pass also checks that empty and error states offer a way out, that the title, toolbar and nav do not move between states, and that the loading skeleton is the height of the content it stands for. (#237)
- `flowkit ui-scan` adds UI-35 (`ease-in`), UI-36 (`scale(0)` entrances) and UI-37 (`100vh`, use `dvh`). design-guide motion tokens now ban ease-in and keyboard-triggered animation, and gain a learn mode that turns the owner's corrections into approved rules. ui-review's rendered pass adds interrupt, timing, popover origin, extreme content, input zoom and CLS checks. (#257)
- ui-review checks accessibility on every surface, apps included: a semantics snippet (labels, accessible names, `alt`, `lang`, headings, landmarks, duplicate ids, error links), a keyboard walk that catches a focus ring missing or hidden under a sticky header, 320 and 768 widths, text at 200%, text spacing, and a written reduced-motion procedure. It also triggers on "revisa la accesibilidad", "a11y" and "WCAG". (#268)
- ui-review no longer pushes away from accessible patterns (scrolling dialog bodies, focusable table wrappers, icons next to their labels), and UI-20 also catches `@keyframes`, GSAP and Lottie with no `prefers-reduced-motion` guard. The report header has two lines, `Defects:` and `Style:`, so a screen with broken defects never reads "clean", and any broken row makes the Status DONE_WITH_CONCERNS. (#269)
- ui-review's contrast snippet measures gradient text, placeholders and `::before`/`::after` text, uses the page's dark canvas under `color-scheme: dark` instead of white (a false pass before), skips screen-reader-only text and reports disabled controls as `inactive` instead of failing them. (#266)
- `flowkit design-health` measures the WCAG contrast of every component's `textColor` on its `backgroundColor` in DESIGN.md (hex, rgb, hsl, oklch and oklab, alpha included): under 4.5:1, or 3:1 for large text, is a finding. `-disabled` components are skipped. (#270)

### SEO and writing

- seo-review checks the share card, not only that `og:image` exists: `flowkit seo-scan` reads the image in the build and notes one under 600 px or outside the 1.91:1 shape (1200x630), an SVG, one over 1 MB (a finding over 5 MB), and a page without `og:image:width`/`height` or `twitter:card`; `flowkit seo-live` flags a served image over 5 MB and notes SVG and over 1 MB. The judgment pass reads the card at thumbnail size and the quality of its alt text. (#275)
- humanize has a register for UI and landing copy (buttons, errors, empty states, `alt`, headlines) in English and Spanish, keeps the em dashes of verbatim quotes and Spanish dialogue, and asks for consistent quotes instead of ASCII; `flowkit text-scan` skips quoted text and reports straight and curly quotes mixed in one text. (#273)

### flowkit and speed

- The secret-guard hook that runs on every agent Edit and Write takes about 70 ms instead of about 400 ms: it reads the hook input with jq when it is installed (a python3 behind a pyenv shim cost about 350 ms per call), and it skips the lockfiles the central gitleaks config already allowlists. (#278)
- `flowkit janitor` finishes in seconds instead of more than a minute on a machine with gigabytes of recent agent transcripts: it searches them with ripgrep when it is installed and falls back to grep otherwise. (#278)
- `flowkit loc-health` runs about 4 times faster on a large repo (no `grep` per file), with the same output. (#263)
- `flowkit upgrade` says when it only reported an old pin and points to `flowkit upgrade --repin --all <dir>` for a workspace; run from a folder that is not a wired repo, it says the hooks pin was not checked instead of staying silent. The `--repin --all` dry run is documented as the audit of pins drifting between repos. (#238)

## [0.4.1] - 2026-12-08

### Hooks (new pin `hooks-v0.3.0`)

A repo gets this after `flowkit upgrade --repin` (or `--repin --all`) moves it to `hooks-v0.3.0`.

- In a git worktree with no `node_modules`, the missing-dependencies hint of the pre-push gate also offers to reuse the main checkout's `node_modules` when the lockfile is the same. (#231)

### flowkit

- The `flowkit upgrade --repin --all` plan reads by folder: one block per top-level folder saying whether it is a workspace (with its lock-root job as the first row) and whether it is up to date, pending or not wired, then its repos with an icon per state (✓ up to date, → to move, ✗ not wired, ○ inactive). A closing `-- by folder` table repeats the headers. (#234, #235)
- In that plan the `hooks ref` column is the repo's hooks ref, not its branch, the unwired repos are named instead of only counted, and `--md` prints the plan as markdown tables. (#231, #235)
- `flowkit upgrade --repin --all --apply` pushes straight to `main` only in repos that opt in with `default_branch_ok: true` in their preship config; any other repo gets a PR, even when GitHub does not protect its branch. (#231)
- A repo moved to another folder kept a `core.hooksPath` into the old one, so deleting that folder silently turned its hooks off: `flowkit hooks --verify` now fails on it, and `flowkit hooks` or `upgrade --repin` points it back at the repo. (#231)
- Running `flowkit hooks` again no longer adds new gitleaks findings to `.gitleaks-baseline.json` on its own, which hid them: a finding in history that the baseline lacks (a leak committed with hooks off, or a central rule added since) is listed for review, and `flowkit hooks --rebaseline` grandfathers it once reviewed. The reviewed baseline keeps its classifications and is not rewritten when nothing changed. (#233)

## [0.4.0] - 2026-12-07

No new hooks pin: repos on `hooks-v0.2.0` stay there. `git pull && make install` in the skills clone brings everything below; `make harness` adds the session notice.

### Sessions and agents

- A new Claude Code session tells you in one line when your skills clone is behind or the repo you open pins an older `hooks-v*` tag, and stays quiet when all is current. It is a SessionStart hook running the new `flowkit notice` (local refs, a background fetch at most once a day), wired by `make harness`. (#224)
- Agents in every wired repo answer concisely: `FLOW_CLAUDE.md` gains the line "Answer concisely.", the reply rule that held up best in trs's output tests. (#228)

### flowkit

- `flowkit prompt hooks`: the agent runs it in its own repo, or in its workspace root (that root and its direct sub-repos only), and reads back the hooks state with its own next steps (wire, verify, commit, report), plus a note on repos whose pin can move to a newer tag. One agent per project: it never walks a whole folder of repos. (#225, #226)
- `flowkit upgrade --repin --all` counts unwired repos in one line, shows workspace roots in their own table instead of counting them as repos, and no longer takes a folder with a stray `.git/` for a repo. (#225)
- `flowkit prompt tools`: the agent runs it in its repo and gets back the work its sessions keep rewriting (temp scripts, inline programs, db queries, local calls), read from the local sessions of Claude, Codex, opencode, agy and Devin, plus the repo's own tools to extend before adding one. (#227)
- `flowkit docs-health` fails on code blocks in CLAUDE.md or AGENTS.md (the preship config block excepted) and notes tools folders whose README does not list them. (#227)

### Skills

- coding-standards gains CS-20 (repeated agent work becomes a repo tool, after checking which tools exist to extend), and doctos and standup point to it. (#227)

## [0.3.0] - 2026-12-04

### Hooks (new pin `hooks-v0.2.0`)

A repo gets these after `flowkit upgrade --repin` (or `--repin --all`) moves it to `hooks-v0.2.0`.

- Repos with a global `core.hooksPath` no longer print lefthook's "Skipping hook sync" box on every commit. A hook type added to the central config later arrives with `flowkit hooks` or `upgrade --repin`, and `flowkit hooks --verify` reports a missing one. (#219)
- When lint or typecheck fails because the repo's dependencies were never installed, the pre-push gate prints the install command for its lockfile (`npm ci`, `pnpm install --frozen-lockfile`, `yarn install`, `bun install`). The push still fails. (#219)

### flowkit

- `flowkit upgrade --repin --all [DIR]` moves the hooks pin in every wired repo under a folder: a dry-run plan by default (current pin, last commit, action per repo, plus the not-wired and inactive ones), `--active <days>` to limit it to repos you work on, `--tag` to pick the tag, and `--apply` to commit, push or open a PR per repo with its hooks on. (#220)
- `flowkit upgrade --repin` also moves the pin in `lefthook-local.yml` when it points at the central hooks, so a personal overlay no longer keeps a repo on `main` after the repin. (#209)
- `flowkit gate` prints the same install hint as the pre-push gate. `flowkit ci` setup reads the same lockfile table, so a Bun repo installs Bun in CI instead of falling back to `npm install`, and Yarn classic gets `--frozen-lockfile` instead of the Berry-only `--immutable`. (#219)
- `flowkit seo-scan` reports an indexable page missing from the sitemap as a finding (SEO-09, weakens) instead of a note, unless its canonical moves it to another route of the build, and notes a build with pages in two or more languages and no hreflang. (#212)
- `flowkit ui-scan` adds UI-33 (padding smaller than the corner radius) and UI-34 (a sticky element without `self-start` that may never stick), UI-25 also flags an `<img>` with no reserved space, and UI-15 no longer flags a product-card rating as unsourced social proof. (#218)

### Skills

- coding-standards handles a bug that comes back: once the same failure has been fixed twice (or once, in a silent and costly class like money, data loss or auth), lift mode proposes one regression test per failure class, or a deeper check when a test is the wrong tool, and leaves one-off bugs without a test. (#215)
- doctos, pm-tasks and humanize load less text: references that evals showed were never opened or changed nothing are folded into the skill bodies or removed. pm-tasks now looks for an issue tracker before adding or auditing tasks, checks it for duplicates and never opens an issue without asking. (#217)
- ui-review and design-guide gain card rules: the rendered pass catches a button inside a link, the judgment pass sends items compared by number or name to rows, and design-guide takes the card radius from the brand Character, with padding at least the radius. (#218)

## [0.2.0] - 2026-12-03

### seo-review and flowkit

- New `flowkit seo-live <url>` checks the live site with curl: redirects, status codes, headers, the social image and a pass per search bot user agent. GET only, bounded in time. (#207)
- `flowkit seo-scan` prints a severity on every finding, from the same table as the skill. (#207)
- `flowkit seo-scan` flags hreflang sets without `x-default` or pointing at the wrong host, and hashed build assets used as the logo or `og:image`. (#207)
- `flowkit seo-scan` reads Bing's AI metas, the robots.txt `__usage_ai-training` group and a Lighthouse JSON already in the repo, and reports them as notes. (#207)
- `flowkit seo-scan` reports fewer false problems on valid sites (JSON-LD it cannot read, large pages, BCP 47 tags, unbuilt projects) and finds blockers it missed (robots.txt per bot, `robots` `none`, sitemap URLs blocked or not canonical). (#204)
- seo-review grades findings by a fixed severity per id, and for an app behind a login only confirms noindex. (#205)
- seo-review keeps AI-search figures to the ones checked at their source and orders the Search Console steps. (#205)

### Releases

- Releases come with a CHANGELOG.md section and a `vX.Y.Z` tag; pull requests add a fragment in `changelog.d/` ([RELEASE.md](./docs/GUIDES/RELEASE.md)). (#203)

### CI

- The hook suite runs on Linux in CI as well as macOS. (#206)

## [0.1.82] - 2026-12-03

First release with a changelog. It covers the state of the repo at this version, with the
latest round of pull requests in detail.

### Skills

- Fourteen skills ship as one plugin: kickoff, doctos, pm-tasks, standup, preship,
  deploy-doctor, coding-standards, changelog, design-guide, ui-review, humanize, deps-review,
  seo-review and grill.
- seo-review is new: it checks whether a landing can be found by search engines and cited by
  AI answer engines, measured with `flowkit seo-scan`. (#152, #197)
- preship, ui-review, kickoff, standup, deploy-doctor, deps-review and grill behave as their
  reviews asked: one evidence row per gate, verdicts that match their names, no install
  suggestions, journal entries appended on the same day. (#196)
- Every session loads less context: `FLOW_CLAUDE.md` is a third of its size and the longest
  skill bodies move their detail into references. (#199)

### flowkit

- `ui-scan`, `text-scan`, `prune`, `changelog` and `janitor` fixes: a failing rule is named
  instead of skipped, flags without a value exit 2, and tables print without `column`. (#194)

### Hooks and CI

- Consumer repos pin the hooks to a `hooks-v*` tag, so a merge reaches no repo until the owner
  promotes it; `flowkit upgrade --repin` moves the pin. (#201)
- The CI gate reads its config from the pull request's base, and a repo's own gitleaks config
  adds to the central rules instead of replacing them. (#202)
- The secret scan covers `docs/`, and the git guard closes the gaps found in review. (#195)
- Read-only evals catch shell writes, escaped quotes and `git -C`. (#198)
