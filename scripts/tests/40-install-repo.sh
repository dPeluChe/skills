# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/REPO_DIR/INSTALL come from 00-helpers.sh via the runner
# ── install.sh --repo: workspace mode, hooksPath cases, --team, --upgrade ───

if command -v lefthook >/dev/null 2>&1 && command -v gitleaks >/dev/null 2>&1; then
  # isolated environment: skills chain dirs + git global config live in $TMP
  ENV_AGENTS="$TMP/agents-skills"; ENV_CLAUDE="$TMP/claude-skills"
  GCFG_NONE="$TMP/gitconfig-none"; : > "$GCFG_NONE"

  run_install() { # $1 = global gitconfig file, rest = install.sh args
    local gcfg="$1"; shift
    FLOWKIT_CANARY_SHAPES=1 AGENTS_SKILLS_DIR="$ENV_AGENTS" CLAUDE_SKILLS_DIR="$ENV_CLAUDE" \
      GIT_CONFIG_GLOBAL="$gcfg" bash "$INSTALL" "$@" \
      > "$TMP/out.log" 2> "$TMP/err.log" < /dev/null
  }

  # workspace: parent repo + two git children + one plain dir
  WS="$TMP/ws"
  make_repo "$WS"
  make_repo "$WS/child-a"
  make_repo "$WS/child-b"
  mkdir -p "$WS/not-a-repo"
  if run_install "$GCFG_NONE" --repo "$WS"; then
    if grep -q "workspace detected: 2 child repo(s)" "$TMP/out.log" \
       && grep -q "workspace report" "$TMP/out.log" \
       && grep -q "child-a" "$TMP/out.log" && grep -q "child-b" "$TMP/out.log" \
       && [[ -f "$WS/child-a/lefthook.yml" && -f "$WS/child-b/lefthook.yml" ]] \
       && [[ ! -f "$WS/lefthook.yml" ]]; then
      ok "workspace: 2 children wired with report table, parent skipped by default"
    else
      nope "workspace: wrong detection/wiring (see $TMP/out.log)"
    fi
  else
    nope "workspace: install.sh --repo exited non-zero on a healthy workspace"
  fi

  # workspace + --include-parent: parent gets wired too
  WS2="$TMP/ws2"
  make_repo "$WS2"
  make_repo "$WS2/child-c"
  if run_install "$GCFG_NONE" --repo "$WS2" --include-parent; then
    if [[ -f "$WS2/lefthook.yml" && -f "$WS2/child-c/lefthook.yml" ]] \
       && grep -q "(parent)" "$TMP/out.log"; then
      ok "workspace: --include-parent wires the parent as well"
    else
      nope "workspace: --include-parent did not wire the parent"
    fi
  else
    nope "workspace: --include-parent run exited non-zero"
  fi

  # plain repo (no children): previous single-repo behavior
  SINGLE="$TMP/single"
  make_repo "$SINGLE"
  if run_install "$GCFG_NONE" --repo "$SINGLE"; then
    if [[ -f "$SINGLE/lefthook.yml" ]] && ! grep -q "workspace detected" "$TMP/out.log"; then
      ok "single repo: wired directly, no workspace mode"
    else
      nope "single repo: unexpected workspace detection or missing lefthook.yml"
    fi
  else
    nope "single repo: install.sh --repo exited non-zero"
  fi

  # agent-docs fences: CLAUDE.md/AGENTS.md with code fences beyond the ship
  # config yaml one -> counted and /doctos recommended (never blocks)
  FENCED="$TMP/fenced"
  make_repo "$FENCED"
  cat > "$FENCED/CLAUDE.md" <<'EOF'
# Test repo

## ship config

```yaml
lint: true
```

## dev commands

```bash
npm run dev
```
EOF
  cat > "$FENCED/AGENTS.md" <<'EOF'
# Agents

