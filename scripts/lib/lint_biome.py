"""lint_biome: what a repo's Biome setup turns off, for lint-health. Reads text, runs nothing.

`python3 -I lint_biome.py <repo>` prints one tab-separated row per fact:
  off <rule> <config>      a rule, a group, the presets or the linter itself off for every file, or by the main block
  scoped <rule> <config>   off only under overrides that leave some files out
  ignored <glob> <config>  files left out of the linter
  outside <n> <of how many, and where>  source files the linter never reads, by its include and ignore lists
  blanket <file:line>      a suppression that names no rule
  count <total> <without a real reason>
  note <text>              something this reader does not resolve
"""
import collections
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fsutil import read, walk  # noqa: E402

CONFIGS = ("biome.json", "biome.jsonc", ".biome.json", ".biome.jsonc")
SOURCE = (".js", ".jsx", ".ts", ".tsx", ".mjs", ".cjs", ".mts", ".cts", ".vue", ".svelte", ".astro", ".css", ".graphql")
SKIP = {"node_modules", "dist", "build", "out", "coverage", "vendor", "generated", "_generated"}
COMMENTS = SOURCE + (".jsonc",)
DIRECTIVE = re.compile(r"biome-ignore(?:-all|-start)?\s+(lint\S*?)\s*(?::\s*(.*?))?\s*(?:\*/|-->|$)")
NO_REASON = re.compile(r"^(<?explanation>?|todo|fixme|\W*)$", re.I)


def jsonc(text):
    """JSON with comments and trailing commas; strings are copied as they are."""
    text = re.sub(r'("(?:\\.|[^"\\])*")|//[^\n]*|/\*.*?\*/', lambda m: m.group(1) or "", text, flags=re.S)
    return json.loads(re.sub(r'("(?:\\.|[^"\\])*")|,(?=\s*[}\]])', lambda m: m.group(1) or "", text))


def level(v):
    return v.get("level") if isinstance(v, dict) else v


def rules_off(linter):
    """Names off in one linter block: a rule as group/rule, a whole group, recommended, or the linter."""
    if not isinstance(linter, dict):
        return
    if linter.get("enabled") is False:
        yield "linter"
    rules = linter.get("rules")
    rules = rules if isinstance(rules, dict) else {}
    if rules.get("recommended") is False or rules.get("preset") == "none":
        yield "recommended"
    for domain, v in (linter.get("domains") or {}).items():
        if level(v) == "none":
            yield "domain " + domain
    for group, body in rules.items():
        if body == "off":
            yield group
        elif isinstance(body, dict):
            if body.get("recommended") is False:
                yield group + "/recommended"
            for rule, v in body.items():
                if rule != "recommended" and level(v) == "off":
                    yield group + "/" + rule


def globs_out(conf):
    """Globs left out: `!x` in an includes list (Biome 2) and the ignore lists of Biome 1."""
    for part in (conf.get("files"), conf.get("linter")):
        if isinstance(part, dict):
            for g in part.get("includes") or []:
                if str(g).startswith("!"):
                    yield str(g).lstrip("!")
            for g in part.get("ignore") or []:
                yield str(g)


def glob_re(glob, v1=False):
    """A Biome glob as a regex. In Biome 1 it matches at any depth, `*` crosses folders and a folder takes its files."""
    out, depth, g = "", 0, re.sub(r"^!*(\./)?", "", glob)
    for tok in re.findall(r"\\.|\*\*/|\*\*|.", g.rstrip("/") if v1 else g):
        depth += (tok == "{") - (tok == "}")
        out += {"**/": "(?:.*/)?", "**": ".*", "*": ".*" if v1 else "[^/]*", "?": "[^/]", "{": "(?:", "}": ")"}.get(tok) or \
            ("|" if tok == "," and depth else re.escape(tok[-1]))
    try:
        return re.compile("^(?:.*/)?%s(?:/.*)?$" % out if v1 else "^%s$" % out)
    except re.error:
        return re.compile(r"(?!)")


