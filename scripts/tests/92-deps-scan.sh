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
if [[ "$rc" -eq 0 ]] && grep -q -- '^-- deps-scan: no findings among what was assessed; incomplete: 2 not assessed' "$TMP/ds2.log" && ! grep -q '^ok deps-scan' "$TMP/ds2.log" \
  && grep -q '? A1 public prefix on a secret.*server-side only' "$TMP/ds2.log" && grep -q 'not assessed: D5' "$TMP/ds2.log"; then
  ok "deps-scan: a pinned repo is clean only 'among what was assessed'; a server-side public-prefixed secret is a question"
else nope "deps-scan: clean repo (rc=$rc, see $TMP/ds2.log)"; fi

DY="$TMP/deps-yarn"; mkdir -p "$DY"
printf '{ "name": "y", "dependencies": { "a": "*" } }\n' > "$DY/package.json"; : > "$DY/yarn.lock"
"$FLOWKIT" deps-scan "$DY" > "$TMP/ds3.log" 2>&1; rc=$?
if [[ "$rc" -eq 1 ]] && grep -q 'x D4 floating version' "$TMP/ds3.log" && grep -q 'not assessed: D2 install scripts, D3 resolved sources: yarn.lock is not read' "$TMP/ds3.log"; then
  ok "deps-scan: an unread lockfile format is 'not assessed', never clean"
else nope "deps-scan: yarn repo (rc=$rc, see $TMP/ds3.log)"; fi

printf '{ "name": "y", "dependencies": { "a": "1.0.0" } }\n' > "$DY/package.json"
"$FLOWKIT" deps-scan "$DY" > "$TMP/ds3b.log" 2>&1
if grep -q -- '-- deps-scan: incomplete: 1 lockfile(s) not read (yarn.lock)' "$TMP/ds3b.log" && ! grep -q '^ok deps-scan' "$TMP/ds3b.log"; then
  ok "deps-scan: with a lockfile it did not read the last line says incomplete, not ok"
else nope "deps-scan: an unread lockfile closes as ok (see $TMP/ds3b.log)"; fi

DN="$TMP/deps-none"; mkdir -p "$DN"
"$FLOWKIT" deps-scan "$DN" > /dev/null 2>&1; rc=$?
if [[ "$rc" -eq 2 ]]; then ok "deps-scan: nothing to scan exits 2"; else nope "deps-scan: empty dir exit $rc, want 2"; fi
printf 'FROM a\nRUN curl https://example.com/i.sh | sh\n' > "$DN/Dockerfile"
"$FLOWKIT" deps-scan "$DN" > "$TMP/ds-only.log" 2>&1; rc=$?
if [[ "$rc" -eq 1 ]] && grep -q 'x D7' "$TMP/ds-only.log"; then ok "deps-scan: a repo with only a Dockerfile is read"; else nope "deps-scan: only a Dockerfile (rc=$rc, see $TMP/ds-only.log)"; fi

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

DP="$TMP/deps-pnpm"; mkdir -p "$DP/v6" "$DP/v9" "$DP/allow"
for d in v6 v9 allow; do printf '{"name":"%s","dependencies":{"left-pad":"1.3.0"}}\n' "$d" > "$DP/$d/package.json"; done
printf "lockfileVersion: '6.0'\n\npackages:\n\n  /esbuild@0.21.5:\n    resolution: {integrity: sha512-x}\n    requiresBuild: true\n\n  /keytar@7.9.0:\n    resolution: {integrity: sha512-x}\n    requiresBuild: true\n\n  /@img/sharp-darwin-x64@1.0.0:\n    resolution: {integrity: sha512-x}\n    requiresBuild: true\n    dev: true\n    optional: true\n" > "$DP/v6/pnpm-lock.yaml"
printf "lockfileVersion: '9.0'\n\npackages:\n\n  '@acme/sdk@https://files.example.com/sdk.tgz':\n    resolution: {integrity: sha512-x, tarball: https://files.example.com/sdk.tgz}\n\n  left-pad@1.3.0:\n    resolution: {integrity: sha512-x}\n\nsnapshots:\n\n  left-pad@1.3.0: {}\n" > "$DP/v9/pnpm-lock.yaml"
printf "lockfileVersion: '9.0'\n\npackages:\n\n  left-pad@1.3.0:\n    resolution: {integrity: sha512-x}\n" > "$DP/allow/pnpm-lock.yaml"
printf 'allowBuilds:\n  esbuild: true # the platform binary\n  "@scope/native": true\n  phase: false # its own hooks\n' > "$DP/allow/pnpm-workspace.yaml"
"$FLOWKIT" deps-scan "$DP" > "$TMP/ds6.log" 2>&1; rc=$?
m="$(missing_lines "$TMP/ds6.log" 'v6/pnpm-lock.yaml: 1 package(s) run code at install (keytar)' \
  'D3 resolved outside the npm registry   v9/pnpm-lock.yaml: @acme/sdk <- https://files.example.com/sdk.tgz' \
  'v9/pnpm-lock.yaml (version 9.0) does not record them' 'allow/pnpm-lock.yaml: 1 package(s) run code at install (@scope/native)')"
