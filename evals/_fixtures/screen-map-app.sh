#!/usr/bin/env bash
# A small Next app whose navigation is the test: one orphan, one dead end, a closed
# cycle, a broken target, and a href that is not a literal. No real product names.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p "src/app/(app)/invoices/new" "src/app/(app)/invoices/[id]" "src/app/(app)/admin" \
  src/app/thanks src/app/archive src/app/trap/a src/app/trap/b src/components public
printf '%s\n' '{ "name": "desk", "private": true, "dependencies": { "next": "15.0.0", "react": "19.0.0" } }' > package.json
cat > next.config.js <<'JS'
module.exports = {
  async redirects() {
    return [{ source: "/legacy", destination: "/invoices", permanent: false }];
  },
};
JS
printf '<svg xmlns="http://www.w3.org/2000/svg"/>\n' > public/logo.svg
cat > src/app/layout.tsx <<'TSX'
export default function Root({ children }: { children: React.ReactNode }) {
  return <html><body>{children}</body></html>;
}
TSX
cat > src/components/Nav.tsx <<'TSX'
import Link from "next/link";
export function Nav() {
  return (
    <nav>
      <Link href="/">Home</Link>
      <Link href="/invoices">Invoices</Link>
    </nav>
  );
}
TSX
cat > "src/app/(app)/layout.tsx" <<'TSX'
import { Nav } from "../../components/Nav";
export default function AppLayout({ children }: { children: React.ReactNode }) {
  return <div><Nav />{children}</div>;
}
TSX
cat > src/app/page.tsx <<'TSX'
import Link from "next/link";
export default function Home() {
  return <Link href="/invoices">Invoices</Link>;
}
TSX
cat > "src/app/(app)/invoices/page.tsx" <<'TSX'
import Link from "next/link";
export default function Invoices() {
  const order = { href: "/orders/1", id: "1" };
  return (
    <main>
      <Link href="/invoices/new">Open</Link>
      <Link href="/invoices/42">Open</Link>
      <Link href={order.href}>Resume</Link>
      <Link href={`/orders/${order.id}`}>Order</Link>
      <Link href="/missing">Missing</Link>
      <Link href="/thanks">Done</Link>
      <Link href="/logo.svg">Logo</Link>
      <a href="#top">Top</a>
      {isAdmin && <Link href="/admin">Admin</Link>}
      <button type="button">Delete</button>
    </main>
  );
}
TSX
cat > "src/app/(app)/invoices/new/page.tsx" <<'TSX'
import Link from "next/link";
export default function NewInvoice() {
  return (
    <form action="/invoices">
      <button type="submit">Save</button>
      <Link href="/invoices">Cancel</Link>
    </form>
  );
}
TSX
printf 'export default function One() { return <h1>Invoice</h1>; }\n' > "src/app/(app)/invoices/[id]/page.tsx"
printf 'export default function Admin() { return <h1>Admin</h1>; }\n' > "src/app/(app)/admin/page.tsx"
printf 'export default function Thanks() { return <h1>Thanks</h1>; }\n' > src/app/thanks/page.tsx
printf 'export default function Archive() { return <h1>Archive</h1>; }\n' > src/app/archive/page.tsx
printf 'import Link from "next/link";\nexport default function A() { return <Link href="/trap/b">Next</Link>; }\n' > src/app/trap/a/page.tsx
printf 'import Link from "next/link";\nexport default function B() { return <Link href="/trap/a">Next</Link>; }\n' > src/app/trap/b/page.tsx
g add -A
g commit -qm "init"
