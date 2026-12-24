# Investor artwork manifest

Nine decorative illustrations, 360×360 transparent WebP, bundled under `production/investor/assets/redesign/`. The first four were exported in #214 from the [recovered generated reference atlas](assets/shehnat-illustration-atlas.webp); the five remaining files were recovered from the prepared local artwork crop candidate (same illustration concepts). The earlier local review composites exist but are not exact-head CI or owner acceptance. Explicit crop/edge review at display sizes and all supported surfaces remains pending. No external asset or dynamic loading dependency added.

| File | Bytes | SHA-256 | Allowed context |
| --- | ---: | --- | --- |
| `ship.webp` | 33440 | `0f36351870d2f2ae87c7e1f7815f8ef05ac758e5795ad7b7f93910240fabaff4` | Trade header and neutral commodity fallback. |
| `coffee.webp` | 38050 | `ac1c3885a79f41ac06a08af04bae787fa6def615dcbb845ae1488d8f11b2f0b8` | Coffee card/detail only. |
| `rice.webp` | 44030 | `847b020e741862663ae52f1a3a863859c97095f2ad5c4e82e9eed39bca8efc88` | Rice card/detail only. |
| `wallet.webp` | 27906 | `0de1b0f5d63b49b4203a366fd8a86213434ec67617b8f1ac4e9a94980c8b5e06` | Balance header; not a displayed balance. |
| `calculator.webp` | 29324 | `2d84da2720d90eca9616ca6e973acbe2bc4591d6af3b5af1f4b90641a4532f08` | Calculator, never a return forecast or result. |
| `tracking.webp` | 31800 | `9ad2999e310c7df12c8ff24bdd9ad1cf453278db706a385ab9d1aa6573c5947a` | Timeline header; never actual location, delivery or ETA. |
| `verification.webp` | 22730 | `e17ec7302e5c5e08e2e0e6edf95734d3f49d49a8269139c5250c49b6a85c66c0` | KYC header; never proof of approval. |
| `upload.webp` | 17820 | `4bf909c04d64c9ffd973d0bed1a30f3b462ce46523c95ccddfb0b57ca5817b94` | Evidence upload header; never upload completion. |
| `confirmation.webp` | 27374 | `b9c0e5f9e930288834e6c8cf98e579c7b48165e4a2c243398dee24ed788e7748` | Authoritative confirmed outcome only; gallery preview synthetic. |

Total encoded asset bytes: 272474. The typed choices use `InvestorHeroArt`, which is bounded and excludes decorative images from semantics. All choices are visible in the isolated synthetic gallery. The pilot uses only wallet/known commodity/neutral trade art; calculator, tracking, verification, upload and confirmation await contextual production adoption after the owner gates. Test sources cover each bundled image and fallback; execution and approval are not claimed.
