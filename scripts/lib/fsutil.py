"""fsutil: file reading, tree walking and the crash wrapper shared by the scanners (stdlib only)."""
import os

READ_MAX = 2_000_000


def read(p, limit=READ_MAX, truncate=False):
    """Text of p; past `limit` its head when truncate, else "" (the caller treats it as unread)."""
    try:
        if not truncate and os.path.getsize(p) > limit:
            return ""
        with open(p, encoding="utf-8", errors="replace") as fh:
            return fh.read(limit) if truncate else fh.read()
    except OSError:
        return ""


def walk(root, skip):
    """(dir, files) under root; skip(name) prunes a subdirectory."""
    for d, dirs, fs in os.walk(root):
        dirs[:] = [x for x in dirs if not skip(x)]
        yield d, fs


def run(main, name):
    try:
        return main()
    except Exception as e:  # exit 1 means findings; a crash must not read as one
        print("-- %s: not run: %s: %s" % (name, type(e).__name__, e))
        return 2
