# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/INSTALL/FF_REMOTE come from 00-helpers.sh via the runner
# ── hooks pin: consumers fetch a hooks-v* tag, not main (issue #155) ─────────

if command -v lefthook >/dev/null 2>&1 && command -v gitleaks >/dev/null 2>&1; then
  PIN_GCFG="$TMP/pin-gitconfig"; : > "$PIN_GCFG"
  PIN_SRC="$TMP/pin-remote"
  git clone -q "$FF_REMOTE" "$PIN_SRC"

  run_pin() { # $1 = cwd, rest = install.sh args; PIN_REMOTE / PIN_TAGS override $PIN_SRC
    local cwd="$1"; shift
    ( cd "$cwd" && REMOTE_URL="${PIN_REMOTE:-$PIN_SRC}" HOOKS_TAG_SRC="${PIN_TAGS:-$PIN_SRC}" \
      AGENTS_SKILLS_DIR="$TMP/pin-agents" CLAUDE_SKILLS_DIR="$TMP/pin-claude" \
      GIT_CONFIG_GLOBAL="$PIN_GCFG" bash "$INSTALL" "$@" ) \
      > "$TMP/out.log" 2> "$TMP/err.log" < /dev/null
  }
  pin_of() { sed -n 's/^[[:space:]]*ref:[[:space:]]*//p' "$1/lefthook.yml"; }

  # no tag yet: main plus a one-line note, so wiring works before the first release
  PIN_A="$TMP/pin-notag"; make_repo "$PIN_A"
  run_pin "$PIN_A" --repo "$PIN_A"
  if [[ "$(pin_of "$PIN_A")" == "main" ]] \
     && grep -q "no hooks-v\* tag published yet: pinned to main" "$TMP/out.log"; then
    ok "hooks pin: no hooks-v* tag -> ref: main + note"
  else
    nope "hooks pin: no-tag fallback wrong (ref '$(pin_of "$PIN_A")', see $TMP/out.log)"
  fi

  # tag present: the newest by version order wins, and the canary still blocks
  git -C "$PIN_SRC" tag hooks-v0.1.9
  git -C "$PIN_SRC" tag hooks-v0.1.10
  PIN_B="$TMP/pin-tag"; make_repo "$PIN_B"
  run_pin "$PIN_B" --repo "$PIN_B"
  if [[ "$(pin_of "$PIN_B")" == "hooks-v0.1.10" ]] \
     && grep -q "hooks pinned to hooks-v0.1.10" "$TMP/out.log" \
     && ! grep -q "no hooks-v\* tag" "$TMP/out.log"; then
    ok "hooks pin: newest hooks-v* tag written as ref (v0.1.10 over v0.1.9)"
  else
    nope "hooks pin: tag not pinned (ref '$(pin_of "$PIN_B")', see $TMP/out.log)"
  fi
  if run_pin "$PIN_B" --repo "$PIN_B" --verify \
     && grep -q "^ok canary:" "$TMP/out.log" && grep -q "^ok jobs:" "$TMP/out.log"; then
    ok "hooks pin: --verify resolves jobs and the canary blocks with a pinned tag"
  else
    nope "hooks pin: --verify failed with a pinned tag (see $TMP/out.log)"
  fi

  # a newer tag: upgrade reports the drift and leaves the file alone
  git -C "$PIN_SRC" tag hooks-v0.2.0
  pin_before="$(cat "$PIN_B/lefthook.yml")"
  run_pin "$PIN_B" --upgrade
  if grep -q "hooks pinned to hooks-v0.1.10, latest is hooks-v0.2.0 -- run: flowkit upgrade --repin" "$TMP/out.log" \
     && [[ "$(cat "$PIN_B/lefthook.yml")" == "$pin_before" ]]; then
    ok "upgrade: pin drift reported, config untouched without --repin"
  else
    nope "upgrade: drift not reported or config rewritten (see $TMP/out.log)"
  fi
  run_pin "$PIN_A" --repo "$PIN_A"
  if grep -q "hooks pinned to main, latest is hooks-v0.2.0 -- run: flowkit upgrade --repin" "$TMP/out.log" \
     && [[ "$(pin_of "$PIN_A")" == "main" ]]; then
    ok "hooks rerun: already-wired repo keeps its pin and is told how to move it"
  else
    nope "hooks rerun: pin note missing or pin moved (see $TMP/out.log)"
  fi

  # --repin moves only our ref: line; a second run is a no-op
  run_pin "$PIN_B" --upgrade --repin
  if grep -q "hooks repinned hooks-v0.1.10 -> hooks-v0.2.0" "$TMP/out.log" \
     && [[ "$(pin_of "$PIN_B")" == "hooks-v0.2.0" ]] \
     && [[ "$(grep -c . "$PIN_B/lefthook.yml")" == "$(printf '%s\n' "$pin_before" | grep -c .)" ]] \
     && grep -q "remotes refreshed" "$TMP/out.log"; then
    ok "upgrade --repin: pin moved to hooks-v0.2.0 and remotes refreshed"
  else
    nope "upgrade --repin: pin not moved (ref '$(pin_of "$PIN_B")', see $TMP/out.log)"
  fi
  # both configs carry our remote: --repin moves the pin in each
  PIN_L="$TMP/pin-both"; make_repo "$PIN_L"
  for f in lefthook.yml lefthook-local.yml; do
    remotes_yml "$PIN_L/$f" "$PIN_SRC" main
  done
  run_pin "$PIN_L" --upgrade --repin
  if [[ "$(pin_of "$PIN_L")" == "hooks-v0.2.0" ]] \
     && grep -q "ref: hooks-v0.2.0" "$PIN_L/lefthook-local.yml" \
     && grep -q "repinned main -> hooks-v0.2.0 in lefthook-local.yml" "$TMP/out.log"; then
    ok "upgrade --repin: lefthook-local.yml with our remote is repinned too"
  else
    nope "upgrade --repin: lefthook-local.yml left on main (see $TMP/out.log)"
  fi
  pin_after="$(cat "$PIN_B/lefthook.yml")"
  run_pin "$PIN_B" --upgrade --repin
  if grep -q "hooks pinned to hooks-v0.2.0 (latest)" "$TMP/out.log" \
     && [[ "$(cat "$PIN_B/lefthook.yml")" == "$pin_after" ]]; then
    ok "upgrade --repin: rerun at the latest tag is a no-op"
  else
    nope "upgrade --repin: rerun changed something (see $TMP/out.log)"
  fi

  # a pin the tag list does not know is never moved down
  git -C "$PIN_SRC" tag -d hooks-v0.2.0 >/dev/null
  run_pin "$PIN_B" --upgrade --repin
  if grep -q "which the tag list does not have" "$TMP/out.log" \
     && [[ "$(pin_of "$PIN_B")" == "hooks-v0.2.0" ]]; then
    ok "upgrade --repin: a pin missing from the tag list is never moved down"
  else
    nope "upgrade --repin: downgraded or wrong message (see $TMP/out.log)"
  fi

  # the remote decides: a tag only in the local clone is never pinned
  PIN_LOCAL="$TMP/pin-local"
  git clone -q "$PIN_SRC" "$PIN_LOCAL"
  git -C "$PIN_SRC" tag hooks-v0.3.0
  git -C "$PIN_LOCAL" tag hooks-v9.9.9
  PIN_C="$TMP/pin-localonly"; make_repo "$PIN_C"
  PIN_TAGS="$PIN_LOCAL" run_pin "$PIN_C" --repo "$PIN_C"
  if [[ "$(pin_of "$PIN_C")" == "hooks-v0.3.0" ]]; then
    ok "hooks pin: a tag only in the local clone is not pinned while the remote answers"
  else
    nope "hooks pin: pinned '$(pin_of "$PIN_C")', expected the remote's hooks-v0.3.0 (see $TMP/out.log)"
  fi
  # offline: an unreachable remote falls back to the local clone's tags
  PIN_D="$TMP/pin-offline"; make_repo "$PIN_D"
  PIN_REMOTE="$TMP/no-such-remote" PIN_TAGS="$PIN_LOCAL" run_pin "$PIN_D" --repo "$PIN_D"
  if [[ "$(pin_of "$PIN_D")" == "hooks-v9.9.9" ]]; then
    ok "hooks pin: unreachable remote falls back to the local clone's tags"
  else
    nope "hooks pin: offline fallback pinned '$(pin_of "$PIN_D")' (see $TMP/out.log)"
  fi

  # one definition of our remotes item: a trailing / or .git still counts
  for pin_sfx in / .git; do
    PIN_E="$TMP/pin-url$pin_sfx"; PIN_E="${PIN_E%/}-sfx"; make_repo "$PIN_E"
    remotes_yml "$PIN_E/lefthook.yml" "$PIN_SRC$pin_sfx" hooks-v0.1.9
    run_pin "$PIN_E" --upgrade
    if grep -q "hooks pinned to hooks-v0.1.9, latest is hooks-v0.3.0" "$TMP/out.log"; then
      ok "upgrade: git_url spelled with '$pin_sfx' is still our remotes item"
    else
      nope "upgrade: git_url with '$pin_sfx' not recognized (see $TMP/out.log)"
    fi
  done

  # no_auto_install: a hook type the config gains after wiring gets no stub on
  # the next commit, so --verify must name it and re-wiring must install it
  PIN_N="$TMP/pin-newhook"; make_repo "$PIN_N"
  run_pin "$PIN_N" --repo "$PIN_N"
  printf 'post-checkout:\n  jobs:\n    - name: hi\n      run: "true"\n' >> "$PIN_N/lefthook.yml"
  run_pin "$PIN_N" --repo "$PIN_N" --verify || true
  cp "$TMP/out.log" "$TMP/pin-newhook-v.log"
  run_pin "$PIN_N" --repo "$PIN_N" || true
  if grep -q "x post-checkout: declared in the merged config but no lefthook stub" "$TMP/pin-newhook-v.log" \
     && grep -q "run: flowkit hooks (or flowkit upgrade --repin)" "$TMP/pin-newhook-v.log" \
     && grep -q "ok post-checkout: effective hooksPath invokes lefthook" "$TMP/out.log"; then
    ok "verify: a hook type added after wiring is flagged; flowkit hooks installs its stub"
  else
    nope "verify: new hook type not flagged or not healed (see $TMP/pin-newhook-v.log / out.log)"
  fi

  run_pin "$TMP" --upgrade --repin
  if grep -q "x --repin: not inside a repo wired" "$TMP/out.log" && grep -q "upgrade --repin --all <dir>" "$TMP/out.log"; then
    ok "upgrade --repin outside a wired repo: says so instead of doing nothing"
  else
    nope "upgrade --repin outside a wired repo: no message (see $TMP/out.log)"
  fi

  # consumer feedback: --dry-run moves nothing, the old heading is named, a newer brew tool is optional
  PIN_D="$TMP/pin-dry"; make_repo "$PIN_D"
  run_pin "$PIN_D" --repo "$PIN_D"
  dry_latest="$(pin_of "$PIN_D")"
  sed -i.bak 's/^\([[:space:]]*ref:[[:space:]]*\).*/\1hooks-v0.1.9/' "$PIN_D/lefthook.yml" && rm -f "$PIN_D/lefthook.yml.bak"
  printf '## ship config\n\nlint: true\n' > "$PIN_D/CLAUDE.md"
  mkdir -p "$PIN_D/ci" "$PIN_D/docs/JOURNAL"
  echo "# lint runs from the ## ship config block" > "$PIN_D/ci/check.yml"
  mkdir -p "$PIN_D/pkg"
  echo "renamed ## ship config today" > "$PIN_D/docs/JOURNAL/NOTE.md"
  echo "- moved the ## ship config block" > "$PIN_D/pkg/CHANGELOG.md"
  git -C "$PIN_D" add ci/check.yml docs/JOURNAL/NOTE.md pkg/CHANGELOG.md
  dry_rc=0; run_pin "$PIN_D" --upgrade --repin --dry-run || dry_rc=$?
  if [[ "$dry_rc" == 1 ]] && grep -q -- "-- updates pending" "$TMP/out.log" && grep -q -- "-- pin-dry: dry run: would set ref: hooks-v0.1.9 -> $dry_latest in lefthook.yml; nothing changed" "$TMP/out.log" \
     && grep -q "remotes cache not refreshed (dry run)" "$TMP/out.log" \
     && grep -q "'## ship config' is the old heading" "$TMP/out.log" \
     && grep -q "'## ship config' also named in: ci/check.yml$" "$TMP/out.log" \
     && [[ "$(pin_of "$PIN_D")" == "hooks-v0.1.9" ]]; then
    ok "upgrade --repin --dry-run: names the ref: change, touches nothing, flags the old heading"
  else
    nope "upgrade --repin --dry-run: wrong plan or file changed (see $TMP/out.log)"
  fi
  cp "$PIN_D/lefthook.yml" "$TMP/pin-dry.yml"
  grep -v '^[[:space:]]*ref:' "$TMP/pin-dry.yml" > "$PIN_D/lefthook.yml"
  run_pin "$PIN_D" --upgrade --repin --dry-run || true
  if grep -q "no ref: line under our remotes item in lefthook.yml -- a repin cannot move it" "$TMP/out.log" \
     && ! grep -q "would set ref:" "$TMP/out.log"; then
    ok "upgrade --repin --dry-run: no ref: line is reported, never promised as a change"
  else
    nope "upgrade --repin --dry-run: promised a ref change on a config with no ref: (see $TMP/out.log)"
  fi
  cp "$TMP/pin-dry.yml" "$PIN_D/lefthook.yml"
  printf '## preship config\n\nlint: true\n' > "$PIN_D/CLAUDE.md"
  run_pin "$PIN_D" --upgrade --repin || true
  grep -q "is the old heading" "$TMP/out.log" && nope "upgrade: '## preship config' read as the old heading (see $TMP/out.log)"
  mkdir -p "$TMP/brew-newer"
  # shellcheck disable=SC2016  # $1 belongs to the stub, not to this shell
  printf '#!/bin/sh\n[ "$1" = outdated ] && echo lefthook\nexit 0\n' > "$TMP/brew-newer/brew"; chmod +x "$TMP/brew-newer/brew"
  dry_rc=0; PATH="$TMP/brew-newer:$PATH" run_pin "$PIN_D" --upgrade || dry_rc=$?
  if [[ "$dry_rc" == 0 ]] && grep -q "newer in brew (optional)" "$TMP/out.log" \
     && grep -q -- "-- nothing pending (· lines above are optional)" "$TMP/out.log"; then
    ok "upgrade: a newer lefthook in brew is optional, exit 0 when the repo has nothing pending"
  else
    nope "upgrade: newer brew tool still fails the run (rc $dry_rc, see $TMP/out.log)"
  fi
  if "$FLOWKIT" upgrade --all --dry-run --help > "$TMP/up-help.log" 2>&1 && grep -q -- "--repin --dry-run" "$TMP/up-help.log" \
     && ! grep -q "^Usage: flowkit <subcommand>" "$TMP/up-help.log"; then
    ok "flowkit upgrade --help: its own usage, with --dry-run and the exit rule"
  else
    nope "flowkit upgrade --help: general help or no --dry-run (see $TMP/up-help.log)"
  fi
  ( cd "$PIN_D" && FK_CENTRAL_ROOT="$REPO_DIR" && . "$REPO_DIR/.lefthook/lib/common.sh" \
    && fk_gitleaks git --staged --redact ) > "$TMP/gl-quiet.log" 2>&1 || true
  # an override of the renamed job holds the repin; a long list of old refs is counted, not cut
  PIN_O="$TMP/pin-oldjob"; make_repo "$PIN_O"
  run_pin "$PIN_O" --repo "$PIN_O"
  sed -i.bak 's/^\([[:space:]]*ref:[[:space:]]*\).*/\1hooks-v0.1.9/' "$PIN_O/lefthook.yml" && rm -f "$PIN_O/lefthook.yml.bak"
  printf 'pre-push:\n  jobs:\n    - name: ship-config-gate # off while debugging\n      skip: true\n' > "$PIN_O/lefthook-local.yml"
  dry_o=0; run_pin "$PIN_O" --upgrade --repin --dry-run || dry_o=$?
  if [[ "$dry_o" == 1 ]] && grep -q "held until the override above is renamed" "$TMP/out.log" \
     && ! grep -q "would set ref:" "$TMP/out.log"; then
    ok "upgrade --repin --dry-run: a held pin is reported as held, not as a coming move"
  else
    nope "upgrade --repin --dry-run: held pin previewed as a move (rc $dry_o, see $TMP/out.log)"
  fi
  for i in 1 2 3 4 5 6 7; do echo "see ## ship config" > "$PIN_O/ref$i.md"; done
  git -C "$PIN_O" add ref1.md ref2.md ref3.md ref4.md ref5.md ref6.md ref7.md
  old_rc=0; run_pin "$PIN_O" --upgrade --repin || old_rc=$?
  if [[ "$old_rc" == 1 ]] && [[ "$(pin_of "$PIN_O")" == "hooks-v0.1.9" ]] \
     && grep -q "override the job 'ship-config-gate', now 'preship-config-gate'" "$TMP/out.log" \
     && ! grep -q "run: flowkit upgrade --repin" "$TMP/out.log" \
     && grep -q "also named in: ref1.md, ref2.md, ref3.md, ref4.md, ref5.md (+2 more)$" "$TMP/out.log"; then
    ok "upgrade --repin: an override of the old job name holds the pin; old refs listed with +N more"
  else
    nope "upgrade --repin: old job override moved the pin or refs list wrong (rc $old_rc, see $TMP/out.log)"
  fi
  # --quiet keeps only what is not ok, with the real exit; a repin prunes caches no config pins
  PIN_Q="$TMP/pin-quiet"; make_repo "$PIN_Q"
  run_pin "$PIN_Q" --repo "$PIN_Q"
  q_cache="$(git -C "$PIN_Q" rev-parse --absolute-git-dir)/info/lefthook-remotes"
  q_base="$(basename "$PIN_SRC")"
  mkdir -p "$q_cache/$q_base-hooks-v0.0.1" "$q_cache/$q_base-hooks--v0.0.2" "$q_cache/other-hooks-v0.0.1"
  q_pin="$(pin_of "$PIN_Q")"
  printf '  - git_url: %s\n    ref: hooks-v0.1.9\n' "$PIN_SRC" >> "$PIN_Q/lefthook.yml"
  q_rc=0; run_pin "$PIN_Q" --upgrade --quiet || q_rc=$?
  if [[ "$q_rc" == 0 ]] && ! grep -q '^ok ' "$TMP/out.log" && grep -q -- "^-- everything up to date" "$TMP/out.log" \
     && [[ ! -d "$q_cache/$q_base-hooks-v0.0.1" && ! -d "$q_cache/$q_base-hooks--v0.0.2" && -d "$q_cache/other-hooks-v0.0.1" ]] \
     && ls -d "$q_cache/$q_base"-hooks*v0.1.9 >/dev/null 2>&1 \
     && ls -d "$q_cache/$q_base"-hooks*"${q_pin#hooks-}" >/dev/null 2>&1; then
    ok "upgrade --quiet: no ok lines, real exit; old caches of our remote pruned, the pinned one and others kept"
  else
    nope "upgrade --quiet / cache prune wrong (rc $q_rc, see $TMP/out.log; $(cd "$q_cache" && echo *))"
  fi
  sed -i.bak -e '/^  - git_url: .*\n*/{N;/hooks-v0.1.9/d;}' "$PIN_Q/lefthook.yml" && rm -f "$PIN_Q/lefthook.yml.bak"
  [[ "$(pin_of "$PIN_Q")" == "$q_pin" ]] || nope "fixture: second remotes item not removed"
  sed -i.bak 's/^\([[:space:]]*ref:[[:space:]]*\).*/\1hooks-v0.1.9/' "$PIN_Q/lefthook.yml" && rm -f "$PIN_Q/lefthook.yml.bak"
  run_pin "$PIN_Q" --upgrade --repin --quiet || true
  if grep -q "hooks repinned hooks-v0.1.9 -> " "$TMP/out.log" && [[ "$(grep -c '^ok ' "$TMP/out.log")" == 1 ]]; then
    ok "upgrade --repin --quiet: the repin line to commit stays, other ok lines go"
  else
    nope "upgrade --repin --quiet: repin line hidden or ok noise kept (see $TMP/out.log)"
  fi
  if ! run_pin "$PIN_Q" --upgrade --repin --all . --quiet && grep -q "quiet is for one repo" "$TMP/err.log"; then
    ok "upgrade --quiet with --all: rejected"
  else
    nope "upgrade --quiet with --all should be rejected (see $TMP/err.log)"
  fi
  printf 'token = "ghp_%s"\n' "8kQ2mZx7Rt4Lp9Wv3Nc6Hy1Bd5Fg0Js2Ke7A" > "$PIN_D/leak.txt"
  git -C "$PIN_D" add leak.txt
  gl_rc=0; ( cd "$PIN_D" && FK_CENTRAL_ROOT="$REPO_DIR" && . "$REPO_DIR/.lefthook/lib/common.sh" \
    && fk_gitleaks git --staged --redact ) > "$TMP/gl-leak.log" 2>&1 || gl_rc=$?
  git -C "$PIN_D" rm -q --cached leak.txt; rm -f "$PIN_D/leak.txt"
  if [[ ! -s "$TMP/gl-quiet.log" && "$gl_rc" == 1 ]] && grep -q "leaks found: 1" "$TMP/gl-leak.log" \
     && ! grep -q "$(printf '\033')" "$TMP/gl-leak.log"; then
    ok "gitleaks in the hooks: a clean scan prints nothing, a finding still prints (no color)"
  else
    nope "gitleaks in the hooks: banner or color codes leak (see $TMP/gl-quiet.log)"
  fi
else
  echo "· lefthook/gitleaks not installed -- hooks pin fixtures skipped (non-fatal)"
fi
