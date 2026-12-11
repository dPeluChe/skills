# Changelog

What changes for the people who install these skills, flowkit and the hooks. Newest first.
Releases are tagged `vX.Y.Z`; hook pins use their own `hooks-vX.Y.Z` tags
([docs/GUIDES/RELEASE.md](./docs/GUIDES/RELEASE.md)).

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

- design-guide and ui-review agree on every figure, and taste stops posing as a defect. (#272)
  - design-guide `tokens.md` holds the type scale, radii, hit areas and input size in one table, and ui-review cites it. The seeded scale (12/14/16, then steps of 1.25 or more from body up) passes the review's type check.
  - Each ui-review catalog row is a defect (with its WCAG criterion or measured failure) or a signal (taste). A signal alone stays at polish, so hype words, icon-card grids, process strips and default fonts drop from friction.
  - design-guide asks first for an existing brand (logo, palette, faces, manual) and uses its values; the mappings from a product's world to a hue are gone.
  - `flowkit ui-scan`: UI-32 skips a face DESIGN.md declares and flags six faces instead of twenty (Roboto, Open Sans, Lato and Nunito no longer); UI-16 no longer flags Continue or Confirm.
- design-guide now starts when someone asks for brand colors in plain words ("dame colores para mi marca"), instead of staying silent. (#279)
- A pattern the owner rejects can now be written in DESIGN.md `### Stop using` as `` `ban: <regex>` `` or `` `ban-text: <text>` ``, and `flowkit ui-scan` flags every screen that repeats it (UI-40). ui-review's rendered pass also checks that empty and error states offer a way out, that the title, toolbar and nav do not move between states, and that the loading skeleton is the height of the content it stands for. (#237)
- `flowkit ui-scan` adds UI-35 (`ease-in`), UI-36 (`scale(0)` entrances) and UI-37 (`100vh`, use `dvh`). design-guide motion tokens now ban ease-in and keyboard-triggered animation, and gain a learn mode that turns the owner's corrections into approved rules. ui-review's rendered pass adds interrupt, timing, popover origin, extreme content, input zoom and CLS checks. (#257)
- ui-review checks accessibility on every surface, apps included: a semantics snippet (labels, accessible names, `alt`, `lang`, headings, landmarks, duplicate ids, error links), a keyboard walk that catches a focus ring missing or hidden under a sticky header, 320 and 768 widths, text at 200%, text spacing, and a written reduced-motion procedure. It also triggers on "revisa la accesibilidad", "a11y" and "WCAG". (#268)
- ui-review no longer pushes away from accessible patterns: a dialog body that scrolls and a focusable table wrapper are not UI-30/31, an icon next to its label is kept (`aria-hidden`), errors name `aria-invalid`/`aria-describedby`, and truncated text must be reachable without a hover. UI-20 also catches `@keyframes`, GSAP and Lottie with no `prefers-reduced-motion` guard. The report header now has two lines, `Defects:` and `Style:`, so a screen with broken defects never reads "clean"; any broken row makes the Status DONE_WITH_CONCERNS. Landing motion advice keeps the LCP visible from the first frame. (#269)
- ui-review's contrast snippet measures gradient text, placeholders and `::before`/`::after` text, uses the page's dark canvas under `color-scheme: dark` instead of white (a false pass before), skips screen-reader-only text and reports disabled controls as `inactive` instead of failing them. (#266)
- `flowkit design-health` measures the WCAG contrast of every component's `textColor` on its `backgroundColor` in DESIGN.md (hex, rgb, hsl, oklch and oklab, alpha included): under 4.5:1, or 3:1 for large text, is a finding. `-disabled` components are skipped. (#270)

### SEO and writing

- seo-review checks the share card, not only that `og:image` exists: `flowkit seo-scan` reads the image in the build and notes one under 600 px or outside the 1.91:1 shape (1200x630), an SVG, one over 1 MB (a finding over 5 MB), and a page without `og:image:width`/`height` or `twitter:card`; `flowkit seo-live` flags a served image over 5 MB and notes SVG and over 1 MB. The judgment pass reads the card at thumbnail size and the quality of its alt text. (#275)
- humanize has a register for UI and landing copy, keeps other people's dashes, and asks for consistent quotes instead of ASCII. (#273)
  - New UI and landing register (buttons, errors, empty states, confirmations, `alt`, headlines) with English and Spanish before and after; ui-review points to it as the one list of UI copy rules.
  - Verbatim quotes (`>`, `«»`, `“”`) and Spanish dialogue keep their em dashes; the author's own prose still has zero. `flowkit text-scan` skips them.
  - Quotes and apostrophes must be consistent rather than ASCII; `flowkit text-scan` reports straight and curly mixed in one text. ASCII stays required in code, markdown source, commits and ATS CVs.
  - The unsourced "90%" figure is gone.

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
