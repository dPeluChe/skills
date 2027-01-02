"""session-signals: the test work in agent sessions, for `flowkit prompt tools` (stdlib only).

test_keys: narrowed test runs typed by hand (one test file, one name filter), worth a named target.
fail_keys: the failing tests a run printed; one seen in 2+ sessions keeps coming back.
"""
import re
import shlex

PREFIX = re.compile(r"^(?:\w+=\S*\s+|(?:trs|time|command|exec|uv run|poetry run|pipenv run)\s+)*")
RUNNER = re.compile(
    r"^(python3? -m pytest|pytest|npx (?:vitest|jest|playwright test)|vitest(?: run)?|jest|playwright test"
    r"|go test|cargo test|bun test|(?:npm|pnpm|yarn)(?: run)? test[\w:-]*)(?=\s|$)")
SAME = {"python -m pytest": "pytest", "python3 -m pytest": "pytest", "npx vitest": "vitest", "vitest run": "vitest",
        "npx jest": "jest", "npx playwright test": "playwright test"}
FILTER = re.compile(r"^(?:(-k)(?!=)(.+)|(-k|-t|-run|-g|--grep|--testNamePattern|--test-name-pattern)(?:=(.+))?)$")
# cargo test flags that take no value; any other flag's next word is its value, not a test name
CARGO_BOOL = {"--release", "--no-run", "--no-fail-fast", "--all", "--workspace", "--lib", "--bins", "--tests", "--benches",
              "--examples", "--all-targets", "--doc", "--all-features", "--no-default-features", "--frozen", "--locked",
              "--offline", "-q", "--quiet", "-v", "-vv", "--verbose", "--ignore-rust-version", "--keep-going", "--timings",
              "--future-incompat-report", "--unit-graph", "-r"}
HEREDOC = re.compile(r"(?<!<)<<-?[ \t]*(?:'([^'\n]+)'|\"([^\"\n]+)\"|\\?([A-Za-z_][\w.-]*))")
MARK = re.compile("<<\0(\\d+)\0")  # stands for a heredoc whose body was taken out
KEY_MAX = 70
CONTROL = re.compile(r"&&|\|\||[;|(\n]")
TEST_PATH = re.compile(r"(?:^|/)(?:tests?|spec|__tests__|e2e)/[^./]|[._-](?:test|spec)\.\w+$|(?:^|/)test_\w+\.py$"
                       r"|_test\.(?:go|py)$")
FAIL_HINTS = ("FAILED", "FAIL ", "FAIL:")
ANSI = re.compile(r"\x1b\[[0-9;]*m")
FAILS = (
    re.compile(r"^FAILED (\S+::.+?)(?: - |$)"),                                 # pytest, ids may hold spaces
    re.compile(r"^\s*FAIL\s+(?:\|[^|\s]+\|\s+)?(\S+\.(?:test|spec)\.\w+|\S*__tests__/\S+)(?:\s+>\s+(.+))?"),  # vitest; bare jest = file
    re.compile(r"^--- FAIL: (\S+)"),                                             # go test
    re.compile(r"^test (\S+) \.\.\. FAILED"),                                    # cargo test
)


def heredocs(cmd):
    """(the command lines, each heredoc as MARK with its number; the bodies). One line can open several."""
    rows, keep, bodies, i = cmd.split("\n"), [], [], 0
    while i < len(rows):
        ln, i = rows[i], i + 1

        def take(m):
            nonlocal i
            end = m.group(1) or m.group(2) or m.group(3)
            at = next((n for n in range(i, len(rows)) if rows[n].strip() == end), None)
            if at is None:  # a << inside a text, or a shift
                return m.group(0)
            bodies.append("\n".join(rows[i:at]))
            i = at + 1
            return "<<\0%d\0" % (len(bodies) - 1)
        keep.append(HEREDOC.sub(take, ln))
    return "\n".join(keep), bodies


def without_heredocs(cmd):
    """The command lines with each heredoc body dropped: a body is data, not commands."""
    return MARK.sub("<<EOF", heredocs(cmd)[0])


def segments(cmd, control=CONTROL):
    """Command segments split on shell control operators outside quotes and backslash escapes."""
    out, cur, q, i = [], [], "", 0
    while i < len(cmd):
        c = cmd[i]
        if c == "\\" and q != "'" and i + 1 < len(cmd):
            cur.append(cmd[i:i + 2]); i += 2
            continue
        if q:
            q = "" if c == q else q
        elif c in "'\"":
            q = c
        else:
            m = control.match(cmd, i)
            if m:
                out.append("".join(cur)); cur = []; i = m.end()
                continue
        cur.append(c)
        i += 1
    return out + ["".join(cur)]


def _filter(args):
    """The name filter in any spelling: -k x, -kx, -k=x, --grep=x."""
    for i, a in enumerate(args):
        m = FILTER.match(a)
        if m:
            val = m.group(2) or m.group(4) or (args[i + 1] if i + 1 < len(args) else "")
            if val:
                return "%s %s" % (m.group(1) or m.group(3), shlex.quote(val))
    return ""


def _cargo(args):
    """cargo's name filter is positional; --test NAME or --test=NAME picks the target."""
    pos = args[:args.index("--")] if "--" in args else args
    tgt, names, skip = [], [], False
    for a in pos:
        if skip:
            skip = False
        elif a.startswith("--test="):
            tgt.append(a[7:])
        elif a == "--test":
            tgt.append(None)
        elif a.startswith("-"):
            skip = "=" not in a and a not in CARGO_BOOL
        elif tgt and tgt[-1] is None:
            tgt[-1] = a
        else:
            names.append(a)
    return " ".join(["--test " + t for t in tgt if t] + names[:1])


def _key(runner, flt, target):
    """Target last and whole: coverage reads it; a long filter is cut instead."""
    room = KEY_MAX - len(runner) - len(target) - 2
    if flt and len(flt) > room:
        flt = flt[:max(room, 12)].rstrip() + "..."
    return " ".join(x for x in (runner, flt, target) if x)


def _args(text):
    try:
        return shlex.split(text)
    except ValueError:
        return text.split()


def test_keys(cmd, redact):
    """(kind, key) per narrowed test run, target last so coverage reads the file; whole suites are not tools."""
    out = []
    for seg in segments(without_heredocs(cmd)):
        seg = PREFIX.sub("", seg.strip())
        m = RUNNER.match(seg)
        if not m:
            continue
        args = _args(seg[m.end():])
        go_pkg = m.group(1) == "go test"
        target = next((a for a in args if not a.startswith("-") and (TEST_PATH.search(a.split("::")[0])
                       or (go_pkg and a.startswith("./") and not a.endswith("...")))), "")
        flt = _filter(args)
        if m.group(1) == "cargo test" and not flt:
            flt = _cargo(args)
        if target or flt:
            out.append(("test run", redact(_key(SAME.get(m.group(1), m.group(1)), flt, target))))
    return out


def fail_keys(text, redact):
    """(kind, key) per failing test a run printed; durations and colors dropped."""
    out = []
    for line in ANSI.sub("", text).splitlines():
        for rx in FAILS:
            m = rx.match(line)
            if m:
                out.append(("test fail", redact(" > ".join(g for g in m.groups() if g))[:80]))
                break
    return out
