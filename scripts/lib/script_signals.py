"""script-signals: the throwaway scripts in agent sessions, for `flowkit prompt tools` (stdlib only).

steps: every command in one shell call. temp_runs: the temp scripts it starts.
heredoc_writes: the ones it writes. sources: what a script reads, to group scripts with other names.
"""
import os
import re

from session_signals import MARK, heredocs, segments

EXTS = ("py", "sh", "js", "mjs", "cjs", "ts", "swift", "rb", "pl", "sql")
SCRIPT_EXT = tuple("." + e for e in EXTS)
EXT_RE = "|".join(EXTS)
TMP = re.compile(r"(?:/private)?/tmp/|/scratchpad(?:/|$)|/var/folders/")
TMP_ROOT = re.compile(r"(?:/private)?/(?:tmp|var/folders)(?:/|$)|/(?:[\w.-]+/)*scratchpad(?:/|$)")
INTERP = r"(?:python3?|node|bash|sh|zsh|tsx|ts-node|deno(?: run)?|bun(?: run)?|uv run(?: python3?)?|ruby|perl|swift)"
SCRIPT_RUN = re.compile(r"(?:\S*/)?(?:" + INTERP + r"\s+(?:-\S+\s+)*)?(['\"]?[^\s'\"();|&<>]+\.(?:%s))(?![\w.])" % EXT_RE)
PIPE = re.compile(r"[|(){}`]|(?<![>&])&(?![>&])")
QUOTED = re.compile(r'"((?:[^"\\]|\\.)*)"')
INNER = re.compile(r"\$\(([^()]*)\)")
STEP = re.compile(r"&&|\|\||[;\n]|(?<![>&])&(?![>&])")  # not the & of 2>&1 or &>file
ASSIGN = re.compile(r"(?:^|[\s;&(])([A-Za-z_]\w*)=(\"[^\"\n]*\"|'[^'\n]*'|[^\s;&)]+)")
VAR = re.compile(r"\$(?:(\w+)|\{(\w+)\})")
CD = re.compile(r"^[\s({]*cd\s+['\"]?([^\s'\"]+)")
LEAD = re.compile(r"^(?:\s+|(?:do|then|else|if|while|until|!|time|trs|exec|nohup|command|sudo|env|npx|bunx|pnpm exec)\s+"
                  r"|timeout\s+\S+\s+|xargs\s+(?:-\S+\s+)*|repokit turn\s+(?:--\s+)?|\w+=(?:\"[^\"]*\"|'[^']*'|\S*)\s+)+")
HERE_WRITE = re.compile(r"(?:\bcat\b[^|;&\n]*?>|\btee\s)\s*['\"]?([^\s'\"<>]+)")
URL = re.compile(r"https?://(?:[^/\s'\"`@]+@)?([\w.-]+(?::\d+)?)(/[^\s'\"`?#)$]*)?")
NO_HOST = re.compile(r"^(?:[\w-]+|(?:[\w-]+\.)*(?:w3\.org|example\.\w+))$")  # a placeholder, or an XML namespace
DB_FILE = re.compile(r"(?<![\w./~-])([\w./~-]*\w\.(?:db|sqlite3?|duckdb))\b")
LITERAL = re.compile(r"(['\"`])((?:(?!\1).)*)(\1|$)")
FILE_NAME = re.compile(r"(?:.*/)?([\w.-]*\w\.[a-z]\w{0,6})$")
JS_IMPORT = re.compile(r"(?:\bfrom\s*|\bimport\s*\(?\s*|\brequire\(\s*)['\"]([^'\"]*/[^'\"]+)['\"]")
PY_IMPORT = re.compile(r"^\s*(?:from\s+([\w.]+)\s+import|import\s+([\w.]+))", re.M)
ID = re.compile(r"/(?:\d+|(?=[^/]*\d)[^/]{12,})(?=/|$)")


def folders(cmd):
    """The names that one call gives to a temp folder. Any other value can be a secret, and is never read."""
    known = {}
    for name, val in ASSIGN.findall(cmd):
        val = fill(val.strip("'\""), known)
        if TMP_ROOT.match(val):
            known[name] = val
    return known


def fill(text, known):
    return VAR.sub(lambda m: known.get(m.group(1) or m.group(2), m.group(0)), text) if known else text


def steps(cmd):
    """(command, its heredoc body) for every command of a shell call, not only the ones on its first line."""
    text, bodies = heredocs(cmd)
    for seg in segments(text, STEP):
        m = MARK.search(seg)
        yield MARK.sub("<<EOF", seg), bodies[int(m.group(1))] if m else ""


def temp_runs(seg, cwd=""):
    """Names of the temp scripts one command starts; cwd is the last folder the same call moved to."""
    out = []
    for part in segments(seg, PIPE):
        m = SCRIPT_RUN.match(LEAD.sub("", part))
        if m:
            path = m.group(1).strip("'\"")
            if TMP.search(path if path.startswith(("/", "~", "$")) else os.path.join(cwd, path)):
                out.append(os.path.basename(path))
        for text in QUOTED.findall(part):  # "$(python3 x.py)" runs it; any other text only names it
            for inner in INNER.findall(text):
                out += temp_runs(inner, cwd)
    return out


def moved(seg):
    m = CD.match(seg)
    return m.group(1) if m else ""


def heredoc_writes(seg, body):
    """(path, content) of a file written with cat > file <<EOF, which is how many agents write a script."""
    m = HERE_WRITE.search(seg) if body else None
    return [(m.group(1), body)] if m else []


def sources(content, tracked):
    """What a script works on: modules of this repo, urls, database files. tracked maps a path without extension to the file."""
    out = set()
    for host, path in URL.findall(content):
        if host != "localhost" and NO_HOST.match(host):
            continue
        out.add(host + ID.sub("/<id>", (path or "/").rstrip("/.,") or "/"))
    out.update(DB_FILE.findall(content))
    mods = [re.sub(r"\.\w+$", "", p) for p in JS_IMPORT.findall(content)]
    mods += [(a or b).replace(".", "/") for a, b in PY_IMPORT.findall(content)]
    for mod in mods:
        parts = [p for p in mod.split("/") if p not in ("", ".", "..", "@", "~")]
        for i in range(len(parts)):  # an absolute or relative path ends in the tracked one
            hit = tracked.get("/".join(parts[i:]))
            if hit:
                out.add(hit)
                break
    return out


def by_stem(files):
    """Tracked files by path without extension; a package answers to its folder."""
    out = {}
    for f in files:
        stem, ext = os.path.splitext(f)
        if ext in SCRIPT_EXT + (".tsx", ".jsx"):
            out.setdefault(stem, f)
            if os.path.basename(stem) in ("__init__", "index"):
                out.setdefault(os.path.dirname(stem), f)
    out.pop("", None)
    return out


def shown(source):
    """A source as the brief prints it: a file by its name, a url by its host and first folder. The rest can be a secret."""
    if DB_FILE.fullmatch(source):
        return os.path.basename(source)
    host, _, path = source.partition("/")
    if os.path.splitext(source)[1] in SCRIPT_EXT + (".tsx", ".jsx"):
        return source
    first, _, rest = path.partition("/")
    return host + "/" + first + ("/..." if rest else "")


def no_literals(key):
    """An inline program without the text in its quotes, which can be a secret; a file name stays."""
    def hide(m):
        f = FILE_NAME.match(m.group(2))
        return m.group(1) + (f.group(1) if f else "..." if m.group(2) else "") + m.group(3)
    return LITERAL.sub(hide, key)
