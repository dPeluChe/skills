"""md_lint.py <file.md>...: tables that render, English prose, `## Contents` atop long skill
references, no paragraph copied between SKILL.md files, and a warning for a SKILL.md body over
budget. Spanish is allowed in quotes, backticks or `>` blocks, in the Spanish reference and in
`*.es.md`."""
import os
import re
import sys

FENCE = re.compile(r"^\s*(`{3,}|~{3,})(.*)$")
BUDGET_TOKENS, BUDGET_LINES, BYTES_PER_TOKEN = 5000, 500, 3.6

SPANISH = re.compile(
    r"\b(que|los|las|del|para|una|est[aá]|hay|esto|como|c[oó]mo|qu[eé]|tambi[eé]n|pero|cuando"
    r"|archivos|reglas|c[oó]digo|tareas|pendientes?|sesi[oó]n|revisa|cumple|dame|hazme)\b",
    re.I,
)
QUOTED = re.compile(r"`[^`\n]*`|\"[^\"\n]*(?:\n[^\"\n]*)?\"|“[^”]*”|«[^»]*»")


def cells(row):
    row = re.sub(r"`[^`]*`", "x", row.strip())
    return len(re.split(r"(?<!\\)\|", row.strip("|")))


class Fences:
    """Tracks ``` and ~~~ fences of any length; a fence closes only on its own char and length."""

    def __init__(self):
        self.open = None

    def step(self, line):
        m = FENCE.match(line)
        if not m:
            return False
        mark = m.group(1)
        if self.open is None:
            self.open, self.info = mark, m.group(2).strip()
        elif mark[0] == self.open[0] and len(mark) >= len(self.open) and not m.group(2).strip():
            self.open = None
        else:
            return False
        return True


def body_of(text):
    if text.startswith("---\n"):
        end = text.find("\n---\n", 4)
        if end != -1:
            return text[end + 5:]
    return text


def check(path):
    text = open(path, encoding="utf-8").read()
    lines = text.split("\n")
    out = []
    i, raw, fences = 0, False, Fences()
    while i < len(lines):
        line = lines[i]
        if fences.step(line):
            raw = fences.open is not None and fences.info == "text"
            i += 1
            continue
        # templates in fences are checked too: the agent copies them into its report
        if line.lstrip().startswith("|") and not raw:
            start = i
            rows = []
            while i < len(lines) and lines[i].lstrip().startswith("|"):
                rows.append(lines[i])
                i += 1
            if len(rows) < 2 or not re.match(r"^\s*\|?\s*:?-{3,}", rows[1]):
                out.append(f"{path}:{start + 1}: table without a separator row")
            width = cells(rows[0])
            for k, row in enumerate(rows):
                if cells(row) != width:
                    out.append(f"{path}:{start + k + 1}: table row has {cells(row)} cells, header {width}")
            continue
        i += 1
    if "spanish" not in path.lower() and not path.endswith(".es.md"):
        # fences first: QUOTED would eat the backticks of a fence marker
        unfenced, fences = [], Fences()
        for line in lines:
            moved = fences.step(line)
            unfenced.append("" if moved or fences.open or line.lstrip().startswith(">") else line)
        prose = QUOTED.sub(lambda m: "\n" * m.group(0).count("\n"), "\n".join(unfenced)).split("\n")
        for n, line in enumerate(prose, 1):
            if len(SPANISH.findall(line)) >= 2:
                out.append(f"{path}:{n}: Spanish outside quotes: {line.strip()[:80]}")
    if "/references/" in path and len(lines) > 100 and not re.search(r"^## Contents\s*$", text, re.M):
        out.append(f"{path}:1: reference over 100 lines without a ## Contents list")
    return out


def paragraphs(text):
    paras, cur, fences = [], [], Fences()
    for line in body_of(text).split("\n") + [""]:
        if fences.step(line) or fences.open:
            continue
        if line.strip():
            cur.append(line.strip())
        elif cur:
            paras.append(" ".join(cur))
            cur = []
    return [p for p in paras if len(p) > 70 and not p.startswith("|")]


def skill_checks(paths):
    out, warn, seen = [], [], {}
    for path in paths:
        if os.path.basename(path) != "SKILL.md":
            continue
        text = open(path, encoding="utf-8").read()
        body = body_of(text)
        tokens = len(body.encode("utf-8")) / BYTES_PER_TOKEN
        if tokens > BUDGET_TOKENS or body.count("\n") > BUDGET_LINES:
            warn.append(f"WARN {path}: body ~{tokens:.0f} tokens, {body.count(chr(10))} lines (budget {BUDGET_TOKENS} / {BUDGET_LINES})")
        for p in set(paragraphs(text)):
            if p in seen and seen[p] != path:
                out.append(f"{path}: paragraph also in {seen[p]}: {p[:60]}")
            seen.setdefault(p, path)
    return out, warn


files = sys.argv[1:]
problems = [p for f in files for p in check(f)]
dupes, warnings = skill_checks(files)
problems += dupes
print("\n".join(problems + warnings).strip())
sys.exit(1 if problems else 0)
