"""public_terms: fail when a tracked public file names a vetted term (a person, client or private project)."""
import hashlib
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fsutil import read, run  # noqa: E402

# Terms are stored as hashes so the list itself does not publish the names it protects.
WORD = re.compile(r"[^\W_]+")
PATH = re.compile(r"/(?:Users|home)/(?!<|\$|me/|you/|USER|runner/)[A-Za-z][\w.-]*/")


def h(gram):
    return hashlib.sha256(gram.encode()).hexdigest()[:16]


def grams(text):
    words = WORD.findall(text.lower())
    return set(words) | {" ".join(p) for p in zip(words, words[1:])}


def main(argv):
    if argv[1:2] == ["--hash"]:
        for t in argv[2:]:
            words = WORD.findall(t.lower())
            if not 1 <= len(words) <= 2:
                print("-- public-terms: '%s' has %d words; the scan matches one or two" % (t, len(words)))
                return 2
            print(h(" ".join(words)))
        return 0
    listed = read(argv[1])
    if not listed:
        print("-- public-terms: not run: cannot read %s" % argv[1])
        return 2
    banned = {ln.split()[0] for ln in listed.splitlines() if ln.strip() and not ln.startswith("#")}
    bad = []
    for f in argv[2:]:
        for n, line in enumerate(read(f).splitlines(), 1):
            if any(h(g) in banned for g in grams(line)):
                bad.append("%s:%d: a vetted term" % (f, n))
            elif PATH.search(line):
                bad.append("%s:%d: a personal home path" % (f, n))
    print("\n".join(bad))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(run(lambda: main(sys.argv), "public-terms"))
