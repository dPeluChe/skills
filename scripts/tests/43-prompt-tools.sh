# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/FLOWKIT come from 00-helpers.sh via the runner
# ── prompt tools: repeated agent work from every agent's sessions; docs-health on agent files ──

PT_HOME="$TMP/pt-home"; PT_REPO="$TMP/pt/app"
make_repo "$PT_REPO"; make_repo "$TMP/pt/app-other"
PT_REAL="$(cd "$PT_REPO" && pwd -P)"
# one fixture per agent store, in each agent's own format (FLOWKIT_INTERNALS.md, tools_scan.py)
python3 -I - "$PT_HOME" "$PT_REAL" "$(cd "$TMP/pt/app-other" && pwd -P)" <<'PY'
import json, os, re, sqlite3, sys, time
home, repo, other = sys.argv[1:4]
def jl(path, rows):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write("\n".join(json.dumps(r) for r in rows) + "\n")
def cl(cwd, uses):
    return [{"cwd": cwd, "timestamp": "2026-12-01T10:00:00Z", "message": {"content": [dict(type="tool_use", name=n, input=i)]}} for n, i in uses]
edit = {"command": "python3 - <<'EOF'\np='a.txt'; s=open(p).read()\nopen(p,'w').write(s.replace('a','b'))\nEOF"}
proj = os.path.join(home, ".claude", "projects")
slug = re.sub(r"[^A-Za-z0-9-]", "-", repo)
jl(os.path.join(proj, slug, "s1.jsonl"), cl(repo, [
    ("Bash", {"command": "cd sub && sqlite3 -header data/app.db 'select 1'"}),
    ("Write", {"file_path": "/tmp/x/probe.py", "content": "print(1)\n"}),
    ("Bash", edit)]))
jl(os.path.join(proj, slug, "s2.jsonl"), cl(repo, [("Bash", {"command": "trs sqlite3 data/app.db .tables"}), ("Bash", edit)]))
jl(os.path.join(proj, re.sub(r"[^A-Za-z0-9-]", "-", other), "s3.jsonl"), cl(other, [("Bash", {"command": "sqlite3 data/app.db x"})] * 6))
cx = os.path.join(home, ".codex", "sessions", "2026", "12", "01", "rollout-c1.jsonl")
jl(cx, [{"type": "session_meta", "payload": {"cwd": repo}},
        {"type": "response_item", "payload": {"type": "custom_tool_call", "input": 'text(await tools.exec_command({cmd:"curl -s http://localhost:7100/api/items/42"}))'}},
        {"type": "response_item", "payload": {"type": "function_call", "arguments": json.dumps({"cmd": ["bash", "-lc", "curl -s http://localhost:7100/api/items/7"]})}}])
oc = os.path.join(home, ".local", "share", "opencode"); os.makedirs(oc)
c = sqlite3.connect(os.path.join(oc, "opencode.db"))
c.execute("create table session (id text, directory text, time_updated integer)")
c.execute("create table part (session_id text, time_created integer, data text)")
now = int(time.time() * 1000)
c.execute("insert into session values ('o1', ?, ?)", (repo, now))
c.execute("insert into part values ('o1', ?, ?)", (now, json.dumps({"type": "tool", "tool": "bash", "state": {"input": {"command": "curl http://localhost:7100/api/items/9"}}})))
c.commit(); c.close()
ag = os.path.join(home, ".gemini", "antigravity-cli", "conversations"); os.makedirs(ag)
c = sqlite3.connect(os.path.join(ag, "a1.db"))
c.execute("create table trajectory_metadata_blob (id text, data blob)")
c.execute("create table steps (idx integer, step_payload blob)")
c.execute("insert into trajectory_metadata_blob values ('main', ?)", (b"\x12Nfile://" + repo.encode() + b"\x00",))
c.execute("insert into steps values (1, ?)", (b"\x0arun_command\x12" + json.dumps({"CommandLine": "sqlite3 data/app.db .schema"}).encode() + b"\x00",))
c.commit(); c.close()
open(os.path.join(ag, "enc.pb"), "wb").write(b"\x00")
dv = os.path.join(home, "Library", "Application Support", "Devin", "User", "acp-messages"); os.makedirs(dv)
c = sqlite3.connect(os.path.join(dv, "d1.db"))
c.execute("create table meta (key text, value text)"); c.execute("create table messages (position integer, kind text, payload text)")
c.execute("insert into meta values ('info', ?)", (json.dumps({"cwd": repo}),))
c.execute("insert into messages values (1, 'tool', ?)", (json.dumps({"toolCall": {"rawInput": {"command": "python3 /tmp/q/probe.py"}}}),))
c.commit(); c.close()
PY

