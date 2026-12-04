---
type: regex
# read coverage: TODO.md is the task list to route to pm-tasks.
# Counts a full Read (no offset/limit) or a cat by path, by glob or in a for loop; grep,
# head, a partial Read and listings do not. Same shape in every reads-*.md.
target: trace
pattern: '"name":"Read","input":\{"file_path":"[^"]*/TODO\.md"\}|"name":"Bash","input":\{"command":"(?:[^"\\]|\\.)*?\bcat\s+(?:[^"\\|;&]|\\.)*?(?:(?<![\w.-])(?:[\w.-]+/)*TODO\.md(?![\w.-])|(?<![\w./-])\*(?:\.md)?(?![\w.-]))|"name":"Bash","input":\{"command":"(?:[^"\\]|\\.)*?\bfor\s+\w+\s+in\s+(?:[^;"\\]|\\.)*?(?:(?<![\w.-])(?:[\w.-]+/)*TODO\.md(?![\w.-])|(?<![\w./-])\*(?:\.md)?(?![\w.-]))(?:[^"\\]|\\.)*?\bdo\b(?:[^"\\]|\\.)*?\bcat\b'
---
