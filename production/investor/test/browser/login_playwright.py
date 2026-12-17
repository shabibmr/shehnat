"""Run Playwright against the compiled, disconnected Flutter login fixture.

From production/investor (Flutter version and lockfile per README):
  flutter pub get --enforce-lockfile
  flutter build web --target=test/browser/login_preview.dart --no-web-resources-cdn
  python3 -m http.server 8765 --bind 127.0.0.1 --directory build/web
In another shell:
  python3 -m pip install playwright
  python3 -m playwright install chromium
  python3 test/browser/login_playwright.py --url http://127.0.0.1:8765
Do not deploy the fixture. No live account or API calls are permitted.
"""
import argparse
import json
import re
from pathlib import Path
from urllib.parse import urlparse

from playwright.sync_api import expect, sync_playwright

VIEWPORTS = [(320, 568), (360, 640), (360, 800), (390, 844),
             (412, 915), (430, 932), (768, 1024), (1440, 900)]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--url", default="http://127.0.0.1:8765")
    parser.add_argument("--output", default="build/login-playwright")
    parser.add_argument("--chromium-executable")
    args = parser.parse_args()
    origin = urlparse(args.url)
    if origin.scheme != "http" or origin.hostname not in {"127.0.0.1", "localhost"}:
        parser.error("Use only a local disconnected fixture.")
    output = Path(args.output)
    output.mkdir(parents=True, exist_ok=True)
    results = []
    with sync_playwright() as playwright:
        options = {"headless": True}
        if args.chromium_executable:
            options["executable_path"] = args.chromium_executable
        browser = playwright.chromium.launch(**options)
        for width, height in VIEWPORTS:
            context = browser.new_context(
                viewport={"width": width, "height": height}, device_scale_factor=1
            )
            page = context.new_page()
            attempts, errors, external = [], [], []
            page.on("console", lambda msg: attempts.append(msg.text)
                    if msg.text.startswith("LOGIN_FIXTURE_RESTORE_ATTEMPT ") else None)
            page.on("pageerror", lambda error: errors.append(str(error)))

            def restrict(route):
                target = urlparse(route.request.url)
                if (target.scheme, target.netloc) == (origin.scheme, origin.netloc):
                    route.continue_()
                else:
                    external.append(route.request.url)
                    route.abort()

            page.route("**/*", restrict)
            name = f"{width}x{height}"
            page.goto(args.url, wait_until="load")
            expect(page).to_have_url(re.compile(r"/login/?$"), timeout=30000)
            google = page.get_by_role("button", name="Sign in with Google", exact=True)
            create = page.get_by_role("button", name="Create account", exact=True)
            logo = page.get_by_role("img", name="Shehnat Halal Investments")
            heading = page.get_by_role("heading", name="Welcome to SHEHNAT")
            expect(google).to_be_enabled(timeout=30000)
            expect(create).to_be_enabled()
            expect(logo).to_be_visible()
            expect(heading).to_be_visible()
            expect(page.get_by_role("button", name="Retry session", exact=True)).to_have_count(0)
            expect(page.get_by_role("button", name="Retry sign-out", exact=True)).to_have_count(0)
            assert attempts == ["LOGIN_FIXTURE_RESTORE_ATTEMPT 1",
                                "LOGIN_FIXTURE_RESTORE_ATTEMPT 2"], attempts
            page.wait_for_timeout(500)
            # Check positions before any scroll or click. Do not use locator
            # scrolling helpers that could conceal an overflowing login.
            controls = [logo, heading, google, create]
            before = [item.bounding_box() for item in controls]
            for box in before:
                assert box is not None, (name, box)
                assert box["x"] >= -1 and box["y"] >= -1, (name, box)
                assert box["x"] + box["width"] <= width + 1, (name, box)
                assert box["y"] + box["height"] <= height + 1, (name, box)
            assert before[2]["height"] >= 55, (name, before[2])
            assert before[3]["height"] >= 55, (name, before[3])
            assert before[2]["y"] + before[2]["height"] <= before[3]["y"] + 1
            page.screenshot(path=str(output / f"{name}.png"), animations="disabled")
            page.mouse.move(width / 2, height / 2)
            page.mouse.wheel(0, 600)
            page.wait_for_timeout(500)
            after = [item.bounding_box() for item in controls]
            for a, b in zip(before, after):
                assert b is not None and abs(a["y"] - b["y"]) <= 1, (name, a, b)
            assert not errors, (name, errors)
            assert not external, (name, external)
            results.append({"viewport": name, "restore_attempts": len(attempts),
                            "scroll": "none", "screenshot": f"{name}.png"})
            print(f"PASS {name}")
            context.close()
        browser.close()
    (output / "results.json").write_text(json.dumps(results, indent=2) + "\n")


if __name__ == "__main__":
    main()
