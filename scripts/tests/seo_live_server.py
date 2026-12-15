"""Fixture site for 91-seo-live.sh: `python3 -I seo_live_server.py <broken|clean> <port-file>`.

Binds 127.0.0.1 on a free port, forks, writes "<port> <server pid>" to <port-file> and returns;
the child serves until killed.
`broken` plants one defect per L- id the offline test can reach; `clean` answers every check right.
"""
import os
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

MODE, PORT_FILE = sys.argv[1], sys.argv[2]
BROKEN = MODE == "broken"


def home(port):
    canon = "http://%s127.0.0.1:%d/" % ("www." if BROKEN else "", port)
    og = "/og-missing.png" if BROKEN else "/og.png"
    icons = ('<link rel="icon" href="%s"><link rel="apple-touch-icon" href="/apple.png"><link rel="manifest" href="/site.webmanifest">'
             % ("/icon-missing.svg" if BROKEN else "/icon.svg"))
    if not BROKEN:  # an inline data: icon and a .ico served with a generic type are both fine
        icons += '<link rel="icon" href="data:image/png;base64,iVBORw0KGgo="><link rel="icon" href="/brand.ico">'
    return ('<!doctype html><html lang="en"><head><title>T</title><link rel="canonical" href="%s">'
            '<meta property="og:image" content="%s">%s%s<script type="application/ld+json">'
            '{"@context":"https://schema.org","@type":"Organization","url":"http://127.0.0.1:%d/","logo":"http://127.0.0.1:%d/logo.png"}'
            '</script></head><body><h1>T</h1><a href="/about">About</a></body></html>'
            % (canon, og, '<meta name="twitter:image" content="/og-heavy.png">' if BROKEN else "", icons, port, port))


class H(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def send(self, code, ctype="text/html; charset=utf-8", body="", headers=()):
        data = body.encode()
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        for k, v in headers:
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        port, path, host = self.server.server_address[1], self.path, self.headers.get("Host", "")
        ua = self.headers.get("User-Agent", "")
        if host.startswith("localhost"):
            return self.send(200, body=home(port)) if BROKEN else self.send(301, headers=[("Location", "http://127.0.0.1:%d/" % port)])
        if BROKEN and "PerplexityBot" in ua:
            return self.send(403, body="<title>Attention Required</title>")
        if path == "/":
            return self.send(200, body=home(port))
        if path == "/old":
            return self.send(302, headers=[("Location", "/mid")]) if BROKEN else self.send(301, headers=[("Location", "/")])
        if path == "/evil":
            return self.send(302, headers=[("Location", "file:///etc/passwd")])
        if path == "/mid":
            return self.send(301, headers=[("Location", "/")])
        if path == "/about":
            return self.send(200, body="<h1>About</h1>")
        if path == "/about/":
            return self.send(200, body="<h1>About</h1>") if BROKEN else self.send(308, headers=[("Location", "/about")])
        if path == "/down":
            return self.send(500, body="<h1>Error</h1>")
        if path == "/admin":
            return self.send(200, body="<h1>Admin</h1>", headers=[] if BROKEN else [("X-Robots-Tag", "noindex")])
        if path == "/robots.txt":
            body = "User-agent: *\nAllow: /\n\nSitemap: http://127.0.0.1:%d/sitemap.xml\n" % port
            return self.send(200, "text/html" if BROKEN else "text/plain", body)
        if path == "/sitemap.xml":
            return self.send(200, "application/xml", '<?xml version="1.0"?><urlset/>')
        if path == "/og-heavy.png":
            return self.send(200, "image/png", "p" * (6 * 1048576))
        if path == "/site.webmanifest" and not BROKEN:
            return self.send(200, "application/manifest+json", '{"icons":[{"src":"/apple.png","sizes":"512x512"}]}')
        if path == "/brand.ico" and not BROKEN:
            return self.send(200, "application/octet-stream", "ico")
        if path in ("/og.png", "/favicon.ico", "/logo.png", "/icon.svg", "/apple.png") and not BROKEN:
            return self.send(200, "image/png", "png")
        return self.send(200, body=home(port)) if BROKEN else self.send(404, body="not found")


srv = ThreadingHTTPServer(("127.0.0.1", 0), H)
# bound and listening before the fork: the caller waits for this process, never polls for a port
pid = os.fork()
if pid:
    with open(PORT_FILE, "w") as fh:
        fh.write("%d %d\n" % (srv.server_address[1], pid))
    os._exit(0)
srv.serve_forever()
