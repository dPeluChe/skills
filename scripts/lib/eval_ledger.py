"""eval_ledger: append `claude plugin eval` results to evals/ledger.tsv, one row per case and
arm, so every later run has a baseline to compare with; `compare` prints the change.

  python3 -I scripts/lib/eval_ledger.py add [--judge MODEL] [--backfill] [--clean] <result.json|dir>...

Tokens come from the traces, which only outlive the run with `claude plugin eval --keep-temp`;
--clean then removes those kept run folders once read.
  python3 -I scripts/lib/eval_ledger.py compare [case-glob]
"""
import fnmatch
import glob
import json
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LEDGER = os.environ.get("EVAL_LEDGER") or os.path.join(ROOT, "evals", "ledger.tsv")
COLS = ("run_id source sha claude agent_model judge_model case arm runs score pass_rate delta errors "
        "turns_mean turns_max secs_mean secs_max cost_mean cost_max judge_cost_mean "
        "in_tok_mean out_tok_mean cache_read_mean cache_write_mean thinking_mean").split()
TOKENS = (("in_tok_mean", "input_tokens"), ("out_tok_mean", "output_tokens"),
          ("cache_read_mean", "cache_read_input_tokens"), ("cache_write_mean", "cache_creation_input_tokens"))
FINE = {"score", "pass_rate", "delta", "cost_mean", "cost_max", "judge_cost_mean"}


def num(v, digits=4):
    if v is None:
        return "-"
    return str(int(v)) if float(v).is_integer() else ("%.*f" % (digits, v)).rstrip("0").rstrip(".")


def mean(xs):
    xs = [x for x in xs if x is not None]
    return sum(xs) / len(xs) if xs else None


def trace_facts(path):
    """Model and token usage from a run's trace; traces live in temp dirs, so read them now.
    A run cut at the turn cap has no result line: input and cache tokens then come from its
    messages, while output and thinking stay unknown (streamed lines carry partial counts)."""
    model, usage, msgs = None, None, {}
    try:
        with open(path, encoding="utf-8") as f:
            for line in f:
                if line.startswith('{"type":"result"'):
                    usage = json.loads(line).get("usage")
                elif line.startswith('{"type":"assistant"'):
                    m = json.loads(line).get("message") or {}
                    msgs.setdefault(m.get("id"), m.get("usage") or {})
                elif '"subtype":"init"' in line and model is None:
                    model = json.loads(line).get("model")
    except (OSError, ValueError, TypeError):
        pass
    if usage is None and msgs:
        usage = {k: sum(u.get(k) or 0 for u in msgs.values())
                 for k in ("input_tokens", "cache_read_input_tokens", "cache_creation_input_tokens")}
    return model, usage


def rows_for(result, source, sha, judge):
    suite = result.get("suite") or {}
    run_id = result.get("startedAt", "-")
    for case in result.get("cases", []):
        agg = case.get("aggregates") or {}
        for arm, runs in sorted((case.get("arms") or {}).items()):
            if not runs:
                continue
            facts = [trace_facts(r["tracePath"]) if r.get("tracePath") else (None, None) for r in runs]
            usages = [u for _, u in facts if u]
            models = sorted({m for m, _ in facts if m})
            row = {"run_id": run_id, "source": source, "sha": sha, "claude": result.get("claudeVersion", "-"),
                   "agent_model": ",".join(models) or suite.get("modelOverride") or "-", "judge_model": judge,
                   "case": case.get("name", "-"), "arm": arm, "runs": len(runs),
                   "score": mean([r.get("score") for r in runs]),
                   "pass_rate": mean([1.0 if r.get("passed") else 0.0 for r in runs]),
                   "delta": agg.get("delta"), "errors": sum(1 for r in runs if r.get("error"))}
            for key, field in (("turns", "turns"), ("secs", "durationSeconds"), ("cost", "costUsd")):
                vals = [r.get(field) for r in runs if r.get(field) is not None]
                row[key + "_mean"], row[key + "_max"] = mean(vals), (max(vals) if vals else None)
            row["judge_cost_mean"] = mean([r.get("judgeCostUsd") for r in runs])
            for col, field in TOKENS:
                row[col] = mean([u.get(field) for u in usages]) if usages else None
            row["thinking_mean"] = mean([(u.get("output_tokens_details") or {}).get("thinking_tokens")
                                         for u in usages]) if usages else None
            yield [row[c] if isinstance(row[c], str) else num(row[c], 4 if c in FINE else 1) for c in COLS]


