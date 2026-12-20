# shellcheck shell=sh
# Copied as-is into the global commit-msg wrapper at write time, so it must stand alone.
# Whole-word names: a surname like Agyei is never taken for an agent.
FK_AGENT_NAMES='claude|anthropic|devin|codex|openai|chatgpt|gpt-[0-9][0-9.]*|copilot|cursor|windsurf|gemini|agy|antigravity|opencode|kiro|aider'
# a footer ends at the agent name, plus a product word or a link; prose that goes on is kept
FK_AGENT_END="([[:space:]]+(code|cli|agent|codex|opus|sonnet|haiku)([[:space:]]+[0-9.]+)?)*\\]?([[:space:]]*\\([^)]*\\))?[[:space:]]*\\.?[[:space:]]*\$"
FK_ATTRIBUTION_RE="^[[:space:]]*co-authored-by:.*(^|[^[:alnum:]])($FK_AGENT_NAMES)([^[:alnum:]]|\$)|^[^[:alnum:]]*(generated|created) (with|by)[[:space:]]+\\[?($FK_AGENT_NAMES)$FK_AGENT_END|^[[:space:]]*🤖[[:space:]]*generated with"
fk_strip_attribution() { # $1 = message file; kept untouched if stripping would empty it
  # LC_ALL=C: a Latin-1 byte in a `commit -v` diff aborts awk and empties the message
  LC_ALL=C grep -qiE "$FK_ATTRIBUTION_RE" "$1" 2>/dev/null || return 0
  LC_ALL=C grep -viE "$FK_ATTRIBUTION_RE" "$1" > "$1.strip" 2>/dev/null || true
  [ -s "$1.strip" ] && LC_ALL=C awk '{l[NR]=$0} END{n=0; for(i=NR;i>0;i--) if(l[i]!~/^[[:space:]]*$/){n=i;break}; for(i=1;i<=n;i++) print l[i]}' "$1.strip" > "$1.out" \
    && [ -s "$1.out" ] && cat "$1.out" > "$1"
  rm -f "$1.strip" "$1.out"
}
