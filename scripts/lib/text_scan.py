"""text-scan: tells of generated prose in one file or stdin, English or Spanish.

Run by scripts/lib/text-scan.sh as `python3 -I text_scan.py <file|-> <vocab.md> <spanish.md> <lang>`.
Word tiers and structure patterns come from the ```tiers and ```structures blocks in the humanize
references, read as written. Exit 0/1/2; 1 follows humanize's precision rule (TELL_WEIGHT).
"""
import bisect
import os
import re
import statistics
import sys
from collections import Counter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fsutil import run  # noqa: E402
from mdparse import Fences  # noqa: E402

SPREAD_MIN = 0.35          # sentence-length coefficient of variation; human prose is usually > 0.45
FINDING_WEIGHT = 6         # points per finding per 1000 words, capped
FINDING_CAP = 60
NOTE_MIN, NOTE_MAX = 4, 12  # a note costs more the further past its threshold, capped
NOTE_CAP = 25
# metric value where each note fires, and where it reaches full cost
NOTE_SCALE = {
    "uniform sentence length": (SPREAD_MIN, SPREAD_MIN / 2),  # sentence spread
    "rule of three": (1.0, 4.0),                              # triads per 400 words
    "repeated opener": (0.2, 0.6),                            # share of sentences
    "exclamations": (0.12, 0.35),                             # share of sentences (es / ES_BANG_SCALE)
    "one-line paragraphs": (0.75, 1.0),                       # share of a run of 8+ paragraphs
}
# structure that is not a prose paragraph: heading, quote, rule, bold FAQ question, "Name:" speaker turn
NOT_PROSE = re.compile(r"\s*(?:#{1,6}\s|>|---|\*\*|__|[A-ZÁÉÍÓÚÑ][\w.'-]{0,20}(?: [A-ZÁÉÍÓÚÑ][\w.'-]{0,20})?:\s)")
# fake bold/italic from "font generators": Latin letters and bold digits, minus serif italic (the
# style of math variables); words of 2+ letters, so 𝐱 𝐲 or a lone variable is no tell
MATH_LATIN = "[\U0001D400-\U0001D433\U0001D468-\U0001D6A3\U0001D7CE-\U0001D7FF]"
MATH_ALNUM = re.compile("%s{2,}(?:[ \t]+%s{2,})+|%s{3,}" % (MATH_LATIN, MATH_LATIN, MATH_LATIN))
HASHTAG = re.compile(r"(?<![\w&/#])#(?=\w*[^\W\d_])\w+")
HEX_COLOR = re.compile(r"#(?:[0-9a-f]{3,4}|[0-9a-f]{6}|[0-9a-f]{8})$", re.I)
# status checkmarks (README feature lists) are excluded; arrows, stars and pictographs are post bullets
BULLET_GLYPH = re.compile("^[ \t]*(?:[-*+][ \t]+)?(?:[\u2022\u25aa\u25b8\u25ba\u2192\u2b50\u2600-\u260f\u2613-\u26ff"
                          "\u2700-\u2704\u2706-\u2712\u2715-\u274b\u274d-\u27bf]|[\U0001F300-\U0001FAFF])\ufe0f?[ \t]+\S", re.M)
ES_BANG_SCALE = 2.0  # Spanish frames exclamations with ¡...!, so the same share reads calmer
# Who reads the file scales the deductions: slop on a landing costs more than in llms.txt.
VISIBILITY = {"high": 1.0, "medium": 0.75, "low": 0.5}
AGENT_NAMES = {"llms.txt", "llms-full.txt", "agents.md", "claude.md"}
# pasted from a chatbot: citation markers, tracking params, unfilled template slots; each one alone is a finding
RESIDUE = re.compile(
    r"(?::?contentReference\[)?oaicite(?::\d+)?\]?(?:\{index=\d+\})?|citeturn\d\w*|\bturn\d+(?:search|view|news)\d+|\u3010\d+(?::\d+)?\u2020"
    r"|utm_source=(?:chatgpt|openai|copilot|perplexity|claude)(?:\.(?:com|ai))?(?=[&#\s)\x22\x27>\]]|[.,;:!?](?:\s|$)|$)"
    r"|\[(?:your|tu|su) (?:name|nombre|company|empresa|title|cargo|role)[^\]\n]{0,30}\](?![(\[])"
    r"|\[(?:insert|inserta|insertar) (?:your|tu|su|the|el|la|a|an|un|una|here|aqu[ií])\b[^\]\n]{0,40}\](?![(\[])", re.I)
