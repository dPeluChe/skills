"""session-signals: the test work in agent sessions, for `flowkit prompt tools` (stdlib only).

test_keys: narrowed test runs typed by hand (one file, one name filter), worth a named target.
fail_keys: the failing tests a run printed; one seen in 2+ sessions keeps coming back.
"""
import re

RUNNER = re.compile(
    r"\b(python3? -m pytest|pytest|npx (?:vitest|jest|playwright test)|vitest(?: run)?|jest|playwright test"
    r"|go test|cargo test|bun test|(?:npm|pnpm|yarn)(?: run)? test[\w:-]*)\b([^|;&\n]*)")
FILTER = ("-k", "-t", "-run", "-g", "--grep", "--testNamePattern", "--test-name-pattern")
TEST_PATH = re.compile(r"(?:^|/)(?:tests?|spec|e2e)(?:/|$)|[._-](?:test|spec)\.\w+$|^test_\w+\.py|_test\.go$|\.(?:py|ts|tsx|js|mjs|go|rs)$")
ANSI = re.compile(r"\x1b\[[0-9;]*m")
FAILS = (
    re.compile(r"^FAILED (\S+::\S+)"),                                          # pytest
    re.compile(r"^\s*FAIL\s+(\S+\.(?:test|spec)\.\w+)(?:\s+>\s+(.+))?"),         # vitest, jest
    re.compile(r"^--- FAIL: (\S+)"),                                             # go test
    re.compile(r"^test (\S+) \.\.\. FAILED"),                                    # cargo test
)


def test_keys(cmd, redact):
    """(kind, key) per narrowed test run; a whole-suite run is normal work, not a tool."""
    out = []
    for m in RUNNER.finditer(cmd):
        args = m.group(2).split()
        target = next((a for a in args if not a.startswith("-") and a != "./..." and TEST_PATH.search(a)), "")
        flt = next((args[i] + " " + args[i + 1] for i, a in enumerate(args[:-1]) if a in FILTER), "")
        if target or flt:
            key = " ".join(x for x in (m.group(1), target, flt.strip("'\"")) if x)
            out.append(("test run", redact(key)[:70]))
    return out


def fail_keys(text, redact):
    """(kind, key) per failing test a run printed; durations and colors dropped."""
    out = []
    for line in ANSI.sub("", text).splitlines():
        for rx in FAILS:
            m = rx.match(line)
            if m:
                name = " > ".join(g for g in m.groups() if g)
                out.append(("test fail", redact(name)[:80]))
                break
    return out
