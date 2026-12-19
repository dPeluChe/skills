# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/INSTALL/FF_REMOTE/WRAPPER come from 00-helpers.sh via the runner
# ── pre-push gate: quiet on success with one final line, full output on failure,
# FLOWKIT_HOOKS_VERBOSE=1 streams; flowkit hooks --verify --code runs it for real ──

ok_gate() { # $1 = fixture dir, $2 = pushed files; env passes through
  # shellcheck disable=SC2086  # the file list is split on purpose
  ( cd "$1" && sh "$WRAPPER" $2 ) > "$TMP/out.log" 2> "$TMP/err.log"
}

make_fixture "$TMP/okl-pass" <<'EOF'
## preship config

```yaml
lint: echo NOISY-LINT-LINE
typecheck: echo NOISY-TYPECHECK-LINE
```
EOF
if ok_gate "$TMP/okl-pass" "src/app.ts" \
   && grep -q "pre-push ok: lint, typecheck in [0-9]*s (build and tests run in flowkit gate --full, not on push)" "$TMP/err.log" \
   && ! grep -q "NOISY" "$TMP/err.log" && [[ "$(wc -l < "$TMP/err.log" | tr -d ' ')" == 1 ]]; then
  ok "gate: a passing push prints one line naming what ran and what did not, none of the command output"
else
  nope "gate: quiet success wrong (see $TMP/err.log)"
fi
if FLOWKIT_HOOKS_VERBOSE=1 ok_gate "$TMP/okl-pass" "src/app.ts" \
   && grep -q "lint: echo NOISY-LINT-LINE" "$TMP/err.log" && grep -q "^NOISY-LINT-LINE" "$TMP/err.log" \
   && grep -q "^NOISY-TYPECHECK-LINE" "$TMP/err.log" && grep -q "pre-push ok:" "$TMP/err.log"; then
  ok "gate: FLOWKIT_HOOKS_VERBOSE=1 streams each command and its output, then the final line"
else
  nope "gate: verbose mode wrong (see $TMP/err.log)"
fi

make_fixture "$TMP/okl-fail" <<'EOF'
## preship config

```yaml
lint: echo LINT-PASSED-QUIETLY
typecheck: echo TYPE-ERROR-DETAIL; echo second line; false
```
EOF
if ! ok_gate "$TMP/okl-fail" "src/app.ts" \
   && grep -q "typecheck: echo TYPE-ERROR-DETAIL" "$TMP/err.log" && grep -q "^TYPE-ERROR-DETAIL" "$TMP/err.log" \
   && grep -q "^second line" "$TMP/err.log" && grep -q "pre-push FAILED" "$TMP/err.log" \
   && ! grep -q "LINT-PASSED-QUIETLY\|pre-push ok:" "$TMP/err.log"; then
  ok "gate: a failure prints the failing command and all its output, not the commands that passed"
else
  nope "gate: failure output wrong (see $TMP/err.log)"
fi

make_fixture "$TMP/okl-lintonly" <<'EOF'
## preship config

```yaml
lint: "true"
```
EOF
if ok_gate "$TMP/okl-lintonly" "src/app.ts" \
   && grep -q "preship config has no typecheck: key -- typecheck skipped" "$TMP/err.log" \
   && grep -q "pre-push ok: lint in" "$TMP/err.log" && ! grep -q "ok: lint, typecheck" "$TMP/err.log"; then
  ok "gate: a missing typecheck key is named and the final line lists only lint"
else
  nope "gate: partial config wrong (see $TMP/err.log)"
fi

if command -v lefthook >/dev/null 2>&1 && command -v gitleaks >/dev/null 2>&1; then
  OK_GCFG="$TMP/okl-gitconfig"; : > "$OK_GCFG"
  OK_SRC="$TMP/okl-remote"; git clone -q "$FF_REMOTE" "$OK_SRC"
  run_okl() { # $1 = cwd, rest = install.sh args
    local cwd="$1"; shift
    ( cd "$cwd" && REMOTE_URL="$OK_SRC" HOOKS_TAG_SRC="$OK_SRC" AGENTS_SKILLS_DIR="$TMP/okl-agents" \
      CLAUDE_SKILLS_DIR="$TMP/okl-claude" GIT_CONFIG_GLOBAL="$OK_GCFG" bash "$INSTALL" "$@" ) \
      > "$TMP/out.log" 2> "$TMP/err.log" < /dev/null
  }
  okl_repo() { # $1 = dir, $2 = typecheck command ("" = no preship block), $3 = "nocode" for a repo with no source file
    mkdir -p "$1/src"; git -C "$1" init -q; git -C "$1" symbolic-ref HEAD refs/heads/main
    echo 'A=1' > "$1/.env.example"
    if [[ "${3:-}" != nocode ]]; then
      echo 'export const a = 1' > "$1/src/app.ts"
      mkdir -p "$1/convex/_generated"; echo 'export declare const api: {}' > "$1/convex/_generated/api.d.ts"
    fi
    # shellcheck disable=SC2016  # literal markdown fence
    if [[ -n "$2" ]]; then printf '## preship config\n\n```yaml\nlint: "true"\ntypecheck: %s\n```\n' "$2" > "$1/CLAUDE.md"
    else echo '# no gate here' > "$1/CLAUDE.md"; fi
    git -C "$1" add -A; GIT_CONFIG_GLOBAL="$OK_GCFG" git -C "$1" -c user.email=t@t.t -c user.name=t commit -q -m base
  }
  okl_wired() { okl_repo "$@"; run_okl "$1" --repo "$1" > /dev/null 2>&1 || true; }
  okl_wired "$TMP/okl-w1" "true"
  if run_okl "$TMP/okl-w1" --repo "$TMP/okl-w1" --verify --code \
     && grep -q "^ok code push: pre-push ok: lint, typecheck in [0-9]*s .*simulated on src/app.ts, nothing pushed" "$TMP/out.log" \
     && grep -q "PASS" "$TMP/out.log"; then
    ok "hooks --verify --code: picks hand-written source over a dotfile and a generated file that sort first, and shows the gate's final line"
  else
    nope "hooks --verify --code: pass case wrong (see $TMP/out.log)"
  fi
  okl_wired "$TMP/okl-w2" "false"
  if ! run_okl "$TMP/okl-w2" --repo "$TMP/okl-w2" --verify --code \
     && grep -q "^x code push: the effective pre-push FAILED on src/app.ts" "$TMP/out.log"; then
    ok "hooks --verify --code: a failing gate fails the verify"
  else
    nope "hooks --verify --code: failing gate not caught (see $TMP/out.log)"
  fi
  okl_wired "$TMP/okl-w3" ""
  if run_okl "$TMP/okl-w3" --repo "$TMP/okl-w3" --verify --code \
     && grep -q "^! code push: passes, but the repo has no '## preship config' block" "$TMP/out.log"; then
    ok "hooks --verify --code: no preship block is a warning, not a false pass"
  else
    nope "hooks --verify --code: no-block case wrong (see $TMP/out.log)"
  fi
  okl_wired "$TMP/okl-w4" "true" nocode
  if run_okl "$TMP/okl-w4" --repo "$TMP/okl-w4" --verify --code \
     && grep -q "^ok code push: pre-push ok: .*simulated on .env.example" "$TMP/out.log"; then
    ok "hooks --verify --code: with no source file it falls back to any file the gate does not skip"
  else
    nope "hooks --verify --code: fallback case wrong (see $TMP/out.log)"
  fi
fi