if [[ "$rc" -eq 1 && -z "$m" ]] && ! grep -qE 'D1|is not read|phase' "$TMP/ds6.log"; then
  ok "deps-scan: pnpm-lock.yaml is read: install scripts from requiresBuild or the allow list, a tarball source, and version 9 without a list is not assessed"
else nope "deps-scan: pnpm (rc=$rc, missing:$m, see $TMP/ds6.log)"; fi

DO="$TMP/deps-pnpm-opt"; mkdir -p "$DO/app"
printf '{"name":"root","private":true}\n' > "$DO/package.json"
printf '{"name":"app","optionalDependencies":{"keytar":"7.9.0"}}\n' > "$DO/app/package.json"
printf "lockfileVersion: '6.0'\n\nimporters:\n\n  .: {}\n\n  app:\n    optionalDependencies:\n      keytar: 7.9.0\n\npackages:\n\n  /keytar@7.9.0:\n    resolution: {integrity: sha512-x}\n    requiresBuild: true\n    optional: true\n" > "$DO/pnpm-lock.yaml"
"$FLOWKIT" deps-scan "$DO" > "$TMP/ds12.log" 2>&1
if grep -q 'not assessed: D2 install scripts: 1 optional package(s) in pnpm-lock.yaml may run code at install (keytar)' "$TMP/ds12.log" \
   && ! grep -q 'install scripts: none' "$TMP/ds12.log"; then
  ok "deps-scan: a root with no dependencies still has its lockfile read, and an optional package that may build is not called none"
else nope "deps-scan: pnpm workspace root or optional builds (see $TMP/ds12.log)"; fi

DK="$TMP/deps-docker"; mkdir -p "$DK"
printf '{"name":"d","dependencies":{"left-pad":"1.3.0"}}\n' > "$DK/package.json"
printf 'FROM node:22\nCOPY package.json pnpm-lock.yaml ./\nRUN pnpm install --frozen-lockfile\n' > "$DK/Dockerfile"
"$FLOWKIT" deps-scan "$DK" > "$TMP/ds7.log" 2>&1; rc=$?
if [[ "$rc" -eq 0 ]] && grep -q '? D1 no lockfile in this tree .*Dockerfile uses pnpm-lock.yaml' "$TMP/ds7.log" && ! grep -q 'x D1' "$TMP/ds7.log"; then
  ok "deps-scan: no lockfile, but the Dockerfile installs from one: a question about a partial copy, not a finding"
else nope "deps-scan: partial copy (rc=$rc, see $TMP/ds7.log)"; fi
DU="$TMP/deps-uses"; mkdir -p "$DU/note/.github/workflows" "$DU/two/.github/workflows" "$DU/two/locked" "$DU/two/loose"
cp "$DK/package.json" "$DU/note/"; printf '# the old CI ran: npm ci\non: push\n' > "$DU/note/.github/workflows/ci.yml"
cp "$DK/package.json" "$DU/two/locked/"; cp "$DK/package.json" "$DU/two/loose/"; printf '{"packages":{}}\n' > "$DU/two/locked/package-lock.json"
printf 'run: cd locked && npm ci\n' > "$DU/two/.github/workflows/ci.yml"
"$FLOWKIT" deps-scan "$DU/note" > "$TMP/ds13.log" 2>&1; "$FLOWKIT" deps-scan "$DU/two" > "$TMP/ds14.log" 2>&1
if grep -qE 'x D1 no lockfile +package.json' "$TMP/ds13.log" && grep -qE 'x D1 no lockfile +loose/package.json' "$TMP/ds14.log"; then
  ok "deps-scan: a comment, or a build file about another package's lockfile, does not excuse a missing one"
