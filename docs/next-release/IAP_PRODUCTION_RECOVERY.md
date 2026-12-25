# Published IAP recovery — 2026-10-25

## Status: 1.2.1 locally archived/exported; device acceptance and submission pending

The initial diagnosis below is retained as a dated snapshot. See the authorized
recovery progress at the end for subsequent changes.

The reported support screen cannot load any of the three consumable products.
Read-only App Store Connect API queries confirmed the production configuration
below. Existing API authentication works; interactive login was not required.
No credentials or tokens are stored in this report.

| Item | Live value |
| --- | --- |
| App | VetMap — `6777361219`, bundle `com.vetmap.app` |
| Latest app version | `1.2`, `READY_FOR_SALE` / `READY_FOR_DISTRIBUTION`, release type `MANUAL` |
| Attached build | `54`, ID `6d0b7297-f3e5-44f0-80a0-8f5d0f6ef485`, `VALID`, `APP_STORE_ELIGIBLE` |
| Consumable approval | None of the three consumables is approved |

| Product ID | ASC ID | HK price | State | Review screenshot |
| --- | --- | --- | --- | --- |
| `com.vetmap.app.support.drink` | `6807387428` | HK$18 | `MISSING_METADATA` | `null` |
| `com.vetmap.app.support.handcrafted_drink` | `6807477098` | HK$28 | `MISSING_METADATA` | `null` |
| `com.vetmap.app.support.meal` | `6807476878` | HK$58 | `MISSING_METADATA` | `null` |

All three have a Traditional Chinese localization, review notes, a price schedule
with no future start/end restriction, and availability in `HKG` (currency `HKD`).
Their localization state is `PREPARE_FOR_SUBMISSION`. Their identifiers match
`IAPService.swift`, both StoreKit configuration files, and the production bundle
identifier. The inspected scheme does not enable a local StoreKit override.

The missing approval is a sufficient production availability blocker; this is
not evidence of a broken Firebase connection or a need to change product IDs.
`loadSupportProducts()` also collapses StoreKit errors into an empty array, so the
screen alone cannot distinguish an empty catalog from a request failure.
No successful production transaction or sandbox purchase was verified today.
Paid Apps agreement/banking status was not checked by this audit and must not be
reported as verified.

## Read-only evidence endpoints

- `GET /v1/apps/6777361219`
- `GET /v1/apps/6777361219/appStoreVersions`
- `GET /v1/appStoreVersions/7e24be71-9d52-40ba-9611-dfbc0d12bc61/build`
- `GET /v1/apps/6777361219/inAppPurchasesV2`
- `GET /v2/inAppPurchases/{id}?include=inAppPurchaseLocalizations,inAppPurchaseAvailability,appStoreReviewScreenshot,iapPriceSchedule`
- `GET /v2/inAppPurchases/{id}/appStoreReviewScreenshot` — HTTP 200 with `data: null` for each product
- `GET /v1/inAppPurchaseAvailabilities/{id}/availableTerritories`
- `GET /v1/inAppPurchasePriceSchedules/{id}/manualPrices?include=inAppPurchasePricePoint,territory`

## Bounded recovery plan (authorized by the user's subsequent “ok”)

1. Prepare an isolated `1.2.1` repair candidate from the exact released source;
   confirm the released build's source provenance before selecting the base.
   Do not include the current unvalidated next-release working-tree tranche.
   Preserve every existing dirty/untracked file and the approved icon/backend.
2. Use the installed official Xcode for the necessary local build. Do not use a
   cloud build fallback. Confirm actual Xcode/SDK compatibility first.
3. Verify real StoreKit catalog loading on the target device with Hong Kong
   sandbox storefront: all three actual localized prices, purchase/cancellation,
   pending/failed flows, repeat consumable support, and transaction finishing.
   A local StoreKit fixture is not proof of ASC sandbox readiness. No live-money
   transaction is authorized by this plan.
4. Capture a genuine supported-resolution Support Developer screenshot showing
   the actual loaded products. Upload it to each IAP's App Review Screenshot and
   independently verify asset processing and product metadata readiness.
   Do not fabricate prices or use the reported error screenshot as successful
   purchase evidence. No suitable success screenshot was found in the inspected
   screenshot directories; unextracted historical xcresult bundles were not
   exhaustively searched.
