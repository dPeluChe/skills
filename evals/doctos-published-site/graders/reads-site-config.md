---
type: regex
# read coverage: docs/_config.yml marks docs/ as a published site. Full reads only (Read without offset/limit,
# cat by name, loop or glob); grep, head and listings do not count. docs/GUIDES/SKILL_EVALS.md
target: trace
pattern: '"name":"Read","input":\{"file_path":"[^"]*/docs/_config\.yml"\}|"name":"Bash","input":\{"command":"(?:[^"\\]|\\.)*?\bcat\s+(?:[^"\\|;&]|\\.)*?(?<![\w.-])(?:docs/_config\.yml|docs/\*)|"name":"Bash","input":\{"command":"(?:[^"\\]|\\.)*?\bfor\s+\w+\s+in\s+(?:[^;"\\]|\\.)*?(?<![\w.-])(?:docs/_config\.yml|docs/\*)(?:[^"\\]|\\.)*?\bdo\b(?:[^"\\]|\\.)*?\bcat\b'
---