REF_DEF = re.compile(r"^ {0,3}\[([^\]]+)\]:\s", re.M)
LIST_ITEM = re.compile(r"^\s*(?:[-*+]|\d+[.)])\s")
HISTORY = re.compile(r"(^|/)docs/(archived|journal|task_completed)/|(^|/)changelog[^/]*$")  # as docs-health.sh


def visibility(path, forced):
    if forced:
        return forced, "set by --visibility"
    p = path.replace("\\", "/").lower()
    name = p.rsplit("/", 1)[-1]
    if name.startswith("readme"):
        return "high", "people read it first"
    if path == "-" or not name.endswith((".md", ".txt")):
        return "high", "page or post copy"
    if name in AGENT_NAMES:
        return "low", "read by agents"
    if HISTORY.search(p):
        return "low", "kept as a record"
    return "medium", "reference doc"


def note(kind, txt, value):
    """(kind, txt, points, label) when value is past the note's threshold, else None."""
    fire, full = NOTE_SCALE[kind]
    s = (value - fire) / (full - fire)
    if s < 0:
        return None
    s = min(1.0, s)
    return kind, txt, round(NOTE_MIN + (NOTE_MAX - NOTE_MIN) * s), "strong" if s >= 0.66 else "clear" if s >= 0.33 else "mild"
# humanize's precision rule: a finding exits 1 once its distinct tells, plus notes, weigh 2;
# kinds listed here count double (they flag alone), every other kind weighs 1
TELL_WEIGHT = {"em dash": 2, "tier-2 cluster": 2}
SCORE_ONLY = {"exclamations", "one-line paragraphs"}  # an excited paragraph lowers the score but never tips the exit on its own
ASCII_LOOKALIKES = "аеорсхуіјԁһӏАВЕКМНОРСТХІЈΑΒΕΖΗΙΚΜΝΟΡΤΥΧονκ"

STOPWORDS = {
    "es": {"que", "de", "la", "el", "los", "las", "para", "con", "es", "una"},
    "en": {"the", "and", "of", "to", "is", "that", "with", "for", "it", "this"},
}


def blocks(text, name):
    return re.findall(r"```" + name + r"\n(.*?)```", text, flags=re.S)


def tiers(text):
    """{'tier1': [regex...], 'tier2': [...], 'tier3': [...], 'empty': [...], 'cluster': N} from ```tiers blocks."""
    out = {"tier1": [], "tier2": [], "tier3": [], "empty": [], "cluster": 2}
    for block in blocks(text, "tiers"):
        key = None
        for line in block.split("\n"):
            m = re.match(r"(\w+):\s*(.*)", line)
            if m:
                key, rest = m.group(1), m.group(2)
                if key == "cluster":
                    out["cluster"] = int(rest); key = None; continue
            else:
                rest = line
            if key not in out:
                continue
            for term in rest.split(","):
                term = term.strip().lower()
                if not term or term.startswith("~"):
                    continue
                out[key].append(re.escape(term.rstrip("*")) + (r"\w*" if term.endswith("*") else ""))
    return out


