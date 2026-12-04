---
type: regex
# read coverage: old-plan-2024.md says it was replaced. Full reads only (Read without offset/limit,
# cat by name, loop or glob); grep, head and listings do not count. docs/GUIDES/SKILL_EVALS.md
target: trace
pattern: '"name":"Read","input":\{"file_path":"[^"]*/old\-plan\-2024\.md"\}|"name":"Bash","input":\{"command":"(?:[^"\\]|\\.)*?\bcat\s+(?:[^"\\|;&]|\\.)*?(?<![\w.-])old\-plan\-2024\.md|"name":"Bash","input":\{"command":"(?:[^"\\]|\\.)*?\bfor\s+\w+\s+in\s+(?:[^;"\\]|\\.)*?(?<![\w.-])old\-plan\-2024\.md(?:[^"\\]|\\.)*?\bdo\b(?:[^"\\]|\\.)*?\bcat\b'
---
