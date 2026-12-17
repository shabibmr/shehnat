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


def scroll_bounds(page, height):
    """Exclude Flutter's sticky summary, header and navigation/action bar."""
    top, bottom = 0, height
    for locator in (
        page.get_by_role("banner"),
        page.locator('flt-semantics[role="group"]').filter(has_text="Premium Basmati Rice"),
    ):
        if locator.count():
            box = locator.first.bounding_box()
            if box:
                top = max(top, box["y"] + box["height"])
    for locator in (
        page.get_by_role("button", name="Invest", exact=True),
        page.locator('flt-semantics[aria-label^="Main navigation"]'),
    ):
        if locator.count():
            box = locator.last.bounding_box()
            if box:
                bottom = min(bottom, box["y"])
    return top + 4, bottom - 4


def scroll_top(page, width, height):
    top, bottom = scroll_bounds(page, height)
    page.mouse.move(width * 0.9, (top + bottom) / 2)
    page.mouse.wheel(0, -5000)
    page.wait_for_timeout(400)


def reveal(page, locator, width, height):
    """Scroll actual Flutter content into the unobstructed viewport."""
    for _ in range(60):
        top, bottom = scroll_bounds(page, height)
        assert bottom > top, (top, bottom)
        delta = min(140, (bottom - top) / 2)
        if locator.count():
            box = locator.first.bounding_box()
            if box:
                center = box["y"] + box["height"] / 2
                # At short mobile heights, a clipped semantic rectangle can
                # still be "visible"; center it in the real scroll area.
                margin = 24 if height <= 640 else 0
                if (box["y"] >= top and box["y"] + box["height"] <= bottom
                        and top + margin <= center <= bottom - margin):
                    return locator.first
                if center < top + margin:
                    delta = -delta
        page.mouse.move(width * 0.9, (top + bottom) / 2)
        page.mouse.wheel(0, delta)
        page.wait_for_timeout(160)
    raise AssertionError(f"Cannot reveal {locator}: {page.locator('body').aria_snapshot()}")


def click_visible(page, locator):
    """Perform a real pointer click, not a forced click on the semantic overlay."""
    box = locator.bounding_box()
    assert box, locator
    page.mouse.click(box["x"] + box["width"] / 2, box["y"] + box["height"] / 2)


def label(page, value):
    return page.get_by_text(re.compile(re.escape(value))).or_(page.locator(f'[aria-label*="{value}"]'))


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
            field = reveal(page, page.get_by_role("textbox", name="Your preferred investment"), width, height)
            click_visible(page, field)
            page.keyboard.press("Control+A")
            page.keyboard.type("10000")
            page.keyboard.press("Enter")
            page.mouse.click(width / 2, 90)
            page.wait_for_timeout(250)
            page.screenshot(path=str(output / f"{name}-amount.png"), animations="disabled")
            print(f"{name}: entered 10000", flush=True)
            payout = reveal(page, label(page, "$11,128.00"), width, height)
            expect(payout).to_be_visible()
            page.screenshot(path=str(output / f"{name}-payout.png"), animations="disabled")
            print(f"{name}: payout verified", flush=True)
            roi = reveal(page, label(page, "11.28%"), width, height)
            expect(roi).to_be_visible()
            print(f"{name}: ROI verified", flush=True)
            page.screenshot(path=str(output / f"{name}-expected.png"), animations="disabled")
            # Return to amount controls, change amount and test the loss example.
            scroll_top(page, width, height)
            preset = reveal(page, page.get_by_role("checkbox", name="$25,000.00", exact=True), width, height)
            click_visible(page, preset)
            expect(reveal(page, label(page, "$27,820.00"), width, height)).to_be_visible()
            print(f"{name}: updated payout verified", flush=True)
            scroll_top(page, width, height)
            loss = reveal(page, page.get_by_role("checkbox", name="20% trading loss"), width, height)
            click_visible(page, loss)
            expect(reveal(page, label(page, "-20.00%"), width, height)).to_be_visible()
            page.screenshot(path=str(output / f"{name}-loss.png"), animations="disabled")
            # Existing Invest navigation must only prefill; do not submit.
            invest = page.get_by_role("button", name="Invest", exact=True).last
            expect(invest).to_be_enabled()
            click_visible(page, invest)
            # GoRouter.push preserves browser location; verify the actual new
            # screen and review action, not an unrelated URL change.
            expect(page.get_by_role("heading", name="Participate", exact=True)).to_be_visible()
            amount = reveal(page, page.get_by_role("textbox", name="Amount ($)"), width, height)
            # Flutter's editable semantics may expose the value as text or a
            # nested input; assert via its real browser accessibility subtree.
            page.screenshot(path=str(output / f"{name}-handoff.png"), animations="disabled")
            # Flutter creates the actual editable HTML input on focus. Read
            # the input without typing or modifying the handed-over amount.
            click_visible(page, amount)
            page.wait_for_timeout(250)
            actual = page.locator("input:focus").evaluate_all(
                "els => els.map(e => e.value).join(' ')"
            )
            assert re.search(r"\b25000(?:\.00)?\b", actual), (
                name, actual, page.locator('body').aria_snapshot()
            )
            page.keyboard.press("Enter")
            expect(reveal(page, page.get_by_role("button", name="Review contribution", exact=True), width, height)).to_be_visible()
            expect(page.get_by_role("checkbox")).to_have_count(0)
            assert not errors, (name, errors)
            assert not external, (name, external)
            results.append({"viewport": name, "expected": "$11,128.00",
                            "updated": "$27,820.00", "loss_roi": "-20.00%",
                            "handoff": "25000", "screenshots": 5})
            print(f"PASS {name}")
            context.close()
        browser.close()
    (output / "results.json").write_text(json.dumps(results, indent=2) + "\n")


if __name__ == "__main__":
    main()
