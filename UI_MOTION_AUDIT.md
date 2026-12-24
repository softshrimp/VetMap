# VetMap UI motion and readability acceptance

> **Superseded (2026-12-24):** the visual and motion contract below is retired. See `VISUAL_SYSTEM.md`. The release evidence, privacy-clearing rules and device gates remain valid history.

## Objective

為任何可以添加的元素創建退出/進入動畫。流暢。尋找其他機會。改進 UI，保持極簡主義，讓它看起來吸引人且易於立即視覺解析。

This is not complete until the rendered UI and interaction checks below pass. A syntax check is not an iOS build or visual acceptance.

## Motion contract

- Shared motion is a brief 0.24-second smooth transition: subtle fade with 8-point entry / 4-point exit movement. No broad animation on map pins or authenticated screen replacement.
- Reduce Motion disables custom spatial animation, shimmer, confetti and press scaling. Native navigation, sheets, dialogs and page swipes retain system behavior.
- Public catalog/filter changes animate on stable visible IDs, not entire mutable models. Errors, empty states, validation and counters have narrow state triggers.
- Private or moderated content must disappear immediately on session changes or blocking. No decorative delayed removal across those boundaries.
- Forms remain mounted while typing. Removing conditional coordinate/cost inputs clears their focus. Drafts and all community functionality remain intact.
- Onboarding copy, start button and legal links stay readable without entrance timers. Page content scrolls; accessibility text sizes omit nonessential artwork.
- Support options use stacked title/description/price at accessibility sizes. No purchase semantics or live prices are changed.

## Implemented surfaces

| Surface | Changes | Verification still required |
| --- | --- | --- |
| Shared feedback | Consistent transitions, cancellable press state, Reduce Motion shimmer/confetti policy | Device animation and cancellation |
| Map and clinic discovery | Filter/search clear, urgent state, status banners, carousel loading/empty/results, list/grid results | Deep-night urgent filtering and map selection while filtering |
| Clinic detail and community | Loading sections, errors, public review/quote insertion, focus-safe conditional fields | Focus removal, block/report immediate disappearance |
| Services and insurance | Search/filter results, zero-results recovery, three browse modes, cards and similar plans | Cloud UI search/browse checks and iPad layout |
| Onboarding and account forms | Native paging with persistent copy/actions, scrolling large-text layout, narrow feedback/spinner transitions | Cloud normal and AX5/Reduce Motion tests; device keyboard |
| Chat and profile | Private-session-safe changes; error feedback and badge updates | Account switch/sign-out/block checks on real session |
| Support developer | Clear price grouping, accessibility vertical layout, loading/error/success feedback | Device layout; do not perform a real purchase |

Native navigation, system alerts, sheets, context menus, and List edit/swipe mechanics are not replaced with competing custom animation. Premium remains disabled by the existing feature flag; its unused upsell is not part of the shipped UI.

## Current evidence — 2026-09-08