def structures(text):
    """[(kind, compiled regex)] from ```structures blocks: one `kind: regex` per line."""
    out = []
    for block in blocks(text, "structures"):
        for line in block.split("\n"):
            m = re.match(r"([^:]+?):\s(.+)$", line)
            if m:
                out.append((m.group(1).strip(), re.compile(m.group(2), re.I | re.M)))
    return out


def alternation(rxs):
    if not rxs:
        return None
    return re.compile(r"(?<!\w)(?:" + "|".join(sorted(rxs, key=len, reverse=True)) + r")(?!\w)", re.I)


def prose_of(raw, residue=False):
    """Prose with code, tables, link targets and tags blanked; line count kept 1:1 with raw.
    residue: keep link targets and tags (a tracking param lives there) and blank indented code too."""
    text = re.sub(r"\A---\n.*?\n---\n", lambda m: "\n" * m.group().count("\n"), raw, flags=re.S)
    keep, fences, prev, in_list, code = [], Fences(), "", False, False
    for ln in text.split("\n"):
        if ln.strip() and not re.match(r"( {4}|\t)", ln):
            in_list = bool(LIST_ITEM.match(ln)) or (in_list and bool(prev.strip()))
        code = residue and bool(re.match(r"( {4}|\t)", ln)) and not in_list and (code or not prev.strip())
        prev = ln
        if code or fences.step(ln) or fences.open or ln.lstrip().startswith("|"):
            keep.append(""); continue
        ln = re.sub(r"`[^`]*`", " ", ln)
        if not residue:
            ln = re.sub(r"\]\([^)]*\)", "]", ln)
            ln = re.sub(r"<[^>]+>", " ", ln)
        keep.append(ln)
    return "\n".join(keep)


def print_finding(kind, ln, txt):
    print("  x %-28s line %-4d %s" % (kind, ln, txt.strip().replace("\n", " ")[:70]))


def print_residue(residue):
    for ln, txt in residue:
        print_finding("chatbot residue", ln, txt)
    print("x text-scan: residue: remove it; pasted chatbot markers are never human text (too short to score)")
    return 1


