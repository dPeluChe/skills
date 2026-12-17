# Humanize: the rest of the patterns table

SKILL.md carries the ten highest-signal patterns; these are the rest, same columns, same rule
(clusters before cutting, SKILL.md § Precision). Load for an edit or detect job on any
draft longer than a short post, and whenever a sentence smells generated but matches none of
the ten. The Spanish examples for every row are in `references/spanish.md`.

| Pattern | Smells like | Fix |
|---|---|---|
| Colon reveal | "The best part: it learns." | Plain sentence |
| Colon-as-connector | "coming from traditional automation: instead of X, we do Y" (colon bolting on a comparison/reframe) | State the point directly; drop the comparison framing |
| Faux-insight setup | "What nobody tells you..." | The claim stands alone |
| Superficial analysis | trailing "-ing": "...highlighting their commitment" | Explain the real mechanism or cut |
| False agency | "the data tells us", "the market rewards", "the decision emerges" | Name the human actor: who decided, who found |
| Weasel attribution | "experts agree" | Name the source or cut |
| Fake-strong verbs / copula avoidance | "serves as a centralized hub", "stands as", "boasts" instead of is/has | "is" or "has", or the concrete verb |
| Synonym cycling | the agent, the assistant, the tool | Repeat the clear word |
| False ranges | "from startups to enterprises", "from X to Y" with no real scale between | State the actual span or drop it |
| Abstract-metaphor nouns | substrate, wedge, flywheel, north star, "API surface", primitive (figurative) | The concrete noun for what it is |
| Diff-anchored writing | docs that narrate the change ("was added to replace", "now uses") instead of the thing | Describe the current state; the diff belongs in the commit |
| Dramatic fragmentation | "That's it. That's the tweet." | Complete sentences |
| Rhetorical / Wh-opener setup | "What if I told you...", paragraphs that open "What makes this hard is...", "Why this matters is..." | Start on the claim itself |
| Robotic rhythm / no parataxis | repeated sentence shapes, staccato chains of short declaratives faking punch | Vary shape; weave with subordinate clauses, or a semicolon where the thought is one thought |
| Transformation pivot | "X becomes Y", "X isn't X anymore" | State what actually happened |
| Automatic moral lesson | life-lesson closer on a technical story | Delete; the story carries it |
| Stacked historical analogies | "Apple didn't build Uber. Facebook didn't build Spotify..." for borrowed authority | Make the argument on its own merits |
| Sycophancy / acknowledgment loop | "Great question!", "You're absolutely right" | Cut; answer directly |
| Engagement-bait closer | "What do you think? Drop a comment!" | Delete unless the author truly wants the CTA |
| Hedge stack | "could potentially perhaps" | One hedge max, or commit |
| Chatbot / reasoning artifact | "As an AI...", "Let me think...", "In this article we will...", "Certainly! Here's...", a closing "Would you like me to...?" | Delete |
| Announcement opener | "I'm thrilled to announce...", "humbled to share" | Start with what happened |
| Pitch hook | "Whether you're a beginner or a pro, ...", "Look no further", "Imagine a world where..." | Name the reader and the thing; start there |
| Aphorism / pull-quote formula | "X is the Y of Z", "the architecture of trust" | Say the literal claim |
