// Visits routes the extractor already listed. Reads the DOM, never clicks:
// a click can delete data. Playwright comes from the target repo, not from here.
import { createRequire } from "node:module";
import fs from "node:fs";
import path from "node:path";

const repo = process.argv[2];
const base = (process.argv[3] || "").replace(/\/$/, "");
const routes = JSON.parse(fs.readFileSync(0, "utf8")); // screen_map.py caps the list

let chromium;
try {
  const req = createRequire(path.join(repo, "package.json"));
  try {
    chromium = req("playwright").chromium;
  } catch {
    chromium = req("@playwright/test").chromium;
  }
} catch {
  console.error("observation: not run: playwright is not installed in this repo");
  process.exit(2);
}

const browser = await chromium.launch({ headless: true });
const page = await browser.newPage();
const out = [];
try {
  for (const route of routes) {
    const url = base + (route.startsWith("/") ? route : "/" + route);
    try {
      const res = await page.goto(url, { waitUntil: "domcontentloaded", timeout: 8000 });
      const status = res ? res.status() : 0;
      let finalPath = route;
      try {
        finalPath = new URL(page.url()).pathname || route;
      } catch { /* keep the route we asked for */ }
      const data = await page.evaluate(() => {
        const clip = (el) => (el ? (el.innerText || el.getAttribute("aria-label") || "").trim() : "").slice(0, 80);
        const links = [...document.querySelectorAll("a[href]")].map((a) => ({
          href: a.getAttribute("href") || "", label: clip(a),
        }));
        const buttons = [...document.querySelectorAll("button, [role='button']")]
          .filter((b) => !b.closest("a"))
          .map((b) => ({ label: clip(b), type: (b.getAttribute("type") || "button").toLowerCase() }));
        const forms = [...document.querySelectorAll("form")].map((f) => ({
          action: f.getAttribute("action") || "",
          label: clip(f.querySelector("button, [type=submit]")),
        }));
        const h1el = document.querySelector("h1");
        return { title: document.title || "", h1: h1el ? h1el.innerText.trim().slice(0, 80) : "", links, buttons, forms };
      });
      out.push({ path: route, status, final_path: finalPath, ...data });
    } catch (err) {
      out.push({ path: route, status: 0, error: String(err).slice(0, 160), links: [], buttons: [], forms: [] });
    }
  }
} finally {
  await browser.close();
}
process.stdout.write(JSON.stringify({ ran: true, routes: out }));
