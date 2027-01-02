# flowkit internals

Why the code is shaped the way it is. The code keeps one-line pointers here; the history
of how each decision was reached lives in the PRs and `docs/JOURNAL/`.

## Module map

`scripts/install.sh` parses the mode and flags, sources these modules and dispatches.
`bin/flowkit` only maps subcommands to installer flags.

| Module | Owns |
|---|---|
| `lib/util.sh` | output helpers, versions, constants, shared git plumbing |
| `lib/chain.sh` | skills symlink chain (sync / check / prune), FLOW and `~/bin/flowkit` links |
| `lib/repo-wire.sh` | `--repo`: wire the central hooks into a repo or a workspace of repos |
| `lib/stamp.sh` | per-repo stamps: gitleaks baseline, FLOW import, steward file |
| `lib/stamp-shipconfig.sh` | the `## preship config` block: stack detection, template, parsing |
| `lib/verify.sh` | `--verify`: effective hook state plus the canary panel |
| `lib/lifecycle.sh` | `--unhook`, `--about`, `--harness`, `--upgrade` |
| `lib/notice.sh` | `--notice`: the SessionStart update notice; the clone-behind check shared with `--upgrade` |
| `lib/repin-all.sh` | `--upgrade --repin --all`: plan and apply the hooks pin move across every repo under a folder; the remotes cache refresh shared with `--upgrade` |
| `lib/prompt.sh` | `--prompt hooks`: one repo, or one workspace and its direct sub-repos: hooks state and the agent's next steps; reuses the repin-all classifier. `--prompt tools` runs `lib/tools_scan.py` (`python3 -I`) |
| `lib/tools_scan.py` | `--prompt tools`: reads each agent's local sessions whose cwd is inside the repo, read-only: Claude `~/.claude/projects/<slug>*/**.jsonl` (Bash, Write; tool_result text with `FAIL` for test failures), Codex `~/.codex/{sessions,archived_sessions}` (session_meta cwd; function_call and exec `cmd:`; function_call_output with `FAIL`), opencode `~/.local/share/opencode/opencode.db` (session.directory; bash and write parts), agy `~/.gemini/antigravity*/conversations/*.db` (workspace URI; `CommandLine`/`TargetFile` JSON inside the step protobuf; the IDE's `.pb` files are encrypted and only counted), Devin `~/Library/Application Support/Devin/User/acp-messages/*.db` (meta cwd; command fields). SQLite opened `immutable=1`. `FLOWKIT_AGENT_HOME` replaces `$HOME` for tests. `lib/shell_words.py` reads each call once (quotes, comments, escapes, heredocs, `$(...)`, `bash -c`) and gives its commands to the other two. `lib/script_signals.py` finds the temp scripts each command of a call starts or writes with a heredoc, and what they read (a tracked module, a URL, a database file): 3+ scripts with other names on one source are a `temp scripts` row. `lib/session_signals.py` keys narrowed test runs (a runner at the start of a command segment with a test file, a go package or a name filter; never a whole suite, a heredoc body, or a test looped in one session) and failing tests (pytest, vitest, go, cargo; a bare jest `FAIL` line is file level); a failure counts in 2+ sessions only |
| `lib/lint-health*.sh`, `lib/lint_biome.py`, `lib/loc-health.sh` | the advisory audits |
| `lib/deps-scan.sh` + `lib/deps_scan.py`, `deps_locks.py`, `deps_build.py` | `--deps-scan`: manifests, package-lock and pnpm-lock read offline, app-cost signals from source; `python3 -I`; never installs or calls the network (exit 0/1/2) |
| `lib/workspace-health.sh` | `--workspace-health`: root repo vs the sub-repos cloned in it: ignore, repos.txt, allowlist, lock-root, map, per-repo state (exit 0/1/2) |
| `lib/workspace-init.sh` | `--workspace-init`: writes the missing files of `templates/workspace/`, installs the lock (`wire_root_lock`) and runs `lock_root_canary` (exit 0/1) |
| `lib/text-scan.sh` + `lib/text_scan.py` | `--text-scan`: one file or stdin, EN/ES; word tiers and structure frames read from the ```` ```tiers ```` and ```` ```structures ```` blocks in `skills/humanize/references`; `python3 -I` (exit 0/1/2; 1 follows humanize's precision rule) |
| `lib/docs-health.sh` | `--docs-health`: tracked Markdown vs the tree: broken relative links, ignored docs/, missing make targets, code blocks in CLAUDE.md/AGENTS.md; tools folders their README misses as notes (exit 0/1/2) |
| `lib/ui-scan.sh` | `--ui-scan`: read-only sign scan for the ui-review skill; also holds `_scan_args` and `_scan_emit` (flags, stable ids, ignore file) shared with ios-scan (exit 0/1/2) |
| `lib/ui-checks.sh`, `lib/ui_tokens.py` | the ui-scan passes that need more than one line: focus styles and scrollers across a stylesheet, hover-only content, custom widgets, untitled routes, contrast between color variables |
| `lib/ios-checks.sh` | The perl `ios-scan.sh` runs: `#if DEBUG` tracking, the render path of a view (IOS-12), credentials, ATS and mocks (IOS-29), and extension targets read from `project.yml` or `.pbxproj` against their own privacy manifest (IOS-07) |
| `lib/ios-scan.sh` | `--ios-scan`: read-only source scan for the ios-review skill: rule tables for app Swift and for CI config (Makefiles, scripts, workflows), one perl pass over app Swift, one JSON read of string catalogs, plus manifests and plists; never builds (exit 0/1/2) |
| `lib/ios-compare.sh` | `--ios-compare`: read-only comparison of a template and its apps (or sibling apps) for the ios-review BLUEPRINT and WORKSPACE modes: tooling units, convention enforcement, ios-scan hits per repo, hashed Swift files (exit 0/1/2) |
| `lib/screen-map.sh` + `lib/screen_map.py` | `--screen-map`: routes, edges and graph checks for the screen-map skill (`screen_routes.py`, `screen_edges.py`, `screen_graph.py`; `screen_observe.mjs` when Playwright is already installed). `python3 -I` (exit 0/1/2) |
| `lib/design-health.sh` | `--design-health`: read-only DESIGN.md check for the design-guide skill; contrast in `design_contrast.py` and `css_color.py`, which ui-scan shares (exit 0/1/2) |
| `lib/changelog.sh` | `--changelog`: read-only release status for the changelog skill (exit 0/1/2) |
| `lib/janitor.sh` | `--janitor`: read-only worktree and branch audit; one `for-each-ref` pass, PR state from `gh`, recent agent sessions from transcripts (exit 0/2) |
| `lib/floor-guard.sh` | `--floor-guard`: diff-scoped check that a branch does not lower the bar (exit 0/1/2) |
| `lib/ci.sh` | `--ci`: stamp the caller of the reusable gate workflow |
| `.lefthook/<hook>/*.sh` | the hook jobs, served to consumers from the remote clone |
| `.lefthook/lib/common.sh` | the one copy of the preship-config parser, gitleaks config and invocation, default branch, `.env` template list, LOC skip list and the code-line counter (`fk_code_lines`); sourced by the hooks, `scripts/gate.sh`, `install.sh` and secret-guard |

Skills chain: `~/.claude/skills/<name> -> ~/.agents/skills/<name> -> <repo>/skills/<name>`.

## Canary panel (verify)

- **A panel, not one shape.** A repo-local `.gitleaks.toml` runs after the central config,
  never instead of it, so it cannot drop a central rule. What can: a central config missing
  from the hooks clone, one that lost a custom rule or `useDefault`, or a hook that stopped
  running. Each of those keeps blocking some shapes while silently missing others, so the
  panel has one shape per central custom rule plus one default-ruleset shape.
- **The github-pat rule has no shape.** A `ghp_` value also matches gitleaks' own default
  rule, so it cannot tell the custom rule from the default one.
- **Fragments, never literals.** This repo scans its own source; a secret-shaped literal would
  be blocked by the gate the panel probes.
- **Deterministic values.** Random draws hit gitleaks' generic-api-key stopword filter about 1%
  of the time and read as a regression (`docs/FEATURES/CANARY_DETERMINISM.md`). The postgres
  host avoids `example` / `placeholder`, which are allowlisted.
- **Judged by the real hook.** Each shape is staged in its own temp index (`GIT_INDEX_FILE`)
  and the verdict comes from the pre-commit hook git would run (local hooksPath, then global,
  then `.git/hooks`), never from a direct scanner call. The user's index is never touched.
- **Warm-up run.** The first run fetches the remotes cache and can execute just-fetched jobs
  even when the steady-state merge is empty, so one throwaway run comes first.
- **Shapes run one at a time.** Running them in parallel halved `--verify` (5.3 s to 2.7 s)
  but is unsafe: a staged canary file is missing from the work tree, and lefthook's pre-commit
  writes it there while its jobs run and removes it after. Concurrent runs race on that: in 2 of
  4 measured runs the panel's secret-shaped files were left behind in the work tree (#264).
- **Cleanup survives a kill.** A verify killed mid-hook can leave the temp index and a canary
  file in the work tree (the hook dies on its closed output pipe before restoring). The probe has
  one exit point that sweeps both, an INT/TERM trap (130/143) does the same and then restores the
  caller's traps, and every run first sweeps what a SIGKILLed run left, skipping the index and
  lock of a verify still alive and never touching a tracked file.

## Hook wiring

- **Displaced hooks are surfaced, not chained.** `lefthook install` moves a pre-existing
  `.git/hooks/<hook>` to `<hook>.old` and never runs it. Appending the old hook to the stub
  would make its exit code final, so an `exit 0` hook would let a blocked secret through.
  verify fails until the repo resolves it.
- **Local hooksPath pin.** lefthook 2.x reads a global `core.hooksPath` directly, installs
  there, clobbers the chain wrappers and never writes the checksum, so every run retries the
  sync and reprints a ~30-line warning. A local pin beats the global one.
- **husky.** git runs `.husky/_/<hook>`, a stub that sources `h`, which runs `.husky/<hook>`,
  where flowkit's delegation line lives. verify follows that one level; reading only the stub
  reported a working gate as inactive.

## lint-health

- **Text grep proposes, eslint decides.** A text read finds `"rule": "off"` anywhere but cannot
  tell repo-wide from a scoped `files:` override, so `eslint --print-config` on one real source
  file (not a test or migration) is authoritative.
- **`--measure`** forces a rule on and counts findings, mutating nothing. Under flat config the
  CLI `--rule` flag silently skips plugin rules (a false 0), so a temp config extends the repo's
  config by absolute path. Any failure is reported as inconclusive, never as 0.
- **`--canary`**, four traps:
  1. run the repo's own lint command, never a synthetic eslint call;
  2. plant one violation per extension present, next to a real file of that extension;
  3. call it blind only when a rule that would catch it is actually on;
  4. a parse error is its own finding, not proof the lint ran. This is the common failure:
     a dependency bump unscopes a preset, clobbers a parser and the output is full of parse
     errors, which a naive canary reads as "the linter ran".
