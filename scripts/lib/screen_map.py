"""screen-map: routes, edges and the graph checks for the screen-map skill.

Run by scripts/lib/screen-map.sh as `python3 -I screen_map.py [flags] [repo]`.
Exit 0 when nothing is wrong with the graph, 1 when a finding is open, 2 when
the scan did not run. `verdict: incomplete` means the browser pass did not run:
that is not a clean map, and this command does not pretend it is.
"""
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fsutil import read, run  # noqa: E402
from screen_edges import config_redirects, scan_edges  # noqa: E402
from screen_graph import SEVERITY, RANK, analyze, applies, bind, classify_all  # noqa: E402
from screen_routes import discover, public_paths  # noqa: E402

OUT = ("docs", "ux", "screen-map")


def parse(argv):
    write, observe, observed, since, root = False, None, None, None, "."
    i = 0
    while i < len(argv):
        a = argv[i]
        if a == "--write":
            write = True
        elif a in ("--observe", "--observed", "--since"):
            if i + 1 >= len(argv) or argv[i + 1].startswith("-"):
                return None, "%s needs a value" % a
            i += 1
            if a == "--observe":
                observe = argv[i]
            elif a == "--observed":
                observed = argv[i]
            else:
                since = argv[i]
        elif a.startswith("-"):
            return None, "unknown flag: %s" % a
        else:
            root = a
        i += 1
    if observe and observed:
        return None, "pass only one of --observe and --observed"
    if observe and not re.match(r"https?://", observe):
        return None, "--observe needs an http(s) URL"
    return (write, observe, observed, since, root), None


def fid(rule, key):
    return "%s-%s" % (rule, hashlib.sha256(("%s|%s" % (rule, key)).encode("utf-8")).hexdigest()[:6])


def pack(item):
    rule, key, what = item[0], item[1], item[2]
    where = item[3] if len(item) > 3 else key
    return {"id": fid(rule, key), "rule": rule, "severity": SEVERITY[rule], "where": where, "what": what}


def load_ignore(root):
    path = os.path.join(root, *OUT, "ignore.md")
    ids = set()
    if not os.path.isfile(path):
        return ids
    for line in (read(path) or "").splitlines():
        if not line.lstrip().startswith(("-", "*")):
            continue
        m = re.search(r"\b(SM-[A-Z]+-[0-9a-f]{6})\b", line)
        if m:
            ids.add(m.group(1))
    return ids


def edge_view(e):
    return {
        "source": e.get("source") or "",
        "target": e.get("target") or "",
        "target_expr": e.get("target_expr"),
        "label": e.get("label") or "",
        "type": e.get("type") or "",
        "condition": e.get("condition"),
        "provenance": e.get("provenance") or "extracted",
        "file": e.get("file") or "",
        "line": e.get("line") or 0,
        "applies_to": e.get("applies_to") or [],
        "redirect_from": e.get("redirect_from"),
        "target_kind": e.get("target_kind") or "",
        "hit": e.get("hit"),
    }


def keep(e):
    if e.get("target_kind") in ("hash",):
        return False
    if e.get("target_kind") == "noop" and not e.get("button_only"):
        return False
    return True


def ekey(e):
    return (e.get("source") or "", e.get("target") or "", e.get("label") or "", e.get("type") or "")


def diff(old, new):
    old_map = {ekey(e): e for e in old}
    new_map = {ekey(e): e for e in new}
    added = [new_map[k] for k in new_map if k not in old_map]
    removed = [old_map[k] for k in old_map if k not in new_map]
    return added, removed


