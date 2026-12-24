# INV-17 responsive and accessibility acceptance

Candidate adaptive shell: compact navigation below 840 logical pixels, rail for wide viewports with adequate height, extended rail at 1200 pixels when text is not enlarged. Compact icons retain semantic labels and tooltips when visible text cannot fit. Native text scaling is not capped. Shared screen content is constrained to 720 pixels and scrollable. Large financial figures and status text remain textual, not color-only.

English is the only released locale. Common navigation/loading/retry copy has a typed localization delegate. The RTL widget test exercises directionality, not approved Arabic translation. Extract remaining messages, obtain reviewed translations for financial and legal copy, verify currency/number semantics and add full locale coverage before enabling languages.

Acceptance still required: 320/390px phones, tablet landscape/portrait, 1024/1440px desktops, browser zoom, 200% text scaling, keyboard focus/activation, TalkBack/VoiceOver, contrast of all actual controls and error states, regression screenshots and approved translations. Tests target the shared shell and financial widgets, not every route. CI and physical-device verification pending.

### Continuation cycle 7 candidate

Extracted wallet statement/recent activity and notification presentation copy into InvestorStrings, retaining English wording, ledger references and financial-state distinctions. Added widget regression for invalid UTC date input preserving the applied filter and valid correction. English remains the only released locale; no translation, RTL-language or physical-device acceptance claimed. Full 71-screen inventory and device/screen-reader acceptance remain outstanding.

### Continuation cycle 13 candidate

Wallet statement adds an accessible direction label and live-region applied filter summary distinct from unsubmitted field input, explicit all-date scope and UUID/reference-order disclosure. Rename misleading older-page actions to load more; existing server wallet.ts orders by journal UUID, not posting time. One widget regression authored and existing navigation assertions updated. Full device/assistive technology and visual acceptance remain open.

## Redesign keyboard pass, 24 December 2026 (IR-16.06, keyboard part only)

Widget tests on Flutter 3.50.2, on source based on `41872ad5`. `test/route_keyboard_sweep_test.dart` tabs through 14 routes at 390 and 1440 px and finds every enabled button, icon button and list tile reachable (28 cases). It does not cover navigation destinations (see `test/semantics_keyboard_test.dart`), custom ink controls, focus order or focus visibility.

| Device check | Result |
|---|---|
| VoiceOver on iPhone | Not run |
| TalkBack on Android | Not run |
| Keyboard only in a real browser | Run in desktop Chrome only; faults found. See the browser walkthrough below |

## Redesign browser walkthrough, 24 December 2026 (IR-16.06 browser keyboard, IR-17.04 scrolling and screen changes)

**Not covered: VoiceOver, TalkBack and real devices.** Also not covered: Safari, Firefox, large text, browser zoom, the real sign-in and signed-out screens.

| | |
|---|---|
| App code | `df612de5` (`redesign/finish`), release web build, Flutter 3.50.2 |
| Browser | Google Chrome 159.0.8154.113 on an Apple M4 Mac, run by script without a visible window, drawing with the real graphics chip |
| Widths | Phone 390 × 844 and desktop 1440 × 900 |
| Data | In-app demo backend only, synthetic data, clock held still. Requests to any other address were blocked, and none was attempted |

The build used a temporary start file, not committed, that opens the demo directly and reports which control has focus. Key presses were real browser key events. Focus visibility was judged by comparing pictures with and without focus. The other app code was unchanged.

### Result

Every signed-in route was opened and tabbed through at both widths. Every control the demo showed was reached, and every control tried worked with Enter or Space. No crash or console error was seen. **The keyboard pass is not clean**: faults 1 and 2 affect most screens. Scrolling was smooth; the only visible delay was late artwork (fault 9).

### Update, 24 December 2026: faults 1 and 2 fixed on `redesign/focus-faults`

`lib/widgets/keyboard_focus.dart` wraps the whole Investor app. Tab and Shift+Tab now bring the control they land on into view from either direction. Whatever has keyboard focus gets a two-line ring, white inside green, so one line shows on any background; text fields keep their own border. The shared design package and Deal Broker are unchanged.

`test/keyboard_focus_test.dart` covers six routes at both widths. In desktop Chrome, 720 Tab and Shift+Tab stops on Home, Explore, Wallet and Profile at both widths all landed on screen. Fault 7's extra stop is still there, but the ring now shows it around the menu. The route table below was not rerun.

