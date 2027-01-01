"""screen-map: routes, edges and graph checks. Exit 0 clean, 1 findings, 2 not run.

`verdict: incomplete` means some screen was never seen in a browser: not a clean map.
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
from screen_observed import flows, merge, redirected  # noqa: E402
from screen_routes import discover, public_paths  # noqa: E402

OUT = ("docs", "ux", "screen-map")
OBSERVE_MAX = 40  # routes per browser pass; the rest is reported as not visited


def parse(argv):
    write, observe, observed, since, out, root = False, None, None, None, None, "."
    i = 0
    while i < len(argv):
        a = argv[i]
        if a == "--write":
            write = True
        elif a in ("--observe", "--observed", "--since", "--out"):
            if i + 1 >= len(argv) or argv[i + 1].startswith("-"):
                return None, "%s needs a value" % a
            i += 1
            if a == "--observe":
                observe = argv[i]
            elif a == "--observed":
                observed = argv[i]
            elif a == "--out":
                out, write = argv[i], True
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
    for flag, path in (("--observed", observed), ("--since", since)):
        if path and not os.path.isfile(path):
            return None, "%s file not found: %s" % (flag, path)
    return (write, observe, observed, since, out, root), None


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


VIEW = ("source", "target", "target_expr", "label", "type", "condition", "provenance", "file", "line",
        "applies_to", "redirect_from", "target_kind", "hit")
VIEW_DEFAULT = {"source": "", "target": "", "label": "", "type": "", "provenance": "extracted",
                "file": "", "line": 0, "applies_to": [], "target_kind": ""}


def views_of(edges):
    """The edges a reader sees: hash links and plain no-ops are not moves between screens."""
    out = []
    for e in edges:
        kind = e.get("target_kind")
        if kind == "hash" or (kind == "noop" and not e.get("button_only")):
            continue
        out.append({k: e.get(k) or VIEW_DEFAULT.get(k) for k in VIEW})
    return out


def ekey(e):
    return (e.get("source") or "", e.get("target") or "", e.get("label") or "", e.get("type") or "")


def diff(old, new):
    old_map = {ekey(e): e for e in old}
    new_map = {ekey(e): e for e in new}
    added = [new_map[k] for k in new_map if k not in old_map]
    removed = [old_map[k] for k in old_map if k not in new_map]
    return added, removed


def observe(root, url, paths):
    script = os.path.join(os.path.dirname(os.path.abspath(__file__)), "screen_observe.mjs")
    if not shutil.which("node"):
        return None, "node is not installed"
    try:
        # 8 s per route in the page script, plus browser start
        proc = subprocess.run(["node", script, root, url], input=json.dumps(paths),
                              capture_output=True, text=True, timeout=60 + 10 * len(paths), cwd=root)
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


def write_out(dest, screens, views, findings, notes, names, verdict, obs_line):
    os.makedirs(dest, exist_ok=True)

    def put(name, text):
        with open(os.path.join(dest, name), "w", encoding="utf-8") as fh:
            fh.write(text)

    def blob(obj):
        return json.dumps(obj, indent=2, sort_keys=True, ensure_ascii=False) + "\n"

    put("screens.json", blob([{k: s[k] for k in ("path", "file", "kind", "dynamic", "framework")} for s in screens]))
    put("edges.json", blob(views))
    put("baseline.json", blob({"screens": [s["path"] for s in screens],
                               "edges": [{k: v[k] for k in ("source", "target", "label", "type")} for v in views]}))
    legend = ("Legend: rectangle is a screen, stadium `([...])` is a dynamic route, "
              "a dotted arrow is a dynamic target, a thick arrow is a redirect.\n\n")
    put("map.md", "# Screen map\n\n" + legend + "```mermaid\n" + mermaid(screens, views) + "```\n")
    rows = ["# Screen map findings", "", "Router: %s" % "+".join(names), obs_line, "verdict: %s" % verdict, ""]
    if findings:
        rows += ["| Id | Severity | Where | What |", "|---|---|---|---|"]
        for f in findings:
            rows.append("| %s | %s | %s | %s |" % (f["id"], f["severity"], f["where"].replace("|", "\\|"), f["what"].replace("|", "\\|")))
    else:
        rows.append("No graph findings.")
    if notes:
        rows += ["", "## Notes", ""] + ["- %s" % n for n in notes]
    put("findings.md", "\n".join(rows + [""]))


def load_json(path, flag):
    try:
        return json.loads(read(path) or ""), None
    except ValueError:
        return None, "%s is not JSON: %s" % (flag, path)


def since_report(base_path, views):
    old, err = load_json(base_path, "--since")
    if err:
        return err
    added, removed = diff((old or {}).get("edges") or [], views)
    print("since: added %d, removed %d" % (len(added), len(removed)))
    for mark, rows in (("+", added[:8]), ("-", removed[:8])):
        for e in rows:
            print("%s %s -> %s \"%s\" (%s)" % (mark, e.get("source"), e.get("target"), e.get("label") or "", e.get("type")))
    return None


def main():
    parsed, err = parse(sys.argv[1:])
    if err:
        print("x screen-map: %s" % err)
        return 2
    write, observe_url, observed_path, since, out, root = parsed
    root = os.path.abspath(root)
    dest = os.path.abspath(out) if out else os.path.join(root, *OUT)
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
    static = sorted({r["path"] for r in screens if "[" not in r["path"]})
    dynamic = sorted({r["path"] for r in screens if "[" in r["path"]})
    observed, why = None, None
    if observed_path:
        observed, err = load_json(observed_path, "--observed")
        if err:
            print("x screen-map: %s" % err)
            return 2
    elif observe_url:
        observed, why = observe(root, observe_url, static[:OBSERVE_MAX])
    found, notes = analyze(routes, raw, flags)
    flows(root, routes, found)
    ran = bool(observed and observed.get("ran"))
    unvisited = []
    if ran:
        merge(raw, observed, routes, found, notes)
        seen = {r.get("path") for r in observed.get("routes") or [] if not redirected(r)}
        unvisited = [p for p in static if p not in seen]
        if unvisited:
            notes.append("%d screen(s) not visited: %s" % (len(unvisited), ", ".join(unvisited[:8])))
    if dynamic and (ran or observe_url):
        notes.append("%d dynamic route(s) not visited" % len(dynamic))
    rows = sorted((pack(i) for i in found), key=lambda f: (RANK[f["severity"]], f["id"]))
    ignored = load_ignore(root)
    shown = [f for f in rows if f["id"] not in ignored]
    dropped = len(rows) - len(shown)
    if ran:
        obs_line = "observation: ran (%d route(s))" % len(observed.get("routes") or [])
        verdict = "findings" if shown else ("incomplete" if unvisited else "clean")
    else:
        obs_line = "observation: not run" + ((": " + why) if why else "")
        verdict = "incomplete"
    views = views_of(raw)
    print("-- screen-map: %s, %d screen(s), %d edge(s)" % ("+".join(names), len(screens), len(views)))
    print(obs_line)
    print("verdict: %s" % verdict)
    for f in shown:
        print("x %s %s %s %s" % (f["id"], f["severity"], f["where"], f["what"]))
    for n in notes:
        print("note: %s" % n)
    if dropped:
        print("note: ignored: %d finding(s)" % dropped)
    base_path = since or (os.path.join(dest, "baseline.json") if write else None)
    if base_path and os.path.isfile(base_path):
        err = since_report(base_path, views)
        if err:
            print("x screen-map: %s" % err)
            return 2
    elif write:
        print("since: first run")
    if write:
        write_out(dest, screens, views, shown, notes, names, verdict, obs_line)
    return 1 if shown else 0


if __name__ == "__main__":
    sys.exit(run(main, "screen-map"))
