"""Checks that need more than the code: declared flows and the browser pass."""
import os
import re

from fsutil import read
from screen_common import NAV
from screen_graph import _asset, _best, _join, _kind_of

LOCALE = re.compile(r"^/(ar|ca|cs|da|de|el|en|es|fi|fr|he|hi|hu|id|it|ja|ko|nb|nl|no|pl|pt|ro|ru|sv|th|tr|uk|vi|zh)(-[A-Za-z]{2,4})?$")
NOT_FOUND = re.compile(r"^(404|not found|page not found|no encontrado|pagina no encontrada|página no encontrada)$", re.I)


def _flow_steps(text):
    """Line-based reader for the flow shape the skill documents: `name:`, then `- at:` steps."""
    title, cur, steps = None, None, []
    for line in text.splitlines():
        if re.match(r"^name:\s*\S", line):
            title = line.split(":", 1)[1].strip().strip("'\"")
        elif re.match(r"^\s*(-\s+)?at:\s*", line) and line[:1] in (" ", "-"):
            if cur:
                steps.append(cur)
            cur = {"at": line.split(":", 1)[1].strip().strip("'\"")}
        elif cur is not None and re.match(r"^\s+(label|to|do):\s*", line):
            k, v = line.strip().split(":", 1)
            cur[k] = v.strip().strip("'\"")
    if cur:
        steps.append(cur)
    return title, steps


def flows(root, routes, findings):
    base = os.path.join(root, "docs", "ux", "screen-map", "flows")
    if not os.path.isdir(base):
        return
    for name in sorted(os.listdir(base)):
        if not name.endswith((".yaml", ".yml")):
            continue
        title, steps = _flow_steps(read(os.path.join(base, name)))
        title = title or name
        for step in steps:
            for key in ("at", "to"):
                val = (step.get(key) or "").split("?")[0]
                if val.startswith("/") and "[" not in val and not _best(routes, val):
                    findings.append(("SM-FLOW", name + "|" + key + "|" + val,
                                     "flow \"%s\" %s %s has no route" % (title, key, val), name))


def redirected(route):
    """The browser ended on another screen (a login, most often): this one was never seen."""
    final = (route.get("final_path") or "").split("?")[0].rstrip("/")
    path = (route.get("path") or "").rstrip("/")
    if not route.get("final_path") or final == path:
        return False
    long, short = sorted((final, path), key=len, reverse=True)
    prefix = long[:len(long) - len(short)] if long.endswith(short) else ""
    return not LOCALE.match(prefix)  # /es/x is /x; /me/x is not


def _status(route, findings, notes):
    src, status = route.get("path") or "", route.get("status") or 0
    h1 = (route.get("h1") or "").strip()
    if status >= 500:
        findings.append(("SM-ERROR", src, "HTTP %s" % status, src))
    elif status >= 400 or NOT_FOUND.match(h1):
        findings.append(("SM-404", src, "HTTP %s" % status if status >= 400 else "renders a not-found page", src))
    elif status == 0 and route.get("error"):
        notes.append("%s was not observed: %s" % (src, route["error"][:120]))


def _buttons(route, findings):
    src = route.get("path") or ""
    link_labels = {(l.get("label") or "").strip().casefold() for l in route.get("links") or []}
    for btn in route.get("buttons") or []:
        label = (btn.get("label") or "").strip()
        if btn.get("type") == "submit" or not label or not NAV.match(label):
            continue
        if label.casefold() not in link_labels:
            findings.append(("SM-BUTTON", src + "|" + label, "button \"%s\" has no destination" % label, src))


def merge(edges, observed, routes, findings, notes):
    index, by_src = {}, {}
    for e in edges:
        kind = e.get("target_kind")
        label = (e.get("label") or "").strip().casefold()
        for src in e.get("applies_to") or ():
            if kind not in ("hash", "noop", "dynamic"):
                index.setdefault((src, e.get("target"), label), e)
            if e.get("provenance") == "extracted" and kind not in ("hash", "noop", "dynamic", "asset"):
                by_src.setdefault(src, []).append(e)
    for route in observed.get("routes") or []:
        src = route.get("path") or ""
        _status(route, findings, notes)
        if redirected(route):
            notes.append("%s redirected to %s: that screen was not seen" % (src, route["final_path"]))
            continue
        seen_keys = set()
        for link in route.get("links") or []:
            href = (link.get("href") or "").strip()
            if not href or href.startswith("#"):
                continue
            kind = _kind_of(href, "${" in href)
            target = _join(src or "/", href) if kind == "path" else href
            key = (src, target, (link.get("label") or "").strip().casefold())
            seen_keys.add(key)
            hit = index.get(key)
            if hit:
                hit["provenance"] = "both"
            else:
                edges.append({"file": "", "line": 0, "raw": href, "dynamic": kind == "dynamic",
                              "label": link.get("label") or "", "type": "link", "condition": None,
                              "config": False, "button_only": False, "source": src, "applies_to": [src],
                              "target_kind": "observed", "target": target, "target_expr": href if kind == "dynamic" else None,
                              "hit": None, "provenance": "observed"})
        for e in by_src.get(src, ()):
            if (src, e.get("target"), (e.get("label") or "").strip().casefold()) not in seen_keys:
                notes.append("extracted but not seen: %s -> %s \"%s\"" % (src, e.get("target"), e.get("label") or ""))
        _buttons(route, findings)
    # an observed link to a path no route owns is still a broken route
    for e in edges:
        if e.get("provenance") == "observed" and e.get("target_kind") == "observed":
            target = e.get("target") or ""
            if target.startswith("/") and not _asset(target, set()) and not _best(routes, target):
                e["target_kind"] = "broken"
                where = "%s -> %s" % (e.get("source"), target)
                findings.append(("SM-BROKEN", where + "|" + (e.get("label") or ""),
                                 "seen link \"%s\" has no route" % (e.get("label") or target), where))
