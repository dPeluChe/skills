"""deps-scan, build files: what a Dockerfile or a workflow downloads (D7) and runs without its lockfile (D1).

Reads text only. A line is cut into commands and pipes; what each curl or wget keeps decides whether
it is a download: a call to an API or a health check keeps nothing.
"""
import os
import re

SHELLS = r"(?:ba|z|da|a|k)?sh"
WRAPPED = r"(?:sudo\s+(?:-[ugh]\s+\S+\s+|-\S+\s+|\w+=\S*\s+)*)?(?:(?:/usr)?(?:/bin/)?env\s+(?:-\S+\s+)*)?(?:\w+=\S*\s+)*(?:/\S*/)?"
OTHERS = r"(?:php|perl|ruby|python[\d.]*|node)"
# an interpreter runs what arrives unless it was given its own code or a script of its own
RUNS = re.compile(r"\s*%s(?:%s\b|%s\b(?!(?:\s+-d\s+\S+|\s+-(?!d\s)\w+)*\s+(?:-\w*[cmepnr]|[^\s\-;&|)\"'<>`])))" % (WRAPPED, SHELLS, OTHERS))
RUNS_INSIDE = re.compile(r"(?:(?<![\w.-])(?:%s|%s|source|eval)(?:\s+-\S+)*|(?:^|\s)\.)\s+(?:<\s*)?(?:<\(|[\"']?(?:\$\(|`))\s*(?:/\S*/)?$" % (SHELLS, OTHERS))
TAKES = re.compile(r"\s*%s(?:(?:bsdtar|tar|zstd|unzip|gunzip|bunzip2|xz|gpg|tee|dpkg|rpm)\b|apt-key\s+add\b|cat\s*>|\(\s*cd\b)" % WRAPPED)
TOOL = re.compile(r"(?<![\w.-])(curl|wget)(?:\.exe)?[\"']?(?=\s)")
# a name with no dot is this machine or a service of the same compose
URL = re.compile(r"(https?)://(?!127\.|0\.0\.0\.0)([^\s\"'/:]*\.[^\s\"'`)]*)")
CHECKED = re.compile(r"sha(?:256|512)|shasum|\bgpgv\b|\bgpg\b.*--verify|cosign\s+verify|minisign\s+-\w*V|attestation\s+verify|checksum", re.I)
# a digest that is only printed, written to a file or cut into pieces: nobody compares it
PRINTED = re.compile(r"(?:^|&&|\|\||;|\bRUN\b|\brun:)\s*(?:sudo\s+)?g?(?:sha\d+sum|shasum)(?:\s+(?!-\w*c|--check)[^\s|;&<>`)]+)*(?:\s*\|\s*(?:sudo\s+)?(?:tee|awk|cut|sed|head|tr|cat)\b(?:\"[^\"]*\"|'[^']*'|[^|;&<>])*)*(?:\s*>>?\s*[^\s|;&]+)?\s*(?=$|&&|\|\||;)")
# a check whose failure is thrown away, or only told, stops nothing
IGNORED = re.compile(r"[^;&]*\|\|\s*(?:(?:true|:)(?=\s*(?:$|[;&)\"'`]))|(?:echo|printf)\b(?!(?:(?!\|\|).)*\b(?:exit|return|false)\b)[^;&]*)")
# a RUN goes on after a command that fails and a `;` or a new line, unless the shell was told to stop
STOPS = re.compile(r"\bset\s+(?:-\w+\s+)*-\w*e|\berrexit\b|^\s*SHELL\b.*[\"']-\w*e|\b%s\s+(?:-\w+\s+)*-\w*e" % SHELLS)
GOES_ON = re.compile(r"(?:^\s*RUN\b|(?<=;))(?!\s*(?:if|while|until|for|case|then|do|else)\b)(?:(?!\bexit\b|[;(){}]).)*;(?=\s*(?!fi\b|done\b|esac\b|[)}])\S)", re.I)
COMPARES = re.compile(r"(?:sum\b.*\s(?:-\w*c\b|--check)|--verify|\bverify\b|\bgpgv\b|minisign)", re.I)
FUNCTION = re.compile(r"\b[\w-]+\s*\(\)\s*\{")
JOB = re.compile(r"\s*[\w\"'-]+:\s*$")
STEP = re.compile(r"^\s*- (?:name|run|uses|id|if|env|shell|with|working-directory):")
HEREDOC = re.compile(r"(?<!<)<<(?!<)-?\s*[\"']?([A-Za-z_]\w*)")
BLOCK = re.compile(r"^(\s*(?:-\s+)*)[\w.-]+:\s*([|>])[-+\d]*\s*$")
LOOSE_INSTALL = re.compile(r"(?:\bnpm ci\b|--frozen-lockfile|--immutable)[^|;&]*\|\|\s*[({]?\s*(?:rm\b[^|;&]*(?:&&|;)\s*)?"
                           r"(?:npm|pnpm|yarn|bun)(?=\s+(?:i|install|add|up|update)\b|\s+-(?![^|;&]*\sci\b)|\s*(?:$|[;&|)\"']))(?![^|;&]*(?:--frozen-lockfile|--immutable))")
