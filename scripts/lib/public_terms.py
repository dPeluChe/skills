"""public_terms: fail when a tracked public file names a vetted term (a person, client or private project)."""
import hashlib
import re
import sys

# Terms are stored as hashes so the list itself does not publish the names it protects.
WORD = re.compile(r"[a-záéíóúñü0-9]+")
PATH = re.compile(r"/(?:Users|home)/(?!<|\$|me/|you/|USER|runner/)[A-Za-z][\w.-]*/")


def digest(term):
    return hashlib.sha256(" ".join(WORD.findall(term.lower())).encode()).hexdigest()[:16]


def main(argv):
    if argv[1:2] == ["--hash"]:
        for t in argv[2:]:
            print(digest(t))
        return 0
    banned = {ln.split()[0] for ln in open(argv[1]) if ln.strip() and not ln.startswith("#")}
    bad = []
    for f in argv[2:]:
        try:
            text = open(f, encoding="utf-8", errors="replace").read()
        except OSError:
            continue
        for n, line in enumerate(text.splitlines(), 1):
            words = WORD.findall(line.lower())
            grams = words + [" ".join(p) for p in zip(words, words[1:])]
            hits = {g for g in grams if hashlib.sha256(g.encode()).hexdigest()[:16] in banned}
            if hits or PATH.search(line):
                bad.append("%s:%d: %s" % (f, n, "a vetted term" if hits else "a personal home path"))
    print("\n".join(bad))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