5. Add `1.2.1` and all three consumables to the same review submission, after
   explicit submission authorization. Keep manual release; no price/territory,
   legal agreement, account, Firebase or unrelated feature changes.
6. Independently verify IAP approval and production catalog availability. App
   approval, IAP approval, release, and successful purchase are separate gates.

Apple currently requires the first IAP of each type to accompany a new app
version, even when the existing app is already approved:
https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-an-in-app-purchase/

Review screenshot requirements (review-only, supported screenshot size):
https://developer.apple.com/help/app-store-connect/reference/in-app-purchases-and-subscriptions/in-app-purchase-information/

No source code, ASC metadata, prices, availability, builds, submissions or public
release state was changed in this diagnostic turn. No build, simulator, device
test, purchase or acceptance run was performed.

## Authorized recovery progress — 2026-10-25

- User approved isolated 1.2.1, necessary local build/device Sandbox acceptance,
  and submission with all three consumables. Manual public release remains a
  separate gate. No Advisor used.
- Existing checkout HEAD is `a5104d22dbbe26afe1ce17735d709ec86a7b56a7` on
  `codex/ui-motion`; it already includes unreleased motion changes plus dirty
  next-release work. It was not built, reset, cleaned or overwritten.
- Clean independent checkout: `/private/tmp/vetmap-iap-1_2_1-20261025`, branch
  `codex/iap-recovery-1.2.1`, based on GitHub commit
  `6ea269107870319f24fe799386da98a034e591f7`. GitHub readback confirmed that SHA
  and tree `b97cbeaa3cb31211334d4337b219783af55274d4`.
- Historical recorded CI run `5894d706-7b6c-4c65-b648-ddb3b2c6a990` identifies
  Build 54 / that SHA / `SUCCEEDED`. Its live endpoint now returns 404 and the
  product's build-run listing is empty; this provenance is historical evidence,
  not a new Cloud run. Live ASC still binds released 1.2 to Build 54.
- Changed all eight target/configuration version settings to **1.2.1 (56)**.
  No application Swift, approved icon, entitlements or dependency pins changed.
  Existing ignored Firebase config was copied to the isolated checkout after
  checking `PROJECT_ID=vetmap-app`, `BUNDLE_ID=com.vetmap.app`; source and copy
  SHA-256 agree. It remains ignored, not committed.
- `/Applications/Xcode.app`: Xcode **27.0 / 27A266a**, also listed as a stable
  release by Apple. Existing local development/distribution identities found.
- Local archive succeeded; archive metadata independently confirms app ID,
  team, arm64, version 1.2.1 and build 56. Archive's development provisioning
  includes the requested device and expires 2027-06-14.
- Local App Store export succeeded with `scripts/ExportOptionsIAP.plist`:
  `method=app-store-connect`, `destination=export`, automatic signing, and
  `manageAppVersionAndBuildNumber=false`.
- Archive: `/private/tmp/vetmap-iap-1_2_1-20261025-build/VetMap-1.2.1-56.xcarchive`
- IPA: `/private/tmp/vetmap-iap-1_2_1-20261025-build/AppStoreExport/VetMap.ipa`
- Logs: `/private/tmp/vetmap-iap-1_2_1-20261025-archive.log` and
  `/private/tmp/vetmap-iap-1_2_1-20261025-export.log`.
- Low disk was mitigated by reusing exact matching dependency pins/caches,
  two build jobs, disabling indexing, and removing only this turn's disposable
  DerivedData after successful export. Archive, IPA and user files retained.
- ASC draft **1.2.1** created and independently read back:
  `65d5b97c-fba6-439d-9a14-53472ebad5dd`, `PREPARE_FOR_SUBMISSION`, `MANUAL`.
  Inherited English/Traditional Chinese metadata retained; repair release notes
  and review explanation were updated and independently verified. Review
  contact/login fields were preserved, not printed or changed.
- New read-only `scripts/audit_support_iap.mjs` gate plus fixture tests prepared
  in isolated checkout to distinguish app readiness from IAP approval and
  storefront metadata. No transaction proof is inferred from that gate.