# short options that take a value, so that the rest of the group or the next word is not another option
VALUES = {"curl": set("AbcCdDeEFhHKmoPQrtTuUwxXyYz"), "wget": set("aABDeGiIlnoOPQRtTUwX")}
SENDS = re.compile(r"^--(?:data\S*|json|form\S*|post-\S+|body-\S+|head|spider|upload-file)(?:=|$)")


def mask(line):
    """Same length, with the | ; & that separate nothing (a URL, a quoted text, 2>&1) out of the way."""
    hide = lambda m: re.sub(r"[|;&]", "_", m.group(0))
    line = re.sub(r"\\[|;&]", "__", line)
    line = re.sub(r"([\"'])https?://[^\"'\s]*\1", hide, line)
    line = re.sub(r"\"[^\"]*\"|'[^']*'", lambda m: m.group(0) if re.search(r"curl|wget", m.group(0)) else hide(m), line)
    line = re.sub(r"\d?>&\d", lambda m: " " * len(m.group(0)), line)
    return line.replace("&>", " >")


def kept_as(tool, words):
    """Name of the file that a curl or a wget leaves: '' for its own name in the URL, None when it keeps nothing."""
    name, words = ("" if tool == "wget" else None), iter(words)
    for w in words:
        out = re.match(r"(\d?)>>?(?!\()(.*)", w)
        if out:
            if out.group(1) in ("", "1"):
                name = out.group(2) or next(words, "")
        elif SENDS.match(w):
            return None
        elif w.startswith("--"):
            key, _, value = w.partition("=")
            if key in ("--output", "--output-document"):
                name = value or next(words, "")
            elif key in ("--remote-name", "--remote-name-all"):
                name = ""
            elif key == "--request" and (value or next(words, "")).upper() != "GET":
                return None
        elif w.startswith("-"):
            for i, c in enumerate(w[1:], 2):
                if tool == "curl" and c in "dFIT":
                    return None
                if tool == "curl" and c == "O":
                    name = ""
                if c not in VALUES[tool]:
                    continue
                value = w[i:] or next(words, "")
                if c == ("o" if tool == "curl" else "O"):
                    name = value
                if tool == "curl" and c == "X" and value.upper() != "GET":
                    return None
                break
    return None if name in ("-", "/dev/null", "/dev/stdout") else name


def downloads(line, docker):
    """(runs, scheme, names the file can have, where it starts, text) of what a line brings and keeps."""
    if docker and re.match(r"\s*HEALTHCHECK\b", line, re.I):
        return
    add = re.match(r"\s*(?:ONBUILD\s+)?ADD\s+(.*)", line, re.I) if docker else None
    if add and "--checksum" not in line:
        words = re.sub(r"[\[\]\",]", " ", add.group(1)).split()
        for w in words[:-1]:
            m = URL.match(w)
            if m:
                yield False, m.group(1), [n for n in (base(m.group(2)), os.path.basename(words[-1])) if n.strip(".")], 0, line
    masked, start = mask(line), 0
    for end in [m.start() for m in re.finditer(r"\|\||[;&]", masked)] + [len(masked)]:
        stages, at = masked[start:end].split("|"), start
        for i, stage in enumerate(stages):
            for m in TOOL.finditer(stage):
                url = URL.search(line, at + m.end(), at + len(stage))
                if not url:
                    continue
                rest = stages[i + 1:]
                runs = bool(RUNS_INSIDE.search(stage[:m.start()]) or any(RUNS.match(s) for s in rest))
                words = [w.strip("\"'") for w in re.sub(r"[)`]+\s*[\"']?\s*$", "", stage[m.end():]).split()]
                name = kept_as(m.group(1), words)
                if runs or name is not None or (rest and TAKES.match(rest[0])):
                    yield runs, url.group(1), [base(name or url.group(2)) or url.group(2)], start, line[at:end]
            at += len(stage) + 1
        start = end + 1


def base(path):
    return os.path.basename(path.split("?")[0].rstrip("/"))


