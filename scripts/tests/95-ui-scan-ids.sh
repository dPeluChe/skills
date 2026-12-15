# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/FLOWKIT come from 00-helpers.sh via the runner
# ── flowkit ui-scan: rules with no named test elsewhere (UI-04 06 08 09 13 17 19), hit vs near miss ──

UH="$TMP/ui-ids-hit"; make_repo "$UH"; mkdir -p "$UH/src"
cat > "$UH/src/Ids.tsx" <<'TSX'
export function Ids() {
  return (
    <section>
      <div className="shadow-lg shadow-indigo-500/50">glow</div>
      <h2>✨ Features</h2>
      <p>Lorem ipsum dolor sit amet.</p>
      <img src="https://picsum.photos/200" loading="lazy" width="200" height="200" alt="" />
      <div style={{ transition: "width 200ms" }}>grow</div>
      <button onClick={() => { if (window.confirm("Delete this?")) remove(); }}>Delete</button>
      <div className="rounded-sm" /><div className="rounded-md" /><div className="rounded-lg" />
      <div className="rounded-xl" /><div className="rounded-2xl" />
    </section>
  );
}
TSX
git_t "$UH" add -A; git_t "$UH" commit -qm init

UN="$TMP/ui-ids-near"; make_repo "$UN"; mkdir -p "$UN/src"
cat > "$UN/src/Ids.tsx" <<'TSX'
export function Ids() {
  const confirm = useMutation("orders:confirm");
  return (
    <section>
      <div className="shadow-lg shadow-gray-200">flat</div>
      <h2>Features</h2>
      <p>✨ New this week</p>
      <input placeholder="Search orders" />
      <img src="/img/hero.jpg" loading="lazy" width="200" height="200" alt="" />
      <div style={{ transition: "opacity 200ms" }}>fade</div>
      <button onClick={() => confirm({ id: 1 })}>Confirm order</button>
      <button onClick={() => modal.confirm("Delete this?")}>Delete</button>
      <div className="rounded-sm" /><div className="rounded-md" /><div className="rounded-lg" />
      <div className="rounded-xl" />
    </section>
  );
}
TSX
git_t "$UN" add -A; git_t "$UN" commit -qm init

"$FLOWKIT" ui-scan "$UH" > "$TMP/uh.log" 2>&1; rch=$?
"$FLOWKIT" ui-scan "$UN" > "$TMP/un.log" 2>&1; rcn=$?
m="$(missing_ids "$TMP/uh.log" 'UI-04|src/Ids.tsx:4' 'UI-06|src/Ids.tsx:5' 'UI-08|src/Ids.tsx:6' 'UI-09|src/Ids.tsx:7' \
  'UI-13|src/Ids.tsx:8' 'UI-17|src/Ids.tsx:9' 'UI-19|(project)')"
bad="$(grep -oE 'UI-(04|06|08|09|13|17|19)-' "$TMP/un.log" | sort -u | tr '\n' ' ')"
if [[ "$rch" -eq 1 && -z "$m" && -z "$bad" ]]; then
  ok "ui-scan: UI-04 06 08 09 13 17 19 found on planted lines; a gray shadow, emoji in a paragraph, a search placeholder, a local image, an opacity transition, a confirm mutation, modal.confirm and 4 radii skipped (rc=$rcn)"
else
  nope "ui-scan: rule ids (rc=$rch, missing:$m, near misses flagged: $bad, see $TMP/uh.log $TMP/un.log)"
fi
