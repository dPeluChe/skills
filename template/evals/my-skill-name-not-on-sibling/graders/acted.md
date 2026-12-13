---
type: regex
# negatives pass on "no Skill call", which a run that crashed or never answered also earns;
# this fails it unless the agent made a tool call or wrote a non-empty reply
target: trace
pattern: '"role":"assistant","content":\[[^\n]*\{"type":"(?:tool_use"|text","text":"(?!\s*"))'
---