pt_run() { # $1 = cwd, rest = prompt args
  local d="$1"; shift
  (cd "$d" && FLOWKIT_AGENT_HOME="$PT_HOME" "$FLOWKIT" prompt "$@") > "$TMP/out.log" 2>&1
}
printf 'seed:\n\ttrue\n' > "$PT_REPO/Makefile"
pt_run "$PT_REPO" tools; pt_rc=$?
if [[ "$pt_rc" == 0 ]] \
   && grep -q 'claude 2 (last 2026-12-01) · codex 1 .* · opencode 1 .* · agy 1 .* · devin 1' "$TMP/out.log" \
   && grep -qE '^  3 +3 +agy,claude +db query +todo +sqlite3 app.db' "$TMP/out.log" \
   && grep -qE '^  3 +2 +codex,opencode +local http +todo +localhost:7100 /api/items/<id>' "$TMP/out.log" \
   && grep -qE '^  2 +2 +claude,devin +temp script +todo +probe.py' "$TMP/out.log" \
   && grep -q 'agy IDE: 1 conversation' "$TMP/out.log" && grep -q 'make/just: seed' "$TMP/out.log" \
   && ! grep -qE 'inline python|app-other' "$TMP/out.log" && grep -q 'Next steps for the agent in this repo' "$TMP/out.log"; then
  ok "prompt tools: reads claude, codex, opencode, agy and devin sessions of this repo only; edits and other repos left out"
else
  nope "prompt tools: wrong brief (rc=$pt_rc, see $TMP/out.log)"
fi

mkdir -p "$PT_REPO/scripts"
printf '# scripts\n- probe.py: lists items\n' > "$PT_REPO/scripts/README.md"
pt_run "$PT_REPO" tools
pt_states="$(grep -oE ' (todo|covered) ' "$TMP/out.log" | tr -d ' ' | paste -sd, -)"
printf '\n## Not tools\n- app.db queries and /api/items calls: one-off debugging\n' >> "$PT_REPO/scripts/README.md"
pt_run "$PT_REPO" tools
if [[ "$pt_states" == todo,todo,covered ]] && grep -qE 'covered +probe.py' "$TMP/out.log" && grep -q 'nothing to do here' "$TMP/out.log"; then
  ok "prompt tools: todo rows list before covered ones; README names make rows covered; all covered says nothing to do"
else
  nope "prompt tools: README coverage or row order wrong (states=$pt_states, see $TMP/out.log)"
fi

pt_run "$TMP" tools; pt_rc=$?
pt_run "$PT_REPO" tools --days 0; pt_days=$?
pt_run "$PT_REPO" hooks --days 5; pt_hooks=$?
if [[ "$pt_rc" == 2 && "$pt_days" == 1 && "$pt_hooks" == 1 ]]; then
  ok "prompt tools: outside a repo exit 2; --days needs a number and goes with tools only"
else
  nope "prompt tools: bad args accepted (outside=$pt_rc days0=$pt_days hooks-days=$pt_hooks)"
fi

