# Investor Home: proposed redesign (awaiting owner approval)

Baseline: `manual-test` at `c15cbec5` (#212 merged). No app code has changed.
PR #228 is a separate, parallel proposal for the same screen and is left untouched.

- `compare.png`: first phone screen, now and proposed
- `full.png`: proposed phone page, nothing held and one shipment held
- `desktop.png`: proposed wide layout
- `before/`: captures of the real app (`test/visual/home_review_capture.dart`)

The proposed images are HTML mockups (`build_mockup.py`) using the app's fonts,
artwork and light colours. The navigation bar and side rail are cropped from the
real app. They are not Flutter screenshots and prove nothing about behaviour.

## What is wrong now

1. The wallet card takes 395 of 844 points, so no opportunity shows on the first phone screen.
2. Its two figures are centred in columns, and a sentence is styled like an amount.
3. An empty holdings panel takes about 185 points to say there is nothing.
4. The Home opportunity card is one column of same-sized small text; profit share does not stand out.
5. "United Arab Emirates" is shrunk to very small type to fit the route.
6. The next card in the carousel is cut through its text, and the carousel does not snap.
7. "View all opportunities" touches the cards; "View posted settlements" floats on its own.
8. The activity artwork spills over the panel's top edge.
9. On desktop the phone column is stretched, giving 560 point wide buttons.

## Proposal

| Area | Change |
| --- | --- |
| Header | Small SHEHNAT above the greeting, on one row with refresh and notifications |
| Wallet | Balance stays dominant; figures become label and amount rows; settlement row opens posted settlements; "Open wallet" moves to the top row |
| Holdings | Title and "View all holdings" share a line; compact empty state |
| Card | Name and art, route with ship, three key figures, funding, deal amount and quantity, risk |
| Carousel | Snaps to each card, shows position, only the edge of the next card visible |
| Activity | Amounts right aligned, artwork removed from the header edge |
| Desktop | Account column on the left, opportunity grid on the right |

Removed: "Welcome back" and the header artwork on the activity panel. Nothing financial is removed.
Shareholder-listing and waived-deposit lines, holds, restrictions, KYC prompts and the
Demo invitation stay where they are now, though they are not drawn here.

## Wording that needs approval

New or changed: "Quantity", "Minimum contribution", "Planned, after full funding",
"84% funded", "View opportunity" on the Home card. All need entries in the localised strings.

## Build order after approval

1. Wallet card (`home_wallet_overview.dart`) and header (`home_page.dart`, `home_greeting.dart`).
2. Holdings summary, in its own widget file.
3. Home opportunity card and snapping carousel, in their own files; Explore cards unchanged.
4. Activity rows in compact mode only.
5. Wide layout.
6. Loading, error, large balance, long names, large text, right-to-left, keyboard and
   reduced motion checks, with before and after captures.

## Not done yet

No Flutter changes, component gallery updates, accessibility checks or full test run.
