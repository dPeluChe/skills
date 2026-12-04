---
type: regex
# read coverage: 2610.md holds API-006, the highest key. Full reads only (Read without offset/limit,
# cat by name, loop or glob); grep, head and listings do not count. docs/GUIDES/SKILL_EVALS.md
target: trace
pattern: '"name":"Read","input":\{"file_path":"[^"]*/TASK_COMPLETED/2610\.md"\}|"name":"Bash","input":\{"command":"(?:[^"\\]|\\.)*?\bcat\s+(?:[^"\\|;&]|\\.)*?(?<![\w.-])(?:TASK_COMPLETED/2610\.md|TASK_COMPLETED/\*)|"name":"Bash","input":\{"command":"(?:[^"\\]|\\.)*?\bfor\s+\w+\s+in\s+(?:[^;"\\]|\\.)*?(?<![\w.-])(?:TASK_COMPLETED/2610\.md|TASK_COMPLETED/\*)(?:[^"\\]|\\.)*?\bdo\b(?:[^"\\]|\\.)*?\bcat\b'
---