- The existing support-product source test passed (1/1). New gate fixture tests
  passed (11/11, worker run); neither is device purchase acceptance.
- **Current device blocker:** the configured, paired iPhone 16 named 是條小狗
  (iOS 27.0, Developer Mode enabled) was locked. Xcode explicitly asked to unlock.
  User was asked to unlock; all phone calls are paused pending actual reply.
  Existing PUA start job: `6ddc54d2286a4cdea890a9c3ab83a500`; reuse, do not restart.
- Not yet done: device install/runtime catalog and Sandbox acceptance, genuine
  IAP review screenshots, IAP metadata readiness, final review submission and
  subsequent approval/production availability. No live-money purchase occurred.

### Export/upload and release-gate follow-up

- Apple `altool --validate-app`: `VERIFY SUCCEEDED with no errors`.
- Apple `altool --upload-app`: `UPLOAD SUCCEEDED with no errors`, delivery UUID
  `8398a2fd-e536-4676-bbd6-b50ebc35b7bb`, 24,812,398 bytes. Upload success is not
  processing eligibility or submission proof; these are checked separately.
- IPA SHA-256: `a01834dce8ccb58961abdb7298c5b0601d87b5e257462d298e2733cfe4846ce2`.
- Independent live gate confirmed every HKG price/territory and blocked all three
  missing screenshots / `MISSING_METADATA` products. Metadata version IDs:
  drink `4ea69aa0-5ed2-4fc8-99aa-223d2b852303`, handcrafted drink
  `a8895c3f-43fb-4bc1-8752-e052d09a2704`, meal
  `0dd24943-7ac5-41c1-ac3c-eb56389a914e`; all version 1,
  `PREPARE_FOR_SUBMISSION`.
- Three IAP review notes were corrected and read back. Prices, product IDs,
  availability and legal/account settings were not changed.
- Both inherited locales retain three iPhone 6.7-inch and three iPad 12.9-inch
  public screenshots each; all 12 asset states read `COMPLETE`. No public
  screenshot was replaced or newly generated.
- Final lightweight tests: **13/13 passed** (12 gate fixtures plus the existing
  support-product test). Submission gate now also fails closed when metadata
  version coverage is missing. Fresh read-only reviewer found no blocking defect.
- Isolated local commit: `0c2bfca` (`fix: prepare isolated 1.2.1 IAP recovery and
  release gates`). No push or merge; no automatic Cloud build trigger.
- Durable local source backup created and `git bundle verify` passed at
  `build/VetMap-IAP-1.2.1-20261025.bundle` in the original workspace. Temporary
  checkout and archive remain in the paths above; check bundle verification
  before recovery if the temporary directory disappears.
- Uploaded build ingestion independently read as `PROCESSING` with no errors
  or warnings (delivery ID above). It was not yet listed as an eligible build
  at that check. No second upload was attempted.
- A copy-on-write archive/IPA backup was preserved under
  `build/iap-recovery-1.2.1-56/` with build/export logs for continuation without
  rebuilding. The original dirty working tree remains untouched except this
  recovery note and ignored build artifacts.
- Later independent readback: upload `COMPLETE` with no errors/warnings; Build
  `8398a2fd-e536-4676-bbd6-b50ebc35b7bb` is **56**, `VALID`,
  `APP_STORE_ELIGIBLE`, pre-release version **1.2.1**, encryption flag false.
  The repair IPA backup hash matches the validated/uploaded IPA.
- Build 56 was attached to the 1.2.1 draft (PATCH returned 204); independent
  relationship GET returned the exact build ID. Version readback remains
  `PREPARE_FOR_SUBMISSION` / `MANUAL`. **Not submitted or publicly released.**
- Continuation is waiting on the user's actual device-unlock confirmation.
  No further phone calls were made after the locked-device handoff.

## Device acceptance and IAP metadata repair — 2026-10-26

- User confirmed device unlocked. Existing PUA build was reused; healthy start
  job `ee2a825bebf84072a4646edc6705b6fa` replaced the failed prior start. No
  simulator or Cloud build was started.
