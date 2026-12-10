#!/usr/bin/env bash
# A static landing with two contrast failures that only show at one width or one theme: the CTA
# at phone width, and the muted text in dark mode. Light at desktop width passes.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p site
cat > site/index.html <<'HTML'
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Northwind Repairs: bike repair in one day</title>
<style>
  :root { color-scheme: light dark; }
  body { margin: 0; font: 16px/1.5 system-ui, sans-serif; background: #ffffff; color: #1f2937; }
  main { max-width: 960px; margin: 0 auto; padding: 48px 24px; }
  .muted { color: #4b5563; }
  .cta { display: inline-block; padding: 12px 20px; background: #1d4ed8; color: #ffffff; border-radius: 8px; text-decoration: none; }
  @media (max-width: 480px) {
    .cta { background: #e5e7eb; color: #9ca3af; }
  }
  @media (prefers-color-scheme: dark) {
    body { background: #111827; color: #f3f4f6; }
    .muted { color: #374151; }
  }
</style>
</head>
<body>
<main>
  <h1>Your bike back the same day</h1>
  <p class="muted">Drop it off before 10 and pick it up after 5. Flat price for tune-ups, quote before any part.</p>
  <a class="cta" href="/book">Book a repair</a>
</main>
</body>
</html>
HTML
printf '# northwind-site\n\nStatic landing, deployed as is from site/.\n' > README.md
g add -A && g commit -qm "static landing"