def whole(lines, docker):
    """The lines with what goes on in the next one: after a `|` or a `&&`, and in a folded (`>`) block of YAML."""
    out, folded, more = [], None, False
    for line in lines:
        if folded is not None and (not line.strip() or len(line) - len(line.lstrip()) > folded):
            out[-1] += " " + line.strip()
            continue
        block = None if docker else BLOCK.match(line)
        folded = len(block.group(1)) if block and block.group(2) == ">" else None
        if more:
            out[-1] += " " + line.strip()
        else:
            out.append(line)
        more = not block and bool(re.search(r"(?:\||&&)\s*$", line))
    return out


def steps(text, docker):
    """(place, step, line): an instruction or its heredoc in a stage of a Dockerfile, a step in a job of a workflow."""
    text = re.sub(r"(?m)^[ \t]*#(?!!).*(?:\n|\Z)", "", text)
    text = re.sub(r"\\[ \t]*\n", " ", re.sub(r"(?m)[ \t]#(?!!).*$", "", text))
    lines = whole(text.splitlines(), docker)
    place, step, until, jobs = 0, 0, None, None
    for i, line in enumerate(lines):
        if until:
            until = None if line.strip() == until else until
        elif docker:
            step += 1
            place += bool(re.match(r"\s*FROM\s", line, re.I))
            opened = HEREDOC.search(line)
            until = opened.group(1) if opened and opened.group(1) in map(str.strip, lines[i + 1:]) else None
        else:
            step += bool(STEP.match(line))
            indent = len(line) - len(line.lstrip())
            if line.strip() and indent == 0:
                jobs = -1 if re.match(r"jobs:\s*$", line) else None
            elif line.strip() and jobs is not None and JOB.match(line):
                jobs = indent if jobs < 0 else jobs
                place += indent == jobs
        yield place, step, line


def checks_in(lines, docker):
    """(place, step, where, line) of the lines that compare something; where is the last place in the text that does."""
    blank = lambda m: " " * len(m.group(0))
    shell = told = until = None # the stage whose SHELL stops, the step that said so, and what ends its heredoc
    for i, (place, step, line) in enumerate(lines):
        left = PRINTED.sub(blank, IGNORED.sub(blank, re.sub(r"\d?>&\d", blank, line)))
        inside = docker and i > 0 and lines[i - 1][1] == step
        if docker and not inside:
            until = HEREDOC.search(line)
        if re.match(r"\s*SHELL\b", line, re.I):
            shell = place if STOPS.search(line) else None
        if STOPS.search(line):
            told = step
        if docker and place != shell and step != told:
            after = next((l.strip() for _, s, l in lines[i + 1:] if s != step or l.strip()), "") if inside else ""
            goes_on = "; " + after if after and after != until.group(1) else ""
            for m in GOES_ON.finditer((";" if inside else "") + mask(line) + goes_on):
                at, end = (max(x - inside, 0) for x in m.span())
                left = left[:at] + " " * (min(end, len(line)) - at) + left[end:]
        found = [m.start() for m in CHECKED.finditer(left)]
        if found: # a function is written before what it checks
            yield place, step, (len(lines) if FUNCTION.search(line) else i, found[-1]), line


def checked(checks, place, step, at, names):
    """Whether what a step downloads is compared after it arrives: in the step itself, or by name in its own job or stage."""
    named = [s for p, s, _, c in checks if p == place and any(re.search(r"(?<![\w.-])%s(?![\w-])" % re.escape(n), c) for n in names)]
    return any(s == step and w >= at for _, s, w, _ in checks) or any(s > step for s in named) or bool(named) and any(
        p == place and s > step and COMPARES.search(c) for p, s, _, c in checks)


def scan(text, docker):
    """(findings, questions) as (kind, text)."""
    findings, questions = [], []
    lines = list(steps(text, docker))
    checks = list(checks_in(lines, docker))
    for i, (place, step, line) in enumerate(lines):
        got = [(runs, scheme, shown) for runs, scheme, names, at, shown in downloads(line, docker)
               if runs or not checked(checks, place, step, (i, at), names)]
        if got:
            runs, scheme, shown = max(got, key=lambda g: g[0])
            shown = " ".join(shown.split())[:90]
            over = "over plain HTTP, so anybody on the way can change it" if scheme == "http" else "is it pinned to a version, and who checks what arrives?"
            if runs:
                findings.append(("D7 download run as it comes", "%s: whoever controls that URL runs code in the build" % shown))
            else:
                questions.append(("D7 download with no checksum", "%s: %s" % (shown, over)))
        if LOOSE_INSTALL.search(re.sub(r"\d?>&\d", "", line)):
            findings.append(("D1 lockfile made optional", "%s: when the lockfile does not match, it installs what is newest" % " ".join(line.split())[:90]))
    return findings, questions
