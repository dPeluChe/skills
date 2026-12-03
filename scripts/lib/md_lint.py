"""md_lint.py <file.md>...: tables that render, and English prose. Spanish is allowed in
quotes, backticks or `>` example blocks, and in a file named as the Spanish reference."""
import re
import sys

SPANISH = re.compile(
    r"\b(que|los|las|del|para|una|est[aá]|hay|esto|como|c[oó]mo|qu[eé]|tambi[eé]n|pero|cuando"
    r"|archivos|reglas|c[oó]digo|tareas|pendientes?|sesi[oó]n|revisa|cumple|dame|hazme)\b",
    re.I,
)
QUOTED = re.compile(r"`[^`\n]*`|\"[^\"\n]*(?:\n[^\"\n]*)?\"|“[^”]*”|«[^»]*»")


def cells(row):
    row = re.sub(r"`[^`]*`", "x", row.strip())
    return len(re.split(r"(?<!\\)\|", row.strip("|")))


def check(path):
    text = open(path, encoding="utf-8").read()
    lines = text.split("\n")
    out = []
    i, fence, raw = 0, False, False
    while i < len(lines):
        line = lines[i]
        if line.lstrip().startswith("```"):
            fence = not fence
            raw = fence and line.strip() == "```text"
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
    if "spanish" not in path.lower():
        prose, fence = [], False
        for line in QUOTED.sub(lambda m: "\n" * m.group(0).count("\n"), text).split("\n"):
            if line.lstrip().startswith("```"):
                fence = not fence
            prose.append("" if fence or line.lstrip().startswith(">") else line)
        for n, line in enumerate(prose, 1):
            if len(SPANISH.findall(line)) >= 2:
                out.append(f"{path}:{n}: Spanish outside quotes: {line.strip()[:80]}")
    return out


problems = [p for f in sys.argv[1:] for p in check(f)]
print("\n".join(problems))
sys.exit(1 if problems else 0)
