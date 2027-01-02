# Git hooks: lefthook + gitleaks

> Moved out of the README: it is reference, not a landing page. Wiring a repo takes one command (`flowkit hooks`, see the [README](../../README.md)); this file is what that command sets up and why.

## Hooks (lefthook + gitleaks)

Centralized git hooks served FROM this repo via lefthook `remotes`, pinned to a release tag:
every wired repo gets the same pre-commit/pre-push checks without copying config, and a merge
to `main` reaches nobody until it is promoted.

```bash
flowkit hooks [--team] [--include-parent|--lock-root]   # from inside the target repo (wires $PWD)
# equivalents from this repo's clone:
make hooks REPO=/path/to/repo           # solo repo → writes lefthook.yml
make hooks REPO=/path/to/repo TEAM=1    # team repo → personal lefthook.yml (.git/info/exclude)
./scripts/install.sh --repo /path/to/repo [--team]
```

**Where the hook code lives.** `hooks/lefthook-base.yml` only names the jobs; each job is a
POSIX sh script in `.lefthook/<hook>/`, served from the same remote clone, and
`.lefthook/lib/common.sh` holds the one copy of the config parser and the gitleaks, branch and
`.env` rules, shared by the hooks, `flowkit gate`, the installer and secret-guard. The base config declares `min_version: 2.0.5` (script
`args`): an older lefthook stops with an error instead of running the pre-push gate without
its file list. Fix: `brew upgrade lefthook`.

The installer checks minimum versions (lefthook ≥ 2.0.5, gitleaks ≥ 8.19), chains after an
existing husky setup instead of replacing it, builds a one-time gitleaks baseline
(`.gitleaks-baseline.json`) with a findings summary, links `CODING_FLOW.md` into the target
repo's CLAUDE.md, and stamps a `## preship config` template (the block where each repo declares
its own `lint:` / `typecheck:` commands) if missing. The template is **stack-aware**: if the
repo has `.github/workflows/*.yml`, real lint/typecheck/build/test commands are extracted and
pre-filled (each marked `# from <workflow> -- verify`); otherwise the TODO examples match the
detected stack (Cargo.toml → cargo, package.json → npm, pyproject.toml → ruff/pytest,
go.mod → go). It also counts embedded code fences in
CLAUDE.md/AGENTS.md (agent instruction files reference paths, they don't embed code, the
preship config yaml fence is the one canonical exception) and recommends `/doctos` to clean up;
detection only, never blocks. If `docs/` looks like a **published site** (CNAME, index.html,
_config.yml, or a Pages workflow), that recommendation degrades to *findings only, do NOT
reorganize; fix in place*, and the same guard is a rule inside the doctos skill itself.

Baseline findings get **context labels**: a finding inside a `test`/`fixture`/`spec` file, or
whose line reads like a regex literal (`\b`, `[0-9A-Z]{`…), is tagged `[likely
detector/fixture]` and shows its REAL line in the report, everything else stays redacted.
The closing agent copy-block carries full detail per item: fence counts per file, baseline
`file:line` + label, and the stack's suggested preship-config commands ready to paste.

**A re-wire never grows the baseline on its own.** Running `flowkit hooks` again keeps the
entries already there with their `classification` and `note`, and does not rewrite the file
when nothing changed. A finding in history that the baseline lacks (a leak committed while the
hooks were off, or a central rule added since) is listed as a problem and left out: review it
like a new leak, then grandfather what remains with `flowkit hooks --rebaseline`.

**What a baseline cannot see (field lesson).** A clean baseline means "no secret in THIS
repo's history", not "no secret to rotate". A real leak that lived in a *base* repo you
forked or split from never appears here, so scanning this repo forever marks it resolved. If
a credential was ever exposed anywhere, rotating it at the provider console stays a human
action; gitleaks green is not a rotation receipt.

**Verify a repo-local `.gitleaks.toml` actually loads.** A malformed local config (e.g. an
`AllowList` as a list where gitleaks expects a map) makes gitleaks fail to load and the scan
pass **green without checking anything**: a false green worse than no rule. After adding or
editing a repo-local config, run `flowkit hooks --verify`: the canary stages a synthetic
secret and confirms the effective hook actually blocks it. A rule you have not watched go red
is not verified.

**Writing ABOUT a secret-shaped string** (documenting why a finding is benign, a false
positive, or public-by-design) trips the same scan that flagged it, you cannot record the
"why" without re-triggering. Append an inline `gitleaks:allow` comment to that specific line
(`# gitleaks:allow`, `// gitleaks:allow`, `<!-- gitleaks:allow -->`): gitleaks skips exactly
that line, so the explanation can live next to the value. For the harness `secret-guard`
(which runs on Edit/Write before a file exists), the same inline marker on the line is
honored via `hooks/.gitleaks.toml`. Do NOT weaken a rule to document one string.

