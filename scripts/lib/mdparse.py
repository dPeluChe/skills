"""mdparse: markdown pieces shared by md_lint.py and text_scan.py (fences, frontmatter)."""
import re

FENCE = re.compile(r"^\s*(`{3,}|~{3,})(.*)$")


class Fences:
    """Tracks ``` and ~~~ fences of any length; a fence closes only on its own char and length."""

    def __init__(self):
        self.open, self.info = None, ""

    def step(self, line):
        """True when the line is a fence marker that opened or closed a fence."""
        m = FENCE.match(line)
        if not m:
            return False
        mark = m.group(1)
        if self.open is None:
            self.open, self.info = mark, m.group(2).strip()
        elif mark[0] == self.open[0] and len(mark) >= len(self.open) and not m.group(2).strip():
            self.open = None
        else:
            return False
        return True


def body_of(text):
    if text.startswith("---\n"):
        end = text.find("\n---\n", 4)
        if end != -1:
            return text[end + 5:]
    return text