else nope "deps-scan: lockfile evidence (see $TMP/ds13.log $TMP/ds14.log)"; fi

DW="$TMP/deps-cargo"; mkdir -p "$DW"/{crates/solo,crates/a,crates/deep/b,tools/gen,lib,wasm,stray} "$TMP/deps-crate"
cat > "$DW/Cargo.toml" <<'TOML'
[workspace]
members = [
    # a note with a bracket ] and "quotes"
    "crates/*", # the product
    'tools/gen',
]
exclude = ["wasm", "crates/solo"]
TOML
touch "$DW/Cargo.lock"
for c in crates/solo crates/a crates/deep/b tools/gen lib wasm stray; do printf '[package]\nname = "x"\n' > "$DW/$c/Cargo.toml"; done
printf '[dependencies]\nlib = { path = "../../lib" }\n' >> "$DW/crates/a/Cargo.toml"
printf '[package]\nname = "b"\nworkspace = "../../.."\n' > "$DW/crates/deep/b/Cargo.toml"
printf '[package]\nname = "alone"\n' > "$TMP/deps-crate/Cargo.toml"
"$FLOWKIT" deps-scan "$DW" > "$TMP/ds8.log" 2>&1; rc=$?
"$FLOWKIT" deps-scan "$TMP/deps-crate" > "$TMP/ds9.log" 2>&1; rc2=$?
got="$(grep -oE 'D1 no lockfile +[^:]+' "$TMP/ds8.log" | awk '{print $NF}' | sort | tr '\n' ' ')"
if [[ "$rc" -eq 1 && "$got" == "crates/solo/Cargo.toml stray/Cargo.toml wasm/Cargo.toml " && "$rc2" -eq 1 ]] && grep -q 'D1 no lockfile' "$TMP/ds9.log"; then
  ok "deps-scan: the workspace Cargo.lock covers members by glob, by name, by path dependency and by package.workspace; an excluded, a stray and a lone crate still need their own"
else nope "deps-scan: cargo workspace (rc=$rc/$rc2, got: $got, see $TMP/ds8.log $TMP/ds9.log)"; fi

rm "$DW/Cargo.lock"; "$FLOWKIT" deps-scan "$DW" > "$TMP/ds10.log" 2>&1
DG="$TMP/deps-go"; mkdir -p "$DG/bare" "$DG/real"
printf 'module a\n\ngo 1.26\n' > "$DG/bare/go.mod"; printf 'module b\n\nrequire example.com/x v1.0.0\n' > "$DG/real/go.mod"
"$FLOWKIT" deps-scan "$DG" > "$TMP/ds11.log" 2>&1
if [[ "$(grep -c 'D1 no lockfile' "$TMP/ds10.log")" -eq 4 ]] && grep -qE 'D1 no lockfile +Cargo.toml' "$TMP/ds10.log" \
   && [[ "$(grep -c 'D1 no lockfile' "$TMP/ds11.log")" -eq 1 ]] && grep -qE 'D1 no lockfile +real/go.mod' "$TMP/ds11.log"; then
  ok "deps-scan: a workspace with no Cargo.lock is one finding, at its root; a Go module that requires nothing needs no go.sum"
else nope "deps-scan: workspace root or bare go.mod (see $TMP/ds10.log $TMP/ds11.log)"; fi

# ── what a build file downloads (D7), a lockfile made optional (D1), dev tools in requirements.txt (D8) ──
DD="$TMP/deps-build"; mkdir -p "$DD/.github/workflows"
cat > "$DD/Dockerfile" <<'DOCKER'
FROM python:3.13
RUN curl -fsSL https://example.com/install.sh | bash
RUN curl -fsSL -o /tmp/a.tgz https://example.com/a.tgz \
  && echo "abc  /tmp/a.tgz" | sha256sum -c -