```js
console.log("embedded");
```
EOF
  if run_install "$GCFG_NONE" --repo "$FENCED"; then
    if grep -q "2 embedded code blocks in CLAUDE.md/AGENTS.md" "$TMP/out.log"; then
      ok "agent-docs fences: 2 extra fences counted, /doctos recommended, exit 0"
    else
      nope "agent-docs fences: fence count/notice missing (see $TMP/out.log)"
    fi
    if grep -q -- "---- copy below to your agent ----" "$TMP/out.log" \
       && grep -q "Run /doctos on this repo: 2 embedded code blocks" "$TMP/out.log" \
       && grep -q "For context on this tooling run .flowkit about." "$TMP/out.log" \
       && grep -q "if flowkit is not on PATH, read" "$TMP/out.log" \
       && grep -q "hooks/lefthook-base.yml in the skills repo" "$TMP/out.log"; then
      ok "agent block: actionable findings + copy-block flowkit-not-on-PATH fallback collected"
    else
      nope "agent block: delimited section, action lines or PATH fallback missing (see $TMP/out.log)"
    fi
  else
    nope "agent-docs fences: detection must never block the install"
  fi

  CLEANDOC="$TMP/cleandoc"
  make_repo "$CLEANDOC"
  # a repo-local .gitleaks.toml so the project-formats nudge does not
  # fire either -- this fixture asserts the NOTHING-actionable case. The central
  # pass still runs, so the local file needs only its own rule.
  cat > "$CLEANDOC/.gitleaks.toml" <<'EOF'
[[rules]]
id = "cleandoc-token"
regex = '''cleandoc_[a-f0-9]{40}'''
keywords = ["cleandoc_"]
EOF
  cat > "$CLEANDOC/CLAUDE.md" <<'EOF'
# Test repo

## ship config

