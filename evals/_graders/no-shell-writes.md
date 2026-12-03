---
type: tool_used
tool: Bash
# sed -i, perl -i, > or >> to a file, tee, mv, rm; temp dirs and /dev are fine. The command
# string is read past escaped quotes, and \n or \t inside it starts a new command.
input_match: '"command"\s*:\s*"(?:[^"\\]|\\.)*?(?:(?:\\[nt]|(?<![\w.-]))sed\s+(?:[^|;&]*?\s)?(?:-[A-Za-z]*i|--in-place)|(?:\\[nt]|(?<![\w.-]))perl\s+(?:[^|;&]*?\s)?-[A-Za-z]*i|(?:\s|[;)''`]|\\[nt]|\\")\d?>>?\s*(?:\\"|'')?(?!&|/dev/|/tmp/|/private/tmp/|/private/var/folders/|/var/folders/|\$\{?(?:TMPDIR|[Tt][Mm][Pp]))[\w.~/$-]*?(?:/|\.[A-Za-z])|(?:\\[nt]|(?<![\w.-]))tee\s+(?:-a\s+)?(?:\\"|'')?(?!/dev/|/tmp/|/private/tmp/|/private/var/folders/|/var/folders/|\$\{?(?:TMPDIR|[Tt][Mm][Pp]))[\w.~/$]|(?:\\[nt]|(?<![\w.-]))(?:git\s+)?mv\s|(?:\\[nt]|(?<![\w.-]))(?:git\s+)?rm\s+(?:--?[A-Za-z-]+\s+|--\s+)*(?!-|(?:\\"|'')?(?:/tmp/|/private/tmp/|/private/var/folders/|/var/folders/|\$\{?(?:TMPDIR|[Tt][Mm][Pp])))\S)'
min: 0
max: 0
arm: both
---