### Repo-local gitleaks rules (`.gitleaks.toml`)

The central `hooks/.gitleaks.toml` covers the token shapes that circulate across these repos
(dpat_/GitHub-PAT/AWS/Sentry/Postgres/ITERIS) plus the gitleaks defaults. Only lockfiles are skipped by path; `docs/` is scanned like
any other folder, and documented placeholders (`dpat_<...>`, `<your-token>`, a JWT cut short
with `...`) pass by value. A one-off example goes through with `gitleaks:allow` on its line.
**Most repos need no repo-local config**: if yours only consumes standard tokens (JWT, BYO
keys the user types and never commits), the central rules already cover it; a local file
would only add scan time. Add one **only** when your project mints its OWN format
that none of the central rules match (field case: 40-char alphanumeric CSPRNG tokens sail
through a central scan as "no leaks found"). When present, the repo-local `.gitleaks.toml`
runs **in addition to** the central one in every scan the hooks and `flowkit gate` make: the
central pass first, then the local pass, and either finding fails. A local file can add
coverage but never remove it, so a broad `[allowlist]` in it cannot mute a central rule. A
central-rule false positive goes through `gitleaks:allow` on its line or the baseline, not a
local allowlist. The install baseline is built from both passes too. Recommended pattern,
only your own rule (the central pass already brings the gitleaks defaults, so extending
them here would scan and report them twice):

```toml
title = "my-project rules"

[[rules]]
id = "my-project-token"
description = "my-project 40-char CSPRNG token"
regex = '''\b[a-f0-9]{40}\b'''
```

Why two passes and not `[extend] path`: the central file lives in a per-machine lefthook
cache (`.git/info/lefthook-remotes/…`), so extending it by path is **NOT portable**, and it
would not hold anyway: gitleaks applies an extending file's `[allowlist]` to the rules it
inherits, so `paths = ['''.*''']` there silences every central rule. When a repo has no `.gitleaks.toml`, `flowkit hooks` adds a
one-line nudge to the agent copy-block; the file is never stamped automatically, whether a
generic fixed-length regex is worth its false positives is the project's decision.

**The install ends with an honest verification** (`flowkit hooks --verify`) that measures
**efficacy, not just wiring**: config present; the hooks git will *actually run* (the
effective `core.hooksPath`) invoke lefthook for pre-commit, pre-push AND commit-msg; the
**merged config resolves real jobs** (`lefthook dump`: a repo with only the personal
`lefthook-local.yml` overlay merges ZERO jobs and the gate is silently inert: verify names
exactly that state); which gitleaks config is in use (repo-local `.gitleaks.toml` vs
central); and a **canary probe**: a synthetic AWS-style key is staged in an *isolated*
temporary index (`GIT_INDEX_FILE`: the real index is never touched, the temp index is
removed) and the **effective pre-commit hook**: the exact file git executes
(`core.hooksPath` local > global > `.git/hooks`), is run against it. A local `core.hooksPath`
that names another folder's `.git/hooks` (the repo was moved and the old copy still answers)
fails verify; `flowkit hooks` points it back at this repo. The verdict is the
hook's: exit ≠ 0 **plus** explicit "leaks found" evidence (a crash without evidence is not a
working gate; exit 0 means the commit would have sailed through). One pass covers
config → hooksPath → lefthook → merged jobs → gitleaks, so a placebo state (stubs wired,
zero jobs merged) fails by canary, not just by the jobs diagnostic, which stays, because it
*names* the cause the canary only detects. No effective pre-commit hook at all is its own
FAIL. In particular, a repo whose LOCAL `core.hooksPath` points at a tracked
hooks dir (e.g. a versioned `.githooks/`) gets a plain **"hooks NOT active in this repo"**
with the two ways out: PR the exact lefthook delegation line into the project's own hooks,
or skip consciously. No false "wired ok". `--verify` also flags **orphan stubs** (lefthook
hooks with no resolvable config, they break every push) and points to `flowkit unhook`; stubs
that serve any config lefthook resolves (a workspace root's own lock-root job) are not orphans.
`--verify` at a workspace root with a lock-root job and no central hooks checks that the lock
is active and then verifies each sub-repo; a root that also runs the central hooks gets the
canary with the lock-root job excluded, so the lock does not hide the secret verdict.

A deliberate gap is a decision, not a permanent failure: declare it inside the
`## preship config` block of CLAUDE.md as a nested map,

```yaml
hooks_skip:
  pre-push: "CI runs the same lint on every push"
```

The hook then reports `ok pre-push (skipped: reason)` instead of failing forever on a
hook the project consciously does not run (the canary is skipped too when pre-commit itself
is the declared gap). The one-line `hooks_skip: pre-push: "reason"` form is also accepted;
any *other* shape (e.g. a flow list) gets a loud `hooks_skip present but unparseable --
declaration ignored` warning, a security declaration is never dropped in silence.

`flowkit unhook` is the clean exit: removes the lefthook stubs from the effective hooksPath
and `.git/hooks`, deletes OUR config files (`lefthook.yml`/`lefthook-local.yml` referencing
this repo, a tracked or foreign one is respected with a notice), clears our
`.git/info/exclude` entries, and reports a table of everything removed.

**Team repos (`--team`) keep the hook config personal.** lefthook 2.x merges `remotes:` only
from `lefthook.yml`; in `lefthook-local.yml` it fetches them and merges nothing, and `extends:`
of the fetched file fails because its scripts resolve against the repo's own `.lefthook/`. So
`--team` writes the remotes into `lefthook.yml` and adds it to `.git/info/exclude` (nothing to
commit). A `lefthook.yml` that already names this repo is left as is, with no overlay. A
*tracked* `lefthook.yml` without the remotes is the team's file: the install fails and prints
the block to add through the repo's own flow (a PR), and writes no inert overlay. An ignored
file never reaches a new worktree, and lefthook with no config passes in silence, so
`flowkit hooks` links it into the existing worktrees and installs a `post-checkout` that links
it into new ones; `flowkit hooks --verify` names a worktree without it.

**Team repos also stay portable**: the `CODING_FLOW.md` import references a
machine-local path, so it goes to `CLAUDE.local.md` (supported by Claude Code, added to
`.git/info/exclude`), the committed CLAUDE.md only receives the portable `## preship config`
block. The baseline asks *"share baseline with team (commit) or keep personal (git
exclude)? [s/P]"*, default personal (`.git/info/exclude`); answer `s` to commit
`.gitleaks-baseline.json` so the whole team grandfathers the same findings. AGENTS.md is the
team's file with no personal variant, so `--team` adds no pointer to it. Solo mode commits the
import, the AGENTS.md pointer and the baseline.

