# shellcheck shell=sh
# Copied as-is into the global commit-msg wrapper at write time, so it must stand alone.
# Whole-word names: a surname like Agyei is never taken for an agent.
FK_AGENT_NAMES='claude|anthropic|devin|codex|openai|chatgpt|gpt-[0-9][0-9.]*|copilot|cursor|windsurf|gemini|agy|antigravity|opencode|kiro|aider'
FK_ATTRIBUTION_RE="^[[:space:]]*(co-authored-by:.*(^|[^[:alnum:]])($FK_AGENT_NAMES)([^[:alnum:]]|\$)|(.*[[:space:]])?generated with[[:space:]]+\\[?($FK_AGENT_NAMES)([^[:alnum:]]|\$)|created (by|with)[[:space:]]+\\[?($FK_AGENT_NAMES)([^[:alnum:]]|\$))|🤖.*generated with"
fk_strip_attribution() { # $1 = message file; kept untouched if stripping would empty it
  grep -qiE "$FK_ATTRIBUTION_RE" "$1" 2>/dev/null || return 0
  grep -viE "$FK_ATTRIBUTION_RE" "$1" > "$1.strip" 2>/dev/null || true
  [ -s "$1.strip" ] && awk '{l[NR]=$0} END{n=0; for(i=NR;i>0;i--) if(l[i]!~/^[[:space:]]*$/){n=i;break}; for(i=1;i<=n;i++) print l[i]}' "$1.strip" > "$1"
  rm -f "$1.strip"
}