### Update, 24 December 2026: faults 3, 4 and 5 fixed

- **Fault 3:** Opportunity Details keeps the page and its fixed buttons as two separate Tab groups (`lib/widgets/keyboard_focus_region.dart`).
- **Fault 4:** a Portfolio filter keeps focus on the chosen chip. Elsewhere, when the focused control disappears nothing is focused, so Enter cannot press something unasked, and the next Tab or Shift+Tab carries on from that place.
- **Fault 5:** on the web, Tab past the last control of a page hands focus back to the browser. Dialogs still keep focus inside.

`test/keyboard_focus_test.dart` covers each. In a demo web build at 1024 px, Home only: Tab and Shift+Tab reached a test button placed outside the app. Faults 3 and 4 were checked in widget tests, not in a real browser; the notification, withdrawal and proof-upload cases of fault 4 use the same code but have no test of their own.

### Faults, most serious first

These are observations, not fixes. "Likely file" is the best lead from reading the code; paths are under `production/investor/` unless shown otherwise.

| # | Seriousness | Screen | Steps and what happens | Likely file |
|---|---|---|---|---|
| 1 | High | Every screen that scrolls, both widths | Tab past the last menu item so focus starts again at the top, or press Shift+Tab from the top. Focus moves to a control that is off screen and the page does not scroll to it. Enter still works on it: on Home, "Add funds" opened while out of sight. | Flutter's own Tab handling only scrolls one way when focus wraps. The app-side place to handle it is `lib/widgets/investor_layout.dart` or `lib/app.dart` |
| 2 | High | Every screen, both widths | Tab to a dark green button (Invest, Review contribution, Confirm contribution, Review request). The focus outline is the same green as the button, so only a slight lightening shows. Icon buttons, text buttons, chips, list rows and menu items get only a pale tint. White outlined buttons and text fields are clear. | `../packages/shehnat_ui/lib/src/tokens.dart` (`focusRing` equals the button green), `../packages/shehnat_ui/lib/src/widget_parts/shehnat_button.dart`, `../packages/shehnat_ui/lib/src/theme.dart` |
| 3 | Medium. **Recheck: screen being changed elsewhere** | Opportunity Details, phone width; milder on desktop | Tab through the calculator. Focus keeps jumping down to the fixed "Calculate my possible return" and "Invest" buttons between the amount choices, then back up. | `lib/participation/shipment_detail_page.dart` (fixed bottom buttons) |
| 4 | Medium | Portfolio; Notifications; Participate; Withdraw; Add funds | Use a control that changes the page, and focus jumps to the top: a Portfolio filter goes to Refresh; "Mark as read" with "Unread only" on goes to Refresh notifications; "Review contribution" goes to Refresh; confirming a withdrawal or uploading proof goes to Back. The person has to Tab down again. | `lib/participation/portfolio_page.dart` (filter is rebuilt on each choice), `lib/features/notifications/presentation/notifications_page.dart`, `lib/participation/invest_page.dart`, `lib/features/withdrawal/presentation/withdrawal_page.dart`, `lib/features/top_up/presentation/top_up_page.dart` |
| 5 | Medium | All screens | Tab never leaves the app. With a test button placed before and after the app on the page, neither was ever reached; focus circles inside. Chrome's own shortcuts were not tested as a way out. | Focus loop at the top level: `lib/router/app_router.dart`, `lib/app.dart` |
| 6 | Medium | KYC documents (`/kyc`) | Open the address directly. There is no Back arrow and no menu, so the page offers no way to the rest of the app. Opened from Profile, it does have Back. | `lib/router/app_router.dart`, `lib/features/kyc/presentation/kyc_page.dart` |
| 7 | Low | All screens with the main menu | One Tab press between the page and the menu lands on nothing visible. | `lib/screens/widget_parts/adaptive_investor_shell.dart` (the wrapper that handles arrow keys takes focus itself) |
| 8 | Low | Screens opened from another screen, such as Bank accounts from Profile | The address stays on the first screen. Browser Back and Forward work, but refreshing the browser on Bank accounts returned to Profile. | `lib/router/app_router.dart`, and the screens that open pages with `push` |
| 9 | Low | Home, first visit | The wallet picture appears just after the rest of the card. On a deliberately slowed connection it was missing for between two and three seconds. The space is kept, so nothing jumps. | `lib/widgets/investor_hero_art.dart` (loaded only when first shown) |
| 10 | Low | Long screens | On arrival, or with focus in the top bar, Page Down and the arrow keys do nothing. After tabbing to a button in the page, Page Up, Page Down and Down arrow scroll. Home and End did not scroll. | `lib/widgets/investor_layout.dart` |
| 11 | Low | Main menu | An arrow key changes screen once, then focus leaves the menu, so a second arrow press does nothing. | `lib/screens/widget_parts/adaptive_investor_shell.dart` |

