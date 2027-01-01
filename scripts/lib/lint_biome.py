"""lint_biome: what a repo's Biome setup turns off, for lint-health. Reads text, runs nothing.

`python3 -I lint_biome.py <repo>` prints one tab-separated row per fact:
  off <rule> <config>      a rule, a group, the presets or the linter itself off for every file
  scoped <rule> <config>   off only under overrides
  ignored <glob> <config>  files left out of the linter
  blanket <file:line>      a suppression that names no rule
  count <total> <without a real reason>
  note <text>              something this reader does not resolve
"""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fsutil import read, walk  # noqa: E402

CONFIGS = ("biome.json", "biome.jsonc", ".biome.json", ".biome.jsonc")
SOURCE = (".js", ".jsx", ".ts", ".tsx", ".mjs", ".cjs", ".mts", ".cts", ".vue", ".svelte", ".astro", ".css", ".graphql")
SKIP = {"node_modules", "dist", "build", "out", "coverage", "vendor", "generated", "_generated"}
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
    if not isinstance(rules, dict):
        return
    if rules.get("recommended") is False:
        yield "recommended"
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


def main(root):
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
        for over in conf.get("overrides") or []:
            if isinstance(over, dict):
                for rule in rules_off(over.get("linter")):
                    print("scoped\t%s\t%s" % (rule, name))
        for g in globs_out(conf):
            print("ignored\t%s\t%s" % (g, name))
        if conf.get("extends"):
            print("note\t%s extends %s: rules off there are not read" % (name, json.dumps(conf["extends"])))
    total = bare = 0
    for d, files in walk(root, lambda x: x in SKIP or x.startswith(".")):
        for f in sorted(files):
            if not f.endswith(SOURCE):
                continue
            text = read(os.path.join(d, f))
            if "biome-ignore" not in text:
                continue
            for n, line in enumerate(text.splitlines(), 1):
                for m in DIRECTIVE.finditer(line):
                    total += 1
                    bare += bool(NO_REASON.match((m.group(2) or "").strip()))
                    if m.group(1) == "lint":
                        print("blanket\t%s:%d: %s" % (os.path.relpath(os.path.join(d, f), root), n, line.strip()[:100]))
    print("count\t%d\t%d" % (total, bare))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))
