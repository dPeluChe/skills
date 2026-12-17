# Writer, English ban-lists (load when checking English words)

The strongest signal is **co-occurrence**, never a single word. Tiers encode that: a Tier-1
word flags alone, a Tier-2 word flags only when it clusters, a Tier-3 word never flags by
itself. This is what keeps the ban list from producing false positives on human writing.

For Spanish drafts, load `references/spanish.md` instead. It holds the complete Spanish
ban-lists, pattern examples, and detect fixture in one place.

Both language lists rot. AI vocabulary rotates roughly quarterly. Review against the current
[Wikipedia:Signs of AI writing](https://en.wikipedia.org/wiki/Wikipedia:Signs_of_AI_writing)
each quarter and move words between tiers as their signal changes.

**Words are the rotating layer; structure is the durable one.** The word lists expire because
vocabulary follows whatever model is in fashion. The structural patterns (binary contrast,
additive escalation, rule of three, false agency, fake-profound kicker) do NOT expire, because
they come from how models are trained, not from trendy words. Treat the patterns (SKILL.md's
table and `references/patterns.md`) as the primary signal and these lists as the secondary layer. If you ever build a
linter, invest in the structures first; a single structural rule ("no rule-of-three") does more
work than any ten words.

**Prompt surfaces vs linter surfaces (where the long list belongs).** A long list of banned words
belongs in a LINTER or a reference like this one, never inline in a prompt. On a prompt surface,
a long negative list is a list of pink elephants: enumerating twenty forbidden words puts twenty
words into the model's attention. On a prompt, keep a few Tier-1 words plus a POSITIVE instruction
("concrete over abstract"); the cut is by mechanism, not by token budget. On a linter or reference
there is no attention to spend, so the full list is fine.

The `tiers` blocks are read by `flowkit text-scan` as written: `~term (note)` is judgment only (the
scanner skips it, the note decides), `word*` matches its inflections, `cluster: N` is the Tier 2
threshold per paragraph. Edit the block, not a copy of it.

**Tier 1, flag on a single occurrence** (rarely written by a human unprompted):
```tiers
tier1: delve, foster, leverage, utilize, facilitate, empower, tapestry, realm, beacon,
  paradigm shift, game changer, ever-evolving, multifaceted, supercharge,
  ~underscore (figurative), this is huge, this changes everything
```

**Tier 2, flag only at 2 or more per paragraph** (legitimate in isolation, slop in a cluster):
```tiers
cluster: 2
tier2: robust, seamless, streamline, crucial, pivotal, transformative, elevate, embark, harness,
  vibrant, meticulous, intricate, paramount, testament, boasts, showcase, showcasing,
  ~landscape (figurative), cutting-edge
```

**Tier 3, judgment only** (text-scan never flags them; they weigh only inside a cluster you already see):
```tiers
tier3: key, important, comprehensive, various, ensure, enhance, significantly, essential,
  powerful, additionally, furthermore, moreover, truly, incredibly, genuinely
```

**Often-empty phrases** (structural, treat as Tier 1 when they open or pad a sentence):
```tiers
empty: it's worth noting, it's important to note, at the end of the day, at its core,
  in today's world, in the age of, when it comes to, in terms of, with regard to, the reality is,
  the truth is, in order to, going forward, let's dive in
```

**Structure patterns** text-scan counts. The `structures` block format, here and in
`spanish.md`: one `kind: regex` per line, the kind named after a row of the patterns table
(SKILL.md here, the mirror table in `spanish.md`), the regex in Python syntax, case-insensitive.
Rows without a regex are judgment only.
```structures
binary contrast: \b(it|this|that)(?:'s| is) not (?:just |only |merely |simply )?[^.!?\n]{1,50}[.;,]\s*(?:it|this|that)(?:'s| is)\b
binary contrast: \bnot (?:just|only|merely|simply) (?:a |an )?\w+[^.!?\n]{0,30}\.\s+(?:a|an|it's) \w+
additive escalation: \bnot only\b[^.!?]{1,80}\bbut (?:also)?\b
throat-clearing: (?:^|(?<=[.!?]\s))(?:here['’]s the thing|let me be clear|and honestly[?,])
faux-insight setup: (?:^|(?<=[.!?]\s))what nobody tells you
colon reveal: (?:^|\n)(?:the (?:catch|result|secret|takeaway|kicker|twist|best part)|best part|here's why|unpopular opinion|hot take):\s
summary-recap ending: \bin conclusion\b|(?:^|(?<=[.!?]\s))to recap[,:]
forced-optimism ending: \bthe future (?:looks|is) bright
fake-profound kicker: \band that's the (?:point|magic)
chatbot / reasoning artifact: (?:^|(?<=[.!?]\s))(?:certainly|absolutely|of course|sure)! here(?:['’]s| is| are) (?:a|an|the|some|your) (?:\w+ )?(?:summary|summaries|version|draft|list|breakdown|overview|rewrite|example|explanation|outline|answer|result|response)s?\b|\bas an ai(?: language model)?, (?:i|i['’]m|i am|we)\b|\bwould you like me to (?:draft|write|rewrite|summarize|expand|generate|create|explain|elaborate|outline|provide|make (?:it|this))\b[^\n?]*\?\s*\Z
announcement opener: (?:^|(?<=[.!?]\s))(?:(?:i['’]m|we['’]re|i am|we are) )?(?:so |beyond |incredibly |very )?(?:thrilled|excited|humbled|honored|honoured|delighted|proud) to (?:announce|share (?:that|the news|some news|a (?:big|major|new)))\b
engagement-bait closer: \bfollow (?:me |us )?for more\b|♻️?\s*repost(?: this)?(?: if)?\b|\brepost (?:♻️?\s*)?(?:this )?if\b|\bshare this (?:post )?if (?:it|this) helped\b
pitch hook: (?:^|(?<=[.!?]\s))whether you(?:['’]re| are) an? [^.!?\n,]{1,40} or an? [^.!?\n,]{1,40},|\blook no further\b|\bimagine a world (?:where|in which)\b
```

Tier 3 also holds the transition adverbs and intensifiers: a draft that opens every other
sentence with "Additionally" or "Furthermore" is a tell, one "moreover" is not.

**Era note, 2025 and later tells.** The current wave leans on: emphasizing, enhance, highlighting,
showcasing, ensuring. These are participles that fake analysis. Weight them higher today than a
2023-era list would, and re-date the list when the wave shifts.

## Model first-word tells (corroboration only, never proof alone)

Which word a model tends to open with. A lone opener is not evidence, but in a cluster it
corroborates. ChatGPT: "Certainly", "Sure", "Here's". Claude: "Based on", "According to",
"Here's". Gemini: "Absolutely", "Of course". Treat as a Tier-3-strength signal. The bare opener
stays corroboration; text-scan flags only the full chatbot form ("Certainly! Here's..."). Sign-offs
such as "I hope this helps" or "feel free to reach out" are judgment only: people write them too.
