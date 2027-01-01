# Investor artwork manifest

Fifteen decorative illustrations, 360×360 transparent WebP, bundled under `production/investor/assets/redesign/`. The first four were exported in #214 from the [recovered generated reference atlas](assets/shehnat-illustration-atlas.webp); the five remaining files were recovered from the prepared local artwork crop candidate (same illustration concepts). The earlier local review composites exist but are not exact-head CI or owner acceptance. Explicit crop/edge review at display sizes and all supported surfaces remains pending. The six goods pictures (tea, spices, oils, fruit, pulses, goods) were generated with Canva on 25 December 2026 in the same style and await owner review. No external asset or dynamic loading dependency added.

| File | Bytes | SHA-256 | Allowed context |
| --- | ---: | --- | --- |
| `ship.webp` | 33440 | `0f36351870d2f2ae87c7e1f7815f8ef05ac758e5795ad7b7f93910240fabaff4` | Trade header, and the funding marker on Home opportunity cards. |
| `coffee.webp` | 38050 | `ac1c3885a79f41ac06a08af04bae787fa6def615dcbb845ae1488d8f11b2f0b8` | Coffee card/detail only. |
| `rice.webp` | 44030 | `847b020e741862663ae52f1a3a863859c97095f2ad5c4e82e9eed39bca8efc88` | Rice card/detail only. |
| `wallet.webp` | 27906 | `0de1b0f5d63b49b4203a366fd8a86213434ec67617b8f1ac4e9a94980c8b5e06` | Balance header; not a displayed balance. |
| `calculator.webp` | 29324 | `2d84da2720d90eca9616ca6e973acbe2bc4591d6af3b5af1f4b90641a4532f08` | Calculator, never a return forecast or result. |
| `tracking.webp` | 31800 | `9ad2999e310c7df12c8ff24bdd9ad1cf453278db706a385ab9d1aa6573c5947a` | Timeline header; never actual location, delivery or ETA. |
| `verification.webp` | 22730 | `e17ec7302e5c5e08e2e0e6edf95734d3f49d49a8269139c5250c49b6a85c66c0` | KYC header; never proof of approval. |
| `upload.webp` | 17820 | `4bf909c04d64c9ffd973d0bed1a30f3b462ce46523c95ccddfb0b57ca5817b94` | Evidence upload header; never upload completion. |
| `confirmation.webp` | 27374 | `b9c0e5f9e930288834e6c8cf98e579c7b48165e4a2c243398dee24ed788e7748` | Authoritative confirmed outcome only; gallery preview synthetic. |
| `tea.webp` | 33206 | `c8ff76e2ca4db1fa14e4953f293b992cdccb8e8166a6db274ae146d9ce917b5f` | Tea card/detail only. |
| `spices.webp` | 28326 | `8b553b78c23008ee8e8f2d483b3bc609881b5e9ab30f9df806f90f962e0ba5a5` | Spice card/detail only. |
| `oils.webp` | 30024 | `bab2f599aca4b199a8ae643ed37ece6a7ca38adb07965a908e894be3a70834e5` | Edible oil and nut card/detail only. |
| `fruit.webp` | 29744 | `1c2383d75d29fcb76673c068c6884b52c0025cad04ce7ddcea2f91d33e3d0c15` | Fruit and date card/detail only. |
| `pulses.webp` | 27460 | `df726ebbf69c826e5e9618e294fcb0386b6af111699e81d17d8497c158850898` | Pulse and sugar card/detail only. |
| `goods.webp` | 24520 | `e6ca5fc659b16315a836afc5f46210eab774e3b1000cb65b274a7a2a2a312d78` | Neutral fallback for any other goods. |

Total encoded asset bytes: 445754. The typed choices use `InvestorHeroArt`, which is bounded and excludes decorative images from semantics. All choices are visible in the isolated synthetic gallery. The pilot uses only wallet/known commodity/neutral trade art; calculator, tracking, verification, upload and confirmation await contextual production adoption after the owner gates. Test sources cover each bundled image and fallback; execution and approval are not claimed.