- Fresh original-snapshot review: `fix-first`. Findings covered onboarding state coalescing, accessibility Dynamic Type overflow, and focus cleanup. Parent removed timer-based onboarding reveals, added scrolling/decorative reduction, and cleared conditional-field focus. Fresh re-review is required after integration.
- Explicit-path Swift frontend parse and `git diff --check` passed for the 29 current UI/test source files. Full directory git scans can stall on iCloud dataless objects; explicit source paths are used instead.
- Final integrated source regression run passed 29/29; a separate set covering catalog favourites, last-known-good community refreshes, latest-request isolation and App Review copy passed 10/10 (39 unique tests). Cloud UI tests remain pending; duplicate reruns are not summed.
- Added real XCUI interaction tests to the existing Cloud-tested screenshot target: onboarding page/action continuity, AX5 plus Reduce Motion, and service browse/search-clear recovery. They capture screenshots for visual inspection. Accessibility launch overrides are DEBUG-only and do not persist device settings.
- A second fresh review found a read-only SwiftUI environment key used as a writable override and an immutable UserDefaults launch-argument fixture. Both were corrected before Cloud: the app motion getter composes the real system preference with a custom internal test override; the onboarding fixture resets the persistent key in DEBUG App initialization, so Start can change it. A macOS SwiftUI API probe including the actual shared helpers passes typecheck. This tests the app policy, not the OS-wide Reduce Motion setting; real device settings still need acceptance. All 39 regression checks passed again after these corrections.
- Work is isolated on branch `codex/ui-motion`. Fresh review `motion_review_v3` returned **ship** for the 29-file source candidate after the final corrections, with no findings and independent explicit-path parse/patch checks. This is source readiness only, not Cloud or device acceptance.
- Latest successful Xcode Cloud remains old Run 54 / source `6ea269107870319f24fe799386da98a034e591f7`. Candidate Run 55 was created but canceled before starting; see dispatch evidence below.
- Physical device `是條小狗` is currently connected. Installed VetMap is the App Store version **1.1 (49)**, not the new motion candidate. iPhone Mirroring was opened and a reconnect attempted but still reports paused. This is device/version evidence only, not new-build UI validation.

## Change ownership

The existing uncommitted `ProductListView` list/grid/detail modes are retained and extended, not discarded or attributed as new work. Any release candidate containing this file must retain those modes. Unrelated user changes to the main scheme, general UITests, archive/export scripts, legacy logs and duplicate/untracked files must not be included automatically. No production data, StoreKit price, account state or App Review submission is changed by this UI work.

## Remaining completion gates

### Candidate dispatch — 2026-09-08

- Source candidate `4b2c35a` was committed and pushed to `codex/ui-motion`; draft PR #1 preserves unrelated workspace changes. GitHub validation run `34165492332` passed.
- Two manual Xcode Cloud start requests returned server-side HTTP 500. Live workflow history still ended at Run 54; no duplicate candidate build was observed. The existing branch-push trigger will be temporarily extended to this candidate branch and restored after dispatch verification.
- ASC 1.2 draft `7e24be71-9d52-40ba-9611-dfbc0d12bc61` was created with manual release. No old build is attached and no review submission has been sent.
- Candidate documentation commit `37fe550afe961ea4719c4b38fb8a326f65ac36af` triggered Run 55 (`51956b07-523e-414a-858e-882b30d7ca85`). Apple returned terminal `CANCELED`, `startedDate: null`, `cancelReason: null`, zero actions and zero builds. This is not a build/test pass. The temporary candidate-branch rule was removed and the original main-only trigger read back successfully.
- Chrome's VetMap ASC page redirects to login with `authResult=FAILED`; user login is requested to inspect the Cloud cancellation reason. API access remains functional for metadata. Both 1.2 locales now have update notes for optional one-time support, strict urgent-mode filtering and accessible UI refinements. The inherited review detail's obsolete no-IAP statement was replaced with the three consumable product IDs and support flow, while existing contact/demo credentials were preserved and read back. The three IAP review screenshots and exact new binary are still required; no submission has been made.

1. Done: integrate, inspect the full diff and pass a new fresh read-only review.
2. Done: commit only the motion-related source/test/documentation scope; preserve unrelated dirty files.
3. Run Xcode Cloud for the exact candidate commit and inspect Test/Archive terminal results and UI screenshots. Do not run local xcodebuild/archive on this macOS Beta host.
4. Install the exact Cloud development artifact on `是條小狗`; verify ordinary/Reduce Motion behavior, filter/search/empty recovery, conditional-field keyboard behavior, large text, and privacy-clearing boundaries. Collect actual rendered evidence.
5. Reconcile any runtime findings and rerun the relevant gates before claiming the original objective complete.

The separate 1.2 submission gate now has its version record and updated notes, but still needs the new build attachment and the three IAP review screenshots. Those ASC prerequisites are not proof of this UI goal and must not substitute for runtime acceptance.
