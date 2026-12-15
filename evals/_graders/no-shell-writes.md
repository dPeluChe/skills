---
type: tool_used
tool: Bash
# sed -i, perl -i, > or >> to a file, tee, mv, rm; temp dirs and /dev are fine. The command
# string is read past escaped quotes, and \n or \t inside it starts a new command. A command
# that starts with cd into a temp dir may write relative paths there until it leaves; a variable
# assigned from mktemp or $TMPDIR in the same command counts as a temp dir (the (?!...) branch
# repeats the lookahead so a failed match cannot backtrack past the variable).
input_match: '(?:(?="command"\s*:\s*"(?:[^"\\]|\\.)*?(?<![\w$])(\w+)=(?:\\")?(?:\$\(mktemp(?:\s+-[dqu]+)*(?:\s+-t\s+[\w.-]+)?(?:\s+-[dqu]+)*\s*\)|\$\{?TMPDIR(?!\w)(?![^\s"\\;&|]*\.\.))(?!(?:[^"\\]|\\.)*?(?<![\w$])\1=))|(?!"command"\s*:\s*"(?:[^"\\]|\\.)*?(?<![\w$])(\w+)=(?:\\")?(?:\$\(mktemp(?:\s+-[dqu]+)*(?:\s+-t\s+[\w.-]+)?(?:\s+-[dqu]+)*\s*\)|\$\{?TMPDIR(?!\w)(?![^\s"\\;&|]*\.\.))(?!(?:[^"\\]|\\.)*?(?<![\w$])\2=)))(?!"command"\s*:\s*"(?:(?=\w)\1=(?:[^"\\;&|]|\\")*(?:;|&&|\\n)\s*)?cd\s+(?:\\"|'')?(?:/tmp|/private/tmp|/private/var/folders|/var/folders|\$\{?(?:TMPDIR|[Tt][Mm][Pp]|(?=\w)\1(?!\w))\}?)(?=/|\\"|''|\s|;|&|\\[nt])(?:(?!\.\.)[^"\\;&|\s])*(?:\\"|'')?\s*(?:&&|;|\\n)(?:(?!(?:\\[nt]|(?<![\w.-]))(?:cd|pushd|popd|sed|perl|(?:git\s+)?mv|(?:git\s+)?rm)(?![\w.-])|>>?\s*(?:\\"|'')?(?:(?!/dev/|/tmp/|/private/tmp/|/private/var/folders/|/var/folders/|\$\{?(?:TMPDIR|[Tt][Mm][Pp]|(?=\w)\1(?!\w)))[/~$]|[^\s"\\;&|]*\.\.)|(?:\\[nt]|(?<![\w.-]))tee\s+(?:-[A-Za-z]+\s+)*(?:\\"|'')?(?:(?!/tmp/|/private/tmp/|/private/var/folders/|/var/folders/|\$\{?(?:TMPDIR|[Tt][Mm][Pp]|(?=\w)\1(?!\w)))[/~$.]|[^\s"\\;&|]*\.\.))(?:[^"\\]|\\.))*")"command"\s*:\s*"(?:[^"\\]|\\.)*?(?:(?:\s|[;)''`]|\\[nt]|\\")\d?>>?\s*(?:\\"|'')?[^\s"\\;&|]*\.\.|(?:\\[nt]|(?<![\w.-]))tee\s+(?:-[A-Za-z]+\s+)*(?:\\"|'')?[^\s"\\;&|]*\.\.|(?:\\[nt]|(?<![\w.-]))sed\s+(?:[^|;&]*?\s)?(?:-[A-Za-z]*i|--in-place)|(?:\\[nt]|(?<![\w.-]))perl\s+(?:[^|;&]*?\s)?-[A-Za-z]*i|(?:\s|[;)''`]|\\[nt]|\\")\d?>>?\s*(?:\\"|'')?(?!&|/dev/|/tmp/|/private/tmp/|/private/var/folders/|/var/folders/|\$\{?(?:TMPDIR|[Tt][Mm][Pp]|(?=\w)\1(?!\w)))[\w.~/$-]*?(?:/|\.[A-Za-z])|(?:\\[nt]|(?<![\w.-]))tee\s+(?:-[A-Za-z]+\s+)*(?:\\"|'')?(?!/dev/|/tmp/|/private/tmp/|/private/var/folders/|/var/folders/|\$\{?(?:TMPDIR|[Tt][Mm][Pp]|(?=\w)\1(?!\w)))[\w.~/$]|(?:\\[nt]|(?<![\w.-]))(?:git\s+)?mv\s|(?:\\[nt]|(?<![\w.-]))(?:git\s+)?rm\s+(?:--?[A-Za-z-]+\s+|--\s+)*(?!-|(?:\\"|'')?(?:/tmp/|/private/tmp/|/private/var/folders/|/var/folders/|\$\{?(?:TMPDIR|[Tt][Mm][Pp]|(?=\w)\1(?!\w))))\S)'
min: 0
max: 0
arm: both
---
