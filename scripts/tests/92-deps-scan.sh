# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/FLOWKIT/REPO_DIR come from 00-helpers.sh via the runner
# ── flowkit deps-scan: dependency and app-cost risk, offline, never "clean" for what it did not read ──

DS="$TMP/deps-app"; mkdir -p "$DS"
( cd "$DS" && bash "$REPO_DIR/evals/deps-review-app/fixture.sh" ) > /dev/null 2>&1
"$FLOWKIT" deps-scan "$DS" > "$TMP/ds1.log" 2>&1; rc=$?
m="$(missing_lines "$TMP/ds1.log" 'x A1 secret in the client bundle' 'NEXT_PUBLIC_OPENAI_API_KEY' 'x A2 remote Google Fonts' \
  'x A3 no privacy page' 'x D3 resolved outside the npm registry' '? D2 install scripts' 'sharp@0.34.1' \
  '? A4 sends SMS/email' 'twilio' '? A5 usage-billed services' 'openai' 'not assessed: D5 known advisories')"
if [[ "$rc" -eq 1 && -z "$m" ]] && ! grep -q 'SUPABASE_ANON_KEY' "$TMP/ds1.log" && ! grep -q 'FAKE0000' "$TMP/ds1.log"; then
  ok "deps-scan: the eval fixture's planted costs are found; anon key passes; no secret value printed"
else nope "deps-scan: fixture (rc=$rc, missing:$m, see $TMP/ds1.log)"; fi

DC="$TMP/deps-clean"; mkdir -p "$DC/api"
printf '{ "name": "c", "dependencies": { "left-pad": "1.3.0" } }\n' > "$DC/package.json"
printf '{ "lockfileVersion": 3, "packages": { "": {}, "node_modules/left-pad": { "version": "1.3.0", "resolved": "https://registry.npmjs.org/left-pad/-/left-pad-1.3.0.tgz" } } }\n' > "$DC/package-lock.json"
printf 'const k = process.env.NEXT_PUBLIC_STRIPE_SECRET_KEY;\n' > "$DC/api/charge.ts"
"$FLOWKIT" deps-scan "$DC" > "$TMP/ds2.log" 2>&1; rc=$?
if [[ "$rc" -eq 0 ]] && grep -q 'ok deps-scan: no findings among what was assessed' "$TMP/ds2.log" \
  && grep -q '? A1 public prefix on a secret.*server-side only' "$TMP/ds2.log" && grep -q 'not assessed: D5' "$TMP/ds2.log"; then
  ok "deps-scan: a pinned repo is clean only 'among what was assessed'; a server-side public-prefixed secret is a question"
else nope "deps-scan: clean repo (rc=$rc, see $TMP/ds2.log)"; fi

DY="$TMP/deps-yarn"; mkdir -p "$DY"
printf '{ "name": "y", "dependencies": { "a": "*" } }\n' > "$DY/package.json"; : > "$DY/yarn.lock"
"$FLOWKIT" deps-scan "$DY" > "$TMP/ds3.log" 2>&1; rc=$?
if [[ "$rc" -eq 1 ]] && grep -q 'x D4 floating version' "$TMP/ds3.log" && grep -q 'not assessed: D2 install scripts, D3 resolved sources: yarn.lock is not read' "$TMP/ds3.log"; then
  ok "deps-scan: an unread lockfile format is 'not assessed', never clean"
else nope "deps-scan: yarn repo (rc=$rc, see $TMP/ds3.log)"; fi

DN="$TMP/deps-none"; mkdir -p "$DN"
"$FLOWKIT" deps-scan "$DN" > /dev/null 2>&1; rc=$?
if [[ "$rc" -eq 2 ]]; then ok "deps-scan: nothing to scan exits 2"; else nope "deps-scan: empty dir exit $rc, want 2"; fi

DF="$TMP/deps-fp"; mkdir -p "$DF/lib/src/api" "$DF/lib/src/__tests__" "$DF/py"
printf '{ "name": "ui-lib", "peerDependencies": { "react": ">=18" }, "dependencies": { "clsx": "2.1.1" } }\n' > "$DF/lib/package.json"
printf '{ "lockfileVersion": 3, "packages": { "": {}, "node_modules/clsx": { "version": "2.1.1", "resolved": "https://registry.npmjs.org/clsx/-/clsx-2.1.1.tgz" } } }\n' > "$DF/lib/package-lock.json"
printf 'export const k = import.meta.env.VITE_OPENAI_API_KEY;\n' > "$DF/lib/src/api/openai.ts"
printf 'expect(process.env.NEXT_PUBLIC_STRIPE_SECRET_KEY).toBeDefined(); // fonts.googleapis.com\n' > "$DF/lib/src/__tests__/env.test.ts"
printf '[project]\nname = "svc"\ndependencies = ["httpx==0.27.0"]\n[project.urls]\nHomepage = "https://example.test"\n' > "$DF/py/pyproject.toml"
"$FLOWKIT" deps-scan "$DF" > "$TMP/ds5.log" 2>&1
if grep -q 'x A1 secret in the client bundle.*VITE_OPENAI_API_KEY' "$TMP/ds5.log" && ! grep -qE '^ *[x?] A[23] |STRIPE|example\.test' "$TMP/ds5.log"; then
  ok "deps-scan: src/api in an SPA is client code; tests, peer-only React and project URLs are not findings"
# finding lines only: a bare A2 also matched the random tmp dir name in the log header
else nope "deps-scan: false positives or negatives (see $TMP/ds5.log)"; fi
