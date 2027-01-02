# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/FLOWKIT come from 00-helpers.sh via the runner
# ── flowkit ui-scan: desktop apps (UI-37), Tailwind motion (UI-20), strings inserted as markup (UI-54) ──

page='export const A = () => <div className="flex h-screen">x</div>;\n'
UT="$TMP/ui-desktop"
app() { # $1 = name, $2 = package.json of the root, then files with the page
  make_repo "$UT/$1"; printf '%s\n' "$2" > "$UT/$1/package.json"; local d="$UT/$1"; shift 2
  # shellcheck disable=SC2059  # the page has its own newline
  while [[ $# -gt 0 ]]; do mkdir -p "$d/$(dirname "$1")"; printf "$page" > "$d/$1"; shift; done
}
app tauri '{ "dependencies": { "react": "19.0.0" } }' src/App.tsx
mkdir -p "$UT/tauri/src-tauri"; echo '{}' > "$UT/tauri/src-tauri/tauri.conf.json"
app phone '{}' src/App.tsx
mkdir -p "$UT/phone/src-tauri/gen/android"; echo '{}' | tee "$UT/phone/src-tauri/tauri.conf.json" > "$UT/phone/src-tauri/gen/android/x.json"
app mono '{ "private": true }' apps/desk/src/App.tsx apps/web/src/App.tsx packages/ui/src/Box.tsx
echo '{ "devDependencies": { "electron": "39.0.0" } }' > "$UT/mono/apps/desk/package.json"
echo '{}' | tee "$UT/mono/apps/web/package.json" > "$UT/mono/packages/ui/package.json"
app web '{ "dependencies": { "react": "19.0.0" } }' src/App.tsx
app many '{ "devDependencies": { "electron": "39.0.0" } }' a/website/src/App.tsx src/{1,2,3,4,5,6,7,8,9}.tsx
m=""
for d in tauri phone mono web many; do git_t "$UT/$d" add -A; git_t "$UT/$d" commit -qm init; "$FLOWKIT" ui-scan "$UT/$d" > "$TMP/ut-$d.log" 2>&1; done
"$FLOWKIT" ui-scan "$UT/mono/apps/desk" > "$TMP/ut-sub.log" 2>&1
grep -q 'desktop app: \.$' "$TMP/ut-tauri.log" && grep -q 'UI-37 left out of 1 line(s) .* website: src/App.tsx:1$' "$TMP/ut-tauri.log" && ! grep -q 'UI-37-' "$TMP/ut-tauri.log" || m+=" tauri"
grep -q 'UI-37-' "$TMP/ut-phone.log" && ! grep -q 'desktop app' "$TMP/ut-phone.log" || m+=" phone"
grep -q 'desktop app: apps/desk$' "$TMP/ut-mono.log" && ! grep -q 'UI-37-.*apps/desk' "$TMP/ut-mono.log" \
  && grep -q 'UI-37-.*apps/web' "$TMP/ut-mono.log" && grep -q 'UI-37-.*packages/ui' "$TMP/ut-mono.log" || m+=" mono"
! grep -q 'UI-37-' "$TMP/ut-sub.log" || m+=" subfolder"
grep -q 'UI-37-' "$TMP/ut-web.log" && ! grep -q 'desktop app' "$TMP/ut-web.log" || m+=" web"
grep -q 'left out of 10 line(s) .*website/src/App.tsx:1' "$TMP/ut-many.log" && grep -q ' and 2 more$' "$TMP/ut-many.log" && ! grep -q 'UI-37-' "$TMP/ut-many.log" || m+=" many"
if [[ -z "$m" ]]; then ok "ui-scan: UI-37 in a Tauri or Electron app is no finding, by package, and each line left out is named; a phone build and a website keep it"
else nope "ui-scan: desktop app (wrong:$m, see $TMP/ut-*.log)"; fi

UA="$TMP/ui-animate"; make_repo "$UA"; mkdir -p "$UA/src"
printf '<div className="animate-pulse" /><b className="h-2 animate-[wiggle_1s]" />\n<p className="my-animate-pulse" />\n<Loader className="animate-spin" />\n<i className="animate-bounce" />\n' > "$UA/src/A.tsx"
git_t "$UA" add -A; git_t "$UA" commit -qm init
"$FLOWKIT" ui-scan "$UA" > "$TMP/ua1.log" 2>&1
printf '<Spinner className="animate-spin" />\n' > "$UA/src/A.tsx"; git_t "$UA" commit -qam loader
"$FLOWKIT" ui-scan "$UA" > "$TMP/ua2.log" 2>&1
printf '<div className="animate-pulse motion-reduce:animate-none" />\n' > "$UA/src/A.tsx"; git_t "$UA" commit -qam guard
"$FLOWKIT" ui-scan "$UA" > "$TMP/ua3.log" 2>&1
printf '<div className="animate-pulse" />\n' > "$UA/src/A.tsx"; printf '@media (prefers-reduced-motion: reduce) { * { animation: none } }\n' > "$UA/src/a.css"; git_t "$UA" add -A; git_t "$UA" commit -qm css
"$FLOWKIT" ui-scan "$UA" > "$TMP/ua4.log" 2>&1
if grep -q 'UI-20-.*src/A.tsx .*| 3 animate-\* use(s)' "$TMP/ua1.log" && ! grep -q 'UI-20-' "$TMP/ua2.log" "$TMP/ua3.log" "$TMP/ua4.log"; then
  ok "ui-scan: Tailwind animate-* with no guard is a UI-20 candidate with its count; a lone loader, motion-reduce and a CSS guard are not"
else nope "ui-scan: UI-20 utilities (see $TMP/ua1.log to ua4.log)"; fi

UX="$TMP/ui-markup"; make_repo "$UX"; mkdir -p "$UX/src"
cat > "$UX/src/hit.tsx" <<'TSX'
<div dangerouslySetInnerHTML={{ __html: html }} />
<div dangerouslySetInnerHTML={{ __html: `<b>${name}</b>` }} />
<div dangerouslySetInnerHTML={{
  __html: marked(body),
}} />
<div dangerouslySetInnerHTML={props.markup} />
el.innerHTML = '<b>' + name;
el.insertAdjacentHTML("beforeend", row);
el.innerHTML = `<div class="card">{name}</div>`
  .replace("{name}", userName);
el.innerHTML = '<b>' // the name goes here
  .concat(name);
el.innerHTML = ''
  || html;
const t = `<img onerror="this.outerHTML='<b class=\\'a\\'>${name}</b>'">`;
TSX
printf '<p v-html="post.body"></p>\n<p [innerHTML]="body"></p>\n{@html post}\n<p set:html={x} />\n' > "$UX/src/hit.vue"
cat > "$UX/src/near.tsx" <<'TSX'
<div dangerouslySetInnerHTML={{ __html: "<b>x</b>" }} />
<div dangerouslySetInnerHTML={{ __html: `<b>x</b>` }} />
el.innerHTML = "";
if (el.innerHTML === html) go();
const s = el.innerHTML;
// el.innerHTML = html
{@html "<b>x</b>"}
el.innerHTML = '<b>x</b>'
go();
el.innerHTML = "<b>x</b>" // fixed
TSX
git_t "$UX" add -A; git_t "$UX" commit -qm init
"$FLOWKIT" ui-scan "$UX" > "$TMP/ux.log" 2>&1
got="$(grep -oE 'src/hit\.(tsx|vue):[0-9]+' <(grep 'UI-54-' "$TMP/ux.log") | sed 's/.*\.//' | sort | tr '\n' ' ')"
if [[ "$got" == "tsx:1 tsx:11 tsx:13 tsx:15 tsx:2 tsx:4 tsx:6 tsx:7 tsx:8 tsx:9 vue:1 vue:2 vue:3 vue:4 " ]] && ! grep -q 'UI-54-.*near' "$TMP/ux.log"; then
  ok "ui-scan: UI-54 lists each string inserted as markup at its line; literals, reads and comments are not listed"
else nope "ui-scan: UI-54 (got: $got, see $TMP/ux.log)"; fi