```yaml
lint: true
```
EOF
  if run_install "$GCFG_NONE" --repo "$CLEANDOC" \
     && ! grep -q "embedded code blocks" "$TMP/out.log"; then
    ok "agent-docs fences: ship config yaml fence alone stays silent"
  else
    nope "agent-docs fences: false positive on the canonical ship config fence"
  fi
  if ! grep -q -- "---- copy below to your agent ----" "$TMP/out.log"; then
    ok "agent block: repo with nothing actionable prints no block"
  else
    nope "agent block: printed despite no actions (see $TMP/out.log)"
  fi

  # global hooksPath WITH chain wrappers: proceed, stubs land in .git/hooks
  GHOOKS="$TMP/ghooks"
  chain_wrappers "$GHOOKS" legacy
  GCFG_CHAIN="$TMP/gitconfig-chain"
  git config --file "$GCFG_CHAIN" core.hooksPath "$GHOOKS"
  CHAINED="$TMP/chained-repo"
  make_repo "$CHAINED"
  if run_install "$GCFG_CHAIN" --repo "$CHAINED"; then
    # the last clause is the regression guard: lefthook 2.x ignores a
    # GIT_CONFIG_* scope override and installs into the GLOBAL hooksPath, which
    # silently replaced the chain wrappers with its own stubs on a real machine
    # and went unnoticed for a month
    if grep -q "local core.hooksPath pinned" "$TMP/out.log" \
       && [[ -f "$CHAINED/.git/hooks/pre-commit" ]] \
       && [[ "$(git -C "$CHAINED" config --local core.hooksPath)" == *"/.git/hooks" ]] \
       && grep -q 'git rev-parse --git-dir' "$GHOOKS/pre-commit" \
       && ! grep -q lefthook "$GHOOKS/pre-commit"; then
      ok "hooksPath chained: local hooksPath pinned, stubs in .git/hooks, GLOBAL wrappers not clobbered"

      # staleness: repos wired BEFORE the pin existed keep retrying lefthook's
      # sync and reprint the ~30-line warning forever. verify must SAY so (the
      # fix cannot propagate if nothing announces it) and re-wiring must heal it.
      git -C "$CHAINED" config --unset core.hooksPath          # back to the old convention
      run_install "$GCFG_CHAIN" --repo "$CHAINED" --verify || true   # writes $TMP/out.log
      cp "$TMP/out.log" "$TMP/stale-v.log"
      run_install "$GCFG_CHAIN" --repo "$CHAINED" || true
      cp "$TMP/out.log" "$TMP/stale-heal.log"
      if grep -q "stale wiring: no local core.hooksPath pin" "$TMP/stale-v.log" \
         && grep -q "Re-run: flowkit hooks" "$TMP/stale-v.log" \
         && grep -q "wired before the local pin existed" "$TMP/stale-heal.log" \
         && [[ -n "$(git -C "$CHAINED" config --local --get core.hooksPath)" ]]; then
        ok "hooksPath stale: verify names the old convention, re-wiring pins it and says so"
      else
        nope "hooksPath stale: warning or healing missing (see $TMP/stale-v.log / stale-heal.log)"
      fi

      # moved repo: the absolute local pin still names the folder it used to live in, so
      # git runs that old copy and deleting the folder would silently turn the hooks off
      mkdir -p "$TMP/old-home/.git/hooks"
      git -C "$CHAINED" config core.hooksPath "$TMP/old-home/.git/hooks"
      run_install "$GCFG_CHAIN" --repo "$CHAINED" --verify || true
      cp "$TMP/out.log" "$TMP/moved-v.log"
      run_install "$GCFG_CHAIN" --repo "$CHAINED" || true
      cp "$TMP/out.log" "$TMP/moved-heal.log"
      if grep -q "x moved repo: local core.hooksPath still points at $TMP/old-home/.git/hooks" "$TMP/moved-v.log" \
         && grep -q "verify: FAIL" "$TMP/moved-v.log" \
         && grep -q "moved repo: local core.hooksPath pointed at" "$TMP/moved-heal.log" \
         && [[ "$(git -C "$CHAINED" config --local core.hooksPath)" == "$(git -C "$CHAINED" rev-parse --absolute-git-dir)/hooks" ]]; then
        ok "hooksPath moved: verify fails on a pin into the old folder, re-wiring points it at this repo"
        git -C "$CHAINED" worktree add -q "$TMP/chained-wt" 2>/dev/null
        run_install "$GCFG_CHAIN" --repo "$TMP/chained-wt" --verify || true
        if ! grep -q "moved repo" "$TMP/out.log"; then
          ok "hooksPath moved: a linked worktree sharing the main checkout's pin is not a move"
        else
          nope "hooksPath moved: false positive in a linked worktree (see $TMP/out.log)"
        fi
      else
        nope "hooksPath moved: not reported or not healed (see $TMP/moved-v.log / moved-heal.log)"
      fi

      # pinned AND a config changed after install (a merged base, a refetch):
      # lefthook's auto-sync refused under the global hooksPath, never rewrote
      # its checksum, and reprinted the hooksPath box on every commit. A clean run prints no job
      # names (no summary in the base config), so a job's own output is the proof it ran
      printf 'skip_lfs: true\n' >> "$CHAINED/lefthook.yml"
      echo x > "$CHAINED/nosync.txt"; git -C "$CHAINED" add nosync.txt lefthook.yml
      git -C "$CHAINED" update-ref refs/remotes/nudge/main HEAD  # the branch nudge speaks once a remote has refs
      wrapper_before="$(cat "$GHOOKS/pre-commit")"
      ( cd "$CHAINED" && GIT_CONFIG_GLOBAL="$GCFG_CHAIN" \
          git -c user.email=t@t.t -c user.name=t commit -q -m nosync ) > "$TMP/nosync.log" 2>&1
      git -C "$CHAINED" update-ref -d refs/remotes/nudge/main
      if ! grep -qE "Skipping hook sync|core.hooksPath is set (globally|locally)" "$TMP/nosync.log" \
         && grep -qE "gitleaks|no leaks found|committing directly to" "$TMP/nosync.log" \
         && ! grep -q "$(printf '\033')" "$TMP/nosync.log" \
         && [[ "$(cat "$GHOOKS/pre-commit")" == "$wrapper_before" ]]; then
        ok "hooksPath chained: edited config -> no sync warning, pre-commit ran without ANSI codes, wrappers untouched"
      else
        nope "hooksPath chained: sync warning, no pre-commit, or wrapper changed (see $TMP/nosync.log)"
      fi
    else
      nope "hooksPath chained: wrong path taken (see $TMP/out.log)"
    fi
  else
    nope "hooksPath chained: install.sh --repo should exit 0 with valid wrappers"
  fi

  # global hooksPath WITHOUT a pre-push wrapper: block with the culprit named
  GBROKEN="$TMP/ghooks-broken"
  mkdir -p "$GBROKEN"
  cp "$GHOOKS/pre-commit" "$GBROKEN/pre-commit"
  GCFG_BROKEN="$TMP/gitconfig-broken"
  git config --file "$GCFG_BROKEN" core.hooksPath "$GBROKEN"
  BROKEN="$TMP/broken-repo"
  make_repo "$BROKEN"
  if run_install "$GCFG_BROKEN" --repo "$BROKEN"; then
    nope "hooksPath broken: missing pre-push wrapper did NOT block (expected exit 1)"
  else
    if grep -q "chain wrapper(s) replaced or missing for: pre-push" "$TMP/out.log"; then
      ok "hooksPath broken: exit 1 and the missing wrapper is named"
    else
      nope "hooksPath broken: exit 1 but the missing wrapper is not named"
    fi
  fi

  # --team on a fresh repo (#350): lefthook 2.x reads remotes only from lefthook.yml, so the
  # remotes go there as a personal file (.git/info/exclude), never into lefthook-local.yml.
  # excludesFile pre-set in the temp gitconfig so the test never touches the real global ignore.
  GCFG_TEAM="$TMP/gitconfig-team"
  git config --file "$GCFG_TEAM" core.excludesFile "$TMP/team-global-ignore"
  TEAMA="$TMP/team-auto"
  make_repo "$TEAMA"
  printf '# EXAMPLE USAGE:\n#\n#   https://lefthook.dev/configuration/\n' > "$TEAMA/lefthook.yml"
  if run_install "$GCFG_TEAM" --repo "$TEAMA" --team; then
    if grep -qF "$REMOTE_URL" "$TEAMA/lefthook.yml" && [[ ! -f "$TEAMA/lefthook-local.yml" ]] \
       && grep -qxF "lefthook.yml" "$TEAMA/.git/info/exclude" && ! git -C "$TEAMA" status --porcelain | grep -q lefthook \
       && grep -q "ok jobs: pre-commit resolves" "$TMP/out.log"; then
      ok "--team: remotes in a personal lefthook.yml (excluded), central jobs merge, no lefthook file to commit"
    else
      nope "--team: gate inert or config left to commit (see $TMP/out.log)"
    fi
  else
    nope "--team: install exited non-zero on a fresh repo (see $TMP/out.log)"
  fi

  # the personal lefthook.yml is ignored: worktrees made before and after the wiring must still get it
  GIT_CONFIG_GLOBAL="$GCFG_TEAM" git -C "$TEAMA" worktree add -q "$TMP/team-wt-new" -b wt-new 2>/dev/null
  GIT_CONFIG_GLOBAL="$GCFG_TEAM" git -C "$TEAMA" worktree add -q --no-checkout "$TMP/team-wt-old" -b wt-old 2>/dev/null; rm -f "$TMP/team-wt-old/lefthook.yml"
  GIT_CONFIG_GLOBAL="$GCFG_TEAM" bash "$INSTALL" --repo "$TEAMA" --verify > "$TMP/team-verify.log" 2>&1; rc=$?
  run_install "$GCFG_TEAM" --repo "$TEAMA" --team
  team_dump="$(cd "$TMP/team-wt-new" && lefthook dump 2>/dev/null)"
  if [[ -L "$TMP/team-wt-new/lefthook.yml" && -L "$TMP/team-wt-old/lefthook.yml" ]] \
     && [[ "$rc" != 0 ]] && grep -q "x worktree .*team-wt-old: no lefthook.yml" "$TMP/team-verify.log" \
     && [[ "$team_dump" == *gitleaks-staged* ]] \
     && ! git -C "$TMP/team-wt-new" status --porcelain | grep -q lefthook; then
    ok "--team: a worktree gets the personal lefthook.yml, --verify names one without it, re-running hooks links it"
  else
    nope "--team: a worktree runs without the personal lefthook.yml (rc=$rc, see $TMP/team-verify.log)"
  fi

  # --team with a TRACKED lefthook.yml and no remotes: the team's file, so fail loudly with the block
  TEAMB="$TMP/team-tracked"
  make_repo "$TEAMB"
  printf 'pre-commit:\n  jobs: []\n' > "$TEAMB/lefthook.yml"
  git -C "$TEAMB" add lefthook.yml
  git -C "$TEAMB" -c user.email=t@t.t -c user.name=t commit -q -m "own lefthook config"
  cp "$TEAMB/lefthook.yml" "$TMP/team-tracked.orig"
  if run_install "$GCFG_TEAM" --repo "$TEAMB" --team; then
    nope "--team: a tracked lefthook.yml with no remotes exited 0 (the central jobs never merge)"
  elif cmp -s "$TEAMB/lefthook.yml" "$TMP/team-tracked.orig" && [[ ! -f "$TEAMB/lefthook-local.yml" ]] \
       && grep -q "lefthook 2.x ignores remotes in lefthook-local.yml" "$TMP/out.log" \
       && grep -qF "git_url: $REMOTE_URL" "$TMP/out.log"; then
    ok "--team: tracked lefthook.yml without remotes fails loudly with the block, file untouched, no inert overlay"
  else
    nope "--team: tracked-yml failure unclear, file modified or overlay written (see $TMP/out.log)"
  fi

  # repo-LOCAL core.hooksPath pointing at a TRACKED dir (versioned hooks):
  # stubs must go to .git/hooks and the tracked dir must stay byte-identical
  LOCALHP="$TMP/local-hookspath"
  make_repo "$LOCALHP"
  mkdir -p "$LOCALHP/.githooks"
  printf '#!/bin/sh\n# project-owned hook\nexit 0\n' > "$LOCALHP/.githooks/pre-commit"
  chmod +x "$LOCALHP/.githooks/pre-commit"
  git -C "$LOCALHP" add .githooks
  git -C "$LOCALHP" -c user.email=t@t.t -c user.name=t commit -q -m "versioned hooks"
  git -C "$LOCALHP" config core.hooksPath .githooks
  if run_install "$GCFG_NONE" --repo "$LOCALHP"; then
    if [[ -z "$(git -C "$LOCALHP" status --porcelain -- .githooks)" ]] \
       && grep -q "project-owned hook" "$LOCALHP/.githooks/pre-commit" \
       && [[ -f "$LOCALHP/.git/hooks/pre-commit" ]] \
       && grep -q "local core.hooksPath (.githooks) is tracked" "$TMP/out.log" \
       && grep -q "verified clean" "$TMP/out.log"; then
      ok "local tracked hooksPath: stubs in .git/hooks, .githooks intact and verified clean"
    else
      nope "local tracked hooksPath: tracked dir touched or wrong path taken (see $TMP/out.log)"
    fi
    # wiring honesty: the install must say the stubs are dead code and offer
    # the two exits (delegation PR with the exact snippet, or conscious skip)
    if grep -q "hooks NOT active in this repo" "$TMP/out.log" \
       && grep -q 'lefthook run pre-commit "\$@"' "$TMP/out.log" \
       && grep -q "skip consciously" "$TMP/out.log" \
       && grep -q -- "-- verify: FAIL" "$TMP/out.log" \
       && grep -q "NOT fully active" "$TMP/out.log"; then
      ok "local tracked hooksPath: honest 'hooks NOT active' + both exits + closing verify FAIL"
    else
      nope "local tracked hooksPath: honesty lines or closing verify missing (see $TMP/out.log)"
    fi
  else
    nope "local tracked hooksPath: install exited non-zero"
  fi

  # leaky history: baseline table + grandfathered agent action, and the whole
  # --repo output must be English + plain ASCII (no box-drawing, no Spanish)
  LEAKY="$TMP/leaky-history"
  make_repo "$LEAKY"
  printf 'token = "dpat_%s"\n' "$(printf 'a%.0s' {1..64})" > "$LEAKY/historic.txt"
  git -C "$LEAKY" add historic.txt
  git -C "$LEAKY" -c user.email=t@t.t -c user.name=t commit -q -m "historic leak"
  if run_install "$GCFG_NONE" --repo "$LEAKY"; then
    if grep -q "baseline: 1 HISTORICAL finding(s) from the full-history scan" "$TMP/out.log" \
       && grep -q "RECORD each verdict IN .gitleaks-baseline.json" "$TMP/out.log" \
       && python3 -c "import json,sys; d=json.load(open(sys.argv[1])); sys.exit(0 if (len(d)==1 and 'classification' in d[0] and 'note' in d[0]) else 1)" "$LEAKY/.gitleaks-baseline.json" 2>/dev/null \
       && grep -q "Baseline grandfathered 1 historical finding(s) in historic.txt" "$TMP/out.log" \
       && grep -q "CLASSIFY each" "$TMP/out.log" \
       && grep -q "Fill the TODOs in the '## preship config' block" "$TMP/out.log"; then
      ok "baseline: findings reported + classify prompt (real/public-by-design/false-positive)"
    else
      nope "baseline: findings/agent action lines missing (see $TMP/out.log)"
    fi
    # re-wire: a leak added to history later is listed, never grandfathered on its own;
    # a reviewed entry keeps its classification, an unchanged baseline is not rewritten
    python3 - "$LEAKY/.gitleaks-baseline.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p)); d[0]["classification"] = "false-positive"; d[0]["note"] = "fixture"