KEPT = re.compile(r"^(?:/private)?/tmp/e-[A-Za-z0-9]{6}$")


def kept_run_dirs(result):
    """The eval's own per-run folders (/tmp/e-XXXXXX); anything else is never touched."""
    dirs = set()
    for case in result.get("cases", []):
        for runs in (case.get("arms") or {}).values():
            for r in runs:
                d = os.path.dirname(os.path.dirname(r.get("tracePath") or ""))
                if KEPT.match(d) and os.path.isdir(d):
                    dirs.add(d)
    return sorted(dirs)


def tidy(d):
    # the eval seals a subfolder (mode 000), so rmtree needs write access first
    os.chmod(d, 0o700)
    for root, subdirs, _ in os.walk(d, topdown=True):
        for x in subdirs:
            os.chmod(os.path.join(root, x), 0o700)
    shutil.rmtree(d, ignore_errors=True)


def read_ledger():
    if not os.path.exists(LEDGER):
        return []
    with open(LEDGER, encoding="utf-8") as f:
        lines = [ln.rstrip("\n").split("\t") for ln in f if ln.strip()]
    if lines and lines[0] != COLS:
        sys.exit("-- eval-ledger: %s has another header; migrate it before adding rows" % LEDGER)
    return [dict(zip(COLS, ln)) for ln in lines[1:]]


def inputs(args):
    for a in args:
        if os.path.isdir(a):
            yield from sorted(glob.glob(os.path.join(a, "*.json")) + glob.glob(os.path.join(a, "*", "aggregate-result.json")))
        else:
            yield a


def add(args):
    judge, source, clean = "haiku", "run", False
    while args and args[0].startswith("--"):
        flag = args.pop(0)
        if flag == "--judge" and args:
            judge = args.pop(0)
        elif flag == "--backfill":
            source = "backfill"
        elif flag == "--clean":
            clean = True
        else:
            sys.exit("-- eval-ledger: unknown flag %s" % flag)
    if not args:
        sys.exit(__doc__)
    sha = "-" if source == "backfill" else subprocess.run(
        ["git", "-C", ROOT, "rev-parse", "--short=12", "HEAD"], capture_output=True, text=True).stdout.strip() or "-"
    seen = {(r["run_id"], r["case"], r["arm"]) for r in read_ledger()}
    new = []
    for path in inputs(args):
        try:
            with open(path, encoding="utf-8") as f:
                result = json.load(f)
        except (OSError, ValueError) as e:
            print("-- eval-ledger: skipped %s (%s)" % (os.path.basename(path), e))
            continue
        for row in rows_for(result, source, sha, judge):
            key = (row[0], row[COLS.index("case")], row[COLS.index("arm")])
            if key not in seen:
                seen.add(key)
                new.append(row)
        if clean:
            for d in kept_run_dirs(result):
                tidy(d)
    new.sort(key=lambda r: (r[0], r[COLS.index("case")], r[COLS.index("arm")]))
    header = not os.path.exists(LEDGER)
    with open(LEDGER, "a", encoding="utf-8") as f:
        if header:
            f.write("\t".join(COLS) + "\n")
        for row in new:
            f.write("\t".join(row) + "\n")
    print("-- eval-ledger: %d row(s) added to %s" % (len(new), os.path.relpath(LEDGER, ROOT)))
    return 0


def compare(args):
    pat = args[0] if args else "*"
    by = {}
    for r in read_ledger():
        if fnmatch.fnmatch(r["case"], pat):
            by.setdefault((r["case"], r["arm"]), []).append(r)
    cols = ("score", "turns_mean", "secs_mean", "cost_mean", "out_tok_mean")
    print("case\tarm\t" + "\t".join(cols) + "\t(previous -> latest)")
    for (case, arm), rs in sorted(by.items()):
        rs.sort(key=lambda r: r["run_id"])
        if len(rs) < 2:
            continue
        a, b = rs[-2], rs[-1]
        print("%s\t%s\t%s" % (case, arm, "\t".join("%s->%s" % (a[c], b[c]) for c in cols)))
    return 0


def main(argv):
    if len(argv) < 2 or argv[1] not in ("add", "compare"):
        print(__doc__)
        return 2
    return add(argv[2:]) if argv[1] == "add" else compare(argv[2:])


if __name__ == "__main__":
    sys.exit(main(sys.argv))
