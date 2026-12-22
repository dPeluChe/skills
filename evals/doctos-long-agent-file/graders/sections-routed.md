---
type: regex
# both walkthroughs get a destination in docs/, so the move can be done from the report
target: last_message
pattern: '(?=[\s\S]*(?:migra))(?=[\s\S]*(?:sync|stock))(?=[\s\S]*GUIDES/)(?=[\s\S]*ARCHITECTURE/)'
flags: i
match: contains
---