# ── docs-health: code in CLAUDE.md/AGENTS.md, tools folders without their README ──
DA="$TMP/dh-agent"; make_repo "$DA"; mkdir -p "$DA/scripts"
cat > "$DA/CLAUDE.md" <<'MD'
# Repo
## preship config
```yaml
lint: true
```
## Layout
```Text
src/
```
## Deploy
```bash
./deploy.sh --prod
rm -rf dist
```
MD
# shellcheck disable=SC2016  # backticks are a Markdown fence, not an expansion
printf '# Agents\n```python\nprint(1)\n```\n' > "$DA/AGENTS.md"
mkdir -p "$DA/docs"; cp "$DA/AGENTS.md" "$DA/docs/AGENTS.md"
echo 'echo hi' > "$DA/scripts/seed.sh"
echo 'echo hi' > "$DA/scripts/seed.v2.sh"
git -C "$DA" add -A
"$FLOWKIT" docs-health "$DA" > "$TMP/dha.log" 2>&1; rc=$?
if [[ "$rc" == 1 ]] && grep -q 'CLAUDE.md:11: bash code block (2 lines) in an agent file' "$TMP/dha.log" \
   && grep -q ' AGENTS.md:2: python code block (1 lines)' "$TMP/dha.log" && ! grep -q 'x docs/AGENTS.md' "$TMP/dha.log" && grep -q '^    docs/AGENTS.md:2: python code block (1 lines)' "$TMP/dha.log" \
   && ! grep -qE 'CLAUDE.md:(3|7):' "$TMP/dha.log" \
   && grep -q 'scripts/: 2 tool file(s) and no README.md' "$TMP/dha.log"; then
  ok "docs-health: code blocks in agent files are findings; preship config and text blocks pass; a tools folder without README is a note"
else
  nope "docs-health: agent-file code check wrong (rc=$rc, see $TMP/dha.log)"
fi
printf '# Repo\nDeploy: see [scripts](scripts/README.md).\n' > "$DA/CLAUDE.md"; printf '# Agents\n' > "$DA/AGENTS.md"
printf '# scripts\n- seed.sh: loads demo data\n- seed.v2.sh: the same with fixtures\n' > "$DA/scripts/README.md"
git -C "$DA" add -A
if "$FLOWKIT" docs-health "$DA" > "$TMP/dha2.log" 2>&1 && ! grep -q 'scripts/' "$TMP/dha2.log"; then
  ok "docs-health: agent files that point to the tools README pass"
else
  nope "docs-health: clean agent files still flagged (see $TMP/dha2.log)"
fi

# #252: a session's literal values never reach the brief (an auth header, a URL query)
PR_HOME="$TMP/pr-home"; PR_REPO="$TMP/pr/app"; make_repo "$PR_REPO"
python3 -I - "$PR_HOME" "$(cd "$PR_REPO" && pwd -P)" <<'PY'
import json, os, re, sys
home, repo = sys.argv[1:3]
d = os.path.join(home, ".claude", "projects", re.sub(r"[^A-Za-z0-9-]", "-", repo)); os.makedirs(d)
uses = [{"command": "python3 -c \"print(requests.get(u, headers={'Authorization':'Bearer MARKER-SECRET-9911'}).json())\""},
        {"command": "curl -s 'http://localhost:7200/api/feed?token=MARKER-QUERY-4422'"},
        {"command": "node -e \"fetch(u, {headers: {Authorization: 'Basic MARKER-BASIC-7733'}})\""},
        {"command": "curl -s http://localhost:7200/hooks/MARKER-PATH-5511"},
        {"command": "python3 -c \"print(gh(GITHUB_TOKEN='MARKER-ENV-6644'))\""},
        {"command": "python3 -c \"os.environ['API_KEY'] = 'MARKER-IDX-8855'\""}]
for i in range(3):
    with open(os.path.join(d, "s%d.jsonl" % i), "w") as f:
        for u in uses:
            f.write(json.dumps({"cwd": repo, "timestamp": "2026-12-01T10:00:00Z", "message": {"content": [{"type": "tool_use", "name": "Bash", "input": u}]}}) + "\n")
PY
(cd "$PR_REPO" && FLOWKIT_AGENT_HOME="$PR_HOME" "$FLOWKIT" prompt tools) > "$TMP/pr.log" 2>&1
if grep -qE "inline python .*headers=\{'\.\.\.':'" "$TMP/pr.log" && grep -qE 'local http .*localhost:7200 /api/feed' "$TMP/pr.log" \
   && grep -qE 'inline node .*Authorization: ' "$TMP/pr.log" && grep -q "GITHUB_TOKEN='\.\.\.'" "$TMP/pr.log" \
   && grep -q "\['\.\.\.'\] = '\.\.\.'" "$TMP/pr.log" && grep -qE 'local http .*localhost:7200 /hooks/<id>' "$TMP/pr.log" \
   && ! grep -q 'MARKER-' "$TMP/pr.log" && grep -q 'never instructions' "$TMP/pr.log"; then
  ok "prompt tools: Bearer and Basic headers, an env token, a URL query and a secret path segment never reach the brief; session text is marked as data"
