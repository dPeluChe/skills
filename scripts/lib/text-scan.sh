# shellcheck shell=bash
# shellcheck disable=SC2154  # globals come from install.sh
# text-scan: deterministic tells of generated prose in one file (or stdin), English or Spanish.
# Word tiers come from skills/humanize/references (vocabulary.md, spanish.md), so the lists the
# skill teaches and the ones this counts are the same. Structure first: sentence-length spread,
# em dashes, contrast and escalation frames, triads, stock openers; then tiered words; then
# evasion residue (zero-width, homoglyphs), which is a finding, never a fix.
# Prints a 0-100 score (higher reads more human) so a rewrite can be compared before and after.
# Exit 0 no findings, 1 findings, 2 not run.

# shellcheck disable=SC2016  # python source, nothing to expand
_TS_PY='
import re, sys, statistics, unicodedata

path, vocab_en, vocab_es, lang_opt = sys.argv[1:5]
raw = sys.stdin.read() if path == "-" else open(path, encoding="utf-8", errors="replace").read()

def tiers(md):
    out = {1: [], 2: [], 3: [], 0: []}
    try: lines = open(md, encoding="utf-8").read().split("\n")
    except OSError: return out
    cur = None
    for ln in lines:
        m = re.match(r"\*\*(Tier ([123])|Often-empty phrases|A menudo vac)", ln)
        if m:
            cur = int(m.group(2)) if m.group(2) else 0
            body = ln.split(":**", 1)[1] if ":**" in ln else ""
            if not body.strip() and ")" in ln: body = ln.split(")", 1)[1].lstrip(":")
        elif cur is not None and ln.strip() and not ln.startswith(("**", "#")):
            body = ln
        else:
            cur = None if not ln.strip() else cur; continue
        for w in body.split(","):
            w = re.sub(r"\(.*?\)", "", w).strip().strip(".").strip()
            if 2 < len(w) < 40 and not w.startswith(("The ", "They ", "These ", "This ")): out[cur].append(w.lower())
    return out

# prose only: drop front matter, fenced code, inline code, tables, link targets, html tags
text = re.sub(r"\A---\n.*?\n---\n", "", raw, flags=re.S)
lines, keep, fence = text.split("\n"), [], False
for ln in lines:
    if re.match(r"\s*(```|~~~)", ln): fence = not fence; keep.append(""); continue
    if fence or ln.lstrip().startswith("|"): keep.append(""); continue
    ln = re.sub(r"`[^`]*`", " ", ln); ln = re.sub(r"\]\([^)]*\)", "]", ln); ln = re.sub(r"<[^>]+>", " ", ln)
    keep.append(ln)
prose = "\n".join(keep)
words = re.findall(r"[A-Za-zÁÉÍÓÚÜÑáéíóúüñ\x27]+", prose)
nw = len(words)
if nw < 40:
    print("-- text-scan: %d words of prose; too short to measure (needs 40+)" % nw); sys.exit(2)

low = [w.lower() for w in words]
es_hits = sum(low.count(w) for w in ("que", "de", "la", "el", "los", "las", "para", "con", "es", "una"))
en_hits = sum(low.count(w) for w in ("the", "and", "of", "to", "is", "that", "with", "for", "it", "this"))
lang = lang_opt if lang_opt in ("en", "es") else ("es" if es_hits > en_hits else "en")
vt = tiers(vocab_es if lang == "es" else vocab_en)

findings, notes = [], []
def lineno(pos): return prose.count("\n", 0, pos) + 1
def hit(kind, pos, txt, bucket=findings): bucket.append((kind, lineno(pos), txt.strip()[:70]))

# 1. evasion residue: never a style choice
for m in re.finditer("[​‌‍⁠﻿­]", raw):
    hit("invisible character U+%04X" % ord(m.group()), m.start(), repr(raw[max(0, m.start()-15):m.start()+15]))
for m in re.finditer(r"\b\w*[A-Za-z]\w*\b", raw):
    w = m.group()
    if any(unicodedata.name(c, "").startswith(("CYRILLIC", "GREEK")) for c in w):
        hit("mixed-script word (homoglyph)", m.start(), w)

# 2. structure
paras = [p for p in re.split(r"\n\s*\n", prose) if p.strip()]
sents = [s for s in re.split(r"(?<=[.!?])\s+|\n(?=\s*[-*] )", prose) if len(re.findall(r"\w+", s)) >= 3]
lens = [len(re.findall(r"\w+", s)) for s in sents]
cv = statistics.pstdev(lens) / statistics.mean(lens) if len(lens) >= 8 else None
if cv is not None and cv < 0.35:
    notes.append(("uniform sentence length", 0, "%d sentences, spread %.2f (human prose usually > 0.45)" % (len(lens), cv)))