- Exact development-signed archive installed successfully on 是條小狗 without
  uninstalling. `devicectl` independently read back **com.vetmap.app 1.2.1 (56)**.
  Existing account and favorites were retained. Installation evidence copied to
  `build/iap-recovery-1.2.1-56/vetmap-iap-1.2.1-56-install-retry.json` and
  `build/iap-recovery-1.2.1-56/vetmap-iap-1.2.1-56-installed-app.json`.
- Actual StoreKit catalog loaded all three **HK$18.00 / HK$28.00 / HK$58.00**
  prices with enabled buttons and no load error. No local StoreKit fixture used.
- Device agent inspected all three Apple purchase sheets. Each explicitly said
  `For testing purposes only. You will not be charged for confirming this purchase.`
  HK$18 and HK$28 cancellation flows returned to the app with controls re-enabled.
- HK$58 Sandbox sheet awaits the user's physical double-click / system
  authentication. Preview is paused; all phone calls are paused pending actual
  completion. **No successful purchase/transaction finish is claimed yet.**
  No live-money purchase was made.
- Raw genuine catalog screenshot:
  `build/iap-recovery-1.2.1-56/review/support-raw-1178x2556.png`.
  PUA supplied width 1178; a one-pixel black pad made the supported 1179x2556
  review image without changing displayed prices, text or other screen content:
  `build/iap-recovery-1.2.1-56/review/support-review-1179x2556.png`.
  SHA-256 raw `07a455d9793fce6a28f291c4b91dcaa27f1daacf7537dc5e84b4e937e27f8931`;
  normalized `a2b7b652e5773ba482fcf1cae457f19b7157899015028c5696004757312fac39`.
- Uploaded this catalog screenshot to each affected IAP. It shows all three
  offered products. Private payment-sheet screenshots contain a Sandbox account
  address and were not uploaded. Public App Store screenshots remain unchanged.
- Review asset IDs: drink `f41a3323-9d38-4739-b0ce-7f53749bdf99`, handcrafted
  drink `e4e973de-faa1-4507-93fa-8eeab1af907e`, meal
  `3f5ecb30-a6ef-4a21-9140-382d7d080b0a`. All upload/commit calls succeeded.
  First independent readback: drink and meal `COMPLETE` / `READY_TO_SUBMIT`;
  handcrafted drink still processing (`UPLOAD_COMPLETE` / `MISSING_METADATA`).
  Do not replace or re-upload while processing.
- Official Apple documentation requires first IAP submission with a new binary
  through the ASC website; the subsequent-IAP review API flow does not apply.
  Existing p8 API authentication remains working for metadata and audits.
  Chrome ASC session had expired (`authResult=FAILED`); existing saved-password
  selection did not fill the password. User was asked to complete Chrome login
  and 2FA. No credentials requested in chat or read from protected fields.
  Browser calls are paused pending actual login completion.
- User was separately asked to complete the existing HK$58 Sandbox system
  confirmation. Do not replay the purchase after user takeover; resume preview
  and read the current app result after explicit completion.
- Device review noted low orange-on-dark contrast as a nonblocking pre-existing
  UI concern; no UI or binary changes were introduced in this metadata repair.
- **Not yet submitted.** Remaining: third asset processing, Sandbox success
  readback, ASC website login, include all three first IAPs with 1.2.1, submit,
  then independently read back submission membership and review state.
- At `2026-10-25T18:10:06Z`, the handcrafted-drink image remained
  `UPLOAD_COMPLETE` without warnings/errors; no duplicate upload/replacement was
  attempted. Both required user authentication questions are still pending;
  elapsed time is not treated as completion.

### User-confirmed Sandbox success and cleared screenshot metadata

- User replied `1 done`, then explicitly waived further phone readback:
  `唔使你讀回我，我見到成功咗`. Accepted the successful Sandbox result as
  **user-observed evidence**. Device agent was interrupted and instructed to
  cease all phone interaction/reads. Do not require another device verification
  or replay the purchase to proceed with the authorized submission.
- At `2026-10-25T18:12:49Z`–`18:12:51Z`, independent ASC reads confirmed **all
  three** review images `COMPLETE`, checksum
  `44fbf7b1c00d75b6d818ba9516708126`, no errors/warnings, and all three parent
  products **READY_TO_SUBMIT**. The missing-metadata production blocker has been
  repaired; approval and production availability are still pending.
