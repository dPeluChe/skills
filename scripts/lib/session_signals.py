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
CARGO_VAL = ("--test", "-p", "--package", "--features", "-F", "-j", "--jobs", "--target", "--bin", "--example",
             "--bench", "--manifest-path", "--profile")
CONTROL = re.compile(r"&&|\|\||[;|(\n]")
TEST_PATH = re.compile(r"(?:^|/)(?:tests?|spec|__tests__|e2e)/[^./]|[._-](?:test|spec)\.\w+$|(?:^|/)test_\w+\.py$"
                       r"|_test\.(?:go|py)$")
FAIL_HINTS = ("FAILED", "FAIL ", "FAIL:")
ANSI = re.compile(r"\x1b\[[0-9;]*m")
FAILS = (
    re.compile(r"^FAILED (\S+::.+?)(?: - |$)"),                                 # pytest, ids may hold spaces
    re.compile(r"^\s*FAIL\s+(\S+\.(?:test|spec)\.\w+|\S*__tests__/\S+)(?:\s+>\s+(.+))?"),  # vitest; bare jest = file
    re.compile(r"^--- FAIL: (\S+)"),                                             # go test
    re.compile(r"^test (\S+) \.\.\. FAILED"),                                    # cargo test
)


def segments(cmd):
    """Command segments split on shell control operators outside quotes."""
    out, cur, q, i = [], [], "", 0
    while i < len(cmd):
        c = cmd[i]
        if q:
            q = "" if c == q else q
        elif c in "'\"":
            q = c
        else:
            m = CONTROL.match(cmd, i)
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


def _args(text):
    try:
        return shlex.split(text)
    except ValueError:
        return text.split()


def test_keys(cmd, redact):
    """(kind, key) per narrowed test run, target last so coverage reads the file; whole suites are not tools."""
    out = []
    head = cmd.split("\n", 1)[0] if "<<" in cmd else cmd  # a heredoc body is data, not commands
    for seg in segments(head):
        seg = PREFIX.sub("", seg.strip())
        m = RUNNER.match(seg)
        if not m:
            continue
        args = _args(seg[m.end():])
        go_pkg = m.group(1) == "go test"
        target = next((a for a in args if not a.startswith("-") and (TEST_PATH.search(a.split("::")[0])
                       or (go_pkg and a.startswith("./") and not a.endswith("...")))), "")
        flt = _filter(args)
        if m.group(1) == "cargo test" and not flt:  # cargo takes the name filter positionally
            pos = args[:args.index("--")] if "--" in args else args
            names = [a for j, a in enumerate(pos) if not a.startswith("-") and (j == 0 or pos[j - 1] not in CARGO_VAL)]
            tgt = [pos[j + 1] for j, a in enumerate(pos[:-1]) if a == "--test"]
            flt = " ".join(["--test " + t for t in tgt] + names[:1])
        if target or flt:
            key = " ".join(x for x in (SAME.get(m.group(1), m.group(1)), flt, target) if x)
            out.append(("test run", redact(key)[:70]))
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
