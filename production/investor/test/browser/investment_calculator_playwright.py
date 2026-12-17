"""Playwright acceptance of the real Flutter Opportunity Details route.

From production/investor, using the repository's required Flutter SDK:
  flutter pub get --enforce-lockfile
  flutter build web --target=test/browser/investment_calculator_preview.dart --no-web-resources-cdn
  python3 -m http.server 8765 --bind 127.0.0.1 --directory build/web

In another shell, with Playwright and Chromium installed:
  python3 test/browser/investment_calculator_playwright.py --url http://127.0.0.1:8765

No production build, live account, external request, or financial command.
Screenshots are evidence only, not approved golden baselines.
"""
import argparse
import json
import re
from pathlib import Path
from urllib.parse import urlparse

from playwright.sync_api import expect, sync_playwright

VIEWPORTS = [(320, 568), (390, 844), (768, 1024), (1440, 900)]


def reveal(page, locator, width, height):
    """Scroll actual visible content, not a synthetic DOM mock."""
    page.mouse.move(width / 2, height * 0.70)
    for _ in range(40):
        if locator.count():
            box = locator.first.bounding_box()
            if box and box["y"] >= 0 and box["y"] + box["height"] <= height:
                return locator.first
        page.mouse.wheel(0, 220)
        page.wait_for_timeout(120)
    raise AssertionError(f"Cannot reveal {locator}")


def label(page, value):
    return page.locator("[aria-label]").filter(
        has_text=re.compile(re.escape(value))
    ).or_(page.locator(f'[aria-label*="{value}"]'))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--url", default="http://127.0.0.1:8765")
    parser.add_argument("--output", default="build/calculator-playwright")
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
            name = f"{width}x{height}"
            context = browser.new_context(viewport={"width": width, "height": height})
            page = context.new_page()
            errors, external = [], []
            page.on("pageerror", lambda error: errors.append(str(error)))

            def restrict(route):
                target = urlparse(route.request.url)
                if (target.scheme, target.netloc) == (origin.scheme, origin.netloc):
                    route.continue_()
                else:
                    external.append(route.request.url)
                    route.abort()

            page.route("**/*", restrict)
            page.goto(args.url, wait_until="load")
            expect(page).to_have_url(re.compile(r"/shipments/[^/]+$"), timeout=30000)
            field = reveal(page, page.get_by_role("textbox"), width, height)
            field.click()
            page.keyboard.press("Control+A")
            page.keyboard.type("10000")
            page.keyboard.press("Tab")
            payout = reveal(page, label(page, "$11,128.00"), width, height)
            expect(payout).to_be_visible()
            roi = reveal(page, label(page, "11.28%"), width, height)
            expect(roi).to_be_visible()
            page.screenshot(path=str(output / f"{name}-expected.png"), animations="disabled")
            # Return to amount controls, change amount and test the loss example.
            page.mouse.move(width / 2, height * 0.70)
            page.mouse.wheel(0, -4000)
            page.wait_for_timeout(400)
            field = reveal(page, page.get_by_role("textbox"), width, height)
            field.click()
            page.keyboard.press("Control+A")
            page.keyboard.type("25000")
            page.keyboard.press("Tab")
            expect(reveal(page, label(page, "$27,820.00"), width, height)).to_be_visible()
            page.mouse.move(width / 2, height * 0.70)
            page.mouse.wheel(0, -4000)
            page.wait_for_timeout(400)
            loss = reveal(page, label(page, "20% trading loss"), width, height)
            loss.click()
            expect(reveal(page, label(page, "-20.00%"), width, height)).to_be_visible()
            page.screenshot(path=str(output / f"{name}-loss.png"), animations="disabled")
            # Existing Invest navigation must only prefill; do not submit.
            invest = page.get_by_role("button", name="Invest", exact=True)
            expect(invest).to_be_enabled()
            invest.click()
            expect(page).to_have_url(re.compile(r"/shipments/[^/]+/invest$"))
            amount = reveal(page, page.get_by_role("textbox"), width, height)
            # Flutter's editable semantics may expose the value as text or a
            # nested input; assert via its real browser accessibility subtree.
            actual = amount.evaluate(
                """e => [e.value, e.getAttribute('aria-valuetext'),
                          e.textContent, ...Array.from(e.querySelectorAll('input,textarea'),
                          el => el.value)].filter(Boolean).join(' ')"""
            )
            assert "25000" in actual, (name, actual)
            assert not errors, (name, errors)
            assert not external, (name, external)
            results.append({"viewport": name, "expected": "$11,128.00",
                            "updated": "$27,820.00", "loss_roi": "-20.00%",
                            "handoff": "25000", "screenshots": 2})
            print(f"PASS {name}")
            context.close()
        browser.close()
    (output / "results.json").write_text(json.dumps(results, indent=2) + "\n")


if __name__ == "__main__":
    main()