Also seen, not a keyboard fault: on Add funds at phone width, after proof is uploaded, the "Request reference" number shrinks until it is too small to read (`lib/features/top_up/presentation/top_up_page.dart`).

### Route by route

Results are the same at both widths unless stated. "Common faults" means 1, 2, 5, 7 and 10. Fault 1 and fault 10 matter only where the page scrolls. "Smooth" means no visible stutter while scrolling down, up and down again.

| Route | Keyboard | Scrolling |
|---|---|---|
| `/home` | All reached. Hide amounts and View posted settlements work. Common faults, 11 | Smooth. Fault 9 |
| `/shipments` | All reached. Search panel, category tabs and opening an opportunity work. Common faults | Smooth |
| `/shipments/:id` | **Needs a recheck after the other session's change.** All reached; calculator choices and slider work. Common faults, 3 | Smooth on desktop; two very brief hitches in one of three phone passes. **Recheck** |
| `/shipments/:id/invest` | All reached. A full demo contribution was completed by keyboard. Faults 2, 4, 5, 7 | First step fits without scrolling; the longer review step was not checked for smoothness |
| `/portfolio` | All reached. Filters and View contribution work. Common faults, 4 | Smooth |
| `/portfolio/:id` | Active and completed holdings checked. Help sections open and close. Common faults | Smooth |
| `/wallet` | All reached. Filters, the date error and transaction details work. Common faults | Smooth |
| `/wallet/add` | All reached. Proof upload works with the demo's stand-in file. Common faults, 4 | Smooth |
| `/wallet/withdraw` | All reached. A full demo request was completed. Common faults, 4 | Smooth |
| `/profile` | All reached. Saving the name and the reset question work. Common faults, 8 | Smooth |
| `/profile/bank-accounts` | All reached. Country list and the Remove question work. The form was not submitted. Common faults, 8 | Smooth |
| `/profile/documents` | All reached. Filter and terms work. Common faults | Smooth |
| `/profile/notifications` | All reached. Unread only, Mark as read and Open work. Common faults, 4 | Smooth |
| `/profile/equity` | All reached. Both links work. Common faults | Smooth |
| `/profile/equity/capital` | All reached. Faults 2, 5, 7 | Fits without scrolling |
| `/profile/equity/treasury` | All reached. Date picker and sort switch work. Common faults on phone; 2, 5, 7 on desktop | Smooth on phone; fits on desktop |
| `/kyc` | All reached for an approved investor. Faults 2, 5, 6 | Fits without scrolling |
| `/kyc/status` | All reached. Has a Back arrow when opened directly. Faults 2, 5 | Fits without scrolling |

**Escape:** closed the withdrawal, bank removal and reset questions, the date picker and the bank list, each time returning focus to the control that opened it. Tab stayed inside the question boxes and the date picker, as it should. Escape does not close the search panel or leave a page.

**Browser Back:** returned to the previous screen wherever it was tried, and usually to the control used to leave it. Back out of Opportunity Details needs a recheck.

**Screen changes:** the five menu screens, Opportunity Details, Participate, Add funds and Equity were opened in turn at both widths. No visible stutter. A short "Loading" message can flash first. Demo data answers at once, so waits on a real server were not tested.

### Not reached in the demo

- The KYC upload form, because the demo investor is already approved.
- Error, offline and empty-account versions of the screens.
- The real file chooser, because the demo supplies its own file.
- What "Exit demo" and "Reset demo" do after they are confirmed. The temporary start file switches those two actions off.

Smoothness was judged by script-driven scrolling and captured frames on a fast Mac, not by a person using a phone. No speed was recorded or target set; that is Phase 2.
