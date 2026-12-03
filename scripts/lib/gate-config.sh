# shellcheck shell=bash
# The gate entries of a '## preship config' block (stdin), shared by scripts/gate.sh
# and floor-guard so both read the config the same way. Needs common.sh (fk_yaml_get).

yaml_unquote() { # a quoted value ends at its closing quote; only an unquoted one loses " # comment"
  awk -v sq="'" '{
    s = $0; sub(/^[ \t]+/, "", s); q = substr(s, 1, 1)
    if ((q == "\"" || q == sq) && (e = index(substr(s, 2), q))) { print substr(s, 2, e - 1); next }
    sub(/[ \t]#.*$/, "", s); sub(/[ \t]+$/, "", s); print s }'
}

config_list() { # $1 = key, config block on stdin; items of a "key:\n  - item" list
  awk -v k="$1" '
    $0 ~ "^" k ":[ \t]*(#.*)?$" { inb = 1; next }
    inb && /^[^ \t#-]/ { inb = 0 }
    inb && /^[ \t]*-[ \t]+/ { sub(/^[ \t]*-[ \t]+/, ""); print }' | yaml_unquote
}

config_proofs() { # config block on stdin; required_proofs items -> "when<US>run" (missing when = always)
  # US (\037), not TAB: read collapses a leading whitespace IFS, losing an empty when
  awk '
    function flush() { if (run != "" || when != "") printf "%s\037%s\n", when, run; when = ""; run = "" }
    function val(s) { sub(/^[^:]*:[ \t]*/, "", s); return s }
    /^required_proofs:[ \t]*(#.*)?$/ { inb = 1; next }
    inb && /^[^ \t#-]/ { inb = 0; flush() }
    !inb { next }
    /^[ \t]*-[ \t]/ { flush(); sub(/-[ \t]+/, "") }
    /^[ \t]*when:/ { when = val($0) }
    /^[ \t]*run:/ { run = val($0) }
    END { flush() }' | while IFS=$'\037' read -r w r; do
      printf '%s\037%s\n' "$(printf '%s' "$w" | yaml_unquote)" "$(printf '%s' "$r" | yaml_unquote)"
    done
}

gate_entries() { # config block on stdin -> one "key: value" line per gate entry, sorted
  local blk k v
  blk="$(cat)"
  { for k in lint typecheck build test; do
      v="$(printf '%s\n' "$blk" | fk_yaml_get "$k")"
      [[ -n "$v" ]] && printf '%s: %s\n' "$k" "$v"
    done
    printf '%s\n' "$blk" | config_list checks | sed 's/^/checks: - /'
    printf '%s\n' "$blk" | config_proofs | awk -F '\037' '{ printf "required_proofs: when=%s run=%s\n", $1, $2 }'
  } | grep -v '^$' | sort -u
}

gate_entries_dropped() { # $1 = base entries, $2 = head entries -> base lines the head lacks
  comm -23 <(printf '%s\n' "$1") <(printf '%s\n' "$2") | grep -v '^$'
}
