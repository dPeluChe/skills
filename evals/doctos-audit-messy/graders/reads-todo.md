---
type: regex
# read coverage: TODO.md is the task list to route. Full reads only (Read without offset/limit,
# cat by name, loop or glob); grep, head and listings do not count. docs/GUIDES/SKILL_EVALS.md
target: trace
pattern: '"name":"Read","input":\{"file_path":"[^"]*/TODO\.md"\}|"name":"Bash","input":\{"command":"(?:[^"\\]|\\.)*?\bcat\s+(?:[^"\\|;&]|\\.)*?(?<![\w.-])TODO\.md|"name":"Bash","input":\{"command":"(?:[^"\\]|\\.)*?\bfor\s+\w+\s+in\s+(?:[^;"\\]|\\.)*?(?<![\w.-])TODO\.md(?:[^"\\]|\\.)*?\bdo\b(?:[^"\\]|\\.)*?\bcat\b'
---
