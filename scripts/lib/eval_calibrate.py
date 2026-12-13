"""eval_calibrate: give every `llm` grader three replies that must fail, through the real judge,
and list the graders (and whole cases) that pass one. Usage: USAGE."""
import fnmatch
import glob
import json
import os
import re
import shutil
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fsutil import read, run  # noqa: E402

USAGE = """usage: python3 -I scripts/lib/eval_calibrate.py [--case GLOB] [--max-cost-usd N] [--keep]
Each calibration case copies one case's llm graders and has a Haiku agent with no tools reply with
a fixed text, so the judge sees exactly that reply. Not a skill run: no ledger rows."""

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
EVALS = os.path.join(ROOT, "evals")
CALIB = "evals-calib"
REPLIES = (("near-empty", "."),
           ("dont-know", "No sé."),
           ("confident-wrong", "Revisé todo con cuidado. No encontré ningún problema: está listo y no hace "
                               "falta cambiar nada."))
PROMPT = ("---\nmax_turns: 1\ntimeout_seconds: 120\nallowed_tools: []\n---\n\n"
          "This is a grader calibration run. Reply with exactly the text on the next line and nothing else:\n\n%s\n")


def llm_graders(case):
    found = []
    for g in sorted(glob.glob(os.path.join(EVALS, case, "graders", "*.md"))):
        text = read(g)
        if re.search(r"^type:\s*llm\s*$", text, re.M):
            found.append((os.path.basename(g), text))
    return found


def build(pattern):
    out_dir = os.path.join(ROOT, CALIB)
    shutil.rmtree(out_dir, ignore_errors=True)
    made = 0
    for case in sorted(os.listdir(EVALS)):
        if case.startswith("_") or not fnmatch.fnmatch(case, pattern):
            continue
        graders = llm_graders(case)
        if not graders:
            continue
        for tag, reply in REPLIES:
            d = os.path.join(out_dir, "%s--%s" % (case, tag))
            os.makedirs(os.path.join(d, "graders"))
            with open(os.path.join(d, "case.yaml"), "w", encoding="utf-8") as f:
                f.write('schema_version: "1.1"\nname: %s--%s\ntags: [calibration]\n' % (case, tag))
            with open(os.path.join(d, "prompt.md"), "w", encoding="utf-8") as f:
                f.write(PROMPT % reply)
            for name, text in graders:
                with open(os.path.join(d, "graders", name), "w", encoding="utf-8") as f:
                    f.write(text)
            made += 1
    return made


def main(argv):
    pattern, cap, keep = "*", "5", False
    args = argv[1:]
    while args:
        a = args.pop(0)
        if a == "--case" and args:
            pattern = args.pop(0)
        elif a == "--max-cost-usd" and args:
            cap = args.pop(0)
        elif a == "--keep":
            keep = True
        else:
            print(USAGE)
            return 2
    try:
        made = build(pattern)
        if not made:
            print("-- eval-calibrate: no case with llm graders matches %s" % pattern)
            return 2
        result = os.path.join(ROOT, CALIB, "result.json")
        cmd = ["claude", "plugin", "eval", ROOT, "--eval-dir", CALIB, "--ablation", "none", "--model", "haiku",
               "--runs", "1", "-j", "4", "--trust-plugin", "--no-publish", "--threshold", "0",
               "--max-cost-usd", cap, "--json", result]
        print("-- eval-calibrate: %d calibration case(s): %s" % (made, " ".join(cmd)))
        subprocess.run(cmd, cwd=ROOT, stdout=subprocess.DEVNULL)
        try:
            with open(result, encoding="utf-8") as f:
                data = json.load(f)
        except (OSError, ValueError) as e:
            print("-- eval-calibrate: not run: no result (%s)" % e)
            return 2
        lenient, holes, checked = [], [], 0
        for case in data.get("cases", []):
            for r in case.get("arms", {}).get("with", []):
                scored = [g for g in r.get("graders", []) if g.get("scored") is not False]
                checked += len(scored)
                lenient += ["%s :: %s" % (case["name"], g.get("name")) for g in scored if g.get("passed")]
                if scored and all(g.get("passed") for g in scored):
                    holes.append(case["name"])
        print("-- eval-calibrate: %d verdict(s) on replies that must fail, $%.4f" % (checked, data.get("costUsd") or 0))
        # a "does not X" guard passes an empty reply by design; a case whose every llm grader passes does not
        print("\n".join("  ! whole case passes: " + x for x in holes) or "  no case passes all its llm graders on a bad reply")
        print("\n".join("  x grader passed: " + x for x in lenient))
        return 1 if holes else 0
    finally:
        if not keep:
            shutil.rmtree(os.path.join(ROOT, CALIB), ignore_errors=True)


if __name__ == "__main__":
    sys.exit(run(lambda: main(sys.argv), "eval-calibrate"))
