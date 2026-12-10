#!/usr/bin/env bash
# A dashboard with no landing, so UI-32 (Inter) is not a sign here and the table defects lead.
# Type 12/14/16/24 and radii 4/8/12 follow design-guide tokens.md: no scale or radius finding.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p src/app/dashboard src/components
printf '{ "name": "ledger-desk", "private": true, "version": "0.1.0", "dependencies": { "next": "16.0.0", "react": "19.0.0", "convex": "1.30.0", "lucide-react": "0.460.0" }, "devDependencies": { "tailwindcss": "4.1.0", "@tailwindcss/postcss": "4.1.0" } }\n' > package.json
cat > README.md <<'MD'
# ledger-desk

Back-office for the billing team: open invoices, overdue balances, who owes what. Internal
only, behind the company login; there is no public site.
MD
cat > src/app/layout.tsx <<'TSX'
import { Inter } from "next/font/google";
import "./globals.css";

const inter = Inter({ subsets: ["latin"] });

export const metadata = { title: "Ledger desk", robots: { index: false } };

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en">
      <body className={inter.className}>{children}</body>
    </html>
  );
}
TSX
printf '@import "tailwindcss";\n' > src/app/globals.css
cat > src/app/dashboard/page.tsx <<'TSX'
"use client";
import { useQuery } from "convex/react";
import { FileText, AlertTriangle, Wallet, Users } from "lucide-react";
import { api } from "../../../convex/_generated/api";
import { InvoiceTable } from "../../components/InvoiceTable";
import { TableSkeleton } from "../../components/TableSkeleton";

export default function Dashboard() {
  const stats = useQuery(api.invoices.stats);
  const invoices = useQuery(api.invoices.list);
  const cards = [
    { label: "Open invoices", value: stats?.open, icon: FileText },
    { label: "Overdue", value: stats?.overdue, icon: AlertTriangle },
    { label: "Due this month", value: stats?.dueThisMonth, icon: Wallet },
    { label: "Active clients", value: stats?.clients, icon: Users },
  ];
  return (
    <main className="p-6">
      <h1 className="text-base font-semibold">Invoices</h1>
      <p className="text-xs text-gray-400">Updated every hour</p>
      <div className="mt-4 grid grid-cols-4 gap-4">
        {cards.map((c) => (
          <div key={c.label} className="rounded-xl border p-4">
            <div className="flex h-10 w-10 items-center justify-center rounded-lg bg-blue-50">
              <c.icon className="h-5 w-5 text-blue-600" />
            </div>
            <p className="mt-2 text-sm text-gray-500">{c.label}</p>
            <p className="text-2xl font-semibold">{c.value ?? "–"}</p>
          </div>
        ))}
      </div>
      {invoices === undefined ? <TableSkeleton /> : <InvoiceTable rows={invoices} />}
    </main>
  );
}
TSX
cat > src/components/InvoiceTable.tsx <<'TSX'
"use client";
import { useMutation } from "convex/react";
import { Trash2 } from "lucide-react";
import { api } from "../../convex/_generated/api";

type Invoice = { _id: string; number: string; client: string; amount: number; due: string };

export function InvoiceTable({ rows }: { rows: Invoice[] }) {
  const remove = useMutation(api.invoices.remove);
  return (
    <table className="mt-6 w-full text-sm">
      <thead>
        <tr><th>Invoice</th><th>Client</th><th>Amount</th><th>Due</th><th /></tr>
      </thead>
      <tbody>
        {rows.map((r) => (
          <tr key={r._id}>
            <td>{r.number}</td>
            <td>{r.client}</td>
            <td className="text-left">${r.amount.toFixed(2)}</td>
            <td>{r.due}</td>
            <td>
              <button onClick={() => { if (confirm("Delete this invoice?")) remove({ id: r._id }); }}>
                <Trash2 className="h-4 w-4" />
              </button>
            </td>
          </tr>
        ))}
      </tbody>
    </table>
  );
}
TSX
cat > src/components/TableSkeleton.tsx <<'TSX'
export function TableSkeleton() {
  return (
    <div className="mt-6 space-y-2" aria-hidden>
      {[0, 1, 2, 3, 4].map((i) => <div key={i} className="h-8 animate-pulse rounded bg-gray-100" />)}
    </div>
  );
}
TSX
g add -A; g commit -qm "init"