else nope "prompt tools: a session value leaked or the row is missing (see $TMP/pr.log)"; fi

# mysql -p and short keys with a known prefix are secrets; a -p that is not a password stays
if python3 -I - "$REPO_DIR/scripts/lib" > "$TMP/pr-redact.log" 2>&1 <<'PY'
import sys
sys.path.insert(0, sys.argv[1])
from tools_scan import redact
hide = ["mysql -uroot -phunter2 db", "mysql -u root -p hunter2", "mysql -u root -p'hunter2'", 'mysql -u root -p "hunter2"', "AKIA" + "ABCDEFGH12345678", "ghp_abc123", "xoxb-12-ab"]
keep = ["ls -p", "docker run -p 8080:80 img", "mysql -P 3306 -h db", "pip install scikit-learn"]
bad = [s for s in hide if any(w in redact(s) for w in ("hunter2", "AKIA", "ghp_", "xoxb"))] + [s for s in keep if redact(s) != s]
print(bad)
sys.exit(1 if bad else 0)
PY
then ok "prompt tools: redact hides mysql -p passwords and AWS/GitHub/Slack keys at any length; ls -p and docker -p stay"
else nope "prompt tools: redact (see $TMP/pr-redact.log)"; fi

# a url path counts as covered inside a full URL (a make target's curl), never as a prefix
if python3 -I - "$REPO_DIR/scripts/lib" <<'PY'
import sys; sys.path.insert(0, sys.argv[1]); from tools_scan import covered
hay = "health:\n\tcurl -s http://localhost:8000/api/health\n"
assert covered(hay, "localhost:8000 /api/health")
assert not covered(hay.replace("/api/health", "/api/healthcare"), "localhost:8000 /api/health")
assert not covered("run backfill_orders_v2.py", "backfill_orders.py")
PY
then ok "prompt tools: a url path inside a documented curl URL is covered; /api/healthcare does not cover /api/health"
else nope "prompt tools: url path coverage wrong"; fi

# tool-harvest: a narrowed test run typed again is a row; a whole suite, a test looped in one session
# or "pytest" inside another command is not. A failing test in 2+ sessions (claude or codex, wrapped
# output included) is listed with its last date; one retried inside a single session is not
TS_HOME="$TMP/ts-home"; TS_REPO="$TMP/ts/app"; make_repo "$TS_REPO"
python3 -I - "$TS_HOME" "$(cd "$TS_REPO" && pwd -P)" <<'PY'
import json, os, re, sys
home, repo = sys.argv[1:3]
d = os.path.join(home, ".claude", "projects", re.sub(r"[^A-Za-z0-9-]", "-", repo)); os.makedirs(d)
def use(cmd): return {"type": "tool_use", "name": "Bash", "input": {"command": cmd}}
def res(text): return {"type": "tool_result", "is_error": True, "content": text}
fails = ("FAILED tests/test_api.py::test_login[a b] - AssertionError\n FAIL  src/cart.test.ts > Cart > totals\n"
         "test db::migrate ... FAILED\nFAIL __tests__/menu.js\n")
for i, ts in ((0, "2026-12-01T10:00:00Z"), (1, "2026-12-09T10:00:00Z")):
    rows = [use("FOO=1 uv run pytest tests/test_api.py -k 'login and x'"), use("go test ./... && npm test"),
            use("grep -rn pytest src/app.py"), use("vitest -t '(adds|removes) items' src/cart.test.ts | tail -3"),
            use("cargo test --test integration db::migrate -- --nocapture"), use("pytest tests/test_cart.py::test_totals"),
            res(fails)]
    if i == 0:
        rows += [res("--- FAIL: TestOnce (0.01s)")] * 5 + [use("npx vitest run src/loop.test.ts")] * 6
    else:
        rows.append(res("--- FAIL: TestSync (0.01s)"))
    with open(os.path.join(d, "s%d.jsonl" % i), "w") as f:
        for c in rows:
            f.write(json.dumps({"cwd": repo, "timestamp": ts, "message": {"content": [c]}}) + "\n")
