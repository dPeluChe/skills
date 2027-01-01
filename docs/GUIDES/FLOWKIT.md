# flowkit: the CLI

> Moved out of the README: it is reference, not a landing page. Install and first steps live in the [README](../../README.md); everything the CLI can do lives here.

### flowkit (recommended)

`flowkit` is the CLI for this repo, a generic manager for the skills + hooks + flow
layer. Install once and every operation (sync, doctor, hook wiring, upgrades) is one
command from any directory: `make install` links the skills chain AND drops a
`flowkit` symlink into `~/bin` (it warns with the exact `~/.zshrc` line if `~/bin`
is not in your PATH).

```bash
git clone https://github.com/dPeluChe/skills.git
cd skills && make install   # skills chain + ~/bin/flowkit

# from then on, from ANY directory:
flowkit help       # subcommands, one line each
flowkit install    # re-sync skills after a git pull
flowkit check      # doctor: validate every link without touching anything (exit 0/1)
flowkit prune      # sync + remove dead links left by renamed/deleted skills
flowkit hooks      # wire centralized git hooks into the repo you're standing in
flowkit hooks --verify   # check the EFFECTIVE hook state: config + hooksPath + merged jobs
                         # + gitleaks config in use + canary secret probe, exit 0/1
flowkit hooks --verify --code   # also run the effective pre-push on a source file (lint and
                         # typecheck for real, nothing is pushed)
flowkit unhook     # clean removal from the current repo: stubs, OUR configs, OUR exclude entries
flowkit upgrade    # lefthook/gitleaks versions + clone freshness (exit 1 only when something
                   # needs action; a newer tool in brew is optional); flowkit upgrade --help;
                   # inside a wired repo it also refreshes that repo's lefthook remotes cache
                   # and reports its hooks pin; --repin moves it, --repin --dry-run says
                   # which ref: line would change; --quiet prints only what is not ok
                   # (GUIDES/HOOKS.md)
flowkit upgrade --repin --all [DIR]  # plan the pin move for every wired repo under DIR
                   # (default .): dry run table; --active <days>, --tag <hooks-vX.Y.Z>,
                   # --apply commits, pushes or opens a PR per repo (GUIDES/HOOKS.md)
flowkit prompt hooks [DIR]  # this repo's (or workspace's) hooks state + the agent's next steps
flowkit prompt tools [DIR] [--days N]  # work this repo's agent sessions keep rewriting (temp
                   # scripts, inline programs, db queries, local calls, narrowed test runs),
                   # from claude, codex, opencode, agy and devin; test failures that came back
                   # (claude, codex); the repo's tools to extend first + next steps
flowkit gate       # the repo's gates as one command: secret scan over the branch's commits +
                   # lint/typecheck + the checks: list from the preship config; --full adds
                   # build/test and the required_proofs whose `when` glob matches a changed
                   # file (--proofs alone runs just those; --range A..B, --secrets-only;
                   # --base <rev>: CI reads the config from the PR base, see HOOKS.md)
flowkit docs-health  # links to nothing, docs/ files git ignores, `make` targets that do not
                     # exist, code blocks in CLAUDE.md/AGENTS.md (exit 0/1/2; history folders
                     # skipped; prose paths and tools folders their README misses are notes)
flowkit deps-scan [path]  # offline: lockfiles, install scripts, non-registry sources, client-bundle
                     # secrets, remote fonts, privacy page; questions for billed APIs and SMS;
                     # lists what it could not assess (advisories, canary) (exit 0/1/2)
flowkit seo-scan [path]  # the built site (dist/, out/...): titles, h1, canonical, hreflang, JSON-LD,
                     # robots/sitemap, AI search bots, OG, alt, empty JS shells, internal links,
                     # mixed content, viewport, image size (exit 0/1/2)
flowkit seo-live <url>  # the live site, live.md L-01..L-10: redirects, status, content types,
                     # X-Robots-Tag, other hosts, HSTS, trailing slash, og:image, one host, bot
                     # user agents; curl GET only, 10 s per request (exit 0/1/2)
                     # both take --json: one document on stdout, a fingerprint per finding and the
                     # coverage of each check; seo-scan --base-url adds page_url (references/json.md)
flowkit workspace-health  # a root repo that indexes sub-repos: root ignores them, repos.txt
                     # matches the clones and their remotes, .workspace-allowed, lock-root job,
                     # root docs name each repo, per-repo branch/dirty/unpushed (exit 0/1/2)
flowkit workspace init <name> [dir]  # start a workspace root: index files from templates
                     # (existing ones kept), the lock-root job, its stub, and a canary that
                     # proves the lock with the hook git runs (GUIDES/WORKSPACE.md)
flowkit text-scan <file|->  # generated-prose tells for the humanize skill, 0-100 score to
                     # compare a draft before and after; exit 0/1/2; 1 follows humanize's
                     # precision rule. Pasted chatbot residue (oaicite, citeturn,
                     # utm_source=chatgpt, [Your Name]) exits 1 alone, even under 40 words.
                     # Post formatting: math-letter bold, 10+ hashtags (not hex colours), 3+
                     # lines opening with an emoji or glyph (not status checkmarks), and
                     # score-only notes for broetry (8+ prose paragraphs in a row, 3 in 4 one
                     # short line) and for '!' ending many sentences (es scaled).
                     # Notes weigh by strength, deductions by who reads the file; the scan prints
                     # both (--visibility high|medium|low overrides)
flowkit loc-health [--warn 400] [--comments]  # code lines per file vs loc_limit (comments excluded) +
                     # comment-heavy files; --warn lists what is close, --comments the long blocks
flowkit floor-guard  # does this branch lower the bar? new suppressions/any, skipped or deleted
                     # tests, lost assertions, lowered thresholds, softened CI, an edited or
                     # dropped lint:/typecheck:/build:/test: in CLAUDE.md (exit 0/1/2);
                     # dated exceptions in .floor-guard-allow: <glob> <kind|*> <YYYY-MM-DD> <reason>
flowkit ui-scan    # ui-review layer 1: signs in UI source, stable ids, .ui-review/ignore.md;
                   # --since <report.md> says what a past review's ids are now (fixed/open/new)
                   # a subfolder [path] scans only that folder, untracked files included;
                   # --no-git for a folder that is not a repo, --fixtures to include test data
flowkit screen-map [--write | --out <dir>] [--observe <url>] [path]  # routes and edges from the code, then
                   # orphans, dead ends, cycles with no exit and broken targets. --observe
                   # uses the repo's Playwright. Writes docs/ux/screen-map/ with --write, or <dir> with --out.
                   # No browser pass prints verdict: incomplete (exit 0/1/2)
flowkit ios-scan   # ios-review layer 1: concurrency, silent writes, store, privacy manifest
                   # (app and each extension), credentials in UserDefaults, ATS off, mocks in
                   # Release, package pinning, CI simulator and background-mode risks, Dynamic Type,
                   # Reduce Motion, string catalogs, CI that cannot fail, untested packages,
                   # stable ids, .ios-review/ignore.md, --since <report.md>; never builds
flowkit ios-compare --blueprint <template> <app>...  # ios-review BLUEPRINT and WORKSPACE
                   # (no --blueprint: sibling apps): conventions nothing enforces, tooling the
                   # apps added or dropped, findings inherited or fixed in one app, Swift
                   # files duplicated across apps; same ids, ignore file and --since;
                   # an app it cannot scan is named "not run" and exits 2
flowkit design-health  # DESIGN.md still true: frontmatter, section order, token and @ refs,
                       # component text/background contrast; notes for colors no style file contains
flowkit changelog  # release status: changelog.d/ fragments with the PR that added each (from
                   # git), bump/important flags, last release, manifest version, next version;
                   # --branch fails when a path under changelog_paths: changed with no fragment
                   # and no 'Changelog: none' commit line (no key: passes with a note)
flowkit janitor    # read-only: extra worktrees and local branches in buckets (hold-wip,
                   # hold-open-pr, verify-recent, safe, review, unanalyzed); prints the
                   # delete commands for safe rows, runs none (--base <ref>)
flowkit ci         # opt-in: stamp .github/workflows/flowkit-gate.yml (CI runs flowkit gate per PR)
flowkit harness    # wire the Claude Code harness hooks into ~/.claude/settings.json: the
                   # PreToolUse guards and the SessionStart update notice (GUIDES/HOOKS.md)
flowkit notice     # what that SessionStart hook prints: a line when the skills clone is
                   # behind origin/main, one when this repo pins an older hooks-v* tag;
                   # silent otherwise. Local refs only, a background fetch at most once a day
flowkit about      # what flowkit is + this repo's detected flow status (for agents landing cold)
flowkit version    # flowkit 0.1.x (<short sha>), also --version / -v
```

