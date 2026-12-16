# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/REPO_DIR/INSTALL/FLOWKIT come from 00-helpers.sh via the runner
# ── verify and unhook in the field: --verify, unhook, --team portability, stack-aware
# ship config, baseline context labels, published-site guard ──

if command -v lefthook >/dev/null 2>&1 && command -v gitleaks >/dev/null 2>&1; then
  FF_GCFG="$TMP/ff-gitconfig"; : > "$FF_GCFG"
  git config --file "$FF_GCFG" core.excludesFile "$TMP/ff-global-ignore"

  run_ff() { # isolated env, everything into $TMP; args = install.sh args
    # the canary panel is 90-gitleaks-scope's subject; one shape keeps the real hook path here
    FLOWKIT_CANARY_SHAPES=1 AGENTS_SKILLS_DIR="$TMP/ff-agents" CLAUDE_SKILLS_DIR="$TMP/ff-claude" \
      GIT_CONFIG_GLOBAL="$FF_GCFG" bash "$INSTALL" "$@" \
      > "$TMP/out.log" 2> "$TMP/err.log" < /dev/null
  }

  # ── (1) verify on a healthy wired repo: PASS, exit 0, install closes with it
  FFOK="$TMP/ff-ok"
  make_repo "$FFOK"
  if run_ff --repo "$FFOK"; then
    # the console alone should show the cause: a bare "report missing" makes the
    # reader open the fixture log to learn which of three lines was absent
    ff_missing="$(missing_lines "$TMP/out.log" \
      "-- verify: PASS" \
      "ok pre-commit: effective hooksPath invokes lefthook" \
      "ok gitleaks:")"
    if [ -z "$ff_missing" ]; then
      ok "install closes with the effective-state verification (verify: PASS)"
    else
      nope "install did not close with a real verify report -- missing:$ff_missing (see $TMP/out.log)"
      grep -nE "^(x |- canary|-- verify)" "$TMP/out.log" | sed 's/^/    /'
    fi
  else
    nope "healthy wire for the verify fixture exited non-zero"
  fi
  if ( cd "$FFOK" && GIT_CONFIG_GLOBAL="$FF_GCFG" "$FLOWKIT" hooks --verify ) \
       > "$TMP/ff-fk-verify.log" 2>&1 \
     && grep -q -- "-- verify: PASS" "$TMP/ff-fk-verify.log" && grep -q "ok config:" "$TMP/ff-fk-verify.log"; then
    ok "flowkit hooks --verify: dispatches to the effective-state check, exit 0"
  else
    nope "flowkit hooks --verify: dispatch failed (see $TMP/ff-fk-verify.log)"
  fi

  # ── (1) verify on a repo with LOCAL tracked hooksPath (trs .githooks case):
  # stubs in .git/hooks are dead code -> NOT active, exit 1
  FFTRK="$TMP/ff-tracked-hp"
  make_repo "$FFTRK"
  mkdir -p "$FFTRK/.githooks"
  printf '#!/bin/sh\n# project-owned hook\nexit 0\n' > "$FFTRK/.githooks/pre-commit"
  chmod +x "$FFTRK/.githooks/pre-commit"
  git -C "$FFTRK" add .githooks
  git -C "$FFTRK" -c user.email=t@t.t -c user.name=t commit -q -m "versioned hooks"
  git -C "$FFTRK" config core.hooksPath .githooks
  run_ff --repo "$FFTRK" || true   # wiring is honest but exits 0 (conscious-skip path)
  if run_ff --repo "$FFTRK" --verify; then
    nope "--verify: tracked-hooksPath repo (stubs never invoked) must exit 1"
  elif grep -q "hooks NOT active" "$TMP/out.log" \
       && grep -q -- "-- verify: FAIL" "$TMP/out.log"; then
    ok "--verify: tracked hooksPath -> hooks NOT active, exit 1"
  else
    nope "--verify: exit 1 but NOT-active report missing (see $TMP/out.log)"
  fi

  # ── (2) published-site guard: docs/CNAME degrades the /doctos recommendation
  FFPUB="$TMP/ff-published"
  make_repo "$FFPUB"
  mkdir -p "$FFPUB/docs"
  printf 'example.com\n' > "$FFPUB/docs/CNAME"
  # a fence in CLAUDE.md: the /doctos guidance travels ATTACHED to the fence
  # finding (a standalone second line used to duplicate it)
  # shellcheck disable=SC2016  # backticks are literal markdown fences
  printf '# CLAUDE.md\n\n```js\nconsole.log(1)\n```\n' > "$FFPUB/CLAUDE.md"
  if run_ff --repo "$FFPUB"; then
    hits="$(grep -ic "indings only -- docs/ is a published site, do NOT reorganize; fix in place" "$TMP/out.log" || true)"
    if grep -q "PUBLISHED SITE" "$TMP/out.log" && [ "$hits" -eq 1 ]; then
      ok "published site: guard note + /doctos guidance attached once (no dupe)"
    else
      nope "published site: guard missing or duplicated (hits=$hits, see $TMP/out.log)"
    fi
  else
    nope "published site: install exited non-zero"
  fi

  # ── (3) --team portability: FLOW import in CLAUDE.local.md (excluded), never
  # in the committed CLAUDE.md; baseline defaults to personal (git exclude)
  FFTEAM="$TMP/ff-team"
  make_repo "$FFTEAM"
  if run_ff --repo "$FFTEAM" --team; then
    ff_excl="$FFTEAM/.git/info/exclude"
    if ! grep -qF '@~/.agents/skills/CODING_FLOW.md' "$FFTEAM/CLAUDE.md" 2>/dev/null \
       && grep -qF '@~/.agents/skills/CODING_FLOW.md' "$FFTEAM/CLAUDE.local.md" \
       && grep -qxF "CLAUDE.local.md" "$ff_excl"; then
      ok "--team: FLOW import lives in CLAUDE.local.md + .git/info/exclude, CLAUDE.md stays portable"
    else
      nope "--team: FLOW import leaked into CLAUDE.md or exclude entry missing"
    fi
    if grep -q "^## preship config" "$FFTEAM/CLAUDE.md"; then
      ok "--team: committed CLAUDE.md still gets the portable '## ship config' block"
    else
      nope "--team: ship config block missing from CLAUDE.md"
    fi
    if grep -qxF ".gitleaks-baseline.json" "$ff_excl" \
       && grep -q "baseline personal" "$TMP/out.log"; then
      ok "--team: baseline defaults to personal (.git/info/exclude), choice reported"
    else
      nope "--team: baseline personal default or exclude entry missing (see $TMP/out.log)"
    fi
    if grep -qxF "lefthook.yml" "$ff_excl" && [[ ! -f "$FFTEAM/lefthook-local.yml" ]]; then
      ok "--team: the remotes live in a personal lefthook.yml (excluded), no inert lefthook-local.yml"
    else
      nope "--team: remotes not in an excluded lefthook.yml (see $TMP/out.log)"
    fi
  else
    nope "--team portability: install exited non-zero"
  fi

  # ── (3b) rename + every agent: an old FLOW import is renamed in place, AGENTS.md
  # gets one pointer line, a re-run adds nothing; --team leaves AGENTS.md alone
  FFREN="$TMP/ff-rename"
  make_repo "$FFREN"
  printf '# Fixture\n\n@~/.agents/skills/FLOW_CLAUDE.md\n' > "$FFREN/CLAUDE.md"
  printf '# AGENTS.md\n' > "$FFREN/AGENTS.md"
  ff_ptr="Session and PR rules for every coding agent: read ~/.agents/skills/CODING_FLOW.md and follow it."
  if run_ff --repo "$FFREN" && run_ff --repo "$FFREN" \
     && [[ "$(grep -cxF '@~/.agents/skills/CODING_FLOW.md' "$FFREN/CLAUDE.md")" -eq 1 ]] \
     && ! grep -qF 'FLOW_CLAUDE' "$FFREN/CLAUDE.md" \
     && [[ "$(grep -cxF "$ff_ptr" "$FFREN/AGENTS.md")" -eq 1 ]] \
     && [[ "$(readlink "$TMP/ff-agents/FLOW_CLAUDE.md")" == "$REPO_DIR/CODING_FLOW.md" ]]; then
    ok "FLOW rename: old import renamed in place, one AGENTS.md pointer, old hub name still served"
  else
    nope "FLOW rename: import not renamed, pointer missing or duplicated, or old hub link gone (see $TMP/out.log)"
  fi
  FFTAG="$TMP/ff-team-agents"
  make_repo "$FFTAG"
  printf '# AGENTS.md\n' > "$FFTAG/AGENTS.md"
  if run_ff --repo "$FFTAG" --team && [[ "$(cat "$FFTAG/AGENTS.md")" == "# AGENTS.md" ]] \
     && grep -q "other agents get no FLOW pointer here" "$TMP/out.log"; then
    ok "--team: the team's AGENTS.md is left untouched and the install says why"
  else
    nope "--team: AGENTS.md was edited or the note is missing (see $TMP/out.log)"
  fi
  FFNOAG="$TMP/ff-no-agents"
  make_repo "$FFNOAG"
  if run_ff --repo "$FFNOAG" && [[ ! -f "$FFNOAG/AGENTS.md" ]] \
     && grep -q "no AGENTS.md: agents that read only AGENTS.md" "$TMP/out.log" \
     && { ( cd "$FFNOAG" && CLAUDE_SETTINGS_FILE="$TMP/ff-nosettings.json" "$FLOWKIT" about ) > "$TMP/ff-noag-about.log" 2>&1; true; } \
     && grep -qF "only Claude gets the FLOW rules -- add an AGENTS.md" "$TMP/ff-noag-about.log"; then
    ok "FLOW pointer: no AGENTS.md is created; install and about say only Claude gets the rules"
  else
    nope "FLOW pointer: AGENTS.md created, or the only-Claude note missing (see $TMP/out.log)"
  fi
  # --team legacy imports: the committed CLAUDE.md is the team's (noted, not edited);
  # CLAUDE.local.md is personal (renamed); a committed pointer is acknowledged
  FFTOLD="$TMP/ff-team-old"
  make_repo "$FFTOLD"
  printf '@~/.agents/skills/FLOW_CLAUDE.md\n' > "$FFTOLD/CLAUDE.md"
  if run_ff --repo "$FFTOLD" --team && grep -qxF '@~/.agents/skills/FLOW_CLAUDE.md' "$FFTOLD/CLAUDE.md" \
     && grep -qF "uses the old name" "$TMP/out.log" \
     && { ( cd "$FFTOLD" && CLAUDE_SETTINGS_FILE="$TMP/ff-nosettings.json" "$FLOWKIT" about ) > "$TMP/ff-told-about.log" 2>&1; true; } \
     && grep -qF "old name" "$TMP/ff-told-about.log"; then
    ok "--team: an old import in the committed CLAUDE.md is noted, not edited; about says old name"
  else
    nope "--team: old import in committed CLAUDE.md edited, note missing, or about wrong (see $TMP/out.log $TMP/ff-told-about.log)"
  fi
  FFTLOC="$TMP/ff-team-local"
  make_repo "$FFTLOC"
  printf '# CLAUDE.local.md\n\n@~/.agents/skills/FLOW_CLAUDE.md\n' > "$FFTLOC/CLAUDE.local.md"
  printf '# AGENTS.md\n\n%s\n' "$ff_ptr" > "$FFTLOC/AGENTS.md"
  if run_ff --repo "$FFTLOC" --team \
     && [[ "$(grep -cxF '@~/.agents/skills/CODING_FLOW.md' "$FFTLOC/CLAUDE.local.md")" -eq 1 ]] \
     && ! grep -qF 'FLOW_CLAUDE' "$FFTLOC/CLAUDE.local.md" \
     && grep -qF "AGENTS.md already has the FLOW pointer" "$TMP/out.log" && ! grep -qF "no FLOW pointer here" "$TMP/out.log"; then
    ok "--team: an old import in CLAUDE.local.md is renamed in place; a committed AGENTS.md pointer is acknowledged"
  else
    nope "--team: old import in CLAUDE.local.md not renamed, or pointer note wrong (see $TMP/out.log)"
  fi

  # ── (4) stack detection: Cargo.toml -> cargo-flavored TODO template + suggestion
  FFCARGO="$TMP/ff-cargo"
  make_repo "$FFCARGO"
  printf '[package]\nname = "fixture"\n' > "$FFCARGO/Cargo.toml"
  if run_ff --repo "$FFCARGO"; then
    if grep -q 'TODO e.g. cargo fmt --check && cargo clippy -- -D warnings' "$FFCARGO/CLAUDE.md" \
       && grep -q 'TODO e.g. cargo test' "$FFCARGO/CLAUDE.md" \
       && grep -q "Suggested (cargo): lint: cargo fmt --check" "$TMP/out.log"; then
      ok "stack detection: Cargo.toml -> cargo template + paste-ready suggestion in agent block"
    else
      nope "stack detection: cargo template/suggestion missing (see $FFCARGO/CLAUDE.md)"
    fi
  else
    nope "stack detection: cargo fixture install exited non-zero"
  fi

  # ── (4) CI extraction: real commands from .github/workflows pre-filled and marked
  # ── (loc) ship config honors a documented loc limit in CLAUDE.md, not 500
  FFLOC="$TMP/ff-loc"
  make_repo "$FFLOC"
  printf '[package]\nname = "fixture"\n' > "$FFLOC/Cargo.toml"
  printf '# CLAUDE.md\n\n13. Máx 400 líneas por archivo (aviso a 350).\n' > "$FFLOC/CLAUDE.md"
  if run_ff --repo "$FFLOC"; then
    if grep -q "loc_limit: 400" "$FFLOC/CLAUDE.md" \
       && ! grep -q "loc_limit: 500" "$FFLOC/CLAUDE.md"; then
      ok "ship config: loc_limit taken from CLAUDE.md convention (400, not the 500 default)"
    else
      nope "ship config: documented loc_limit not honored (see $FFLOC/CLAUDE.md)"
    fi
  else
    nope "ship config: loc fixture install exited non-zero"
  fi

  FFCI="$TMP/ff-ci"
  make_repo "$FFCI"
  printf '{ "name": "fixture" }\n' > "$FFCI/package.json"
  mkdir -p "$FFCI/.github/workflows"
  cat > "$FFCI/.github/workflows/ci.yml" <<'EOF'