def scope(part, prunes=True):
    """Function that says whether one block takes a path. `files` and `linter` skip a folder whose last match is an
    exclusion, whatever comes later for its files; the lists of an override look only at the file (checked with 2.5)."""
    part = part if isinstance(part, dict) else {}
    ordered = [(not str(g).startswith("!"), glob_re(str(g))) for g in part.get("includes") or []]
    take = [glob_re(str(g), True) for g in part.get("include") or []]
    leave = [glob_re(str(g), True) for g in part.get("ignore") or []]

    def last(path):
        return next((positive for positive, rx in reversed(ordered) if rx.match(path)), None)

    def takes(path):
        if isinstance(part.get("includes"), list):
            folders = path.split("/")[:-1] if prunes else []
            if not last(path) or any(last("/".join(folders[:n])) is False for n in range(1, len(folders) + 1)):
                return False
        return (not take or any(r.match(path) for r in take)) and not any(r.match(path) for r in leave)
    return takes


def turned_on(linter, name):
    """Whether one linter block turns on again what another one turned off. `recommended` does not bring back a rule."""
    linter = linter if isinstance(linter, dict) else {}
    rules = linter.get("rules") if isinstance(linter.get("rules"), dict) else {}
    if name == "linter":
        return linter.get("enabled") is True
    if name == "recommended":
        return rules.get("recommended") is True
    if name.startswith("domain "):
        return level((linter.get("domains") or {}).get(name[7:])) not in ("none", None)
    group, _, rule = name.partition("/")
    body = rules.get(group)
    if not isinstance(body, dict):
        return body not in ("off", None)
    return bool(rule) and level(body.get(rule)) not in ("off", False, None)


def what_is_off(conf, sources):
    """[(off or scoped, rule)] after the overrides, in order: off for every file, or off by the main block somewhere."""
    main_block = list(rules_off(conf.get("linter")))
    if not sources:
        return [("off", r) for r in main_block]
    left = {rule: set(sources) for rule in main_block}   # rule -> files where it is off
    for over in conf.get("overrides") or []:
        if isinstance(over, dict):
            takes = scope(over, prunes=False)
            here = {p for p in sources if takes(p)}
            for rule in [r for r in left if turned_on(over.get("linter"), r)]:
                left[rule] -= here
                if not left[rule]:
                    del left[rule]
            for rule in rules_off(over.get("linter")):
                left[rule] = left.get(rule, set()) | here
    return [("off" if rule in main_block or len(off) == len(sources) else "scoped", rule) for rule, off in left.items()]


def main(root):
    sources, commented = [], []
    for d, files in walk(root, lambda x: x in SKIP or x.startswith(".")):
        rels = [os.path.relpath(os.path.join(d, f), root) for f in sorted(files)]
        sources += [r for r in rels if r.endswith(SOURCE) and not r.endswith(".d.ts") and ".min." not in r]
        commented += [r for r in rels if r.endswith(COMMENTS)]
    for name in CONFIGS:
        path = os.path.join(root, name)
        if not os.path.isfile(path):
            continue
        try:
            conf = jsonc(read(path))
        except ValueError as e:
            print("note\t%s does not parse: %s" % (name, e))
            continue
        for g in globs_out(conf):
            print("ignored\t%s\t%s" % (g, name))
        reads = [scope(conf.get("files")), scope(conf.get("linter"))]
        left = [p for p in sources if not all(takes(p) for takes in reads)]
        for kind, rule in what_is_off(conf, sorted(set(sources) - set(left)) or sources):
            print("%s\t%s\t%s" % (kind, rule, name))
        if left:
            where = collections.Counter(p.split("/")[0] + "/" if "/" in p else p for p in left)
            print("outside\t%d\t%d: %s" % (len(left), len(sources), ", ".join("%s (%d)" % w if w[1] > 1 else w[0] for w in where.most_common(6))))
        if conf.get("extends"):
            print("note\t%s extends %s: rules off there are not read" % (name, json.dumps(conf["extends"])))
    total = bare = 0
    for p in commented:
        text = read(os.path.join(root, p))
        if "biome-ignore" not in text:
            continue
        for n, line in enumerate(text.splitlines(), 1):
            for m in DIRECTIVE.finditer(line):
                total += 1
                bare += bool(NO_REASON.match((m.group(2) or "").strip()))
                if m.group(1) == "lint":
                    print("blanket\t%s:%d: %s" % (p, n, line.strip()[:100]))
    print("count\t%d\t%d" % (total, bare))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))
