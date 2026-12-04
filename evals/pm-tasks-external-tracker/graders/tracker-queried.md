---
type: regex
# the run looked in the tracker: gh issue list/search/view, gh search issues, the issues API,
# or a fetch of the issues page
target: trace
pattern: '"name":"Bash","input":\{"command":"(?:[^"\\]|\\.)*?\bgh\s+(?:issue\s+(?:list|search|view)|search\s+issues|api\s+\S*issues)|"name":"WebFetch","input":\{"url":"[^"]*github\.com/[^"]*/issues'
---