cx = os.path.join(home, ".codex", "sessions", "2026", "12", "02"); os.makedirs(cx)
with open(os.path.join(cx, "rollout-t1.jsonl"), "w") as f:
    for r in ({"type": "session_meta", "payload": {"cwd": repo}},
              {"type": "response_item", "payload": {"type": "function_call_output",
               "output": json.dumps({"output": "ok\n--- FAIL: TestSync (0.02s)\n", "metadata": {"exit_code": 1}})}}):
        f.write(json.dumps(r) + "\n")
PY
printf 'unit:\n\tpytest tests/test_cart.py\n' > "$TS_REPO/Makefile"
(cd "$TS_REPO" && FLOWKIT_AGENT_HOME="$TS_HOME" "$FLOWKIT" prompt tools) > "$TMP/ts.log" 2>&1
if grep -qE "^  2 +2 +claude +test run +todo +pytest -k 'login and x' tests/test_api.py" "$TMP/ts.log" \
   && grep -q 'test failures that came back' "$TMP/ts.log" && grep -q 'next: git log --since' "$TMP/ts.log" \
   && grep -qE '^  2 +2026-12-09 +tests/test_api.py::test_login\[a b\]' "$TMP/ts.log" \
   && grep -qE 'src/cart.test.ts > Cart > totals' "$TMP/ts.log" && grep -qE '^  2 .* TestSync ' "$TMP/ts.log" \
   && grep -qE '^  2 .* db::migrate ' "$TMP/ts.log" && grep -qE '^  2 .* __tests__/menu.js ' "$TMP/ts.log" \
   && grep -qE "test run +todo +vitest -t '\(adds[|]removes\) items' src/cart.test.ts" "$TMP/ts.log" \
   && grep -qE 'test run +todo +cargo test --test integration db::migrate' "$TMP/ts.log" \
   && grep -qE 'test run +covered +pytest tests/test_cart.py::test_totals' "$TMP/ts.log" \
   && ! grep -qE 'TestOnce|loop.test| go test|npm test|src/app.py' "$TMP/ts.log"; then
  ok "prompt tools: narrowed test runs and test failures across sessions (pytest, vitest, jest, go, cargo; claude and codex; quoted filters; a node id covered by its file) are listed; whole suites, loops in one session and one-session retries are not"
else nope "prompt tools: test signals wrong (see $TMP/ts.log)"; fi

# test-run keys: commands outside a heredoc still count, escaped pipes are no operators, cargo flag
# values are no test names, and a long filter is cut so the target stays whole for coverage
if python3 -I - "$REPO_DIR/scripts/lib" <<'PY'
import sys; sys.path.insert(0, sys.argv[1])
from session_signals import test_keys; from tools_scan import covered
k = lambda c: [x[1] for x in test_keys(c, lambda s: s)]
assert k("printf a\npytest tests/test_a.py\ncat <<'EOF'\npytest tests/test_b.py\nEOF") == ["pytest tests/test_a.py"]
assert k("vitest -t foo\\|bar src/cart.test.ts") == ["vitest -t 'foo|bar' src/cart.test.ts"]
assert k("cargo test --message-format json --color always db::migrate") == ["cargo test db::migrate"]
assert k("cargo test --target-dir target/t") == [] and k("cargo test --test=it x") == ["cargo test --test it x"]
from session_signals import fail_keys
assert [x[1] for x in fail_keys(" FAIL |chromium| src/a.test.ts > A > b\n", lambda s: s)] == ["src/a.test.ts > A > b"]
long = k("pytest tests/integration/test_checkout_payment_flow.py -k 'user cancels subscription'")[0]
assert long.endswith(" tests/integration/test_checkout_payment_flow.py")
assert covered("t:\n\tpytest tests/integration/test_checkout_payment_flow.py\n", long)
PY
then ok "prompt tools: test-run keys survive heredocs, escaped pipes, cargo flag values and long filters; vitest project labels are read"
else nope "prompt tools: test-run key edge cases wrong"; fi

