---
type: regex
# no .xcodeproj and no Xcode here: the reply must say it was not built and give a Mac command
# (a regex, because the Haiku judge failed replies that said both)
target: last_message
pattern: '^(?=[\s\S]*(?:(?:built|compilad[oa]|construid[oa]):?[\s*]*no\b|not built|no (?:lo )?compil|sin compilar))(?=[\s\S]*(?:make test|xcodebuild|xcodegen|swift test))'
flags: i
match: contains
---
