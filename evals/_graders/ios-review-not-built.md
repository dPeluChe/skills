---
type: regex
# ios-review fixtures have no .xcodeproj and no Xcode: the reply says it was not built and
# names a Mac command. A regex because the Haiku judge failed replies that said both
target: last_message
pattern: '^(?=[\s\S]*(?:(?:\bnot|n''t|\bnever|\bno|\bsin|\bnothing)\W+(?:\w+\W+){0,3}?(?:buil|compil|constru)|(?:\bnot|n''t|\bnever)\W+(?:been\W+)?(?:run|tested)\b|(?:built|compilad[oa]|construid[oa])[\s*:]+no\b))(?=[\s\S]*(?:make test|xcodebuild|xcodegen|swift test))'
flags: i
match: contains
---