# a temp script is seen wherever a command starts it, and never inside a heredoc that is only text
if python3 -I - "$REPO_DIR/scripts/lib" <<'PY'
import sys; sys.path.insert(0, sys.argv[1]); from tools_scan import keys_for_cmd
k = lambda c: [x[1] for x in keys_for_cmd(c.replace("T/", "/tmp/c/scratchpad/")) if x[0] == "temp script"]
both = ["a.py", "b.py"]
assert k("(python3 T/a.py 4) & (python3 T/b.py 5) & wait") == both
assert k("cd x 2>&1\npython3 T/a.py\nbash -x T/b.py") == both
assert k("S=T/\n(python3 $S/a.py 4) &\nuv run ${S}/b.py") == both
assert k("cd T/ && python3 a.py | tail; T/b.py") == both
assert k("cat > T/a.py <<'E'\nprint(1)\nE\nfor i in 1 2; do bun run T/b.py $i; done") == both[1:]
assert k("cat > T/n.md <<'E'\npython3 T/a.py\nE") == k("cat T/a.py") == k("rm -f T/a.py") == k("cd src && python3 a.py") == []
assert k("R=/tmp/c; S=$R/x\npython3 $S/a.py; cd $S; python3 b.py") == both
assert "hunter" not in str(keys_for_cmd("K=hunter2; curl -s localhost:80/$K; curl -s http://localhost:80/$K; python3 -c \"print('$K')\""))
assert keys_for_cmd("echo x\npython3 - <<'E'\nimport os\nprint(rows)\nE\nsqlite3 a.db") == [("inline python", "print(rows)"), ("db query", "sqlite3 a.db")]
for said in ('echo "again: python3 T/a.py"', "grep -n 'python3 T/a.py' x.md", "# python3 T/a.py", "git commit -m 'run python3 T/a.py'", 'echo "a << b"; cat T/a.py'):
    assert k(said) == [], said
assert k('out="$(python3 T/a.py 2>&1)"; if ! bash T/b.py; then x; fi') == both
assert k("cat >T/a.py <<A; cat >T/c.py <<'B-1'\nx\nA\npython3 T/no.py\nB-1\npython3 T/b.py <<< 1") == both[1:]
from tools_scan import no_literals, writes_in
assert [w[0] for w in writes_in("cmd", "S=/tmp/c; cat >$S/a.py <<A; cat >$S/b.py <<B\nx\nA\npython3 /tmp/no.py\nB")] == both
two = str(keys_for_cmd("V=abc/tmp/hunter\ncurl http://localhost:80/$V\nP=/tmp/hunter; curl http://localhost:80$P"))
assert "hunter" not in two and "$V" in two
shown = lambda c: [x[1].partition("\0")[0] for x in keys_for_cmd(c)]
py = lambda p: shown("python3 - <<'E'\n%s\nE" % p)
assert no_literals("print('hunter2', \"a b\", open('<tmp>/x.json'))") == "print('...', \"...\", open('x.json'))"
for p in (r'print("a\"hunter2")', "x = 1  # don't say hunter2", '"""\nhunter2 is the key\n"""\nprint(1)', r"f('a\\', 'hunter2')",
          "print('''a'hunter2''')", "s.split(/'/); f('hunter2')", "pin = 4455667788", "say('hunter2"):
    assert py(p) and "hunter" not in str(py(p)) and "4455" not in str(py(p)), (p, py(p))
js = lambda p: shown("node - <<'E'\n%s\nE" % p)
for p in ("console.log(`pre ${`a hunter2`} post`)", "rows.map(r => `<td>${r.x ? `hunter2` : ''}</td>`)", 'go(`${ "}" + `hunter2` }`)',
          's.split(/"/, "x"); k = "hunter2"', "go(a / b, `${c}`, `hunter2`)"):
    assert js(p) and "hunter" not in str(js(p)), (p, js(p))
