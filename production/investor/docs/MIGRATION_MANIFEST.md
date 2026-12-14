# Investor deployment migration manifest

Source snapshot `a9b768bd3acb35f2553dc9e1a5be38d0cefd53eb` on main, refreshed 15 December 2026 from the SQL files in `database/migrations`. The inventory identifies repository files only. The operator-applied staging inventory is still unchecked, so DEP-03 stays partial. Comparing applied identities, checksums and schema with this manifest is Batch 14.

## Merged identities

151 SQL files ordered by full filename. Both historical 052 files are intentional. Preserve full filenames, ordering and content. Do not renumber. Highest numeric prefix on this snapshot is 210.

| Full file identity | SHA-256 |
|---|---|
| `000_uuidv7_compat.sql` | `360ea86632b4c991518e3b92ba6be7f581ac57ea78face5a1403449e70585715` |
| `001_foundation.sql` | `c54e06682f2e8c62a5f4bb5484de1037141dfe8944cd94087fa206b3d8f80225` |
| `002_party_management.sql` | `d0edbae72bb4d3f8bfd631a224e7c000746e152e24d216e7df02302a24e0d87e` |
| `003_common_services.sql` | `78bdaed024a0b58408968141c6d8de6fe8d50a7377b185b01e599e4141e26832` |
| `004_financial_engine.sql` | `a3143186c19ff8143d393a0052a5a56101319a66eabc582f8ba7eb4d078c2c19` |
| `005_trade_management.sql` | `c606046a817d85f17e8bd23fcff8eee3ba6652d856e3bb4b3930179049d4736e` |
| `006_trade_finance.sql` | `8a239ddf7ab5135b438cff76245909738c79261c7027c57d40e395ff7a2235f8` |
| `007_settlement.sql` | `466b3ee9716ca263f069578a898d74acae6b8be1f732f0584ce6fe787af3e2ea` |
| `008_integrity_hardening.sql` | `ac50d3e77b9d844dbe23df7e34ed8c6b6c02977a500d96e2e1c220194c83c86c` |
| `009_typed_adapter_foundation.sql` | `af83012f0d8904f936f26468dd68a0bb51e7fd75b2c2b99c28d4cb5bc4ad51b6` |
| `010_oidc_identity_binding.sql` | `7f17839e2f846f98c6a96ef69cf9561e7bdc0b65abc874abdd5fced8bed5019a` |
| `011_listing_review.sql` | `1f32bbb5e17c6a48a01e1ea8807fa5e1b09add3f27ef49ff8c4b846e000a99a2` |
| `012_listing_review_alias_fix.sql` | `06fb25291122d402f7cd3b184777df17a3f943a1d1e2d367a2d6901100ae4c2f` |
| `013_wallet_foundation.sql` | `9f69e6c4b9a8a76cfbe9b396ca5e897f042feee1ffde833b325368fb354b456c` |
| `014_internal_funding.sql` | `567457b2e44de2118e6bfc943d25a7cd3069e8f528dfc6b1e648733f0d2ad1f3` |
| `015_treasury_overdue_funding.sql` | `190a59036d6da40f2025a602cc949bac5076bd8de96f69dcab28bcf64d51f81f` |
| `016_listing_terms_offers.sql` | `96cb5faa0d7f83affb098a490f35e0ca0ce556a7dabc88fcf528329809137379` |
| `017_listing_review_permissions.sql` | `134442197574bfcc2f76fd97b5c0421b7c631f1b6d9734a69ef4693c298d94e0` |
| `018_listing_final_approval.sql` | `8a86a6e40f6221f782cca6cb93c7b9dc200b59c6fa3cb8a9770aad1a957cfc43` |
| `019_financial_capability_roles.sql` | `092ede840c1a0bb8cf4fe9fbd5acfc7322aa562465f530885027f3441e43b559` |
| `020_iam_registration_command.sql` | `35f0ac9c2b77a85514769363c8580da7f0814b5c6fa103fdbd945f99daa8a32d` |
| `021_profile_assignment_commands.sql` | `e69898450ab2e79bc4f2792c81fab32ea5571ef07d0395cf5d8a6ed8f2a6e394` |
| `022_listing_decision_command.sql` | `08b93a8964bf705d4744c1808feac29e07d82aec9e41f0a0525c73f71454d2d2` |
| `023_kyc_decision_command.sql` | `7e465c0d66fddb3da42704aafb1312bb896458de12309de9ab494844cb51e56b` |
| `024_manager_decision_command.sql` | `4c040ad678b7d7760f8f373ebed14be22731f240a4169c6a9213d38cde98f0d8` |
| `025_kyc_check_command.sql` | `762b31c959d8d1b37f9592f6d833f6e7a2cb68ecb3132b19dd628f5b150f4a26` |
| `026_treasury_review_commands.sql` | `d80c8ebe2b1e561208b87e70df638e8af0ca8ade9b0d9d0a2f9534ebf766836d` |
| `027_kyc_submission_commands.sql` | `4184153cd89c2610a58f76a1253a1abe4a09c6c1932b47a7d5c0fdd18404f09a` |
| `028_manager_submission_command.sql` | `53d4a4144618f604c53b4a1bb3d2cb4b56609ef7088238d992d43ae219384918` |
| `029_draft_application_command.sql` | `49d02b7378eedeaa41162c58497aa2884a20586bdee0f5b0741da4d62b5609af` |
| `030_listing_draft_command.sql` | `9e32c571498f889d88204720de9432726acddcbfac04084bbe267b0b18bc19af` |
| `031_listing_plan_command.sql` | `5aa5068c3695afd860e2befd6720b4213c9b4df2fbd7bab507551ceb435f8deb` |
| `032_listing_submission_command.sql` | `8821d1d6862e379b4429429930b61e465b01a7f3b3d27492a8727ff480858eec` |
| `033_listing_recovery_commands.sql` | `9ee4b46af98dd45c8ba0b8e287bc926b4e3381b1404e2a4402f82b464f534a1f` |
| `034_market_assessment_command.sql` | `04bc57d8018c949cfec881ae8f8ef25708f9c25d34f32934f54281550f01390b` |
| `035_listing_terms_commands.sql` | `53691fd4f9bf3f74e046444446244fe37c22ff39d19476e8210cbe5c0a39e7f9` |
| `036_onboarding_runtime_capability.sql` | `e9e2671dbe0c2d4ebac97304ebdeed43e955560dfe6b7a54bc6c386e59805e02` |
| `037_staff_review_runtime_capability.sql` | `aa182790aa2bf97dd8b27d58331203fff46c42274868457dd17e789e917dc649` |
| `038_trade_runtime_capability.sql` | `5983867052800c321707c252ead35f2797f4574772a8dc2d1ed086acb3ec3bfc` |
| `039_deferred_ledger_trigger_context.sql` | `2adc18af14ab87d4a2553032a97e9e8fe49d42f2f56cf53ae16fccbd8813dc3d` |
| `040_investor_read_capability.sql` | `a888aa25c57bd316250a183143ca8fe6019bd30130b6b6cfdc3553f2ed1c6ad3` |
| `041_registration_lifecycle.sql` | `a3b645d5cd878e23a698c6aa73400194824654b6ab24c755dc6ebe10b0b2e2e2` |
| `042_listing_return_lifecycle.sql` | `7ef46105c608d3dbd18195231e065eda3da0aa5637bb5254ec0b8dcff25dcf78` |
| `043_registration_review_read.sql` | `4e3c9b5a2210e0a8f5175b6a768c9287588d0ec2457442ae784b060f6fb4e8ca` |
| `044_deal_broker_exposure.sql` | `146071c87c8605241a86fe9743867519b91d847ef14858abaca918358b1ed265` |
| `045_master_data.sql` | `de7585e8c7c78f56752620c4e79f58ce6dee1988ee9e2d327b188b30188ccd1a` |
| `046_listing_lifecycle.sql` | `792a9945a49579351476dbcc2fd0be7350ab815fa87ca5a64ee60b42cac8021d` |
| `047_staff_iam.sql` | `aa4b00743200661cb3713a9b254ece8691c7f473c68656985ef8626f2796ff0f` |
| `048_investor_kyc_profile_consent.sql` | `ec1c08839fb5216d9dd1b2860d5c6d9ff3c16ea2f02b6e79f49e60f97e060577` |
| `049_approval_history.sql` | `e8981f4126be51e3501e069cc09ac99e4e6111220c89c593c2dde5531c44d215` |
| `050_investor_read_completion.sql` | `03b63cb75b428b9a14cdacbe5da7b2eb77c295f32c6b173fe28416dff227cebc` |
| `051_wallet_funding_validation.sql` | `d3f86fa1169af77cf8b62e875763406cd08679ba2618ecbe29696ec4b24e54fa` |
| `052_listing_evidence_access.sql` | `d4b743c70347bd69b9ea5a68f4aa38d817f87417a7afbb755dfed4d66d175729` |
| `052_treasury_management.sql` | `74903631c442cd173ca8d650c373a9540e0fed215f82c03648b1758ba43d435b` |
| `053_shareholder_administration.sql` | `012a350697bc3af4b77edbec1505c479021373f66b1c76c68c4247883b6c8f9e` |
| `054_listing_cancellation_refunds.sql` | `6bc7fe02394151ce1965c1b6254a80347348309a7dff7c6eab50b4f67adc9eb6` |
| `055_withdrawal_management.sql` | `2c9639d386d4ecb0c6436a1fa1ded775e32c531143befbbf9b4e73e6d8fbaf2c` |
| `056_shipment_execution.sql` | `aad5791d71820ffc9875345e1eedb58d07d018eddfc40b1a97ebf9eee9eaea8d` |
| `057_shipment_expenses.sql` | `07f6ca3259136477fd5ec4f764516b98f53b3c3eb46fe2b849d2b2efd03615a9` |
| `058_kyc_evidence_recovery.sql` | `e67acbde183edfc7221efbf49be920f95752e80a7805320a0ff24cd6e669929e` |
| `059_shareholder_review_controls.sql` | `d8c248020018a82b78ceac5b0401b010a3f2016900c0f1e1bd1dd750fa911f25` |
| `060_shipment_sales_foundation.sql` | `24479e9578273c70613cb50e582b0faa4821a270b2fb915e1c4a1745aff78e6d` |
| `061_sale_proceeds_utilization.sql` | `9ed50eae22a5defb2ae28eb47c6f0e7f31d2fc73a285efec0977d54946e49193` |
| `062_shareholder_classification.sql` | `296a39a6ccbc2c88e49e75cede1f33ee75b084892854814e1ad3a3aaf81ab233` |
| `063_shareholder_waiver_funding.sql` | `9217b77e0fff4330035568c970b638e37abd63a5831f31baafb28f55b2b55901` |
| `064_treasury_overrun_funding.sql` | `5cfc981dbc97ebef9228afcd37c291e4277f31ffaab31bc0f514447ab98a6a69` |
| `065_shipment_amendments.sql` | `b9e1d9b16cf1cd16e1bf7def5761d05d36262f952307b1670b060a22ec086963` |
| `066_investment_review_binding.sql` | `331ed3456ae993e2533f88ef104cdc801b69fd873e35c9f1f0330e85f2546613` |
| `067_admin_overrun_workbench.sql` | `41291b1b1775aba0a3601342f80e2879385a153933c1406f61b0b6e383d0bd7c` |
| `068_admin_sales_commands.sql` | `abd7886cb8091ef1c2ad8c49c1406edf3ff3e621ca523a05adb517787ff0d8e0` |
| `069_staff_kyc_check_read_model.sql` | `26fdc4c93634857fde8096c2fb14848cac3eff263ea41511789f546d244f383d` |
| `070_investor_withdrawal_review.sql` | `909d6eb59e902b0c1e781ce373d325a92d1380c4fd70856a088b45c5236956f0` |
| `071_investor_notification_inbox.sql` | `b1b86ea24f7b013858fa22c99683d94089be682396a3aa017849c19ce2099772` |
| `072_investor_equity_read.sql` | `2d3d48ede7b705f504b3ed11c74b0a195d3dee463cfe92d064997dc7c477c1ea` |
| `073_investor_top_up_history.sql` | `6e8f3e06483e56bbd9585265f7c2649896c5aacb9105942005671deec3d25e5c` |
| `074_admin_staff_iam.sql` | `baa15cbbb5f56a2f5861c086fe3b83568dcf6bb6a8954c9b899c90e64a4a7b2f` |
| `075_admin_review_queue_page.sql` | `b7ff42bb72a4c484ad66b3fbad6dd29950716d6cdc6c5e473406e32521007e0f` |
| `076_admin_deal_broker_lifecycle.sql` | `a66e2e861d8a32a5f08986a909ef502d0df43c318b42a9799513dc36b61e94c2` |
| `085_admin_audit_search.sql` | `1b8e6bec6d065bde0dd673b09b42985a936b28e10b8121dbc666711a66f6733a` |
| `086_admin_staff_notification_inbox.sql` | `56e5f1c641bd5b524dd3734604720ee58513f27d5f11758b7e63296a7e35c596` |
| `110_outbox_worker.sql` | `eb069c21ae0632325282c3be49b9d2b96f4b63235afe04280f9bfbf2544c55b3` |
| `111_management_reporting.sql` | `a125553e2beec3bf5a2150892c164850b4c86287b68f8a0b8eae11367143015e` |
| `112_outbox_registration_notifications.sql` | `4ec131b006ecd89181b982053dfc2275024514ad7959fbf647584b0452610b74` |
| `113_domain_reporting.sql` | `153f69c6c029d7d7dc0d31e09074caaf3f1488e6e01291558d2ecd73c0e71fc6` |
| `114_settlement_diagnostic_revisions.sql` | `a34f45ab179c21e688f834fe08badaf5c2b3aa057f1d375b1f090a68c1c11c7e` |
| `115_worker_queue_isolation.sql` | `653da81f11d81a0ab5e0a6aaadb6686b1be89d6aea827e2c1ab10ae91fc098fc` |
| `116_financial_broker_reporting.sql` | `a6da270f949a2df5d9923ae77a1a9b49fa2175bbb34323df2ddc06d8fe349698` |
| `117_worker_local_dispatch.sql` | `7fc821042a7d3f345a520142903984c32b61c1122fca8c440efb48c3f0964960` |
| `118_listing_activity_reporting.sql` | `8793309f3d0de93fd8b7e316209847f045e0457b15b853951e7ae3ad677e2366` |
| `119_settlement_diagnostic_review.sql` | `6bd17c53ec5797a6736978c0d2d527ff2a7a04400c674af3c6b923f9062e47a3` |
| `120_worker_financial_event_dispatch.sql` | `fc88f9f0a2282a50955258852e308111e219f3d8e61d3183731d83a3e0710393` |
| `121_reconciliation_diagnostic_history.sql` | `9a89bcb771caddf8e3f2ea988bab7e04fe19d6d959edfa4fab30846b6863597b` |
| `122_financial_activity_reporting.sql` | `2c0673a73c422c9fa1cacac7c2563bf05fd950a69285961cb4284f76300d665e` |
| `123_domain_notice_events.sql` | `3cbede84b54f5fadd3d39a1547218b20ee03044e9ecc5e720103105c32a493da` |
| `124_operational_activity_reporting.sql` | `447892bb84c32b87f08bb5b48ef92089e198be245b5c88028bf720c15317b066` |
| `125_settlement_preparation_check.sql` | `b2d2853d6bc211dd26aebe4358d37f7090d7dd46ecf645f2dd78825d14e9f64f` |
| `126_treasury_export_jobs.sql` | `a42aeb7dcc92781f8b5b8becd2309378e51b371dc350992838e6476135c658b1` |
| `127_treasury_export_job_discovery.sql` | `283c110dac4a3ce8c423f8c886b9d2f84106064873134ffc3b72efb4c09072aa` |
| `128_settlement_diagnostic_integrity.sql` | `6673c6ccc422afa0dbbdf7ee7e432db62391b6459e9186d4b86d4eef74257fef` |
| `129_external_delivery_evidence.sql` | `eeef8f2c6ff127a09e431ef240124455858893424396b2a80ef4b968a3036ffd` |
| `130_reconciliation_diagnostic_retrieval.sql` | `7297ad979952ef77451647f8476146f203a286b5ad554e2ff5dd4c72518e3e1f` |
| `131_treasury_export_processor_capability.sql` | `25fc608bc43be5c6e611044fac13269e13c40d3d4d9d2acc691cd558bdb9d624` |
| `132_legal_consent_commands.sql` | `5808354654f04028f3511a0ba6c96d1e26ea877064fd53198b54ed59b42a1339` |
| `133_payment_diagnostic_evidence.sql` | `9b68f1a20f6672952556681c4387f640887df64f7dcc117e571800e5e24b2e3b` |
| `134_own_effective_legal_consent.sql` | `5e32c5a2cca2c16124551a065b3aa90f47aa958d31e9b397c4ae67f7e2901a8e` |
| `135_own_legal_consent_history.sql` | `977a8746d67e4cc8457a715a7f602df4476bdcd24bbbee95a6d74e4675acc9ca` |
| `136_legal_document_lifecycle.sql` | `b09e0f0c3fcab11c3404a3e000826812b004ae702fa03409c9c747ebdd13a5f1` |
| `137_common_service_command_receipts.sql` | `41fc7b682547ff8fcabdebd4be78130c30656b196f4aa107a7358fde89879267` |
| `138_own_application_comment_history.sql` | `260fa8b94f69f024d626c9e8c0ff2f18392b0fede2a774a408332750f5b2373a` |
| `139_outbox_queue_health.sql` | `0568b18aa56f005c13bb8696a5b1f1b59c3f5996cf406911cf16f87eb753430d` |
| `140_staff_application_comments.sql` | `da597fe2da7c0ff33e9534144795192763327daf60b2be56ff5405c76ee69dfe` |
| `141_amendment_aware_operations_reporting.sql` | `8067be9897bb2a0bcf6cd7098f711742734fde891d214d73df1874420e539496` |
| `142_shipment_change_notices.sql` | `b924925469fd2e51d875fb8f90dbaedd93ef9421f87978634f750a7c70b29298` |
| `143_investor_core_read_models.sql` | `ec73952b4c67a0c5c9f380557271638b690818f1aad7d5318f9232214e3a8ad3` |
| `144_owner_configuration_catalogue.sql` | `cce80eb84178f09b755432de85fe7c526a2c4d6350ff9208ef54489bfb279743` |
| `145_admin_batch2_review_models.sql` | `55f773a6e46acaeb006bfa35abb6290b5ef9c7c9cf5e397ca822689087b9fc8d` |
| `146_definer_search_path_hardening.sql` | `f942bcd305159ceac295a8133f2469986ed1a1e3ed5f2e1b442d16cf34069f2a` |
| `147_expense_evidence_upload.sql` | `9db24ed667942a0ce955eb856f28f9553461045613d73e17c043f195b76078cc` |
| `148_investor_verified_bank_pagination.sql` | `dcb1e94d760b28d503300f0b2de3c01b8b804ec3ddef059e24f94ba6ea7e173a` |
| `151_investor_recent_activity.sql` | `5a075dd11e54118866497837689224a1e18961364ed37db74544f6f4e17d0776` |
| `152_party_bank_accounts.sql` | `1cd5af3bc8000e0720b7a3bc266612afb4a688afecf0af44b1554b12701a6221` |
| `153_manual_topups.sql` | `4f1dba6b4a361bdb2a8c61654cce5d01576c9d275f26c178eb56efd08a4271af` |
| `154_manual_withdrawal_payouts.sql` | `c2805202201efc54c1b79e4b03f6d3ea7e6fe0cb48a62251c04117d3345b8fa0` |
| `155_manual_topup_reversals.sql` | `788d90a14cf479e61bef399be98537a87c0832413f1437cc0f7c351dd265cc66` |
| `156_manual_topup_history.sql` | `c34c5302adfe1d4a7cfea48a164ce8576fd0b32346f980753baaea182db2a726` |
| `157_manual_bank_notices.sql` | `94e498fee260af91c6837e94e267b4c4f0af491e2c4e6ffb152bc24b9c3939f7` |
| `158_manual_topup_review.sql` | `a4e01b0dc851f4f69c53f117650f368ee6368b6c28c04c59de830db6d1da2155` |
| `159_manual_payout_review.sql` | `b5d759ea8adbeba79eed90f4be34fdb82ccc79ddfacb98065f58c3bca4574855` |
| `160_manual_bank_access_log.sql` | `d63b11f4d4221cf763fa00f4ab417c263c72925ab499034907870e013b8aa5c3` |
| `161_manual_bank_updated_at.sql` | `b59da7e2ff10719e35c39558adfa96be6600858e350b7911552295938b080867` |
| `190_investor_withdrawal_outcome.sql` | `5b702bcdcbf1c92ea2ff504d6e6e6a757212238f9ef2d28b4cf51c052e286e85` |
| `191_investor_topup_ledger_receipts.sql` | `19deb35421f94eb322b5f8895de42b484de91e32f55ee89f5fe5a7b611d67535` |
| `192_investor_withdrawal_payout_receipts.sql` | `58a0fe65a7d060a9f4a8b61c533cc808b5703537e275b3ce1f65f1140582b0f9` |
| `193_investor_bank_verification_history.sql` | `cac6b4901605666ef8a0efda21befac22c9fae8cfc1c4d7e19ffa494601eedcb` |
| `194_investor_default_bank_preference.sql` | `97354391ff7dedc033f3f689a3c9ba75696f4d137bdf0b3a096fd0481ad5be58` |
| `195_investor_bank_history_archive.sql` | `f04a8d770dfb249266fe06122caa160519865d8282a01262ebaa8cd31e153c93` |
| `196_investor_bank_branch_and_country.sql` | `62cb372129170ffb1bf9c871e8232a1c1493c6928bb8a7b7e43048e0db9bbd31` |
| `197_investor_bank_return_and_correction.sql` | `9376654b168a8533bffb18d1948970ee47401f2ea212136a2eec82182cb52ecc` |
| `198_settlement_preparation_evidence.sql` | `69deab8b50b973b8096fc7004b22500588ffd808fb4473d20765242922d521d5` |
| `199_financial_command_outcome_discovery.sql` | `9f266a81c13681c57ceb8aa235d7c65e225a304f573a5ccb12636d98743b0b1c` |
| `200_settlement_expense_liability_evidence.sql` | `656777624fe155207ed540700a52536e16dfdea4b7f5d95b8138a63d1d37340c` |
| `201_settlement_v11_allocation_candidates.sql` | `34fb22c15825457dbbdee54f48d87ee44c5ad246f54221cbfeaa392253c31f83` |
| `202_listing_expense_retention_guard.sql` | `66d66f87cd9f9bce672bfd7a19741b861f206e14d2ced21bcf88b0712dfbc36b` |
| `203_settlement_v11_correction_evidence.sql` | `de5dfb2578a330440d02c766061c0d0f55508c5d1d7e7ef4b6384eeb6f814922` |
| `204_settlement_v11_recoverable_recognition.sql` | `77fad08de73dc68801e1ae541162d5877dba971e3600524e98ec329c61cfbe1e` |
| `205_settlement_v11_late_recovery.sql` | `6e7172d5547d735ec7a0c15276ee92cc8fa0f39b852e5b30449da0bbf90ebe3a` |
| `206_settlement_v11_late_recovery_execution.sql` | `ac170351159f09ccb40052b758b3fc9ccb73a00c17aaf2c63eeabe9db003d05e` |
| `207_settlement_v11_post_settlement_receipts.sql` | `2516ddc5611bd14ad519ee21d0c9c6d06c14ae65758a028d94bc920be0ce70b0` |
| `208_settlement_v11_general_financial_approval.sql` | `ce6e353d28257da3c91878e024b84e27a541851f2c31d56b91a02fe444ddf3b6` |
| `209_settlement_v11_atomic_execution.sql` | `672260255141b6dbb340d94fe24772759bcb064ae35a5d68e129601be7bf09b7` |
| `210_settlement_v11_scoped_writer_synchronization.sql` | `e4dbf8e867fc1efdf0359075ab04596f62ebcd8e628d5dd8c2fe1375bf3421f3` |

## Candidate identities and retained history

Accepted current allocations are the files above. Both historical `052` files stay. The 12 December 2026 audit recorded old Batch 2 numbers 096–102 (merged as 132–138), Investor's original candidate 139 (merged as 143), and Admin's original candidate 080 (merged as 144). See the [Backend reservations](../../../docs/production/database/BE-BATCH2-MIGRATION-RESERVATIONS.md), [Admin reservations](../../../docs/production/database/ADMIN-BATCH2-MIGRATION-RESERVATIONS.md), and [PR #89](https://github.com/shabibmr/shehnat/pull/89). This refresh does not renumber files and does not re-scan other branches.

Highest merged numeric prefix on this snapshot: 210.

The operator-applied staging inventory is still unchecked. DEP-03 stays partial until Batch 14 compares this manifest with the live database.

Before staging, follow [database identity reconciliation](../../../database/MIGRATION_IDENTITIES.md) and the [acceptance record](RELEASE_ACCEPTANCE.md). Compare applied full identities, checksums and schema. Rehearse the append-only plan on disposable PostgreSQL and record backup/restore results.