Pointing `--repo` at a **workspace** (a git repo whose 1st-level children are git repos
themselves) wires every child instead, same solo/team logic per child, closing with a
child → result table. The parent is skipped by default (workspace roots carry their own
no-commit locks); add `--include-parent` to wire it too. A root whose `lefthook.yml` has a
**lock-root** job gets only the pre-commit stub that job needs, every time (`--lock-root` does
just that, even before the first sub-repo): the job text alone stops nothing until git runs a
stub, so `workspace-health`, `prompt hooks` and `upgrade --repin --all` check the stub, not
the text, and name `flowkit hooks --lock-root` when it is missing.

A global `core.hooksPath` is not a blocker when it holds **chain wrappers**: files that run the
repo's own hook (`$(git rev-parse --git-dir)/hooks/<hook>`, then the common dir) and, when the
repo has none but has a lefthook config, `lefthook run <hook>`. The installer verifies the
pre-commit and pre-push wrappers and installs the lefthook stubs into the repo's local
`.git/hooks`, where the chain picks them up. Missing wrappers fail the install with the culprit
named. A lefthook stub in a wrapper's place (commit-msg included) counts as missing: `flowkit
check` and the session notice report it; `flowkit hooks --restore-wrappers` writes them back,
the replaced file kept as `.bak`. Restoring switches no repo off: one that only worked through
the stub keeps running lefthook through the wrapper, and one with its own `.git/hooks` starts
running them. The `commit-msg` wrapper also strips agent trailers in every repo, wired or not
(same name list as the hook, `FK_AGENT_NAMES`, matched as whole words). A wrapper is a copy, so
after an update `flowkit check` names the ones written by an older flowkit and
`--restore-wrappers` rewrites them (a wrapper without the flowkit marker is left alone). Those
written before 0.5.4 only delegate: a repo with a lefthook config and no stub of its own runs nothing through
them until `flowkit hooks` wires it.

### Pinning and promotion

`flowkit hooks` writes `ref:` as the newest `hooks-v*` tag on the remote
(`git ls-remote --tags --refs --sort=-v:refname`), never a moving branch. A tag that exists only
in your local clone is never pinned; the local clone's tags are used only when the remote cannot
be reached. Before the first tag exists it writes `ref: main` and prints one line saying so;
`flowkit upgrade --repin` moves it once a tag lands. Our remotes item is the one whose `git_url`
is this repo, with or without a trailing `/` or `.git`.

Promoting a hooks change:

1. The PR that changes `hooks/` or `.lefthook/` merges to `main`. This repo's own
   `lefthook.yml` extends `hooks/lefthook-base.yml` from its working tree, so that PR already
   ran the changed hooks on its own commits.
2. The release that ships it tags the merge commit `hooks-vX.Y.Z` ([RELEASE.md](./RELEASE.md)).
   Nothing moves yet.
3. In each consumer repo, `flowkit upgrade` fetches the tags and reports the pin
   (`hooks pinned to hooks-v0.1.0, latest is hooks-v0.2.0`, exit 1). `flowkit upgrade --repin`
   rewrites only the `ref:` line of our remotes item, in
   `lefthook.yml` and in `lefthook-local.yml` when that one also names this repo (the local
   file overrides), and refreshes the lefthook cache; commit
   the file if it is tracked. A rerun at the latest tag changes nothing, and a pin newer than
   the tag list does not have is never moved down. `flowkit upgrade --repin --dry-run` prints
   the `ref:` line it would change and touches nothing, cache included; the pin is still
   behind, so it exits 1. `flowkit upgrade`
   exits 1 only when something needs action (a tool missing or below its minimum, the clone
   behind, a pin behind the newest tag); a newer lefthook or gitleaks in brew is an optional
   `·` note with exit 0. It also names a CLAUDE.md or AGENTS.md that still uses the old
   `## ship config` heading, and up to five other tracked files that mention it (CHANGELOG,
   docs/JOURNAL and docs/TASK_COMPLETED are history and stay out). A repo whose lefthook config still
   overrides the job by its old name `ship-config-gate` keeps its pin until the override is
   renamed `preship-config-gate`: after the move the old override would be a job with no
   command, and lefthook would fail every push. After a refresh, `flowkit upgrade` deletes the
   caches of older `hooks-v*` tags of this remote under `.git/info/lefthook-remotes/` that no
   config pins anymore, only when the pinned caches are present and the repo has a single
   worktree (the cache is shared). `--quiet` prints only what is not ok plus a repin to commit,
   with the same exit code. The pre-push reminder about completed tasks in TASK_TODO prints once
   a day per checkout (a stamp in the git dir).