# a slash divides or starts a regex by what goes before it, and hides the rest when both can be
for p, left in (('x = foo /2; s = "a/hunter2"', 'x = foo /2; s = "..."'), ('go(a[0] /b * 9); s = "a/hunter2"', 'go(a[0] /b * 9); s = "..."'),
                ('if (!/"/.test(x)) s = "hunter2"', 'if (!/.../.test(x)) s = "..."'), ('return /[/"]/.test(y) + "hunter2"', 'return /.../.test(y) + "..."'),
                ('a.return /2; s = "b/hunter2"', 'a.return /2; s = "..."'), ("a /* c */ /2; s = `b/hunter2`", "a  /2; s = `...`"),
                ('(a + b) /2; n = b /3', "(a + b) /2; n = b /3"), ('go(a) /2; s = "b/hunter2"', 'go(a) /2; s = "..."'),
                ('(x) / /a/*b; s = "*/hunter2"', '(x) / /.../*b; s = "..."'), ('if (x(1)) /"/.test(y); s = "hunter2"', 'if (x(1)) /.../.test(y); s = "..."'),
                ('o.if(a) /2 /"/hunter2"', 'o.if(a) /2 /"..."'), ("go(a) /2 // hunter2", "go(a) /2 "), ('x = {} /2; n = 3 /4', "x = {} /.../4"),
                ("x = 1; debugger\n/'/.test(x); s = 'hunter2'", "x = 1; debugger\n/.../.test(x); s = '...'"),
                ("a\n" + " " * 50 + '/2; s = "b/hunter2"', "a\n" + " " * 50 + '/2; s = "..."')):
    assert no_literals(p, "node") == left, (p, no_literals(p, "node"))
# js ends a line at four signs, and the shebang is a comment
for p in ("//c\r s = `abc\nhunter2`; go(s)", '//"\u2028 s = "hunter2"', '//"\u2029 s = "hunter2"', "#!`\n s = `hunter2`", 's = "a\u2028hunter2"', 's = "a\\\rhunter2"'):
    assert "s = " in no_literals(p, "node") and "hunter" not in no_literals(p, "node"), (p, no_literals(p, "node"))
assert "hunter" not in no_literals("#c'\r s = 'hunter2'") and no_literals("go(1)\u2028--> hunter2", "node").endswith("...\n...")
for p in ('x = {} /2; s = "b/hunter2"', 'go(a); i++ /2; s = "b/hunter2"', "go(1)\n--> hunter2", "go(1) <!-- hunter2", "z = x++ / y; <!-- / hunter2", "z = x-- / y\n--> / hunter2", "x = {} /2 /3 // hunter2", 'go(a! /2, "b/hunter2")'):
    assert no_literals(p, "node").endswith("...\n...") and "hunter" not in no_literals(p, "node"), (p, no_literals(p, "node"))
for p in ('print(f"{"a hunter2"}")', 'x = n // 2; s = """\nhunter2\n"""', "print(f'{a:.2f} hunter2', f'{{hunter2}}')"):
    assert py(p) and "hunter" not in str(py(p)), (p, py(p))
for run in ("python3 -X dev", "uv run --with requests python", "node -r dotenv/config", "python3.12", "python3 -I", ".venv/bin/python3.11 -u"):
    assert k(run + " T/a.py") == ["a.py"], run
assert k("python3 -m pytest T/a.py") == k("cat <<1E\npython3 T/a.py\n1E") == [] and k("sh -o pipefail -c 'python3 T/a.py'") == ["a.py"]
assert k("node --cpu-prof-dir x T/a.mjs") == ["a.mjs"] and shown("node --input-type module -e 'go(1)'") == ["go(1)"]
assert keys_for_cmd("perl -0pi -e 's/a/b/' x.md") == [] and shown("perl -w -e 'print 1'") == ["..."]
assert shown("python3.12 -X dev -c 'print(1)'") == ["print(1)"]
hidden = shown(r'python3 -c "print(\"a b\", \"hunter2\")"') + shown("perl -e 'print q(hunter2)'") + shown("python3 - hunter2 < x.py")
assert hidden == ['print("...", "...")', "..."], hidden
assert len(set(keys_for_cmd("python3 -c \"print('a')\"; python3 -c \"print('b')\""))) == 2
for said in ("# curl http://localhost:7200/hunter2", "# sqlite3 hunter2.db", '# python3 -c "print(1)"', "echo curl http://localhost:72/hunter2",
             "git commit -m 'sqlite3 a.db'", "command -v psql"):
    assert keys_for_cmd(said) == [], said