def observe(root, url, routes):
    paths = [r["path"] for r in routes if r["kind"] == "screen" and "[" not in r["path"]]
    script = os.path.join(os.path.dirname(os.path.abspath(__file__)), "screen_observe.mjs")
    if not shutil.which("node"):
        return None, "node is not installed"
    try:
        proc = subprocess.run(["node", script, root, url], input=json.dumps(paths),
                              capture_output=True, text=True, timeout=180, cwd=root)
    except subprocess.TimeoutExpired:
        return None, "the browser pass timed out"
    if proc.returncode != 0:
        err = (proc.stderr or proc.stdout or "playwright failed").strip().splitlines()
        msg = err[-1] if err else "playwright failed"
        msg = re.sub(r"^observation:\s*not run:\s*", "", msg)
        return None, msg
    try:
        return json.loads(proc.stdout), None
    except ValueError:
        return None, "the browser pass returned no JSON"


def mermaid(screens, edges):
    ids, lines, drawn = {}, ["flowchart TD"], 0

    def nid(path):
        if path not in ids:
            ids[path] = "n" + hashlib.sha256(path.encode("utf-8")).hexdigest()[:8]
        return ids[path]

    def label(e):
        text = (e.get("label") or e.get("type") or "link").replace('"', "'").replace("|", "/")
        text = re.sub(r"\s+", " ", text)[:40]
        return "%s (%s)" % (text, e.get("type") or "link")

    for s in screens:
        left, right = ("([", "])") if s["dynamic"] else ("[", "]")
        lines.append("  %s%s\"%s\"%s" % (nid(s["path"]), left, s["path"].replace('"', "'"), right))
    for e in edges:
        if drawn >= 80:
            break
        src = e.get("source") or ""
        if not src:
            continue
        lab = label(e)
        if e.get("target_kind") == "dynamic":
            lines.append("  %s -.->|\"%s\"| ndyn[\"dynamic\"]" % (nid(src), lab))
            drawn += 1
            continue
        if e.get("target_kind") != "screen" or not e.get("hit"):
            continue
        arrow = "==>" if e.get("type") == "redirect" else "-->"
        # one arrow per control: a screen uses its route node, a layout or component its own
        if src.startswith("/"):
            lines.append("  %s %s|\"%s\"| %s" % (nid(src), arrow, lab, nid(e["hit"])))
        else:
            lines.append("  %s[\"%s\"] %s|\"%s\"| %s" % (nid(src), src.replace('"', "'"), arrow, lab, nid(e["hit"])))
        drawn += 1
    return "\n".join(lines) + "\n"