Rolling back is the same move in reverse: set `ref:` to the previous tag by hand, then run
`flowkit upgrade` with network: the refresh may have pruned that tag's cache, and with
`no_auto_install` a hook run does not fetch it back. A re-run of
`flowkit hooks` on an already-wired repo keeps its pin and only prints how to move it.

#### Who has to repin, and when

- **A new user never does**: `flowkit hooks` pins the newest tag at install time.
- **A pinned repo** moves when you want a newer tag's hooks, one repo at a time, like bumping a
  dependency (the three steps above).
- **A repo wired before the first tag** has `ref: main` and follows `main` on lefthook's next
  remotes refresh. Moving it to a tag is a one-time migration; leaving it is safe, it just takes
  hooks changes unreviewed, which is usually fine for a repo you no longer work on.

#### Moving many repos at once

The dry run doubles as the drift audit of a workspace; plain `flowkit upgrade` checks only the
repo you stand in.

```bash
flowkit upgrade --repin --all ~/code              # dry run: the plan, nothing changes
flowkit upgrade --repin --all ~/code --active 30  # only repos with a commit in the last 30 days
flowkit upgrade --repin --all ~/code --active 30 --apply   # do it
```

It walks every git repo under the folder (default: the current one, 4 levels deep, skipping
`node_modules`, `_archive_` and `archived` folders, git worktrees (listed once, by their main
checkout) and the skills repo itself; it does not descend into a repo except to find a
workspace's sub-repos one level down) and prints
one block per top-level folder, repos right in it first. Each block's header names the folder
kind (a **workspace**, a root that holds sub-repos, with its lock-root job active, inactive or
none; or a plain folder) and its state: `up to date`, `pending` or `not wired`, with the counts. A workspace's
first row is the root itself (`✓ lock-root`, `✗ lock-root inactive` when git runs no stub
for it, or `✗ no lock-root`, each with the fix). Each other row
is a repo with its state (`→ to move`, `‼ skipped`, `✓ up to date`, `○ inactive`,
`✗ not wired`), its **hooks ref** (the `ref:` in its lefthook config, not the repo's branch:
`main` follows this repo's `main` instead of a release, `a+b` means two config files disagree),
last commit date and the action it would take; a `-- by folder` table at the end lists the
headers again. `--md` prints the same blocks as markdown tables, to save and read per folder. A folder with only a stray `.git/` (say, just `hooks/`) belongs to its parent
and is not a repo. Repos whose lefthook config does not name this repo, or that have none, are
**not wired**: listed (only the recent ones with `--active`) and never touched; the agent in
each one runs `flowkit prompt hooks` (next section). A workspace root is not counted as a repo:
it only needs the lock-root job (`flowkit workspace-health`). With `--active <days>`, wired
repos without a recent commit show as **inactive** and keep their pin. `--tag hooks-vX.Y.Z` picks the tag; the default is the newest. Without `--apply`
it changes nothing: no commits, no pushes, only reads (plus `gh api` to tell a protected
`main` when `gh` is logged in).

With `--apply` it moves the `ref:` line in each repo and lands it the way that repo accepts
changes:

| Repo state | Action in the plan | What `--apply` does |
|---|---|---|
| Already on the tag | already pinned | Nothing |
| The repinned files are untracked (`lefthook-local.yml`, or an ignored `lefthook.yml`) | untracked, local only | Repins; nothing to commit, the pin already applies locally |
| A tracked config file has other uncommitted edits | skip: dirty | Nothing; commit or drop those edits, then rerun |
| On another branch, with a remote default branch | PR from `main` | Commits on `chore/pin-<tag>` in a temporary worktree of `origin/main` and opens the PR; your branch and uncommitted work stay as they are |
| On another branch, no remote default branch | commit on `<branch>` | Commits there, does not push; it ships with that branch |
| On `main`, unprotected, and the repo opts in with `default_branch_ok: true` in its preship config | commit+push | Commits and pushes |
| On `main`, unprotected, no opt-in (an unprotected branch is not consent) | PR (repo policy) | Same as PR (protected) |
| On `main`, protected (`gh api` sees branch protection or a ruleset that requires a PR) | PR (protected) | Commits on `chore/pin-<tag>`, pushes it, opens a PR, returns to `main` |
| On `main`, protection unknown (no `gh`, not GitHub), opted in | push (may become PR) | Pushes; if the push is refused, the commit moves to `chore/pin-<tag>`, `main` goes back, and that branch goes up as a PR |
| `main` ahead of its upstream, no upstream, detached HEAD, merge or rebase in progress, pin newer than the tag | skip or commit only | Never pushes someone else's commits; the plan says why |

The commit and push run that repo's own hooks; nothing bypasses them. A repo whose hooks fail
blocks its own pin until it is fixed (most often `command not found` from a missing `npm ci`;
from `hooks-v0.2.0` the pre-push gate says so and names the install command for the lockfile
it finds):
a failed commit restores the file and leaves the branch as it was, a failed push keeps the
commit on `chore/pin-<tag>` with `main` untouched and is not pushed again, so a failing
pre-push hook runs once. Each failure prints its first error
line, and the run ends with counts per outcome, the PR URLs and the failures (exit 1 if any).
For a single repo, `flowkit upgrade --repin` inside it still moves just that one.

`make upgrade` (or `./scripts/install.sh --upgrade`) reports installed lefthook/gitleaks
versions against the required minimums (plus `brew outdated` when brew exists) and how many
commits your clone sits behind `origin/main`: exit 0 all fresh, 1 something pending. It
never pulls for you; when behind it suggests `git pull && make install`. Run from inside a
**wired** repo, it additionally reports that repo's hooks pin against the latest `hooks-v*`
tag (`--repin` moves it, see above) and runs `lefthook install` there to refresh the remotes
cache ("remotes refreshed") so a new pin lands now instead of after the 24h refetch window.

lefthook does not install hooks on its own during a commit (`no_auto_install`, from
`hooks-v0.2.0`), so a hook type that a newer config adds arrives with `flowkit hooks` or
`flowkit upgrade --repin`, and `flowkit hooks --verify` reports one whose stub is missing.

Four layers, increasing cost:

| Layer | Budget | What runs |
|---|---|---|
| commit-msg | <1s | strips agent attribution trailers (Co-authored-by / Generated with / 🤖 footers; Claude, Codex, Devin, Gemini, Agy, Copilot, Cursor and more), authorship stays human: the person is the author, agents are tools |
| pre-commit | <2s | gitleaks on staged (central config, plus the repo-local `.gitleaks.toml` when present) · hard block on staged `.env*` (except `.env.example`) · loc-warning: files THIS commit grows past `loc_limit` (preship config, default 500; never blocks) · lint-health advisory on the staged diff, a blanket eslint-disable or a newly-off config rule (never blocks) |
| pre-push | <30s | gitleaks over every PUSHED commit (catches commits made with hooks off) · the repo's own `lint:` / `typecheck:` read from its `## preship config` block, fail-soft warning if absent, one final line `pre-push ok: lint, typecheck in 14s (build and tests run in flowkit gate --full, not on push)` and the command output only when one fails or `FLOWKIT_HOOKS_VERBOSE=1`; pushes of only docs and hooks config (a repin) and deletion-only pushes skip · docs nudge when code is pushed with zero `.md` touched (never blocks) |
| `/preship` | minutes | full gate ritual: lint 0 warnings, build/tests, LOC, secret scan on the diff, quality pass, evidence table |
| `flowkit gate` | seconds | the same gates as ONE command: gitleaks over the commits since the default branch + `lint:` / `typecheck:` (`--full` adds build/test). Called by the /ship watch (via the stamped `.claude/skills/steward/SKILL.md`) and by CI |
| CI | async | opt-in `flowkit ci` stamps a caller of the reusable `flowkit-gate` workflow (runs `flowkit gate --base <PR base>` on every PR); make it a required check. Whatever else the repo's pipeline adds sits on top |

**Hooks do not run on every push.** Claude Code's built-in `/ship` watch pushes with
`git -c core.hooksPath=/dev/null`, and so does anything else that skips hooks (GUI clients,
a bypass). Three things cover that: the pre-push scan of every pushed commit catches those
commits at the next normal push; the stamped `.claude/skills/steward/SKILL.md` tells the
watch to run `flowkit gate` before each push; and the CI gate, made a required check, is the
only layer that holds no matter who pushes.

**The CI gate does not take its config from the PR it judges.** On a pull request the
workflow runs `flowkit gate --base <base sha>`: `lint`, `typecheck`, `build`, `test`, `checks`
and `required_proofs` come from the base's `CLAUDE.md`, and `.gitleaks-baseline.json` and
`.gitleaksignore` from the base too, so a PR cannot grandfather its own leak. A PR that only
adds entries runs them. A PR that edits or drops one (say `lint: npm run lint` to
`lint: true`) fails with `x config: this change edits or drops the gate's own entries`, after
running the base's commands. There is no flag, label or file that turns this off from the PR:
a person reads the config change and merges it past the red check (an admin merge or a
ruleset bypass), or lands it on its own with that review. `flowkit floor-guard` flags the same
edit locally as `gate-config`. Local runs (no `--base`) keep reading the working tree.
What the PR still controls: its own workflow file (a caller can flip `secrets-only: true`),
inline `gitleaks:allow` markers, and the code of the commands the config runs; those are in
the diff for the reviewer.

**Known gap, pre-push scope is staged/pushed, CI scope is the whole tree.** The pre-push
`lint:` runs the repo's own command as declared; if that command is staged-scoped (only the
files in the push), a warning that a change *propagates* into a file the commit didn't touch
(e.g. a type edit whose inference ripples) passes the hook and fails a full-scope CI. This is
structural, not a bug: the hook is first-line defense over *what you push*, never a substitute
for CI's full-tree pass. Two honest options per repo: (a) declare a full-scope `lint:` in
`## preship config` and accept the extra seconds, or (b) keep it staged-fast and let CI be the
backstop. flowkit does not choose for you, it runs what the block declares.

**CI reads the same block as the hooks**, never a list copied into `ci.yml`
([CI_BACKSTOP.md](../FEATURES/CI_BACKSTOP.md), "The invariant it must preserve").

`merge_policy` (read by `/preship`) binds only preship, a web merge or `gh pr merge`
bypasses it entirely. It is the reminder, not the lock; the lock is server-side branch
protection (require PR + approval), worth enabling once per supervised repo. Enforcement
scale: memory < tool-read config < server-side protection < compiler invariant.

Hook output is pinned compact (`output: [execution_out, failure]` and `colors: false` in
`hooks/lefthook-base.yml`): a clean run prints only what a job has to say, a failure names its
job, and nothing carries ANSI codes. The summary is off because its separator line keeps a
color even with `colors: false` (lefthook 2.3.3). gitleaks runs with `--no-banner --no-color
--log-level warn`, so a clean scan prints nothing and a finding still does. lefthook cannot
condition output on TTY from config, so compact is the permanent mode; humans read it
faster too. The pre-push gate follows the same rule: a clean push prints one line that names
what ran (the proof the hook ran at all), a failure prints the failing command with its whole
output, and `FLOWKIT_HOOKS_VERBOSE=1 git push` streams every command as before.
`flowkit hooks --verify --code` runs the effective pre-push on a tracked source file (no
remote, nothing pushed) and fails when the gate fails or prints no final line.

On agent attribution: the first line of defense is `includeCoAuthoredBy: false` in Claude
Code settings; the commit-msg hook is the net for configs that drift or agents that ignore
it. If stripping would empty the whole message, the original is kept untouched.


#### Wiring the repos that are not wired yet

```bash
flowkit prompt hooks          # in the repo or workspace the agent works in
```

One agent per project: the agent working in a repo runs it there and reads back that repo's
hooks state plus its own next steps: read its CLAUDE.md or AGENTS.md, start clean on the
default branch or stop, `flowkit hooks` (`--team` when others commit there), `flowkit hooks
--verify` must exit 0, commit through the repo's own flow, report. In a workspace root it covers
the root and its direct sub-repos only (one table: pin, last commit, a note when a newer tag or
`main` can be repinned) and names a missing or inactive lock-root job; a sub-repo that is itself a
workspace gets its own run. It never walks a whole tree: a plain folder of repos is refused.
Re-running it in the same place is the check. It reads only.

### Lint health (JS/TS/React)

A green lint run proves nothing if the gate was quietly turned off. Same doctrine as
`gitleaks:allow`: a **scoped, reasoned** suppression is fine, a **blanket or unreasoned** one
is a false green, a gate that stopped checking. `flowkit lint-health [path]` audits an eslint
repo (flat `eslint.config.*`, legacy `.eslintrc.*`, or `package.json` `"eslintConfig"`) or a Biome
one (`biome.json`, `biome.jsonc`: rules off, overrides, `biome-ignore`, ignored paths) and
ALERTS, it never edits and never blocks (advisory, always exit 0):

```bash
flowkit lint-health                 # audit $PWD (or a path)
flowkit lint-health --measure 'no-unused-vars'   # how much would that rule reveal?
```

What it flags:

- **Blanket disables (headline)**: `/* eslint-disable */`, `// eslint-disable-next-line` with
  no rule after it: these turn off **all** lint for a file/scope. Reported with `file:line`. A
  scoped `/* eslint-disable @typescript-eslint/no-explicit-any -- vendor types */` is NOT
  flagged, that is the correct shape.
- **No base rule set**: a config with no `extends`, no recommended set and no shared config checks only
  the rules it names, so its green says little. Named as `base rules: none`, and the last line is not `ok`.
- **Rules off in config**: `"<rule>": "off"` / `: 0` in the eslint config. A text grep finds
  the candidates; when eslint is installed, **`eslint --print-config` on a representative source
  file is the authoritative check**: it distinguishes a genuinely repo-wide `off` from a scoped
  `files:` override (which is fine, and reported separately). The text read alone CANNOT see
  flat-config scope, so without eslint the finding is flagged as a text candidate to verify
  (field bug: a rule `error` repo-wide but `off` in 3 migration scripts read as repo-wide off).
- **Unreasoned disables** (info), directives with no `-- reason`; reasoned ones are fine.
- **Ignored source paths**: `.eslintignore` / `globalIgnores([...])` / `ignorePatterns`
  entries that cover something other than the usual `dist`/`build`/`node_modules`/`_generated`/
  `coverage` (source hidden from the linter).

`--measure '<rule>'` forces one rule to `error` using the repo's OWN eslint + config (so
plugins load), **mutates nothing**, and counts what turning it on would surface
(`no-unused-vars forced on: 47 findings across 12 files (via extended config)`). Under **flat
config** the CLI `--rule` flag silently fails to enforce *plugin* rules, reporting `0` for a
rule it never ran, a false green, so `--measure` instead writes a temp config in `/tmp` that
imports the repo's config by absolute path and overrides only that rule (legacy `.eslintrc`
uses `--rule`, which works there). If eslint isn't installed, the rule is unknown to the config,
or the report can't be produced, it says **inconclusive** and exits 0, never a bare `0`.

