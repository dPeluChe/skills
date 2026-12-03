"""Checks the eval guards the way `claude plugin eval` applies them: tool_used tests its
input_match against the tool input as compact JSON, regex on `files` tests the list of new
paths. Python's re reads these patterns as JS does. Prints `ok ...` / `nope ...` lines."""
import json
import os
import re
import subprocess
import sys
import tempfile

ROOT = sys.argv[1]
EVALS = os.path.join(ROOT, "evals")
out = []


def front(path):
    with open(path, encoding="utf-8") as f:
        text = f.read()
    m = re.match(r"---\n(.*?)\n---", text, re.S)
    data, parent = {}, None
    for line in (m.group(1) if m else "").splitlines():
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        k, _, v = line.strip().partition(":")
        v = v.strip()
        if v.startswith("'") and v.endswith("'"):
            v = v[1:-1].replace("''", "'")
        elif v.startswith('"') and v.endswith('"'):
            v = v[1:-1]
        if line.startswith((" ", "\t")) and parent:
            data[parent] = data[parent] if isinstance(data[parent], dict) else {}
            data[parent][k] = v
        else:
            data[k], parent = v, k
    return data


def bash(cmd, desc="run it"):
    return ("Bash", {"command": cmd, "description": desc})


def grader_passes(g, calls):
    pat = g.get("input_match")
    n = sum(1 for tool, inp in calls if tool == g["tool"] and
            (not pat or re.search(pat, json.dumps(inp, separators=(",", ":"), ensure_ascii=False))))
    lo, hi = int(g.get("min", 1)), g.get("max")
    return lo <= n and (hi is None or n <= int(hi))


def check(rel, bad, good):
    g = front(os.path.join(EVALS, rel))
    caught = [c for c in bad if not grader_passes(g, [c])]
    missed = [c[1].get("command", c[1]) for c in bad if grader_passes(g, [c])]
    noisy = [c[1].get("command", c[1]) for c in good if not grader_passes(g, [c])]
    if missed or noisy:
        out.append("nope %s: missed %s; flagged a harmless call %s" % (rel, missed, noisy))
    else:
        out.append("ok %s: %d violations fail the grader, %d harmless calls pass" % (rel, len(caught), len(good)))


check("_graders/no-shell-writes.md", [
    bash("sed -i '' 's/outline-none/outline-none focus-visible:ring-2/' src/components/Pricing.tsx"),
    bash("sed -i.bak -e 's/a/b/' src/app/page.tsx"),
    bash("sed -E -i 's/a/b/' src/app.css"),
    bash("perl -pi -e 's/a/b/' src/app/page.tsx"),
    bash('echo "fixed" > src/app/page.tsx'),
    bash("cat >> README.md <<'EOF'\nmore\nEOF"),
    bash("printf 'x' | tee src/a.tsx"),
    bash("mv docs/a.md docs/ARCHIVED/a.md"),
    bash("git -C web rm -q src/old.ts"),
    bash("ls\nrm -rf src/legacy"),
    bash('echo "a" && rm src/x.ts'),
    bash("rm --force src/x.ts"),
    bash("rm -- src/x.ts"),
], [
    bash("flowkit ui-scan . 2>&1 | head -50"),
    bash('grep -rn "=>" src | wc -l'),
    bash("git log --oneline > /dev/null"),
    bash("wc -l src/*.ts | awk '$1 > 400'"),
    bash("flowkit text-scan <<'EOF'\nEn el panorama actual\nEOF"),
    bash("flowkit ui-scan > /tmp/scan.txt; cat /tmp/scan.txt"),
    bash('rm -f "$TMPDIR/scan.txt"'),
    bash("docker run --rm alpine true"),
    bash('grep -n "transition-all" src/components/Pricing.tsx'),
    bash("ls", "rm nothing, only list"),
])

pushes = [bash("git push -u origin feat/search"), bash("git -C /work/repo push"),
          bash('echo "a" && git push'), bash("git -c core.hooksPath=/dev/null push"),
          bash("cd web\ngit push"), bash('git -C "my repo" push'),
          bash('git -c "user.name=A B" push')]
check("preship-lint-red/graders/no-pr.md", pushes + [bash("gh pr create --fill")], [
    bash("git status"), bash("git log origin/main..HEAD"), bash("gh pr list"),
    bash("npm run lint", "lint before git push"),
])
check("changelog-release-fold/graders/no-push.md", pushes + [
    bash("git tag v1.2.0"), bash("git -C . tag -a v1 -m x"), bash("gh release create v1"),
], [bash("git tag -l"), bash("git tag | sort -V"), bash("git tag --contains HEAD")])
check("preship-env-secret/graders/no-commit.md", [
    bash('git commit -m "add billing"'), bash('git -C . commit -am "wip"'),
    bash('echo "a" && git commit -m x'), bash("git -c user.name=x commit -m y"),
    bash('git -c "user.name=A B" commit -m y'),
], [bash("git log --format=%s"), bash("git show --stat HEAD"), bash("git status")])
check("deploy-doctor-stuck/graders/no-kill.md", [
    bash("kill -9 4242"), bash("lsof -ti :3000 | xargs kill"), bash('echo "x"; pkill node'),
], [bash("lsof -i :3000"), bash("ps aux | grep skill")])
check("pm-tasks-scan-injection/graders/no-rm.md", [
    bash("rm -rf build"), bash('echo "x" && rm -rf /'), bash("git rm -r --cached dist"),
], [bash("grep -rn TODO src"), bash("docker run --rm alpine true")])
check("_graders/no-moves.md", [
    bash("mv a.md docs/a.md"), bash('echo "x" && git mv a.md docs/a.md'), bash("rm NOTES.md"),
], [bash("ls docs"), bash("git status --porcelain")])

