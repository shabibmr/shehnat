"""Run the built demo on an ephemeral, static-only localhost origin; no deployment."""
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from threading import Thread
from urllib.parse import unquote, urlsplit

from playwright.sync_api import sync_playwright

root = (Path(__file__).resolve().parents[1] / "build" / "web").resolve()
prefix = "/investor-demo/"


class StaticDemo(SimpleHTTPRequestHandler):
    def translate_path(self, path):
        decoded = unquote(urlsplit(path).path)
        if not decoded.startswith(prefix):
            return str(root / "__not_found__")
        target = (root / decoded[len(prefix):]).resolve()
        if target != root and root not in target.parents:
            return str(root / "__not_found__")
        return str(target)

    def end_headers(self):
        self.send_header("Content-Security-Policy", "frame-ancestors 'none'")
        self.send_header("X-Content-Type-Options", "nosniff")
        super().end_headers()


server = ThreadingHTTPServer(("127.0.0.1", 0), StaticDemo)
thread = Thread(target=server.serve_forever, daemon=True)
thread.start()
origin = f"http://127.0.0.1:{server.server_port}"
requests = []
errors = []
try:
    with sync_playwright() as playwright:
        browser = playwright.chromium.launch()
        context = browser.new_context(viewport={"width": 1280, "height": 900})
        context.on("request", lambda request: requests.append((request.method, request.url)))
        page = context.new_page()
        page.on("pageerror", lambda error: errors.append(str(error)))
        page.add_init_script("""
            window.demoPolicyViolations = [];
            document.addEventListener('securitypolicyviolation', event => {
              window.demoPolicyViolations.push(event.violatedDirective + ': ' + event.blockedURI);
            });
        """)
        page.goto(origin + prefix, wait_until="load", timeout=60000)
        # Flutter positions its accessibility bootstrap outside the viewport.
        # Dispatch its activation event, then require real accessible button interactions.
        placeholder = page.locator("flt-semantics-placeholder")
        placeholder.wait_for(state="attached", timeout=60000)
        placeholder.dispatch_event("click", timeout=60000)
        start = page.get_by_role("button", name="Start demo session")
        start.click(timeout=30000)
        page.get_by_role("button", name="Reset demo").click(timeout=15000)
        page.get_by_role("button", name="End demo session").click(timeout=15000)
        start.wait_for(timeout=15000)
        start.click(timeout=15000)
        assert page.evaluate("window.demoPolicyViolations") == [], "CSP violations before reload"
        page.reload(wait_until="load")
        # Flutter positions its accessibility bootstrap outside the viewport.
        # Dispatch its activation event, then require real accessible button interactions.
        placeholder = page.locator("flt-semantics-placeholder")
        placeholder.wait_for(state="attached", timeout=60000)
        placeholder.dispatch_event("click", timeout=60000)
        start.wait_for(timeout=30000)
        assert page.evaluate("window.demoPolicyViolations") == [], "CSP violations after reload"
        assert page.evaluate("localStorage.length === 0 && sessionStorage.length === 0")
        assert page.evaluate("async () => (await indexedDB.databases()).length === 0")
        assert context.cookies() == []
        assert not errors, errors
        for method, url in requests:
            parsed = urlsplit(url)
            if parsed.scheme in ("data", "blob"):
                continue
            assert method in ("GET", "HEAD"), (method, url)
            assert f"{parsed.scheme}://{parsed.netloc}" == origin, url
            assert parsed.path.startswith(prefix), url
            path = (root / unquote(parsed.path[len(prefix):])).resolve()
            assert path == root or (root in path.parents and path.is_file()), url
        assert requests, "No browser requests captured"
        print(f"PASS: {len(requests)} requests; static demo assets only, no cookies or account storage")
        browser.close()
finally:
    server.shutdown()
    server.server_close()