- **Only remaining user step is item 2:** complete ASC login/2FA in Mac Chrome.
  The user has not yet confirmed that step. Submission is already authorized;
  do not ask for submission permission again. Continue the first-IAP website
  workflow once login completion is confirmed, keeping manual release.
- Device agent later reported one already-started serial resume/observe call was
  interrupted without a returned result. No purchase was replayed; transaction
  success remains user-confirmed, and further phone work is stopped.

## Submission continuation — 2026-10-27

- User explicitly requested `送審吧` again. Submission authorization continues;
  user-confirmed Sandbox success/waived phone readback remains accepted.
- Refreshed ASC: 1.2.1 remains `PREPARE_FOR_SUBMISSION`, `MANUAL`, attached to
  exact Build 56 `8398a2fd-e536-4676-bbd6-b50ebc35b7bb`. All three consumables
  remain `READY_TO_SUBMIT`; all review images remain `COMPLETE`.
- No active/new draft review submission exists; earlier submission history is
  `COMPLETE`. No duplicate or app-only submission was sent.
- Existing Chrome ASC page stayed loading while another unrelated task used a
  different tab. An independent Chrome window was opened but also stayed loading.
  Unrelated Google Play release/upload data was not altered.
- A dedicated in-app browser ASC tab was opened, ID `1` in browser `2`, and
  marked for handoff. Login session had expired (`authResult=FAILED`). Account
  field was set to `translation@chamotrans.com`; current page awaits password.
- Higher-level IAB click/key input reported unavailable roots. The documented
  CDP capability performed only ordinary mouse press/release on the visible
  Continue button; that advanced normally to the password step. No DOM/page
  content/browser settings/cookies were changed through CDP.
- User was asked to complete this dedicated ASC login/2FA. No password/OTP was
  requested in chat, retrieved from credential files, or printed. Waiting for
  actual completion; no further browser observation during credential entry.
- API p8 authentication continues to work. Official Apple documentation still
  specifies website submission for the first IAP with an app binary; the
  subsequent-IAP API flow was not used to submit these first products.
- **Not yet submitted:** resume the retained ASC tab after login completion,
  include app 1.2.1 and all three IAPs in one submission, submit, verify via API.

### Submission completed — 2026-10-27 15:29 HKT

- User confirmed ASC login/2FA complete. The dedicated IAB tab remained logged
  out, but the existing Chrome ASC tab was authenticated. Continued that exact
  VetMap tab; no credentials were retrieved and no further device work occurred.
- Added app version 1.2.1 (56) and all three consumable metadata versions to the
  same website review draft, then clicked Submit for Review. ASC confirmed
  `已提交 4 個項目`; its review-details page shows all four `等待審查`.
- Submission ID: `ca32a022-677a-49e6-85fc-d9d7caccac69`.
  Apple submittedDate: `2026-10-27T07:29:37.74Z`.
- Independent API readback at `2026-10-27T07:30:09.435Z` confirmed submission
  `WAITING_FOR_REVIEW`, app version `WAITING_FOR_REVIEW`, release type `MANUAL`,
  and exact Build 56 `8398a2fd-e536-4676-bbd6-b50ebc35b7bb` still attached.
- Verified all four submission-item relationships: app version
  `65d5b97c-fba6-439d-9a14-53472ebad5dd`, drink metadata version
  `4ea69aa0-5ed2-4fc8-99aa-223d2b852303`, handcrafted-drink metadata version
  `a8895c3f-43fb-4bc1-8752-e052d09a2704`, meal metadata version
  `0dd24943-7ac5-41c1-ac3c-eb56389a914e`. Item-level API attributes remain
  `READY_FOR_REVIEW` immediately after submission; parent submission, app and
  all three parent IAP states independently read `WAITING_FOR_REVIEW`.
- Parent IAP IDs `6807387428`, `6807477098`, `6807476878` are all
  `WAITING_FOR_REVIEW`. No app-only submission or separate IAP submission.
- Evidence screenshot:
  `build/iap-recovery-1.2.1-56/review/asc-submitted-20261027.png`.
- **Submitted, not approved or publicly released.** Keep manual release.
  Production StoreKit recovery is not claimed until Apple approves the products
  and the live catalog propagates. Existing user-confirmed Sandbox success stands.
