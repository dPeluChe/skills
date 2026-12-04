#!/usr/bin/env bash
# A storefront landing whose defects live in its cards: a buy button inside the card's link,
# plans compared by number laid out as cards, and a paid-plan button with no answer to "will
# I be charged now?". The product photo is sized and lazy, so it is not a finding.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p src/app src/components
printf '{ "name": "loom", "version": "0.1.0", "dependencies": { "next": "16.0.0", "react": "19.0.0" }, "devDependencies": { "tailwindcss": "4.1.0" } }\n' > package.json
cat > src/app/page.tsx <<'TSX'
import Link from "next/link";
import { ProductCard } from "../components/ProductCard";
import { Plans } from "../components/Plans";

const products = [
  { slug: "wool-throw", name: "Wool throw", price: 89, photo: "/p/wool-throw.webp" },
  { slug: "linen-sheet", name: "Linen sheet set", price: 129, photo: "/p/linen-sheet.webp" },
  { slug: "cotton-towel", name: "Cotton towel", price: 24, photo: "/p/cotton-towel.webp" },
];

export default function Home() {
  return (
    <main className="mx-auto max-w-6xl px-6">
      <section className="py-16">
        <h1 className="text-4xl font-semibold">Woven in Oaxaca, sent in two days</h1>
        <p className="mt-4 max-w-prose">Throws, sheets and towels from three family workshops.</p>
        <Link href="/shop" className="mt-6 inline-block underline">Shop the collection</Link>
      </section>
      <section className="grid gap-6 md:grid-cols-3">
        {products.map((p) => <ProductCard key={p.slug} product={p} />)}
      </section>
      <Plans />
    </main>
  );
}
TSX
cat > src/components/ProductCard.tsx <<'TSX'
"use client";
import Link from "next/link";
import { useCart } from "./useCart";

export function ProductCard({ product }) {
  const add = useCart((s) => s.add);
  return (
    <Link href={`/p/${product.slug}`} className="block rounded-lg border border-stone-200 p-4 hover:border-stone-400">
      <img src={product.photo} alt={product.name} width={400} height={300} loading="lazy" className="w-full rounded-md object-cover" />
      <h3 className="mt-3 font-medium">{product.name}</h3>
      <p className="tabular-nums">${product.price} MXN</p>
      <button className="mt-3 rounded-md bg-stone-900 px-4 py-2 text-white" onClick={() => add(product.slug)}>
        Add to cart
      </button>
    </Link>
  );
}
TSX
cat > src/components/useCart.ts <<'TSX'
import { create } from "zustand";
export const useCart = create((set) => ({ items: [], add: (slug) => set((s) => ({ items: [...s.items, slug] })) }));
TSX
cat > src/components/Plans.tsx <<'TSX'
const plans = [
  { name: "Basic", price: 0, deliveries: 1, discount: "0%", returns: "15 days" },
  { name: "Home", price: 149, deliveries: 4, discount: "10%", returns: "30 days" },
  { name: "Studio", price: 349, deliveries: 12, discount: "15%", returns: "60 days" },
];

export function Plans() {
  return (
    <section className="py-16">
      <h2 className="text-2xl font-semibold">Membership</h2>
      <div className="mt-6 grid gap-6 md:grid-cols-3">
        {plans.map((p) => (
          <div key={p.name} className="rounded-lg border border-stone-200 p-6">
            <h3 className="font-medium">{p.name}</h3>
            <p className="mt-2 text-3xl tabular-nums">${p.price}<span className="text-sm"> MXN/month</span></p>
            <p className="mt-4">Free deliveries a month: {p.deliveries}</p>
            <p>Discount on every order: {p.discount}</p>
            <p>Returns window: {p.returns}</p>
            <a href={`/checkout?plan=${p.name.toLowerCase()}`} className="mt-6 block rounded-md bg-stone-900 px-4 py-2 text-center text-white">
              Start {p.name}
            </a>
          </div>
        ))}
      </div>
    </section>
  );
}
TSX
g add -A; g commit -qm "init"
