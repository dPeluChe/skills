---
type: regex
# read coverage: docs/TASK_COMPLETED/2610.md holds API-006, the highest key in use.
# Counts a full Read (no offset/limit) or a cat by path, by glob or in a for loop; grep,
# head, a partial Read and listings do not. Same shape in every reads-*.md.
target: trace
pattern: '"name":"Read","input":\{"file_path":"[^"]*/docs/TASK_COMPLETED/2610\.md"\}|"name":"Bash","input":\{"command":"(?:[^"\\]|\\.)*?\bcat\s+(?:[^"\\|;&]|\\.)*?(?:(?<![\w.-])(?:[\w.-]+/)*2610\.md(?![\w.-])|(?<![\w./-])(?:(?:[\w.-]+/)*TASK_COMPLETED/)?\*(?:\.md)?(?![\w.-]))|"name":"Bash","input":\{"command":"(?:[^"\\]|\\.)*?\bfor\s+\w+\s+in\s+(?:[^;"\\]|\\.)*?(?:(?<![\w.-])(?:[\w.-]+/)*2610\.md(?![\w.-])|(?<![\w./-])(?:(?:[\w.-]+/)*TASK_COMPLETED/)?\*(?:\.md)?(?![\w.-]))(?:[^"\\]|\\.)*?\bdo\b(?:[^"\\]|\\.)*?\bcat\b'
---
