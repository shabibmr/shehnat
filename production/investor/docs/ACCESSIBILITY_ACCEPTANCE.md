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
| Keyboard only in a real browser | Not run |
