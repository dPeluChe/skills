"""lint_biome: what a repo's Biome setup turns off, for lint-health. Reads text, runs nothing.

`python3 -I lint_biome.py <repo>` prints one tab-separated row per fact:
  off <rule> <config>      a rule, a group, the presets or the linter itself off for every file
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


def glob_re(glob, v1=False, folders=True):
    """A Biome glob as a regex. Biome 1 matches at any depth and its `*` crosses folders; with `folders`, one
    named alone takes what is in it: true for `files`, not for the lists of a tool or an override in Biome 2."""
    out, depth, g = "", 0, re.sub(r"^!*(\./)?", "", glob).rstrip("/")
    for tok in re.findall(r"\*\*/|\*\*|.", g):
        depth += (tok == "{") - (tok == "}")
        out += {"**/": "(?:.*/)?", "**": ".*", "*": ".*" if v1 else "[^/]*", "?": "[^/]", "{": "(?:", "}": ")"}.get(tok) or \
            ("|" if tok == "," and depth else re.escape(tok))
    try:
        return re.compile("^%s%s%s$" % ("(?:.*/)?" if v1 else "", out, "(?:/.*)?" if folders else ""))
    except re.error:
        return re.compile(r"(?!)")


def scope(part, folders=False):
    """Function that says whether one block (files, linter, an override) takes a path."""
    part = part if isinstance(part, dict) else {}
    ordered = [(not str(g).startswith("!"), glob_re(str(g), folders=folders)) for g in part.get("includes") or []]
    take = [glob_re(str(g), True) for g in part.get("include") or []]
    leave = [glob_re(str(g), True) for g in part.get("ignore") or []]

    def takes(path):
        on = not isinstance(part.get("includes"), list)  # an empty list, or one that only excludes, takes nothing
        for positive, rx in ordered:    # the last one that matches decides
            if rx.match(path):
                on = positive
        return on and (not take or any(r.match(path) for r in take)) and not any(r.match(path) for r in leave)
    return takes


def rules_on(linter):
    """Names that one linter block sets to anything but off."""
    rules = linter.get("rules") if isinstance(linter, dict) else None
    for group, body in (rules if isinstance(rules, dict) else {}).items():
        for rule, v in (body if isinstance(body, dict) else {}).items():
            if rule != "recommended" and level(v) not in ("off", None):
                yield group + "/" + rule


def overrides_off(overrides, sources):
    """{rule: True when no source file keeps it, counting all the overrides together}"""
    left = {}   # rule -> files where it is off
    for over in overrides:
        if isinstance(over, dict):
            takes = scope(over)
            here = {p for p in sources if takes(p)}
            for rule in rules_off(over.get("linter")):
                left.setdefault(rule, set()).update(here)
            for rule in rules_on(over.get("linter")):   # a later override wins
                left.get(rule, set()).difference_update(here)
    return {rule: bool(sources) and len(off) == len(sources) for rule, off in left.items()}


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
        for rule in rules_off(conf.get("linter")):
            print("off\t%s\t%s" % (rule, name))
        for g in globs_out(conf):
            print("ignored\t%s\t%s" % (g, name))
        reads = [scope(conf.get("files"), True), scope(conf.get("linter"))]
        left = [p for p in sources if not all(takes(p) for takes in reads)]
        linted = sorted(set(sources) - set(left))
        for rule, all_of_it in overrides_off(conf.get("overrides") or [], linted or sources).items():
            print("%s\t%s\t%s" % ("off" if all_of_it else "scoped", rule, name))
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