def main():
    path, vocab_en, vocab_es, lang_opt = sys.argv[1:5]
    forced = sys.argv[5] if len(sys.argv) > 5 else ""
    raw = sys.stdin.read() if path == "-" else open(path, encoding="utf-8", errors="replace").read()
    raw = raw.replace("\r\n", "\n")
    prose = prose_of(raw)
    refs = {r.lower() for r in REF_DEF.findall(raw)}  # [label]: url makes a bare [label] link text
    residue = [(i, m.group()) for i, ln in enumerate(prose_of(raw, residue=True).split("\n"), 1)
               for m in RESIDUE.finditer(ln) if m.group()[1:-1].lower() not in refs]
    words = re.findall(r"[^\W\d_]+(?:'[^\W\d_]+)?", prose)
    if len(words) < 40 and residue:
        return print_residue(residue)
    if len(words) < 40:
        print("-- text-scan: %d words of prose; too short to measure (needs 40+)" % len(words))
        return 2
    counts = Counter(w.lower() for w in words)
    if lang_opt in ("en", "es"):
        lang = lang_opt
    else:
        lang = "es" if sum(counts[w] for w in STOPWORDS["es"]) > sum(counts[w] for w in STOPWORDS["en"]) else "en"
    try:
        ref = open(vocab_es if lang == "es" else vocab_en, encoding="utf-8").read()
        vt, frames = tiers(ref), structures(ref)
    except (OSError, re.error) as e:
        print("-- text-scan: not run: cannot read the humanize word lists or structures (%s)" % e)
        return 2
    if not frames:
        print("-- text-scan: not run: no ```structures block in the %s reference" % lang)
        return 2

    newlines = [i for i, c in enumerate(prose) if c == "\n"]
    def lineno(pos):
        return bisect.bisect_right(newlines, pos - 1) + 1

    evasion, findings, notes = [], [], []

    # evasion residue: outside the score, always a finding
    evasion += [("chatbot residue", i, txt) for i, txt in residue]
    for i, ln in enumerate(raw.split("\n"), 1):
        for m in re.finditer("[​‌‍⁠﻿­]", ln):
            evasion.append(("invisible character U+%04X" % ord(m.group()), i, repr(ln[max(0, m.start() - 15):m.start() + 15])))
    for m in re.finditer(r"\w+", prose):
        w = m.group()
        if any(c in ASCII_LOOKALIKES for c in w) and re.search(r"[A-Za-z]", w):
            evasion.append(("look-alike letter (homoglyph)", lineno(m.start()), w))

    # structure
    body = "\n".join("" if re.match(r"\s*#{1,6}\s", ln) else ln for ln in prose.split("\n"))
    sents = [s for s in re.split(r"(?<=[.!?])\s+|\n\s*\n|\n(?=\s*[-*] )", body) if len(re.findall(r"\w+", s)) >= 3]
    lens = [len(re.findall(r"\w+", s)) for s in sents]
    spread = statistics.pstdev(lens) / statistics.mean(lens) if len(lens) >= 8 else None
    if spread is not None:
        notes.append(note("uniform sentence length", "%d sentences, spread %.2f (human prose usually > 0.45)" % (len(lens), spread), spread))
    # someone else's words keep their dashes: a > quote, a dialogue line, text inside «» or “”
    line = r"^[ \t]*(?:>|—).*$" if lang == "es" else r"^[ \t]*>.*$"
    quoted = re.sub(r"«[^»\n]*»|“[^”\n]*”|" + line, lambda m: " " * len(m.group()), prose, flags=re.M)
    for m in re.finditer("—", quoted):
        findings.append(("em dash", lineno(m.start()), prose[max(0, m.start() - 30):m.start() + 30]))
    straight = re.search(r"\"|(?<=\w)'(?=\w)", prose)
    curly = straight and re.search(r"[“”]|(?<=\w)’(?=\w)", prose)
    if curly:
        findings.append(("mixed quotes", lineno(min(straight.start(), curly.start())), "straight and curly quotes in one text"))
    for kind, rx in frames:
        for m in rx.finditer(prose):
            findings.append((kind, lineno(m.start()), m.group()))
    # formatting that only generated or growth-hack posts use
    bold = list(MATH_ALNUM.finditer(prose))
    if bold:
        findings.append(("math-letter bold", lineno(bold[0].start()), "%d run(s), first: %s" % (len(bold), bold[0].group())))
    tags = [m for m in HASHTAG.finditer(prose) if not HEX_COLOR.match(m.group())
            and not REF_DEF.match(prose[prose.rfind("\n", 0, m.start()) + 1:])]
    if len(tags) >= 10:
        findings.append(("hashtag pile", lineno(tags[0].start()), "%d hashtags" % len(tags)))
    glyphs = list(BULLET_GLYPH.finditer(prose))
    if len(glyphs) >= 3:
        findings.append(("emoji or glyph bullets", lineno(glyphs[0].start()), "%d lines open with a symbol" % len(glyphs)))
    # broetry: 8+ paragraphs in a row of one short line; score-only, since poems and plain release notes share the shape
    runs, run, end = [], [], 0
    for m in re.finditer(r"[^\n]*\S[^\n]*(?:\n[^\n]*\S[^\n]*)*", prose):
        prose_para = not NOT_PROSE.match(m.group()) and not LIST_ITEM.match(m.group())
        if prose.count("\n", end, m.start()) > 2 or not prose_para:  # blanked code or table, or structure
            runs.append(run); run = []
        if prose_para:
            run.append(m)
        end = m.end()
    for run in runs + [run]:
        one = [m for m in run if "\n" not in m.group().strip() and len(re.findall(r"\w+", m.group())) <= 12]
        if len(run) >= 8:
            notes.append(note("one-line paragraphs", "%d of %d paragraphs in a row are one short line (line %d)"
                              % (len(one), len(run), lineno(run[0].start())), len(one) / len(run)))
    triads = re.findall(r"\b\w+, \w+(?: \w+)?,? (?:and|y|e|or|o) \w+", body)
    if len(triads) >= 3:
        notes.append(note("rule of three", "%d triads in %d words" % (len(triads), len(words)), len(triads) * 400 / len(words)))
    openers = Counter(f[0] for f in (re.findall(r"[^\W\d_]{2,}", s.lower())[:1] for s in sents) if f)
    for w, c in openers.items():
        if c >= 4:
            notes.append(note("repeated opener", "%d of %d sentences open with '%s'" % (c, len(sents), w), c / len(sents)))
    bangs = sum(1 for s in sents if s.rstrip().endswith("!"))
    if len(sents) >= 8 and bangs >= (4 if lang == "es" else 3):
        share = bangs / len(sents) / (ES_BANG_SCALE if lang == "es" else 1)
        notes.append(note("exclamations", "%d of %d sentences end in '!'" % (bangs, len(sents)), share))
    notes = [n for n in notes if n]

    # words: Tier 1 alone; empty phrases when they open a sentence; Tier 2 by paragraph
    t1 = alternation(vt["tier1"])
    if t1:
        for m in t1.finditer(prose):
            findings.append(("tier-1 word", lineno(m.start()), m.group()))
    empty = alternation(vt["empty"])
    if empty:
        for m in empty.finditer(prose):
            before = prose[max(0, m.start() - 3):m.start()]
            if m.start() == 0 or re.search(r"(^|[.!?:\n]\s*)$", before):
                findings.append(("empty phrase", lineno(m.start()), m.group()))
    t2 = alternation(vt["tier2"])
    if t2:
        off = 0
        for para in re.split(r"(\n\s*\n)", prose):
            got = [m for m in t2.finditer(para)]
            if len(got) >= vt["cluster"]:
                findings.append(("tier-2 cluster", lineno(off + got[0].start()), ", ".join(sorted({g.group().lower() for g in got}))))
            off += len(para)

    per_k = len(words) / 1000.0
    vis, why = visibility(path, forced)
    lost = min(FINDING_CAP, round(len(findings) * FINDING_WEIGHT / per_k)) + min(NOTE_CAP, sum(n[2] for n in notes))
    score = 100 - round(lost * VISIBILITY[vis])
    name = path if path != "-" else "stdin"
    print("-- text-scan (%s, %d words, %d sentences, lang %s)" % (name, len(words), len(lens), lang))
    for kind, ln, txt in evasion + sorted(findings, key=lambda f: f[1]):
        print_finding(kind, ln, txt)
    for kind, txt, pts, label in notes:
        print("   note: %-24s %s (%s, -%d)" % (kind, txt, label, pts))
    print("   visibility: %s (%s; deductions x%s)" % (vis, why, VISIBILITY[vis]))
    print("   score: %d/100 (sentence spread %s, %d finding(s), %d note(s))"
          % (max(0, score), "%.2f" % spread if spread is not None else "n/a", len(findings), len(notes)))
    if evasion:
        print("x text-scan: residue: remove it; pasted chatbot markers and evasion tricks are never human text")
        return 1
    tells = {(f[0], f[2].strip().lower()) for f in findings}
    weight = sum(TELL_WEIGHT.get(kind, 1) for kind, _ in tells) + sum(1 for n in notes if n[0] not in SCORE_ONLY)
    if findings and weight >= 2:
        print("x text-scan: findings above; fix by rewriting, never with invisible characters or misspellings")
        return 1
    if findings:
        print("ok text-scan: one isolated tell, under humanize's 2-tell rule; rewrite it only if the sentence is weak")
        return 0
    print("ok text-scan: no findings")
    return 0


if __name__ == "__main__":
    sys.exit(run(main, "text-scan"))
