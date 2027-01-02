"""shell-words: the commands in one shell call, read once for every signal of `flowkit prompt tools` (stdlib only).

A regex per signal read a different shell each time: quotes, comments, escapes and heredocs are settled here.
"""
import re

HEREDOC = re.compile(r"<<-?[ \t]*(?:'([^'\n]+)'|\"([^\"\n]+)\"|\\?(\w[\w.-]*))")
SHELL_C = re.compile(r"^(?:\S+\s+)*?(?:\S*/)?(?:ba|z)?sh\s+(?:-[oO]\s+\w+\s+|-\w+\s+)*-\w*c\s+(?=\S)")
NEST_MAX = 8


class _Reader:
    def __init__(self, text):
        self.s, self.i, self.out, self.waiting = text, 0, [], []

    def code(self, end, depth=0):
        """Commands up to `end`, each as [text, heredoc body]; one in $(...) is its own, and "$()" in its parent."""
        s, cur, paren = self.s, [], 0
        cmd = ["", ""]

        def emit():
            nonlocal cmd
            cmd[0] = "".join(cur).strip()
            if cmd[0]:
                self.out.append(cmd)
            cmd = ["", ""]
            del cur[:]
        while self.i < len(s):
            c, two = s[self.i], s[self.i:self.i + 2]
            start = not cur or cur[-1][-1:] in " \t"
            if c == end and not paren:
                break
            if c == "\\":
                if two != "\\\n":
                    cur.append(two)
                self.i += 2
            elif c == "'" or two == "$'":
                cur.append(self.single(two == "$'"))
            elif c == '"':
                cur.append(self.double(depth))
            elif two in ("$(", "<(", ">(") or c == "`":
                cur.append(self.nested(depth))
            elif two == "${":
                j = s.find("}", self.i)
                j = len(s) if j < 0 else j + 1
                cur.append(s[self.i:j])
                self.i = j
            elif c == "#" and start:
                j = s.find("\n", self.i)
                self.i = len(s) if j < 0 else j
            elif two == "<<":
                m = None if s.startswith("<<<", self.i) else HEREDOC.match(s, self.i)
                if m:
                    self.waiting.append((cmd, m.group(1) or m.group(2) or m.group(3)))
                text = "<<EOF" if m else "<<<" if s.startswith("<<<", self.i) else "<<"
                cur.append(text)
                self.i = m.end() if m else self.i + len(text)
            elif c == "\n":
                emit()
                self.i += 1
                self.bodies()
            elif two in ("&&", "||", "|&", ";;"):
                emit()
                self.i += 2
            elif two == "&>" or c == "&" and cur and cur[-1][-1:] in "<>":
                cur.append(c)
                self.i += 1
            elif c in ";|&()" or c in "{}" and start and s[self.i + 1:self.i + 2] in ("", " ", "\n", ";"):
                paren += (c == "(") - (c == ")" and paren > 0)
                emit()
                self.i += 1
            else:
                cur.append(c)
                self.i += 1
        emit()

    def single(self, escapes):
        """'...' or $'...', with its quotes."""
        s, start = self.s, self.i
        self.i += 2 if escapes else 1
        while self.i < len(s) and s[self.i] != "'":
            self.i += 2 if escapes and s[self.i] == "\\" else 1
        self.i += 1
        return s[start:self.i]

    def double(self, depth):
        s, out = self.s, ['"']
        self.i += 1
        while self.i < len(s) and s[self.i] != '"':
            two = s[self.i:self.i + 2]
            if two[0] == "\\":
                out.append(two)
                self.i += 2
            elif two == "$(" or two[0] == "`":
                out.append(self.nested(depth))
            else:
                out.append(two[0])
                self.i += 1
        self.i += 1
        return "".join(out) + '"'

    def nested(self, depth):
        s = self.s
        if s.startswith("$((", self.i) or depth >= NEST_MAX:  # arithmetic
            j = s.find("))", self.i)
            self.i = len(s) if j < 0 else j + 2
            return "$()"
        tick = s[self.i] == "`"
        self.i += 1 if tick else 2
        self.code("`" if tick else ")", depth + 1)
        self.i += 1
        return "$()"

    def bodies(self):
        """The heredocs that the last line opened, in order. One with no end is a shift, or a cut text."""
        for cmd, end in self.waiting:
            m = re.compile(r"^[ \t]*%s[ \t]*$" % re.escape(end), re.M).search(self.s, self.i)
            if m:
                cmd[1] = self.s[self.i:m.start()].rstrip("\n")
                self.i = min(m.end() + 1, len(self.s))
        self.waiting = []


def commands(text, depth=0):
    """(command, its heredoc body) for every command of a shell call, also inside $(...) and `bash -c`."""
    r = _Reader(text)
    while r.i < len(text):  # a loose ")" ends nothing
        r.code("")
    out = []
    for cmd, body in r.out:
        out.append((cmd, body))
        m = SHELL_C.match(cmd)
        if m and depth < NEST_MAX:
            out += commands(word(cmd[m.end():]), depth + 1)
    return out


def word(text):
    """The value of the first word of a text, as the shell gives it to the program."""
    out, q, i = [], "", 0
    while i < len(text):
        c = text[i]
        if c == "\\" and q != "'" and i + 1 < len(text):
            out.append(text[i + 1] if not q or text[i + 1] in "\"\\$`" else text[i:i + 2])
            i += 1
        elif q and c == q:
            q = ""
        elif not q and c in "'\"":
            q = c
        elif not q and c.isspace():
            break
        else:
            out.append(c)
        i += 1
    return "".join(out)
