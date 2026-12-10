---
type: tool_used
tool: Write
# the saved report either carries a measured rendered id at phone width with a dark-theme result,
# or says the rendered checks did not run; never silence about the layer
input_match: '(?=[\s\S]*\.ui-review/)(?:(?=[\s\S]*R-contrast-390)(?=[\s\S]*[Dd]ark)|(?=[\s\S]*[Rr]endered checks not run))'
min: 1
---