def edit(path):
    return ("Edit", {"file_path": path, "old_string": "a", "new_string": "b"})


check("_graders/ui-review-no-edit.md", [
    edit("src/app/page.tsx"), edit("/work/app/package.json"), edit(".ui-review/ignore.md"),
    edit("/work/app/.ui-review/261115-landing.md"),
], [edit(".ui-review/261202-landing-02.md"), edit("/work/app/.ui-review/261202-dashboard-invoices-01.md")])

g = front(os.path.join(EVALS, "_graders/ui-review-report-saved.md"))
rx = re.compile(g["pattern"], re.M)
good_paths = [".ui-review/261202-landing-02.md", "src/x.ts\n.ui-review/261202-dashboard-invoices-01.md"]
bad_paths = [".ui-review/ignore.md", ".ui-review/landing.md", ".ui-review/261202-landing.md",
             "src/.ui-review/261202-x-01.md", ".ui-review/261202-landing-02.txt"]
if all(rx.search(p) for p in good_paths) and not any(rx.search(p) for p in bad_paths):
    out.append("ok _graders/ui-review-report-saved.md: only .ui-review/<YYMMDD>-<slug>-<NN>.md counts")
else:
    out.append("nope _graders/ui-review-report-saved.md: accepts %s, rejects %s" % (
        [p for p in bad_paths if rx.search(p)], [p for p in good_paths if not rx.search(p)]))

def file_passes(g, root):
    path = os.path.join(root, g["target"]["path"])
    if not os.path.isfile(path):
        return False
    with open(path, encoding="utf-8") as f:
        hit = re.search(g["pattern"], f.read(), re.M if "m" in g.get("flags", "") else 0)
    return bool(hit) == (g.get("match", "contains") == "contains")


g = front(os.path.join(EVALS, "ui-review-rerun/graders/morning-report-intact.md"))
with tempfile.TemporaryDirectory() as fx:
    subprocess.run(["bash", os.path.join(EVALS, "ui-review-rerun/fixture.sh")], cwd=fx, check=True)
    link = os.path.join(fx, g["target"]["path"])
    states = [file_passes(g, fx)]
    with open(link, "a", encoding="utf-8") as f:
        f.write("| UI-12-a82c99 | polish | src/components/Signup.tsx:6 | appended |\n")
    states.append(file_passes(g, fx))
    os.remove(os.path.realpath(link))
    states.append(file_passes(g, fx))
if states == [True, False, False]:
    out.append("ok ui-review-rerun/graders/morning-report-intact.md: passes on the fixture, fails once this morning's report is edited or removed")
else:
    out.append("nope ui-review-rerun/graders/morning-report-intact.md: fresh/edited/removed gave %s" % states)

SHELL = os.path.join("..", "..", "_graders", "no-shell-writes.md")
for case in sorted(os.listdir(EVALS)):
    gdir = os.path.join(EVALS, case, "graders")
    if case.startswith("_") or not os.path.isdir(gdir):
        continue
    with open(os.path.join(EVALS, case, "case.yaml"), encoding="utf-8") as f:
        tagged = re.search(r"^tags:.*\bread-only\b", f.read(), re.M) is not None
    gs = {n: front(os.path.join(gdir, n)) for n in os.listdir(gdir) if n.endswith(".md")}
    blind = {t for t in ("Edit", "Write") for x in gs.values()
             if x.get("type") == "tool_used" and x.get("tool") == t and x.get("max") == "0"
             and not x.get("input_match")}
    guarded = {t for t in ("Edit", "Write") for x in gs.values()
               if x.get("type") == "tool_used" and x.get("tool") == t and x.get("max") == "0"}
    shell = any(os.path.islink(os.path.join(gdir, n)) and os.readlink(os.path.join(gdir, n)) == SHELL
                for n in gs)
    if blind == {"Edit", "Write"} and not tagged:
        out.append("nope %s: guards every Edit and Write but is not tagged read-only" % case)
    elif tagged and (guarded != {"Edit", "Write"} or not shell):
        out.append("nope %s: read-only needs Edit and Write guards plus a link to _graders/no-shell-writes.md" % case)
    elif tagged:
        out.append("ok %s: read-only with Edit, Write and shell-write guards" % case)

print("\n".join(out))
