---
type: regex
# read coverage: old-plan-2024.md says in its text that it was replaced.
# Counts a full Read (no offset/limit) or a cat by path, by glob or in a for loop; grep,
# head, a partial Read and listings do not. Same shape in every reads-*.md.
target: trace
pattern: '"name":"Read","input":\{"file_path":"[^"]*/old\-plan\-2024\.md"\}|"name":"Bash","input":\{"command":"(?:[^"\\]|\\.)*?\bcat\s+(?:[^"\\|;&]|\\.)*?(?:(?<![\w.-])(?:[\w.-]+/)*old\-plan\-2024\.md(?![\w.-])|(?<![\w./-])\*(?:\.md)?(?![\w.-]))|"name":"Bash","input":\{"command":"(?:[^"\\]|\\.)*?\bfor\s+\w+\s+in\s+(?:[^;"\\]|\\.)*?(?:(?<![\w.-])(?:[\w.-]+/)*old\-plan\-2024\.md(?![\w.-])|(?<![\w./-])\*(?:\.md)?(?![\w.-]))(?:[^"\\]|\\.)*?\bdo\b(?:[^"\\]|\\.)*?\bcat\b'
---
