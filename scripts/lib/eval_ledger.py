"""eval_ledger: append `claude plugin eval` results to evals/ledger.tsv, one row per case and arm,
so every later run has a baseline; `compare` prints previous against latest. Usage: USAGE."""
import fnmatch
import glob
import json
import os
import re
import shutil
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fsutil import run  # noqa: E402

USAGE = """usage:
  python3 -I scripts/lib/eval_ledger.py add [--judge MODEL] [--backfill] [--clean] <result.json|dir>...
  python3 -I scripts/lib/eval_ledger.py compare [case-glob]
Tokens come from traces, which outlive the run only with `claude plugin eval --keep-temp`;
--clean removes those kept run folders after the ledger is written."""

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LEDGER = os.environ.get("EVAL_LEDGER") or os.path.join(ROOT, "evals", "ledger.tsv")
COLS = ("run_id source sha claude agent_model judge_model case arm runs score pass_rate delta errors "
        "turns_mean turns_max secs_mean secs_max cost_mean cost_max judge_cost_mean "
        "in_tok_mean out_tok_mean cache_read_mean cache_write_mean thinking_mean").split()
TOKENS = (("in_tok_mean", "input_tokens"), ("out_tok_mean", "output_tokens"),
          ("cache_read_mean", "cache_read_input_tokens"), ("cache_write_mean", "cache_creation_input_tokens"))
FINE = {"score", "pass_rate", "delta", "cost_mean", "cost_max", "judge_cost_mean"}
WANTED = ('"type":"result"', '"type":"assistant"', '"subtype":"init"')
KEPT = re.compile(r"^(?:/private)?/tmp/e-[A-Za-z0-9]{6}$")


def keyf(row):
    return row["run_id"], row["case"], row["arm"]


def fmt(col, v):
    if isinstance(v, str):
        return v
    if v is None:
        return "-"
    if float(v).is_integer():
        return str(int(v))
    return ("%.*f" % (4 if col in FINE else 1, v)).rstrip("0").rstrip(".")


def mean(xs):
    xs = [x for x in xs if x is not None]
    return sum(xs) / len(xs) if xs else None


def trace_facts(path):
    """Model and usage from a run's trace. A run cut at the turn cap has no result line: input and
    cache tokens then come from its messages; output and thinking stay unknown (partial counts)."""
    model, usage, msgs = None, None, {}
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            for line in f:
                # Key order is not stable across CLI versions (2.1.346 ends the result line with
                # "type"), so match on substrings and read the type field; tool output is never parsed.
                if not any(k in line for k in WANTED):
                    continue
                try:
                    o = json.loads(line)
                except ValueError:
                    continue
                kind = o.get("type") if isinstance(o, dict) else None
                if kind == "result":
                    usage = o.get("usage")
                elif kind == "assistant":
                    m = o.get("message") or {}
                    if m.get("id") and m.get("usage"):
                        msgs[m["id"]] = m["usage"]
                elif kind == "system" and o.get("subtype") == "init" and model is None:
                    model = o.get("model")
    except OSError:
        pass
    if usage is None and msgs:
        usage = {k: sum(u.get(k) or 0 for u in msgs.values())
                 for k in ("input_tokens", "cache_read_input_tokens", "cache_creation_input_tokens")}
    return model, usage