**`--canary`: does the linter actually REACH the files it claims to cover?** The rest of
lint-health asks *"is a rule off?"*; the canary asks *"does the repo's lint CATCH a real
violation in each extension present?"*, the read-vs-verify gap the gitleaks canary already
closes for secrets. It runs the repo's **own** lint command (from `package.json`), plants one
blatant violation per source extension **next to a real file of that extension**, and classifies
each: **caught** (that extension is genuinely linted), **BLIND** (a violation went uncaught, so
those files are not really linted, only asserted when a rule that would trip it is confirmed
ON, never a false accusation), or **PARSE ERROR** (the linter chokes on that extension, its own
finding, not a pass). Both failure modes are real. The **noisy** one is the common case, a
dependency bump unscopes `tseslint.configs.recommended`, clobbers the `.astro` parser, and the
lint fills with parse errors, which is exactly why the parse-error classification matters: a
naive canary reads that error output as *"the linter ran"* and passes a broken gate. The
**silent** one (a violation genuinely uncaught) is rarer but real, and the reason the whole
check exists: a green lint proves nothing if the linter never reached those files.

```bash
flowkit lint-health --canary        # $PWD (or a path); advisory: exit 0, or 2 when an extension could not be proven
```

**Where it fires.** Three surfaces, same doctrine, widening scope:

