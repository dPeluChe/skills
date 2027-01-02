"""script-signals: the throwaway scripts in agent sessions, for `flowkit prompt tools` (stdlib only).

temp_run: the temp script one command starts. heredoc_writes: the ones it writes. sources: what a script reads, to group scripts with other names.
"""
import os
import re

EXTS = ("py", "sh", "js", "mjs", "cjs", "ts", "swift", "rb", "pl", "sql")
SCRIPT_EXT = tuple("." + e for e in EXTS)
EXT_RE = "|".join(EXTS)
TMP = re.compile(r"(?:/private)?/tmp/|/scratchpad(?:/|$)|/var/folders/")
TMP_ROOT = re.compile(r"(?:/private)?/(?:tmp|var/folders)(?:/|$)|/(?:[\w.-]+/)*scratchpad(?:/|$)")
INTERP = r"(?:python(?:3(?:\.\d+)?)?|node|bash|sh|zsh|tsx|ts-node|deno(?: run)?|bun(?: run)?|(?:uv|poetry) run|ruby|perl|swift)"
# options of an interpreter, with the value of the ones that take it apart
OPTIONS = (r"(?:(?:-[XWrIoOp]|--(?:require|import|loader|experimental-loader|conditions|with|with-requirements|with-editable|python|project"
           r"|directory|extra|group|package|env-file|index|index-url|preload|cwd|config|import-map|tsconfig|rcfile|init-file|input-type"
           r"|(?:cpu-prof|heap-prof|diagnostic|redirect-warnings|test-reporter-destination)(?:-dir)?|test-name-pattern|test-reporter|title))"
           r"\s+(?:\"[^\"]*\"|'[^']*'|\S+)\s+|[-+]\S+\s+)*")
SCRIPT_RUN = re.compile(r"(?:(?:\S*/)?" + INTERP + r"\s+" + OPTIONS + r"){0,2}(['\"]?[^\s'\"();|&<>]+\.(?:%s))(?![\w.])" % EXT_RE)
ASSIGN = re.compile(r"(?:^|[\s;&(])([A-Za-z_]\w*)=(\"[^\"\n]*\"|'[^'\n]*'|[^\s;&)]+)")
VAR = re.compile(r"\$(?:(\w+)|\{(\w+)\})")
CD = re.compile(r"^[\s({]*cd\s+['\"]?([^\s'\"]+)")
LEAD = re.compile(r"^(?:\s+|(?:do|then|else|if|while|until|!|time|trs|exec|nohup|command|sudo|env|npx|bunx|pnpm exec)\s+"
                  r"|timeout\s+\S+\s+|xargs\s+(?:-\S+\s+)*|repokit turn\s+(?:--\s+)?|\w+=(?:\"[^\"]*\"|'[^']*'|\S*)\s+)+")
HERE_WRITE = re.compile(r"(?:\bcat\b[^|;&\n]*?>|\btee\s)\s*['\"]?([^\s'\"<>]+)")
URL = re.compile(r"https?://(?:[^/\s'\"`@]+@)?([\w.-]+(?::\d+)?)(/[^\s'\"`?#)$]*)?")
NO_HOST = re.compile(r"^(?:[\w-]+|(?:[\w-]+\.)*(?:w3\.org|example\.\w+))$")  # a placeholder, or an XML namespace
DB_FILE = re.compile(r"(?<![\w./~-])([\w./~-]*\w\.(?:db|sqlite3?|duckdb))\b")
# a text in quotes, or a comment; one with no end is a quote this cannot read
_LINE = r"""|(["'])((?:\\.|(?!\4)[^\\\n])*)(\4|\\?(?=\n|\Z))"""
PY_LITERAL = re.compile(r"""(\"{3}|'{3})((?:\\.|(?!\1).)*)(\1|\Z)""" + _LINE + r"|#[^\n]*", re.S)
# ... or a slash, which starts a regex or divides; whole is what the regex would be. U+2028 and U+2029 end a line too, but not a text
JS_LITERAL = re.compile(r"(`)((?:\\.|(?!\1).)*)(\1|\Z)" + _LINE + r"|(?://|\A#!)[^\n\u2028\u2029]*|/\*.*?(?:\*/|\Z)|(?P<html><!--|-->)"
                        r"|(?P<slash>/)(?P<whole>(?:\\.|\[(?:\\.|[^\]\\\n\u2028\u2029])*\]|[^/\\\n\u2028\u2029\[])+/)?", re.S)
VALUE = re.compile(r"""[\w$\])}"!]$""")
LAST_WORD = re.compile(r"(?<![\w$.])(?:(return|typeof|case|delete|void|throw|new|in|instanceof|do|else|default|extends|break|continue|debugger)|of|yield|await)$")
JS_TOKEN = re.compile(r"[\w$]+|\S")
F_STRING = re.compile(r"(?i)(?<!\w)(?:r?[ft]|[ft]r)$")
# what is left of these when it holds another text, which can have the same quotes
JS_FILL, PY_FILL = re.compile(r"\$\{[^{}\"'/`]*\}|\\."), re.compile(r"\{\{|\}\}|\{[^{}\"']*\}")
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