name: ci
on: push
jobs:
  ci:
    runs-on: ubuntu-latest
    steps:
      - run: npm run lint
      - run: npx tsc --noEmit
      - run: npm run build
      - run: npm test
EOF
  if run_ff --repo "$FFCI"; then
    if grep -q 'lint: npm run lint # from ci.yml -- verify' "$FFCI/CLAUDE.md" \
       && grep -q 'typecheck: npx tsc --noEmit # from ci.yml -- verify' "$FFCI/CLAUDE.md" \
       && grep -q 'build: npm run build # from ci.yml -- verify' "$FFCI/CLAUDE.md" \
       && grep -q 'test: npm test # from ci.yml -- verify' "$FFCI/CLAUDE.md" \
       && grep -q "Verify the CI-derived commands" "$TMP/out.log"; then
      ok "CI extraction: lint/typecheck/build/test pre-filled from ci.yml and marked for verification"
    else
      nope "CI extraction: pre-filled commands missing or unmarked (see $FFCI/CLAUDE.md)"
    fi
  else
    nope "CI extraction: fixture install exited non-zero"
  fi

  # ── (4c) npm stack: read the REAL package.json scripts (no CI). Field
  # field case: the static template suggested npm run lint / npm test
  # that did not exist. Fixture has {lint, build} + a vite dep but NO test.
  FFNPM="$TMP/ff-npm-scripts"
  make_repo "$FFNPM"
  cat > "$FFNPM/package.json" <<'EOF'
{
  "name": "client-fixture",
  "scripts": { "lint": "eslint .", "build": "vite build" },
  "devDependencies": { "vite": "^5.0.0" }
}
EOF
  if run_ff --repo "$FFNPM"; then
    if grep -q 'lint: npm run lint # from package.json scripts \[Vite\]' "$FFNPM/CLAUDE.md" \
       && grep -q 'build: npm run build # from package.json scripts' "$FFNPM/CLAUDE.md" \
       && grep -q 'test:.*no "test" script in package.json -- add one or omit' "$FFNPM/CLAUDE.md" \
       && ! grep -q '^test: npm test' "$FFNPM/CLAUDE.md"; then
      ok "npm scripts: present scripts (lint/build) suggested + Vite label; absent test named, never a phantom 'npm test'"
    else
      nope "npm scripts: template did not reflect the real package.json scripts (see $FFNPM/CLAUDE.md)"
    fi
  else
    nope "npm scripts: fixture install exited non-zero"
  fi

  # ── (4d) framework-aware typecheck: an Astro repo must NOT be told to run
  # `tsc --noEmit` (which understands none of its .astro files -- the exact false
  # green /ship warns about). Field feedback (blueprint-landings): suggest the
  # stack's OWN checker (astro check).
  FFASTRO="$TMP/ff-astro"
  make_repo "$FFASTRO"
  cat > "$FFASTRO/package.json" <<'EOF'
{
  "name": "astro-fixture",
  "scripts": { "lint": "eslint ." },
  "dependencies": { "astro": "^4.0.0" }
}
EOF
  if run_ff --repo "$FFASTRO"; then
    if grep -q 'typecheck:.*astro check' "$FFASTRO/CLAUDE.md" \
       && grep -q 'tsc --noEmit does not understand its component files' "$FFASTRO/CLAUDE.md"; then
      ok "framework typecheck: Astro repo suggested 'astro check', not the tsc --noEmit false green"
    else
      nope "framework typecheck: Astro should suggest astro check, not tsc --noEmit (see $FFASTRO/CLAUDE.md)"
    fi
  else
    nope "framework typecheck: Astro fixture install exited non-zero"
  fi

  # ── (5+6) baseline context: fixture-file findings tagged + REAL line shown,
  # ordinary findings stay redacted; agent block carries file:line detail
  FFBASE="$TMP/ff-baseline"
  make_repo "$FFBASE"
  FF_TOKA="dpat_$(printf 'a%.0s' {1..64})"
  FF_TOKB="dpat_$(printf 'b%.0s' {1..64})"
  mkdir -p "$FFBASE/tests"
  printf 'token = "%s"\n' "$FF_TOKA" > "$FFBASE/tests/fixtures.txt"
  printf 'token = "%s"\n' "$FF_TOKB" > "$FFBASE/prod.txt"
  git -C "$FFBASE" add tests prod.txt
  git -C "$FFBASE" -c user.email=t@t.t -c user.name=t commit -q -m "leaks"
  if run_ff --repo "$FFBASE"; then
    if grep -q "likely detector/fixture" "$TMP/out.log" \
       && grep -qF "$FF_TOKA" "$TMP/out.log"; then
      ok "baseline context: tests/fixtures finding tagged and its REAL line shown"
    else
      nope "baseline context: tag or unredacted line missing (see $TMP/out.log)"
    fi
    if ! grep -qF "$FF_TOKB" "$TMP/out.log"; then
      ok "baseline context: ordinary finding stays redacted (secret never printed)"
    else
      nope "baseline context: non-fixture secret leaked into the report"
    fi
    if grep -q "prod.txt:1 (" "$TMP/out.log" \
       && grep -q "tests/fixtures.txt:1 (" "$TMP/out.log"; then
      ok "agent block: baseline detail carries file:line per finding"
    else
      nope "agent block: file:line baseline detail missing (see $TMP/out.log)"
    fi
  else
    nope "baseline context: fixture install exited non-zero"
  fi

  # ── (7) orphan stubs: lefthook hooks without resolvable config -> verify exit 1
  FFORPH="$TMP/ff-orphan"
  make_repo "$FFORPH"
  mkdir -p "$FFORPH/.git/hooks"
  printf '#!/bin/sh\nlefthook run pre-push "$@"\n' > "$FFORPH/.git/hooks/pre-push"
  chmod +x "$FFORPH/.git/hooks/pre-push"
  if run_ff --repo "$FFORPH" --verify; then
    nope "orphan stubs: --verify must exit 1"
  elif grep -q "orphan lefthook stubs -- they will break pushes; run: flowkit unhook" "$TMP/out.log"; then
    ok "orphan stubs: --verify names them and exits 1"
  else
    nope "orphan stubs: exit 1 but the orphan line is missing (see $TMP/out.log)"
  fi

  # ── (8) unhook cleans the orphan and reports it
  if run_ff --unhook "$FFORPH"; then
    if [[ ! -f "$FFORPH/.git/hooks/pre-push" ]] \
       && grep -q "unhook report" "$TMP/out.log" \
       && grep -q "lefthook stub" "$TMP/out.log"; then
      ok "unhook: orphan stub removed and listed in the report table"
    else
      nope "unhook: orphan stub survived or report missing (see $TMP/out.log)"
    fi
  else
    nope "unhook: exited non-zero on the orphan fixture"
  fi

  # ── (8) unhook a fully wired solo repo: our config + stubs gone
  if run_ff --unhook "$FFOK"; then
    if [[ ! -f "$FFOK/lefthook.yml" ]] \
       && ! grep -qs lefthook "$FFOK/.git/hooks/pre-commit" \
       && grep -q "our config" "$TMP/out.log"; then
      ok "unhook: wired solo repo left clean (lefthook.yml + stubs removed)"
    else
      nope "unhook: wired solo repo not fully cleaned (see $TMP/out.log)"
    fi
  else
    nope "unhook: exited non-zero on the wired solo repo"
  fi

  # ── (8) unhook a --team repo: local yml + our exclude entries removed;
  # a TRACKED project lefthook.yml is respected
  printf 'pre-commit:\n  jobs: []\n' > "$FFTEAM/lefthook.yml"
  git -C "$FFTEAM" add -f lefthook.yml
  git -C "$FFTEAM" -c user.email=t@t.t -c user.name=t commit -q -m "own config"
  if run_ff --unhook "$FFTEAM"; then
    if [[ ! -f "$FFTEAM/lefthook-local.yml" && -f "$FFTEAM/lefthook.yml" ]] \
       && ! grep -qxF "CLAUDE.local.md" "$FFTEAM/.git/info/exclude" \
       && ! grep -qxF ".gitleaks-baseline.json" "$FFTEAM/.git/info/exclude" \
       && ! grep -qxF "lefthook.yml" "$FFTEAM/.git/info/exclude" \
       && grep -q "tracked (project-owned) -- left in place" "$TMP/out.log" \
       && grep -q "exclude entry" "$TMP/out.log"; then
      ok "unhook --team: our yml + exclude entries removed, tracked project yml respected"
    else
      nope "unhook --team: wrong cleanup (see $TMP/out.log)"
    fi
  else
    nope "unhook --team: exited non-zero"
  fi

  # ── flowkit surface: unhook + hooks --verify documented in help
  if "$FLOWKIT" help > "$TMP/ff-help.log" 2>&1 \
     && grep -q "unhook" "$TMP/ff-help.log" \
     && grep -q -- "--verify" "$TMP/ff-help.log"; then
    ok "flowkit help: unhook and hooks --verify listed"
  else
    nope "flowkit help: unhook/--verify missing (see $TMP/ff-help.log)"
  fi

  # ── stderr hygiene: a wiring run must emit NO shell errors. This whole class
  # was invisible because every assertion greps stdout: a `grep -c` that prints 0
  # AND exits 1 made a `|| echo 0` fallback yield "0\n0", so an arithmetic test
  # crashed on nearly every wire, on stderr, for weeks. A user running the command
  # raw saw it immediately; the suite never did. Field feedback.
  FFERR="$TMP/ff-stderr"
  make_repo "$FFERR"
  printf 'ok\n' > "$FFERR/README.md"
  git -C "$FFERR" add README.md
  git -C "$FFERR" -c user.email=t@t.t -c user.name=t commit -q -m readme
  run_ff --repo "$FFERR"
  if ! grep -qE 'syntax error|unbound variable|command not found|: line [0-9]+:' "$TMP/err.log"; then
    ok "wiring stderr: no shell errors (syntax/unbound/not-found) leak from a normal wire"
  else
    nope "wiring stderr: shell error during wiring (see $TMP/err.log)"
    grep -nE 'syntax error|unbound variable|command not found|: line [0-9]+:' "$TMP/err.log" | head -3 | sed 's/^/    /'
  fi

  # ── the stamped ship config must survive `prettier --check`. Aligned padding
  # before a trailing comment looks tidy but prettier collapses runs of spaces in
  # markdown, so stamping made format:check FAIL. In one repo that check gates
  # deploy, so installing flowkit left the deploy door red. Field feedback.
  if ! grep -nE '[^ ] {2,}#' "$FFCI/CLAUDE.md" > "$TMP/ff-pad.log" 2>&1; then
    ok "ship config stamp: no aligned padding before comments (prettier --check safe)"
  else
    nope "ship config stamp: padded comment would be rewritten by prettier (see $TMP/ff-pad.log)"
    head -3 "$TMP/ff-pad.log" | sed 's/^/    /'
  fi

  # ── husky indirection: git runs .husky/_/<hook>, a stub that sources the loader
  # `h`, and the delegation flowkit's own installer writes lives in .husky/<hook>.
  # Inspecting only the stub reported "hooks NOT active" on a repo whose gate
  # provably blocked secrets: a false RED on a security check, which also made the
  # canary line ("ALL blocked by the effective pre-commit hook") contradict the
  # verdict three lines above it. Field feedback.
  FFHUSKY="$TMP/ff-husky"
  make_repo "$FFHUSKY"
  mkdir -p "$FFHUSKY/.husky/_"
  # shellcheck disable=SC2016  # husky's stub text is literal, it expands at hook time
  printf '#!/usr/bin/env sh\n. "$(dirname "$0")/h"\n' > "$FFHUSKY/.husky/_/pre-commit"
  # shellcheck disable=SC2016  # same
  printf '#!/usr/bin/env sh\nnpm test\nlefthook run pre-commit "$@"\n' > "$FFHUSKY/.husky/pre-commit"
  chmod +x "$FFHUSKY/.husky/_/pre-commit" "$FFHUSKY/.husky/pre-commit"
  git -C "$FFHUSKY" config core.hooksPath .husky/_
  # shellcheck disable=SC1091  # libs sourced at runtime, in a subshell
  if ( source "$REPO_DIR/scripts/lib/util.sh"; source "$REPO_DIR/scripts/lib/verify.sh"
       hook_invokes_lefthook "$FFHUSKY" pre-commit ) 2>/dev/null; then
    ok "husky indirection: delegation in .husky/<hook> found through the .husky/_ stub"
  else
    nope "husky indirection: false 'hooks NOT active' on a repo that DOES run lefthook"
  fi
else
  echo "· lefthook/gitleaks not installed -- field-feedback fixtures skipped (non-fatal)"
fi