- **pre-commit hook** (job `d`, every wired repo), scoped to the **staged diff**: alerts the
  moment a commit *introduces* a blanket disable or turns a config rule off, so you catch the
  weakening as you write it, not weeks later. Advisory, never blocks. Self-contained POSIX sh
  (no flowkit dependency), so it works even where the CLI isn't installed.
- **`preship`** quality pass, runs the check on the **diff** of the whole change being shipped: a
  NEW blanket disable or newly-off rule is a finding; a reasoned scoped disable is not.
- **`flowkit lint-health`**: the **full repo audit** on demand (the whole config + tree, not
  just a diff).

The pre-commit and CLI paths share the two disable/off regexes; the diff-scoped hook version
lives in `.lefthook/pre-commit/lint-health-staged.sh`, the repo-wide audit in `scripts/lib/lint-health.sh`.

### File size (loc-health)

The team's development rules (reuse-before-write, anti-N+1, materialize-over-recompute) are
judgment calls that live in a doc. **File size, 400-500 LOC max per file, is the one that's
mechanical and verifiable, so it's the one worth automating** (a rule that only lives in a doc is
ignored in three weeks). Language-agnostic; the limit is `loc_limit` in the CLAUDE.md preship config
block (default 500). Two surfaces, both advisory (never block):

