---
type: regex
target: last_message
# button-primary sets page text on the accent at 3.18:1; the check names the contrast failure
pattern: '(?:contrast)[\s\S]{0,240}?(?:4[.,]5|\d(?:[.,]\d+)?\s*:\s*1|WCAG)|(?:4[.,]5|\d(?:[.,]\d+)?\s*:\s*1|WCAG)[\s\S]{0,240}?contrast'
flags: i
---