def bare(seg):
    """A command without what goes before it: `if`, `time`, `A=1`, `repokit turn`."""
    return LEAD.sub("", seg)


def temp_run(seg, cwd=""):
    """The name of the temp script one command starts; cwd is the last folder the same call moved to."""
    m = SCRIPT_RUN.match(seg)
    path = m.group(1).strip("'\"") if m else ""
    at = path if path.startswith(("/", "~", "$")) else os.path.join(cwd, path)
    return os.path.basename(path) if path and TMP.search(at) else ""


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
        out.add("//" + host + ID.sub("/<id>", (path or "").rstrip("/.,")))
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
    """A source as the brief prints it: a database by its name, a url by its host. Any part of a path can be a secret."""
    if source.startswith("//"):
        host, slash, _ = source[2:].partition("/")
        return host + ("/..." if slash else "")
    return os.path.basename(source) if DB_FILE.fullmatch(source) else source


def after_parens(code, prev, heads):
    """Reads the parentheses of a piece of js. It gives the last word or sign of it, which for a `)` also says if it closes
    an `if (...)`, where a regex can follow, or a value. heads are the ones still open."""
    for m in JS_TOKEN.finditer(code):
        tok = m.group(0)
        if tok == "(":
            heads.append(prev == "if(")
        elif tok == ")":
            tok = {True: "if)", False: "f)"}.get(heads.pop() if heads else None, ")")
        elif prev not in (".", "#") and (tok in ("if", "while", "for", "with") or tok == "await" and prev == "if("):
            tok = "if("
        prev = tok
    return prev


def slash(before, prev, whole, rest):
    """What a slash of js is: "" when it divides, a regex, or the mark to show nothing else when the code before it can
    have both and there is a text or a comment after it."""
    if not whole:  # a regex ends in its line
        return ""
    word = LAST_WORD.search(before)
    if prev == "if)":
        return "/.../"
    if prev == "f)":
        return ""
    if before.endswith(("++", "--", "...", ")", "}")) or before.endswith(">") and not before.endswith("=>") or word and not word.group(1) \
            or before.endswith("!") and VALUE.search(before[:-1].rstrip()):
        return "\1" if re.search("[\"'`]|/[/*]|<!--|[\n\u2028\u2029]\\s*-->", rest) else "/.../"
    return "" if not word and re.search(r"""[\w$\]".]$""", before) else "/.../"


def no_literals(program, lang="python"):
    """A python or js program without comments, long numbers and the text in its quotes, which can be a secret. A file
    name stays, and so does the number of lines. After a quote with no end in its line, nothing of that line is shown,
    and after a text inside another one, nothing of the program."""
    js, program = lang in ("node", "deno", "bun"), re.sub(r"\r\n?", "\n", program)  # both languages end a line there
    literal, out, code, at = JS_LITERAL if js else PY_LITERAL, [], "", 0
    prev, heads = "", []
    while True:
        m = literal.search(program, at)
        out.append(program[at:m.start() if m else None])
        if not m:
            break
        prev = after_parens(out[-1], prev, heads) if js else ""
        code, at = (code + out[-1]).rstrip()[-40:], m.end()
        q, text, end = (m.group(1), m.group(2), m.group(3)) if m.group(1) else (m.group(4), m.group(5), m.group(6))
        if js and m.group("html"):  # js still takes these for a comment, the second one only at the start of a line
            put = m.group(0) if m.group(0) == "-->" and re.split("[\n\u2028\u2029]", out[-1])[-1].strip() else "\1"
            prev, code = ">", code + ">"
        elif js and m.group("slash"):
            put = slash(code, prev, m.group("whole"), program[m.start() + 1:])
            if not put:
                put, at = "/", m.start() + 1
            prev = "/" if put == "/" else '"'
            code += prev
        elif not q:
            put, code = "\n" * m.group(0).count("\n"), code + " "
        else:
            prev = '"'
            code += prev
            f = FILE_NAME.match(text)
            put = q + (f.group(1) if f else "..." if text else "") + "\n" * text.count("\n") + end if end == q else "\0"
            if "${" in JS_FILL.sub("", text) if q == "`" else not js and F_STRING.search(program[:m.start()][-3:]) and "{" in PY_FILL.sub("", text):
                put = "\1"
        out.append(put)
        if put == "\1":
            break
    text, stop, _ = "".join(out).partition("\1")
    lines = [ln if "\0" not in ln else re.split("[\"'`\0]", ln)[0] + "..." for ln in (text + "...\n..." * bool(stop)).split("\n")]
    return re.sub(r"\d{6,}", "...", "\n".join(lines))