`flowkit hooks` accepts `--team`, `--include-parent` and `--lock-root`: same semantics as the
installer (see [HOOKS.md](./HOOKS.md)). The CLI is pure dispatch:
all logic lives in `scripts/install.sh`, so the alternatives below stay equivalent.

Versioning: PRs never edit VERSION; user-facing changes add a changelog.d/ fragment ([RELEASE.md](./RELEASE.md)).

### Claude Code (plugin)

```bash
/plugin install dpeluche --marketplace dPeluChe/skills   # all nineteen skills, one plugin
```

### Manual (make / scripts, alternative)

```bash
cd skills && ./scripts/install.sh          # links all skills (chain: ~/.claude/skills → ~/.agents/skills → repo)
./scripts/install.sh preship                  # or just one
./scripts/install.sh --check               # doctor: validate every link without touching anything (exit 0/1)
./scripts/install.sh --prune               # also remove dead links left by renamed/deleted skills
./scripts/install.sh --copy doctos         # copy instead of link (editable, frozen)
```

The chain goes through `~/.agents/skills` as a shared hub so other agent harnesses
can serve the same skills; the script creates both hops and is idempotent, run it
(or `flowkit install`) after every `git pull` that adds skills. `--check` also
validates the `~/bin/flowkit` link.

The `Makefile` wraps the same flows, `make help` lists them:

```bash
make install    # ./scripts/install.sh (also links ~/bin/flowkit)
make check      # ./scripts/install.sh --check
make prune      # ./scripts/install.sh --prune
make upgrade    # ./scripts/install.sh --upgrade
make harness    # ./scripts/install.sh --harness (PreToolUse guards + SessionStart notice)
make test       # bash scripts/test-hooks.sh
```