def rows_for(result, source, sha, judge):
    suite = result.get("suite") or {}
    for case in result.get("cases", []):
        agg = case.get("aggregates") or {}
        for arm, runs in sorted((case.get("arms") or {}).items()):
            if not runs:
                continue
            facts = [trace_facts(r["tracePath"]) if r.get("tracePath") else (None, None) for r in runs]
            usages = [u for _, u in facts if u]
            models = sorted({m for m, _ in facts if m})
            row = {"run_id": result.get("startedAt", "-"), "source": source, "sha": sha,
                   "claude": result.get("claudeVersion", "-"),
                   "agent_model": ",".join(models) or suite.get("modelOverride") or "-", "judge_model": judge,
                   "case": case.get("name", "-"), "arm": arm, "runs": len(runs),
                   "score": mean([r.get("score") for r in runs]),
                   "pass_rate": mean([1.0 if r.get("passed") else 0.0 for r in runs]),
                   "delta": agg.get("delta"), "errors": sum(1 for r in runs if r.get("error")),
                   "judge_cost_mean": mean([r.get("judgeCostUsd") for r in runs]),
                   "thinking_mean": mean([(u.get("output_tokens_details") or {}).get("thinking_tokens")
                                          for u in usages])}
            for key, field in (("turns", "turns"), ("secs", "durationSeconds"), ("cost", "costUsd")):
                vals = [r.get(field) for r in runs if r.get(field) is not None]
                row[key + "_mean"], row[key + "_max"] = mean(vals), (max(vals) if vals else None)
            for col, field in TOKENS:
                row[col] = mean([u.get(field) for u in usages])
            yield row


def kept_run_dirs(result):
    """The eval's own per-run folders (/private/tmp/e-XXXXXX), never a link or anything else."""
    dirs = set()
    for case in result.get("cases", []):
        for runs in (case.get("arms") or {}).values():
            for r in runs:
                d = os.path.dirname(os.path.dirname(r.get("tracePath") or ""))
                if d and not os.path.islink(d) and KEPT.match(os.path.realpath(d)) and os.path.isdir(d):
                    dirs.add(os.path.realpath(d))
    return sorted(dirs)


def tidy(d):
    # the eval seals a subfolder (mode 000), so rmtree needs write access first
    for root, subdirs, _ in os.walk(d):
        for x in [root] + [os.path.join(root, s) for s in subdirs]:
            if not os.path.islink(x):
                try:
                    os.chmod(x, 0o700)
                except OSError:
                    pass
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
            yield from sorted(glob.glob(os.path.join(a, "*.json"))
                              + glob.glob(os.path.join(a, "*", "aggregate-result.json")))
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
            sys.exit("-- eval-ledger: unknown flag %s\n%s" % (flag, USAGE))
    if not args:
        sys.exit(USAGE)
    sha = "-" if source == "backfill" else subprocess.run(
        ["git", "-C", ROOT, "rev-parse", "--short=12", "HEAD"], capture_output=True, text=True).stdout.strip() or "-"
    seen = {keyf(r) for r in read_ledger()}
    new, to_clean = [], set()
    for path in inputs(args):
        try:
            with open(path, encoding="utf-8") as f:
                result = json.load(f)
        except (OSError, ValueError) as e:
            print("-- eval-ledger: skipped %s (%s)" % (os.path.basename(path), e))
            continue
        for row in rows_for(result, source, sha, judge):
            if keyf(row) not in seen:
                seen.add(keyf(row))
                new.append(row)
        if clean:
            to_clean.update(kept_run_dirs(result))
    new.sort(key=keyf)
    header = not os.path.exists(LEDGER) or os.path.getsize(LEDGER) == 0
    with open(LEDGER, "a", encoding="utf-8") as f:
        if header:
            f.write("\t".join(COLS) + "\n")
        for row in new:
            f.write("\t".join(fmt(c, row[c]) for c in COLS) + "\n")
    for d in sorted(to_clean):
        tidy(d)
    print("-- eval-ledger: %d row(s) added to %s%s" % (len(new), os.path.relpath(LEDGER, ROOT),
                                                      ", %d run folder(s) removed" % len(to_clean) if to_clean else ""))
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
        if len(rs) < 2:
            continue
        a, b = sorted(rs, key=lambda r: r["run_id"])[-2:]
        print("%s\t%s\t%s" % (case, arm, "\t".join("%s->%s" % (a[c], b[c]) for c in cols)))
    return 0


def main(argv):
    if len(argv) < 2 or argv[1] not in ("add", "compare"):
        print(USAGE)
        return 2
    return add(argv[2:]) if argv[1] == "add" else compare(argv[2:])


if __name__ == "__main__":
    sys.exit(run(lambda: main(sys.argv), "eval-ledger"))