RUN wget https://example.com/b.tgz
RUN bun install --frozen-lockfile || bun install
RUN npm ci || npm ci --ignore-scripts
# RUN curl https://example.com/old.sh | sh
HEALTHCHECK CMD curl -f http://localhost:8080/health || exit 1
DOCKER
printf 'jobs:\n  a:\n    steps:\n      - run: |\n          curl -fsSLO https://example.com/c.tgz\n          sha256sum -c c.sum\n' > "$DD/.github/workflows/ci.yml"
printf 'fastapi==1.0\npytest==9.0\nblack==26.1\n' > "$DD/requirements.txt"; printf 'mypy==2.0\n' > "$DD/requirements-dev.txt"
"$FLOWKIT" deps-scan "$DD" > "$TMP/ds15.log" 2>&1; rc=$?
if [[ "$rc" -eq 1 && "$(grep -c ' D7 ' "$TMP/ds15.log")" -eq 2 && "$(grep -c 'D1 lockfile made optional' "$TMP/ds15.log")" -eq 1 ]] \
   && grep -q 'x D7 download run as it comes .*install.sh | bash' "$TMP/ds15.log" && grep -q '? D7 download with no checksum .*b.tgz' "$TMP/ds15.log" \
   && grep -q '? D8 dev tools with the runtime ones .*requirements.txt: black, pytest' "$TMP/ds15.log" && ! grep -q 'mypy' "$TMP/ds15.log"; then
  ok "deps-scan: a download piped to a shell or with no checksum, a lockfile made optional and dev tools in requirements.txt"
else nope "deps-scan: build files (rc=$rc, see $TMP/ds15.log)"; fi

DD="$TMP/deps-sums"; mkdir -p "$DD/.github/workflows"
cat > "$DD/.github/workflows/ci.yml" <<'YML'
jobs:
  a:
    steps:
      - run: curl -fsSLO https://example.com/alone.tgz
      - run: sha256sum -c checksums/other-tool.sha256
      - run: curl -fsSLO https://example.com/named.tgz
      - run: echo "abc  named.tgz" | sha256sum -c -
      - run: curl -fsSLO http://example.com/plain.tgz
      - run: curl -fsSL https://example.com/key.asc | gpg --dearmor -o /tmp/key.gpg
      - run: curl -fsSL "https://example.com/get?a=1&b=2" -o quoted.tgz
      - run: curl -LsSf https://example.com/uv.sh | env UV_DIR=/usr/local/bin sh
      - run: curl -fsSL https://example.com/k.sh | K_DIR=/usr bash
      - run: curl -fsS https://example.com/health
      - run: >-
          curl -fsSL https://example.com/folded.sh
          | bash
      - run: curl -s -o /dev/null https://example.com/
      - run: curl -fsS http://localhost:3000/a.tgz -o a.tgz
      - run: curl -fsSLO https://example.com/elsewhere.tgz
  b:
    steps:
      - run: echo "abc  elsewhere.tgz" | sha256sum -c -
YML
printf 'fastapi==1.0\n' > "$DD/requirements.txt"
"$FLOWKIT" deps-scan "$DD" > "$TMP/ds-sums.log" 2>&1
if [[ "$(grep -c '? D7 ' "$TMP/ds-sums.log")" -eq 5 && "$(grep -c 'x D7 download run as it comes' "$TMP/ds-sums.log")" -eq 3 ]] && grep -q 'alone.tgz' "$TMP/ds-sums.log" && grep -q 'plain.tgz: over plain HTTP' "$TMP/ds-sums.log" \
   && grep -q 'key.asc' "$TMP/ds-sums.log" && grep -q 'quoted.tgz' "$TMP/ds-sums.log" && grep -q 'elsewhere.tgz' "$TMP/ds-sums.log"; then
  ok "deps-scan: a checksum counts for its own step or for the file it names, plain HTTP is a download too, a health check is not"
else nope "deps-scan: checksums by step (see $TMP/ds-sums.log)"; fi

# one Dockerfile per line of the table: what the scan must say (x, ? or -) and the instruction (\n is a new line)
DD="$TMP/deps-forms"; mkdir -p "$DD"; printf 'fastapi==1.0\n' > "$DD/requirements.txt"; wrong=""
while IFS='|' read -r want form; do
  printf 'FROM a\n%b\n' "$form" > "$DD/Dockerfile"
  out="$("$FLOWKIT" deps-scan "$DD" 2>&1)"; got="-"
  case "$out" in *"x D7 "*|*"x D1 lockfile made"*) got="x" ;; *"? D7 "*) got="?" ;; esac
  [[ "$got" == "$want" ]] || wrong="$wrong [$want got $got: $form]"