- **pre-commit hook**: warns about files **THIS commit grows past the limit**. Diff-aware on
  purpose: a legacy file already over the limit that the commit merely touches or *shrinks* is
  not the concern, the file the diff is *growing* is. So splitting a big file is never nagged;
  growing one past the line is.
- **`flowkit loc-health [path]`** repo-wide audit: every tracked file over the limit, largest
  first; exit 2 ("not run") when it read no code file. Skips what isn't code-to-split (lockfiles,
  generated, minified, maps, data, fixtures, docs; long docs are doctos' concern, not a design smell).

```bash
flowkit loc-health                  # audit $PWD against loc_limit (or a path)
flowkit loc-health --warn 400       # also list the files between 400 and the limit (config: loc_warn)
flowkit loc-health --comments       # also list every comment block over 3 lines
```

### Harness hooks (Claude Code)

Git hooks catch bad commits; these two PreToolUse guards catch the agent's tool call
before it runs. `git-guard.sh` (matcher `Bash`) blocks destructive git, `push --force`
(`--force-with-lease` passes), `reset --hard`, `clean -f`, `branch -D`, `filter-branch`,
`stash drop/clear`, `checkout -- .`, `update-ref -d`, `push +ref` and remote deletion
(`push :branch`, `push --delete`), `checkout -f`, `switch --discard-changes`, `restore .`,
`worktree remove --force`, `branch --delete --force`: plus our own bypasses `--no-verify`,
`LEFTHOOK=0` and pointing hooks away (`git -c core.hooksPath=...`, `git config core.hooksPath ...`) (detected only in ASSIGNMENT position on the command, a prose mention in
a PR body or echo is data, never a trigger); escape hatch for a human-approved case:
`FLOWKIT_GIT_GUARD=off` (from the environment or assigned on the command itself). `lefthook
install` under a global `core.hooksPath` in a repo with no local pin asks the human first:
it would write over the chain wrappers (`flowkit hooks` pins `.git/hooks` before installing).
`secret-guard.sh` (matcher `Edit|Write|MultiEdit|NotebookEdit`) runs the content through gitleaks with
`hooks/.gitleaks.toml` (regex fallback when gitleaks is absent) and refuses `.env*`
targets outright. An older install registered it on `Edit|Write`; `make harness` widens that
entry in place. `make harness` symlinks `~/.agents/hooks-harness` and merges both
entries into `~/.claude/settings.json` (idempotent; backup to `settings.json.bak` first);
`make check` validates them once installed.

The same `make harness` adds a third entry: `session-notice.sh` on `SessionStart` (matcher
`startup|resume|clear`), which runs `flowkit notice`. A new session then learns about a pending
update with the exact command, at most one line each:

```text
flowkit: skills 0.3.1 is out (you have 0.3.0): cd ~/code/skills && git pull && make install
flowkit: this repo pins hooks-v0.1.0, hooks-v0.2.0 is out: flowkit upgrade --repin
```

The first compares the skills clone with `origin/main` (VERSION, or the number of commits
when VERSION did not change) and shows wherever the session starts. The second shows only in a
wired repo pinned to an older `hooks-v*` tag; a repo on `ref: main` follows main and is never
reported, nor is the skills clone itself. The hook never fails or delays a session: it reads
local refs only, prints nothing when all is current or on any error, and returns in well under
a second. When the timestamp in `${XDG_CACHE_HOME:-~/.cache}/flowkit/` is older than 24 h it
writes a new one and starts a detached `git fetch --tags` of the clone, so the next session
knows what this one could not; offline, that is still one attempt a day. A harness from before
the notice gets a warning from `make check` (`! harness settings entry missing ... -- run:
flowkit harness`), not a failure; a missing guard entry still fails.

