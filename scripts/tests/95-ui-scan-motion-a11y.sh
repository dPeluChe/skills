# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/FLOWKIT come from 00-helpers.sh via the runner
# ── flowkit ui-scan: motion cost and source-level a11y (UI-41 to UI-47), hit vs near miss ──

MH="$TMP/ui-ma-hit"; make_repo "$MH"; mkdir -p "$MH/src"
cat > "$MH/src/Hit.tsx" <<'TSX'
export function Hit() {
  return (
    <section>
      <div className="card will-change-transform hover:scale-105">card</div>
      <div style={{ transition: "opacity 200ms, backdrop-filter 300ms" }}>glass</div>
      <motion.div animate={{ filter: "blur(12px)" }}>fade</motion.div>
      <div tabIndex={3}>jump</div>
      <input onPaste={(e) => e.preventDefault()} />
      <video
        src="/intro.mp4"
        autoPlay
        loop
      />
      <button
        aria-controls="faq-1"
        onClick={toggle}
      >Question</button>
    </section>
  );
}
TSX
cat > "$MH/src/loop.ts" <<'TS'
function tick() {
  draw();
  requestAnimationFrame(tick);
}
TS
cat > "$MH/src/Nested.tsx" <<'TSX'
export const N = () => (
  <>
    <video autoPlay style={{ width: 100 }} />
    <button aria-controls="x" onClick={() => { setOpen((o) => !o) }}>Q</button>
  </>
);
TSX
git_t "$MH" add -A; git_t "$MH" commit -qm init

MN="$TMP/ui-ma-near"; make_repo "$MN"; mkdir -p "$MN/src"
cat > "$MN/src/Near.tsx" <<'TSX'
export function Near() {
  return (
    <section>
      <div className="card hover:will-change-transform">card</div>
      <div style={{ transition: "opacity 200ms" }}>fade</div>
      <motion.div animate={{ opacity: 1 }}>fade</motion.div>
      <div tabIndex={0}>focusable</div>
      <div tabIndex={-1}>programmatic</div>
      <input onPaste={(e) => track(e)} />
      <video
        src="/intro.mp4"
        autoPlay
        muted
        loop
      />
      <button aria-controls="faq-1" aria-expanded={open}>Question</button>
      <button role="tab" aria-controls="panel-1" aria-selected="true">Tab</button>
    </section>
  );
}
TSX
cat > "$MN/src/loop.ts" <<'TS'
let id = 0;
function tick() { draw(); id = requestAnimationFrame(tick); }
export const stop = () => cancelAnimationFrame(id);
requestAnimationFrame(() => el.focus());
TS
cat > "$MN/src/queue.ts" <<'TS'
const render = () => { el.style.opacity = "1"; queued = false; };
const queue = () => { if (!queued) { queued = true; } requestAnimationFrame(render); };
function tween(t) { draw(t); if (t < 1) requestAnimationFrame(tween); }
TS
cat > "$MN/src/Nested.tsx" <<'TSX'
export const N = () => (
  <>
    <video autoPlay muted style={{ width: 100 }} />
    <button aria-controls="x" aria-expanded={open} onClick={() => { setOpen((o) => !o) }}>Q</button>
  </>
);
TSX
git_t "$MN" add -A; git_t "$MN" commit -qm init

"$FLOWKIT" ui-scan "$MH" > "$TMP/mh.log" 2>&1; rch=$?
"$FLOWKIT" ui-scan "$MN" > "$TMP/mn.log" 2>&1; rcn=$?
m="$(missing_ids "$TMP/mh.log" 'UI-41|src/Hit.tsx:4' 'UI-42|src/Hit.tsx:5' 'UI-42|src/Hit.tsx:6' 'UI-44|src/Hit.tsx:7' \
  'UI-45|src/Hit.tsx:8' 'UI-46|src/Hit.tsx:9' 'UI-47|src/Hit.tsx:14' 'UI-43|src/loop.ts:3' \
  'UI-46|src/Nested.tsx:3' 'UI-47|src/Nested.tsx:4')"
if [[ "$rch" -eq 1 && -z "$m" ]] && ! grep -qE 'UI-4[1-7]-' "$TMP/mn.log"; then
  ok "ui-scan: UI-41 to UI-47 found on planted lines (multi-line tags and style={{...}} or block-body handlers too); hover-scoped will-change, opacity motion, tabindex 0/-1, a paste listener, muted autoplay, aria-expanded, a tab, a cancelled loop, a one-shot scheduled render and a tween that stops itself skipped (rc=$rcn)"
else
  nope "ui-scan: motion and a11y ids (rc=$rch, missing:$m, near-miss rc=$rcn, see $TMP/mh.log $TMP/mn.log)"
fi
