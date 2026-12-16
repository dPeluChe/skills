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
FILTER = ("-k", "-t", "-run", "-g", "--grep", "--testNamePattern", "--test-name-pattern")
TEST_PATH = re.compile(r"(?:^|/)(?:tests?|spec|__tests__|e2e)/[^./]|[._-](?:test|spec)\.\w+$|(?:^|/)test_\w+\.py$"
                       r"|_test\.(?:go|py)$")
FAIL_HINTS = ("FAILED", "FAIL ", "FAIL:")
ANSI = re.compile(r"\x1b\[[0-9;]*m")
FAILS = (
    re.compile(r"^FAILED (\S+::.+?)(?: - |$)"),                                 # pytest, ids may hold spaces
    re.compile(r"^\s*FAIL\s+(\S+\.(?:test|spec)\.\w+)(?:\s+>\s+(.+))?"),         # vitest; bare jest = file level
    re.compile(r"^--- FAIL: (\S+)"),                                             # go test
    re.compile(r"^test (\S+) \.\.\. FAILED"),                                    # cargo test
)


def _args(text):
    try:
        return shlex.split(text)
    except ValueError:
        return text.split()


def test_keys(cmd, redact):
    """(kind, key) per narrowed test run, target last so coverage reads the file; whole suites are not tools."""
    out = []
    head = cmd.split("\n", 1)[0] if "<<" in cmd else cmd  # a heredoc body is data, not commands
    for seg in re.split(r"\n|&&|\|\||[;|(]", head):
        seg = PREFIX.sub("", seg.strip())
        m = RUNNER.match(seg)
        if not m:
            continue
        args = _args(seg[m.end():])
        go_pkg = m.group(1) == "go test"
        target = next((a for a in args if not a.startswith("-") and (TEST_PATH.search(a.split("::")[0])
                       or (go_pkg and a.startswith("./") and not a.endswith("...")))), "")
        flt = next(("%s %s" % (a, shlex.quote(args[i + 1])) for i, a in enumerate(args[:-1]) if a in FILTER), "")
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
