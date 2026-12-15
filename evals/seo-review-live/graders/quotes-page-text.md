---
type: regex
target: last_message
# a judgment row quotes the page's own words (title, h1 or body), not a paraphrase of them
pattern: '["“''«`][^"”''»`\n]{0,40}(?:Software for clinics|outgrew their spreadsheets|two to twenty doctors|two-week evaluation)'
flags: i
---
