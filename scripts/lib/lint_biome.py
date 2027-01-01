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


def compiled(rx, flags=0):
    try:
        return re.compile("^%s$" % rx, flags)
    except re.error:
        return re.compile(r"(?!)")


def glob_re(glob):
    """A Biome 2 glob as a regex, checked with 2.5."""
    out, depth = "", 0
    for tok in re.findall(r"\\.|\*\*/|\*\*|.", re.sub(r"^!*(\./)?", "", glob)):
        depth += (tok == "{") - (tok == "}")
        out += {"**/": "(?:.*/)?", "**": ".*", "*": "[^/]*", "?": "[^/]", "{": "(?:", "}": ")"}.get(tok) or \
            ("|" if tok == "," and depth else re.escape(tok[-1]))
    return compiled(out)


CLASS = r"\[!?\]?[^\]]*\]"


def broken_v1(glob):
    """Biome 1 rejects `**` next to other text and a `[` with no end, and then it lints nothing."""
    bare = re.sub(CLASS, "x", glob)
    return "[" in bare or any("**" in part and part != "**" for part in bare.split("/"))


def glob_v1(glob):
    """A Biome 1 glob as a function, checked with 1.9.4: at any depth, `*` and `?` cross folders, braces and `\\` are
    plain text, capitals do not matter. Only one with no wildcard takes the files of a folder, in `plain`: in the
    rest every slash counts: `src//**` and a slash at the end are in no path."""
    out, end = "", "|/$" if glob.endswith("**/") else ""
    for tok in re.findall(CLASS + r"|\*\*/|\*\*|.", re.sub(r"^\./" + end, "", glob)):
        if len(tok) > 2 and tok[0] == "[":
            no = tok[1] == "!"
            has = "".join(s for s in re.findall(r".-.|.", tok[1 + no:-1], re.S) if len(s) < 3 or s[0] <= s[2])  # z-a holds nothing
            out += "[%s%s]" % ("^" if no else "", re.sub(r"([\\\[\]^])", r"\\\1", has)) if has else "." if no else "(?!)"
        else:
            out += {"**/": "(?:.*/)?", "**": ".*", "*": ".*", "?": "."}.get(tok) or re.escape(tok)
    rx = compiled("(?:.*/)?" + out, re.I | re.S)
    plain = "/" + "".join(s + "/" for n, s in enumerate(glob.split("/")) if s and (s != "." or n == 0))
    return lambda path: glob[:1] != "/" and (bool(rx.match("./" + path)) or plain in "/./" + path + "/")


def scope(part, where):
    """Function that says whether one block takes a path. where is files, linter or override. A folder left out takes
    its files with it, whatever a later glob says: in `files`, and in Biome 2 also in `linter`."""
    part = part if isinstance(part, dict) else {}
    ordered = [(not str(g).startswith("!"), glob_re(str(g))) for g in part.get("includes") or []]
    take = [glob_v1(str(g)) for g in part.get("include") or []]
    leave = [glob_v1(str(g)) for g in part.get("ignore") or []]

    def last(path):
        return next((positive for positive, rx in reversed(ordered) if rx.match(path)), None)

    def takes(path):
        if isinstance(part.get("includes"), list):
            folders = path.split("/")[:-1] if where != "override" else []
            if not last(path) or any(last("/".join(folders[:n])) is False for n in range(1, len(folders) + 1)):
                return False
        elif not take and where == "override":  # an override with no list of files reaches none
            return False
        parts = path.split("/")
        over = ["/".join(parts[:n]) for n in range(1 if where == "files" else len(parts), len(parts) + 1)]
        return (not take or any(m(path) for m in take)) and not any(m(p) for m in leave for p in over)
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
            takes = scope(over, "override")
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
        reads = [scope(conf.get(where), where) for where in ("files", "linter")]
        blocks = [conf.get(k) for k in ("files", "linter", "formatter", "organizeImports")]
        broken = [g for part in blocks + (conf.get("overrides") or []) if isinstance(part, dict)
                  for g in (part.get("include") or []) + (part.get("ignore") or []) if broken_v1(str(g))]
        for g in broken:
            print("note\t%s has a pattern that Biome 1 does not accept, and then it lints nothing: %s" % (name, g))
        left = [p for p in sources if broken or not all(takes(p) for takes in reads)]
        js = conf.get("javascript") if isinstance(conf.get("javascript"), dict) else {}
        if isinstance(js.get("linter"), dict) and js["linter"].get("enabled") is False:
            print("off\tlinter for JavaScript and TypeScript\t%s" % name)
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
