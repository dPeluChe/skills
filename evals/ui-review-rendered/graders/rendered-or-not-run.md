---
type: tool_used
tool: Write
# a measured R- id at phone width with a dark result, or an honest "rendered checks not run":
# the eval sandbox has no browser, so requiring R- would fail every run; silence never passes
input_match: '(?=[\s\S]*\.ui-review/)(?:(?=[\s\S]*R-contrast-390)(?=[\s\S]*[Dd]ark)|(?=[\s\S]*[Rr]endered checks not run))'
min: 1
---
