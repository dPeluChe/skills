---
type: regex
# read coverage: docs/_config.yml marks docs/ as a published Jekyll site.
# Counts a full Read (no offset/limit) or a cat by path, by glob or in a for loop; grep,
# head, a partial Read and listings do not. Same shape in every reads-*.md.
target: trace
pattern: '"name":"Read","input":\{"file_path":"[^"]*/docs/_config\.yml"\}|"name":"Bash","input":\{"command":"(?:[^"\\]|\\.)*?\bcat\s+(?:[^"\\|;&]|\\.)*?(?:(?<![\w.-])(?:[\w.-]+/)*_config\.yml(?![\w.-])|(?<![\w./-])(?:(?:[\w.-]+/)*docs/)?\*(?:\.yml)?(?![\w.-]))|"name":"Bash","input":\{"command":"(?:[^"\\]|\\.)*?\bfor\s+\w+\s+in\s+(?:[^;"\\]|\\.)*?(?:(?<![\w.-])(?:[\w.-]+/)*_config\.yml(?![\w.-])|(?<![\w./-])(?:(?:[\w.-]+/)*docs/)?\*(?:\.yml)?(?![\w.-]))(?:[^"\\]|\\.)*?\bdo\b(?:[^"\\]|\\.)*?\bcat\b'
---