def write_out(root, screens, edges, findings, notes, names, verdict, obs_line):
    dest = os.path.join(root, *OUT)
    os.makedirs(dest, exist_ok=True)
    views = [edge_view(e) for e in edges if keep(e)]
    blob = lambda obj: json.dumps(obj, indent=2, sort_keys=True, ensure_ascii=False) + "\n"
    with open(os.path.join(dest, "screens.json"), "w", encoding="utf-8") as fh:
        fh.write(blob([{"path": s["path"], "file": s["file"], "kind": s["kind"], "dynamic": s["dynamic"],
                        "framework": s["framework"]} for s in screens]))
    with open(os.path.join(dest, "edges.json"), "w", encoding="utf-8") as fh:
        fh.write(blob(views))
    with open(os.path.join(dest, "baseline.json"), "w", encoding="utf-8") as fh:
        fh.write(blob({"screens": [s["path"] for s in screens],
                       "edges": [{k: v[k] for k in ("source", "target", "label", "type")} for v in views]}))
    legend = ("Legend: rectangle is a screen, stadium `([...])` is a dynamic route, "
              "a dotted arrow is a dynamic target, a thick arrow is a redirect.\n\n")
    with open(os.path.join(dest, "map.md"), "w", encoding="utf-8") as fh:
        fh.write("# Screen map\n\n" + legend + "```mermaid\n" + mermaid(screens, views) + "```\n")
    rows = ["# Screen map findings", "", "Router: %s" % "+".join(names), obs_line, "verdict: %s" % verdict, ""]
    if findings:
        rows.append("| Id | Severity | Where | What |")
        rows.append("|---|---|---|---|")
        for f in findings:
            rows.append("| %s | %s | %s | %s |" % (f["id"], f["severity"], f["where"].replace("|", "\\|"), f["what"].replace("|", "\\|")))
    else:
        rows.append("No graph findings.")
    if notes:
        rows += ["", "## Notes", ""] + ["- %s" % n for n in notes]
    rows.append("")
    with open(os.path.join(dest, "findings.md"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(rows))


def main():
    parsed, err = parse(sys.argv[1:])
    if err:
        print("x screen-map: %s" % err)
        return 2
    write, observe_url, observed_path, since, root = parsed
    root = os.path.abspath(root)
    if not os.path.isdir(root):
        print("x screen-map: no such directory: %s" % root)
        return 2
    routes, layouts, names, flags = discover(root)
    if not names:
        print("-- screen-map: not run: no supported router (Next app, Next pages, Astro, SvelteKit, Remix, React Router)")
        return 2
    raw, imports = scan_edges(root)
    raw.extend(config_redirects(root))
    for e in raw:
        e.setdefault("provenance", "extracted")
    screens = bind(raw, routes, layouts)
    applies(raw, screens, layouts, imports, root)
    classify_all(raw, routes, public_paths(root))
    observed, why = None, None
    if observed_path:
        if not os.path.isfile(observed_path):
            print("x screen-map: --observed file not found: %s" % observed_path)
            return 2
        try:
            observed = json.loads(read(observed_path) or "")
        except ValueError:
            print("x screen-map: --observed is not JSON: %s" % observed_path)
            return 2
    elif observe_url:
        observed, why = observe(root, observe_url, routes)
    skipped = [r["path"] for r in routes if r["kind"] == "screen" and "[" in r["path"]]
    found, notes = analyze(routes, raw, observed, flags, root)
    if observe_url and why and skipped:
        notes.append("%d dynamic route(s) not visited" % len(skipped))
    rows = sorted((pack(i) for i in found), key=lambda f: (RANK[f["severity"]], f["id"]))
    ignored = load_ignore(root)
    shown = [f for f in rows if f["id"] not in ignored]
    dropped = len(rows) - len(shown)
    if observed and observed.get("ran"):
        obs_line = "observation: ran (%d route(s))" % len(observed.get("routes") or [])
        verdict = "findings" if shown else "clean"
    else:
        obs_line = "observation: not run" + ((": " + why) if why else "")
        verdict = "incomplete"
    n_edges = sum(1 for e in raw if keep(e))
    print("-- screen-map: %s, %d screen(s), %d edge(s)" % ("+".join(names), len(screens), n_edges))
    print(obs_line)
    print("verdict: %s" % verdict)
    for f in shown:
        print("x %s %s %s %s" % (f["id"], f["severity"], f["where"], f["what"]))
    for n in notes:
        print("note: %s" % n)
    if dropped:
        print("note: ignored: %d finding(s)" % dropped)
    base_path = since
    if not base_path and write:
        candidate = os.path.join(root, *OUT, "baseline.json")
        if os.path.isfile(candidate):
            base_path = candidate
    if since and not os.path.isfile(since):
        print("x screen-map: --since file not found: %s" % since)
        return 2
    if base_path and os.path.isfile(base_path):
        try:
            old = json.loads(read(base_path) or "").get("edges") or []
        except ValueError:
            print("x screen-map: --since is not JSON: %s" % base_path)
            return 2
        views = [edge_view(e) for e in raw if keep(e)]
        added, removed = diff(old, views)
        print("since: added %d, removed %d" % (len(added), len(removed)))
        for e in (added[:8] + removed[:8]):
            mark = "+" if e in added else "-"
            print("%s %s -> %s \"%s\" (%s)" % (mark, e.get("source"), e.get("target"), e.get("label") or "", e.get("type")))
    elif write:
        print("since: first run")
    if write:
        write_out(root, screens, raw, shown, notes, names, verdict, obs_line)
    return 1 if shown else 0


if __name__ == "__main__":
    sys.exit(run(main, "screen-map"))