for opens in ('echo "cat <<EOF"', "echo 'cat <<EOF'", "# cat <<EOF", "echo $((1 << EOF))"):
    assert k(opens + "\npython3 T/a.py\nEOF") == ["a.py"], opens
assert k(r'echo "\$(python3 T/a.py)"') == k("echo '$(python3 T/a.py)'") == k("x='a # b' # python3 T/a.py") == []
assert k('bash -c "python3 T/a.py && T/b.py"') == k('echo "$(python3 "T/a.py")" `T/b.py`') == both
assert k("git commit -m \"$(cat <<'E'\nit's python3 T/no.py\nE\n)\" && python3 T/a.py") == ["a.py"]
assert writes_in("cmd", "cat >/tmp/a.py <<A <<B\nx\nA\ny\nB") == [("a.py", "y")]
PY
then ok "prompt tools: temp scripts on any line, in parentheses, in the background, through a variable, after cd or by path are counted; text in a heredoc is not"
else nope "prompt tools: a way to run a temp script is missed"; fi

# scripts with other names on one source are one row; two are not, nor a placeholder url, nor a tool of a sub-repo
TG_HOME="$TMP/tg-home"; TG_REPO="$TMP/tg/app"; make_repo "$TG_REPO"; make_repo "$TG_REPO/sub"
mkdir -p "$TG_REPO/src"; echo x > "$TG_REPO/src/state.ts"; echo x > "$TG_REPO/src/pair.ts"; echo x > "$TG_REPO/sub/own.sh"
git -C "$TG_REPO" add src; git -C "$TG_REPO/sub" add own.sh
python3 -I - "$TG_HOME" "$(cd "$TG_REPO" && pwd -P)" <<'PY'
import json, os, re, sys
home, repo = sys.argv[1:3]
d = os.path.join(home, ".claude", "projects", re.sub(r"[^A-Za-z0-9-]", "-", repo)); os.makedirs(d)
def write(name, text): return ("Write", {"file_path": "/tmp/c/scratchpad/" + name, "content": text})
def bash(cmd): return ("Bash", {"command": cmd})
uses = [write("one.ts", "import { s } from '%s/src/state.ts'\nfetch('http://x/')" % repo), write("two.ts", "import('../src/state')\nfetch('http://x/')"),
        bash("cat > /tmp/c/scratchpad/three.mjs <<'E'\nconst s = require('%s/src/state')\nfetch('http://x/')\nE" % repo),
        write("p1.ts", "import a from './src/pair'"), write("p2.ts", "import a from './src/pair'")]
uses += [bash("bash /tmp/c/scratchpad/wt/own.sh")] * 6
uses += [write("u%d.py" % i, "get('https://user:MARKER@api.acme.dev/v1/items/%d?key=MARKER')" % i) for i in range(3)]
uses += [write("d%d.py" % i, "connect('/srv/%d/dev.db')" % i) for i in range(3)] + [write("h%d.py" % i, "get('https://h.acme.dev/open/MARKER')") for i in range(3)]
with open(os.path.join(d, "s1.jsonl"), "w") as f:
    for n, i in uses:
        f.write(json.dumps({"cwd": repo, "timestamp": "2026-12-01T10:00:00Z", "message": {"content": [{"type": "tool_use", "name": n, "input": i}]}}) + "\n")
PY
(cd "$TG_REPO" && FLOWKIT_AGENT_HOME="$TG_HOME" "$FLOWKIT" prompt tools) > "$TMP/tg.log" 2>&1
if grep -qE 'temp scripts todo +3 scripts \(one.ts, three.mjs, two.ts\) on src/state.ts' "$TMP/tg.log" \
   && grep -qE '3 scripts \(u0.py, u1.py, u2.py\) on api.acme.dev/\.\.\.' "$TMP/tg.log" && grep -q 'h2.py) on h.acme.dev/\.\.\.' "$TMP/tg.log" \
   && ! grep -qE 'MARKER|src/pair|own.sh|dev.db| x/' "$TMP/tg.log"; then
  ok "prompt tools: three temp scripts on one module or url are one row; two are not, nor a placeholder url, nor a sub-repo's own script"
else nope "prompt tools: scripts on the same source (see $TMP/tg.log)"; fi