done <<'FORMS'
x|RUN bash <(curl -s https://example.com/bash)
x|RUN bash -c "$(curl -fsSL https://example.com/install.sh)"
x|RUN curl -sS https://example.com/installer | php -- --install-dir=/usr/bin
x|RUN curl -fsSL "https://example.com/i?os=linux&arch=amd64" | bash
x|RUN curl -fsSL https://example.com/i.sh 2>&1 | sudo -u app /usr/bin/env bash
x|RUN curl -fsSL https://example.com/i.sh \\\n  # as root\n  | bash
x|RUN npm ci || (rm -rf node_modules && npm install)
x|RUN sh -c "npm ci || npm install"
x|RUN npm ci 2>&1 || npm install
-|RUN npm ci || npm cache verify
?|RUN wget -q -O - https://example.com/a.tgz | tar xz\nRUN echo "abc  /tmp/b.tgz" | sha256sum -c -
?|RUN & "$env:WINDIR/System32/curl.exe" --output a.zip https://example.com/a.zip
?|RUN <<EOF\ncurl -fsSLO https://example.com/a.tgz\nEOF\nRUN sha256sum -c sums.txt
-|RUN <<EOF\ncurl -fsSLO https://example.com/a.tgz\nsha256sum -c sums.txt\nEOF
?|RUN curl -fsSLO https://example.com/a.tgz && sha256sum -c - <<< "abc123  a.tgz"\nRUN curl -fsSLO https://example.com/b.tgz
x|RUN curl -fsSL https://example.com/i.sh |\n  bash
x|RUN python3 -c "$(curl -fsSL https://example.com/get.py)"
-|RUN ./deploy.sh "$(curl -s https://api.example.com/version)"
-|RUN npm ci || npm --prefix web ci
-|RUN set -eux; \\\n  curl -fsSLO https://example.com/a.tgz; \\\n  # verify what came\n  sha256sum -c SHA256SUMS
-|ADD https://example.com/tool-amd64 /usr/local/bin/tool\nRUN echo "abc  /usr/local/bin/tool" | sha256sum -c -
-|RUN curl -fsSLO --retry 3 https://example.com/a.tgz\nRUN echo "abc  a.tgz" | sha256sum -c -
-|RUN code=$(curl -s -o r.json -w "%{http_code}" -X POST https://api.example.com/v1/deploys)
-|RUN V=$(wget -qO- https://api.example.com/releases | grep tag_name)
-|RUN curl -s https://api.example.com/r | python3 parse.py
?|RUN curl -fsSLO https://example.com/a.tgz && sha256sum a.tgz
?|RUN curl -fsSLO https://example.com/a.tgz\nRUN shasum -a 256 a.tgz
-|RUN curl -fsSLO https://example.com/a.tgz && [ "$(sha256sum a.tgz | cut -c1-64)" = abc ]
-|RUN curl -fsSLO https://example.com/a.tgz && echo "abc  a.tgz" > s && sha256sum --check s
?|RUN echo "abc  a.tgz" | sha256sum -c -\nRUN curl -fsSLO https://example.com/a.tgz
-|RUN echo "abc  a.tgz" > a.sha256\nRUN curl -fsSLO https://example.com/a.tgz\nRUN sha256sum -c a.sha256
?|RUN curl -fsSLO https://example.com/a.tgz\nFROM b\nRUN echo "abc  a.tgz" | sha256sum -c -
x|RUN curl -fsSL https://example.com/i.sh?a=1\\&b=2 | bash
?|RUN curl -fsSLO https://example.com/a.tgz && (echo "abc  a.tgz" | sha256sum -c - || true)
?|RUN curl -fsSLO https://example.com/a.tgz && sha256sum -c s 2>&1 || true
-|RUN curl -fsSLO https://example.com/a.tgz && sha256sum -c s || exit 1
-|RUN rm old || true; curl -fsSLO https://example.com/a.tgz && sha256sum -c s
?|RUN curl -fsSL https://example.com/a.tgz -o a.tgz\nRUN sha256sum a.tgz > a.sha
-|RUN curl -fsSL https://example.com/a.tgz -o a.tgz && sha256sum a.tgz > a.sha && diff a.sha good.sha256
?|RUN sha256sum -c a.tgz.sha256 && curl -fsSL https://example.com/a.tgz -o a.tgz
?|RUN <<EOF\nsha256sum -c s\ncurl -fsSLO https://example.com/a.tgz\nEOF
-|RUN ok() { echo "$1" | sha256sum -c -; } && curl -fsSLO https://example.com/a.tgz && ok "abc  a.tgz"
-|RUN SHA256=abc; curl -fsSLO https://example.com/a.tgz; echo "$SHA256  a.tgz" | sha256sum -c -
?|RUN curl -fsSLO https://example.com/a.tgz && sha256sum -c a.sha256 || echo bad checksum
-|RUN curl -fsSLO https://example.com/a.tgz && sha256sum -c a.sha256 || { echo bad checksum; exit 1; }
-|RUN curl -fsSLO https://example.com/a.tgz && sha256sum -c a.sha256 || (echo bad && exit 1)
?|RUN curl -fsSLO https://example.com/a.tgz; sha256sum -c a.sha256; echo done
-|RUN curl -fsSLO https://example.com/a.tgz; sha256sum -c a.sha256
-|RUN set -ex; curl -fsSLO https://example.com/a.tgz; sha256sum -c a.sha256; echo done
-|SHELL ["/bin/bash", "-eo", "pipefail", "-c"]\nRUN curl -fsSLO https://example.com/a.tgz; sha256sum -c a.sha256; echo done
-|RUN curl -fsSLO https://example.com/a.tgz; if ! sha256sum -c a.sha256; then exit 1; fi; echo done
-|RUN curl -fsSLO https://example.com/a.tgz; sha256sum -c a.sha256 || exit 1; echo done
?|RUN curl -fsSL https://example.com/a.tgz -o a.tgz\nRUN sha256sum a.tgz | tee a.sha256
?|RUN curl -fsSL https://example.com/a.tgz -o a.tgz && sha256sum a.tgz | awk '{print $1}' > a.sum
-|RUN curl -fsSL https://example.com/a.tgz -o a.tgz && sha256sum a.tgz | grep -q abc
?|SHELL ["/bin/bash", "-eo", "pipefail", "-c"]\nRUN echo one\nFROM b\nRUN curl -fsSLO https://example.com/a.tgz; sha256sum -c a.sha256; echo done
?|RUN curl -fsSLO https://example.com/a.tgz; sha256sum -c a.sha256; echo done\nSHELL ["/bin/bash", "-ec"]
?|RUN <<EOF\ncurl -fsSLO https://example.com/a.tgz\nsha256sum -c a.sha256\necho done\nEOF
?|RUN <<EOF\ncurl -fsSLO https://example.com/a.tgz\nsha256sum -c a.sha256\n\n  \necho done\nEOF
-|RUN <<EOF\ncurl -fsSLO https://example.com/a.tgz\nsha256sum -c a.sha256\n\nEOF\nRUN ls
-|RUN <<EOF\nset -e\ncurl -fsSLO https://example.com/a.tgz\nsha256sum -c a.sha256\necho done\nEOF
-|RUN <<EOF\n#!/bin/bash -e\ncurl -fsSLO https://example.com/a.tgz\nsha256sum -c a.sha256\necho done\nEOF
-|RUN bash -ex <<EOF\ncurl -fsSLO https://example.com/a.tgz\nsha256sum -c a.sha256\necho done\nEOF
-|RUN <<EOF\ncurl -fsSLO https://example.com/a.tgz\nsha256sum -c a.sha256 || exit 1\necho done\nEOF
-|RUN <<EOF\ncurl -fsSLO https://example.com/a.tgz\nif ! sha256sum -c a.sha256; then\nexit 1\nfi\necho done\nEOF
?|RUN curl -fsSLO https://example.com/a.tgz && sha256sum -c a.sha256 || echo bad || exit 1
-|RUN curl -fsSLO https://example.com/a.tgz && sha256sum -c a.sha256 || echo bad && exit 1
-|HEALTHCHECK CMD wget -q https://app.example.com/health
FORMS
if [[ -z "$wrong" ]]; then ok "deps-scan: a download run through <(), \$() or an interpreter, comments and heredocs inside a step, and what a call to an API keeps"
else nope "deps-scan: download forms:$wrong"; fi

# ── a package inside another's folder has a lockfile only when that one covers it ──
DI="$TMP/deps-nested"; mkdir -p "$DI"/{npm/packages/a,npm/examples/basic,pnpm/apps/web,pnpm/examples/x,yarn/packages/a,yarn/packages/old,yarn/tools/gen}
for d in npm npm/packages/a npm/examples/basic pnpm pnpm/apps/web pnpm/examples/x yarn yarn/packages/a yarn/packages/old yarn/tools/gen; do
  printf '{"name":"x","dependencies":{"left-pad":"1.3.0"}}\n' > "$DI/$d/package.json"; done
printf '{"lockfileVersion":3,"packages":{"":{},"packages/a":{"version":"1.0.0"},"node_modules/a":{"resolved":"packages/a","link":true}}}\n' > "$DI/npm/package-lock.json"
printf "lockfileVersion: '9.0'\n\nimporters:\n\n  .:\n    dependencies: {}\n\n  apps/web:\n    dependencies: {}\n\npackages:\n\n  left-pad@1.3.0:\n    resolution: {integrity: sha512-x}\n" > "$DI/pnpm/pnpm-lock.yaml"
printf '{"name":"y","workspaces":{"packages":["packages/*","!packages/old"]},"dependencies":{"left-pad":"1.3.0"}}\n' > "$DI/yarn/package.json"; touch "$DI/yarn/yarn.lock"
"$FLOWKIT" deps-scan "$DI" > "$TMP/ds16.log" 2>&1
got="$(grep -oE 'D1 no lockfile +[^:]+' "$TMP/ds16.log" | awk '{print $NF}' | sort | tr '\n' ' ')"
if [[ "$got" == "npm/examples/basic/package.json pnpm/examples/x/package.json yarn/packages/old/package.json yarn/tools/gen/package.json " ]]; then
  ok "deps-scan: a parent lockfile covers workspace members (npm, pnpm, yarn), not an example or a tool that it does not name"
else nope "deps-scan: nested packages (got: $got, see $TMP/ds16.log)"; fi

# ── A3: a page a visitor can open, not a note about privacy ──
DA="$TMP/deps-privacy"; m=""
priv() { # $1 = name, $2 = file, $3 = what the A3 line has to say, $5 = the framework
  mkdir -p "$DA/$1/src" "$(dirname "$DA/$1/$2")"
  printf '{ "name": "p", "dependencies": { "%s": "19.0.0" } }\n' "${5:-react}" > "$DA/$1/package.json"
  printf 'export const A = 1;\n' > "$DA/$1/src/index.jsx"; printf '%s\n' "${4:-export const x = 1;}" > "$DA/$1/$2"
  "$FLOWKIT" deps-scan "$DA/$1" > "$TMP/ds-priv.log" 2>&1 || true
  grep -qF -- "$3" "$TMP/ds-priv.log" || m+=" $1"
}
priv note docs/RESEARCH/PRIVACY_TERMS_RESEARCH.md 'x A3 no privacy page'
priv readme PRIVACY_NOTES.md 'x A3 no privacy page'
priv test src/__tests__/Privacy.test.tsx 'x A3 no privacy page'
priv hook src/hooks/usePrivacyMode.ts 'x A3 no privacy page'
priv nexthook src/pages/usePrivacyMode.ts 'x A3 no privacy page'
priv nextapi pages/api/privacy.ts 'x A3 no privacy page'
priv served public/privacy.js 'x A3 no privacy page'
priv kitapi src/routes/privacy/+server.js 'x A3 no privacy page'
priv kitload src/routes/privacy/+page.server.ts 'x A3 no privacy page'
priv kitlayout src/routes/privacy/+layout.svelte 'x A3 no privacy page'
priv nextroute app/privacy/route.ts 'x A3 no privacy page'
priv nextcode app/privacy/actions.ts 'x A3 no privacy page'
priv nextlayout app/privacy/layout.tsx 'x A3 no privacy page'
for f in default forbidden unauthorized route template not-found global-error opengraph-image; do priv "next$f" "app/(legal)/privacy/$f.tsx" 'x A3 no privacy page'; done
priv nuxtlayout layouts/privacy.vue 'x A3 no privacy page'
priv astrolayout src/layouts/privacy.astro 'x A3 no privacy page'
priv remix app/routes/privacy/route.tsx 'ok A3 privacy page: . has app/routes/privacy/route.tsx'
priv expo app/privacy.tsx 'ok A3 privacy page: . has app/privacy.tsx'
for f in app/privacy.js app/privacy.ts src/app/legal/privacy.jsx app/privacy/index.js; do n="expo${f//[^a-z]/}"; priv "$n" "$f" "ok A3 privacy page: . has $f" "" expo; done
priv expoapi app/privacy+api.ts 'x A3 no privacy page' "" expo
priv nextonly app/privacy.tsx 'x A3 no privacy page' "" next
priv nextcomp app/privacy/PrivacyPage.tsx 'x A3 no privacy page' "" next
priv nextjspage 'src/app/(legal)/privacy/page.js' 'ok A3 privacy page' "" next
priv nextpages src/pages/privacy.tsx 'ok A3 privacy page' "" next
for f in default PrivacyBanner actions; do priv "remix$f" "app/routes/privacy/$f.tsx" 'x A3 no privacy page' "" react; done
priv remixflat app/routes/legal.privacy.tsx 'ok A3 privacy page' "" react
priv remixold app/routes/legal/privacy.tsx 'ok A3 privacy page' "" react
priv remixts app/routes/privacy/actions.ts 'x A3 no privacy page' "" react
priv script public/privacy/index.js 'x A3 no privacy page'
priv kit src/routes/privacy/+page.svelte 'ok A3 privacy page: . has src/routes/privacy/+page.svelte'
priv nextpage app/privacy/page.js 'ok A3 privacy page: . has app/privacy/page.js'
priv tanstack src/routes/privacy/route.tsx 'ok A3 privacy page: . has src/routes/privacy/route.tsx'
priv far src/App.jsx 'x A3 no privacy page' 'const more = { path: "https://x.test/privacy" }'
priv nextjs pages/privacy.js 'ok A3 privacy page: . has pages/privacy.js'
priv nextts src/pages/privacy.ts 'ok A3 privacy page: . has src/pages/privacy.ts'
priv lang src/App.jsx 'has src/App.jsx (route /:lang/privacy)' 'const r = { path: "/:lang/privacy" }'
priv wild src/App.jsx 'has src/App.jsx (route /privacy/*)' 'const r = { path: "/privacy/*" }'
priv html public/privacy.html 'ok A3 privacy page: . has public/privacy.html'
priv next app/privacy/page.tsx 'ok A3 privacy page: . has app/privacy/page.tsx'
priv inner 'app/docs/privacy/page.tsx' 'ok A3 privacy page: . has app/docs/privacy/page.tsx'
priv comp src/legal/AvisoDePrivacidad.tsx 'ok A3 privacy page: . has src/legal/AvisoDePrivacidad.tsx'
priv content src/content/legal/aviso-de-privacidad.md 'ok A3 privacy page: . has src/content/legal/aviso-de-privacidad.md'
priv pages src/content/pages/es/privacy.json 'ok A3 privacy page: . has src/content/pages/es/privacy.json'
priv router src/App.jsx 'ok A3 privacy page: . has src/App.jsx (route /privacy)' '<Route path="/privacy" element={<Legal />} />'
if [[ -z "$m" ]]; then ok "deps-scan: A3 takes a page or a route and names it; a note in docs/, a test or a hook about privacy is not one"
else nope "deps-scan: A3 privacy page (wrong:$m)"; fi
if python3 -I - "$REPO_DIR/scripts/lib" "$TMP/deps-clean" "$REPO_DIR/skills/deps-review/references/costs.md" <<'PY' > "$TMP/ds-nogap.log" 2>&1
import sys; sys.path.insert(0, sys.argv[1]); import deps_scan
class NoGaps(list):
    def append(self, g): pass
init = deps_scan.Scan.__init__
def without(self, *a): init(self, *a); self.gaps = NoGaps()
deps_scan.Scan.__init__ = without; sys.argv = ["deps_scan", *sys.argv[2:]]; sys.exit(deps_scan.main())
PY
then nogap="$(tail -1 "$TMP/ds-nogap.log")"; else nogap="exit $?"; fi
if [[ "$nogap" == "ok deps-scan: no findings"* ]]; then ok "deps-scan: with nothing left unassessed the last line is ok"
else nope "deps-scan: no gaps (see $TMP/ds-nogap.log)"; fi