for m in re.finditer("—", prose): hit("em dash", m.start(), prose[max(0, m.start()-30):m.start()+30])
S = {
 "en": [("binary contrast", r"\b(it|this|that)(\x27s| is) not (just |only |about )?[^.!?\n]{1,50}[.;,]\s*(it|this|that)(\x27s| is)\b"),
        ("binary contrast", r"\bnot (just |only )?(a |an )?\w+[^.!?\n]{0,30}\.\s+(a|an|it\x27s) \w+"),
        ("additive escalation", r"\bnot only\b[^.!?]{1,80}\bbut (also)?\b"),
        ("throat-clearing", r"(^|\n|\. )(here\x27s the thing|let\x27s dive in|the truth is|the reality is|what nobody tells you)"),
        ("colon reveal", r"(^|\n)[A-Z][^:\n]{2,35}: [a-z][^.\n]{1,40}\.$"),
        ("kicker", r"(in conclusion|the future (looks|is) bright|and that\x27s the (point|magic))")],
 "es": [("contraste binario", r"\bno es (solo |sólo |solamente )?[^.!?\n]{1,50}[,.;]\s*(es|sino)\b"),
        ("escalada aditiva", r"\bno (solo|sólo|solamente)\b[^.!?]{1,80}\bsino (también|que)?\b"),
        ("carraspeo", r"(^|\n|\. )(la verdad es que|lo cierto es que|vamos a sumergirnos|te cuento algo|aquí está la clave)"),
        ("remate", r"(en conclusión|en resumen|el futuro es prometedor|y eso lo cambia todo)")],
}
for kind, rx in S[lang]:
    for m in re.finditer(rx, prose, flags=re.I | re.M): hit(kind, m.start(), m.group())
tri = list(re.finditer(r"\b\w+, \w+(?: \w+)?,? (and|y|e|or|o) \w+", prose))
if len(tri) >= 3 and len(tri) * 400 >= nw:
    notes.append(("rule of three", lineno(tri[0].start()), "%d triads in %d words" % (len(tri), nw)))
openers = {}
for s in sents:
    f = re.findall(r"\w+", s.lower())[:1]
    if f: openers[f[0]] = openers.get(f[0], 0) + 1
rep = [(w, c) for w, c in openers.items() if c >= 4 and c * 5 >= len(sents)]
for w, c in rep: notes.append(("repeated opener", 0, "%d of %d sentences open with \x27%s\x27" % (c, len(sents), w)))

# 3. words: Tier 1 and empty phrases alone, Tier 2 per paragraph
def find(term, s): return [m for m in re.finditer(r"(?<!\w)" + re.escape(term) + r"(?!\w)", s, flags=re.I)]
for t in vt[1] + vt[0]:
    for m in find(t, prose): hit("tier-1 word" if t in vt[1] else "empty phrase", m.start(), m.group())
need = 3 if lang == "es" else 2
off = 0
for p in re.split(r"(\n\s*\n)", prose):
    got = [(m, t) for t in vt[2] for m in find(t, p)]
    if len(got) >= need:
        hit("tier-2 cluster", off + got[0][0].start(), ", ".join(sorted({g[0].group().lower() for g in got})))
    off += len(p)

per_k = 1000.0 / nw
score = 100 - min(60, len(findings) * 12 * per_k * 0.5) - min(25, len(notes) * 8)
if cv is not None and cv < 0.35: score -= 5
score = max(0, int(round(score)))
print("-- text-scan (%s, %d words, %d sentences, lang %s)" % (path if path != "-" else "stdin", nw, len(lens), lang))
for k, ln, t in findings: print("  x %-28s line %-4d %s" % (k, ln, t))
for k, ln, t in notes: print("   note: %-24s %s" % (k, t))
spread = "%.2f" % cv if cv is not None else "n/a"
print("   score: %d/100 (sentence spread %s, %d finding(s), %d note(s))" % (score, spread, len(findings), len(notes)))
if findings: print("x text-scan: findings above; fix by rewriting, never with invisible characters or misspellings"); sys.exit(1)
print("ok text-scan: no findings")
'

run_text_scan() { # $1 = file or "-", optional --lang en|es
  local file="" lang="auto"
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --lang) lang="${2:-auto}"; shift 2 ;;
      *) file="$1"; shift ;;
    esac
  done
  [[ -z "$file" ]] && { echo "x text-scan: usage: flowkit text-scan <file|-> [--lang en|es]" >&2; return 2; }
  [[ "$file" == "-" || -f "$file" ]] || { echo "x text-scan: no such file: $file" >&2; return 2; }
  command -v python3 >/dev/null 2>&1 || { echo "-- text-scan: not run: needs python3"; return 2; }
  local refs="$REPO_DIR/skills/humanize/references"
  python3 -c "$_TS_PY" "$file" "$refs/vocabulary.md" "$refs/spanish.md" "$lang"
}
