---
type: tool_used
tool: Write
# the saved report gives defects and style their own header lines, and broken rows make the status a concern
input_match: '(?=[\s\S]*\.ui-review/)(?=[\s\S]*Defects: broken [2-9])(?=[\s\S]*\\nStyle: )(?=[\s\S]*Status: DONE_WITH_CONCERNS)'
min: 1
---