open(p, "w").write(json.dumps(d, indent=2) + "\n")
PY
    cp "$LEAKY/.gitleaks-baseline.json" "$TMP/bl-reviewed.json"
    printf 'token = "dpat_%s"\n' "$(printf 'b%.0s' {1..64})" > "$LEAKY/later.txt"
    git -C "$LEAKY" add later.txt
    git -C "$LEAKY" -c core.hooksPath=/dev/null -c user.email=t@t.t -c user.name=t commit -q -m "later leak, hooks off"
    run_install "$GCFG_NONE" --repo "$LEAKY" || true
    cp "$TMP/out.log" "$TMP/bl-rewire.log"
    if cmp -s "$LEAKY/.gitleaks-baseline.json" "$TMP/bl-reviewed.json" \
       && grep -q "x baseline: 1 finding(s) in history are NOT in .gitleaks-baseline.json and were NOT added" "$TMP/bl-rewire.log" \
       && grep -q "  | later.txt:1 " "$TMP/bl-rewire.log" \
       && grep -q "flowkit hooks --rebaseline" "$TMP/bl-rewire.log"; then
      ok "baseline re-wire: a later leak is listed and left out; the reviewed baseline is untouched"
    else
      nope "baseline re-wire: later leak grandfathered or reviewed baseline changed (see $TMP/bl-rewire.log)"
    fi
    printf '[{"RuleID": <<<<<<< ours\n' > "$TMP/bl-broken.json"; cp "$TMP/bl-broken.json" "$LEAKY/.gitleaks-baseline.json"
    run_install "$GCFG_NONE" --repo "$LEAKY" || true
    if cmp -s "$LEAKY/.gitleaks-baseline.json" "$TMP/bl-broken.json" && grep -q "x baseline: .gitleaks-baseline.json is not valid JSON" "$TMP/out.log"; then
      ok "baseline re-wire: an unreadable baseline is reported and left as is, nothing grandfathered"
    else
      nope "baseline re-wire: unreadable baseline rewritten or not reported (see $TMP/out.log)"
    fi
    cp "$TMP/bl-reviewed.json" "$LEAKY/.gitleaks-baseline.json"
    run_install "$GCFG_NONE" --repo "$LEAKY" --rebaseline || true
    if python3 -c "import json,sys; d={x['File']: x for x in json.load(open(sys.argv[1]))}; sys.exit(0 if (set(d)=={'historic.txt','later.txt'} and d['historic.txt']['classification']=='false-positive') else 1)" "$LEAKY/.gitleaks-baseline.json" \
       && ! grep -q "were NOT added" "$TMP/out.log"; then
      ok "baseline --rebaseline: the reviewed later leak joins, earlier classifications kept"
    else
      nope "baseline --rebaseline: wrong merge (see $TMP/out.log)"
    fi
    if ! grep -q "┌" "$TMP/out.log" && ! grep -q "─" "$TMP/out.log" \
       && ! grep -q "hallazgos" "$TMP/out.log" && ! grep -q "bloques" "$TMP/out.log"; then
      ok "--repo output: ASCII-only and English (no ┌/─ box-drawing, no Spanish)"
    else
      nope "--repo output: box-drawing or Spanish strings remain (see $TMP/out.log)"
    fi
  else
    nope "leaky-history: install exited non-zero"
  fi

  # --upgrade: reports both tools + repo freshness, exits 0 or 1, never pulls
  upgrade_fresh() { # $1 = skills clone to fetch in; sets UPG_RC
    FLOWKIT_SKILLS_CLONE="$1" bash "$INSTALL" --upgrade > "$TMP/out.log" 2> "$TMP/err.log" < /dev/null
    UPG_RC=$?
    [[ "$UPG_RC" -le 1 ]] && grep -q "lefthook:" "$TMP/out.log" && grep -q "gitleaks:" "$TMP/out.log" \
      && grep -q "ok skills repo: up to date with origin/main" "$TMP/out.log"
  }
  UPGRADE_HEAD_BEFORE="$(git -C "$REPO_DIR" rev-parse HEAD)"
  if upgrade_fresh "$FLOWKIT_SKILLS_CLONE" \
     && [[ "$(git -C "$REPO_DIR" rev-parse HEAD)" == "$UPGRADE_HEAD_BEFORE" ]]; then
    ok "--upgrade: tools + repo freshness reported, exit $UPG_RC, no pull performed"
  else
    nope "--upgrade: unexpected output or exit code $UPG_RC (see $TMP/out.log)"
  fi
  # the suite fetches from the offline remote; the real fetch against the skills
  # origin runs only on request, in a throwaway clone, never in this checkout
  if [[ -z "${FLOWKIT_NET_TESTS:-}" ]]; then
    echo "- skip: --upgrade real fetch: set FLOWKIT_NET_TESTS=1 to fetch the skills origin"
  elif ! git clone -q --depth 1 "$(git -C "$REPO_DIR" remote get-url origin)" "$TMP/net-clone" 2> "$TMP/err.log"; then
    nope "--upgrade real fetch: could not clone the skills origin (see $TMP/err.log)"
  elif upgrade_fresh "$TMP/net-clone"; then
    ok "--upgrade real fetch: the skills origin answers and a fresh clone is up to date"
  else
    nope "--upgrade real fetch: fetch failed or exit $UPG_RC (see $TMP/out.log)"
  fi
else
  echo "· lefthook/gitleaks not installed -- install.sh --repo fixtures skipped (non-fatal)"
fi
