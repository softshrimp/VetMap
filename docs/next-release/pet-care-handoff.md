# Pet care implementation handoff — source only

## Added source files

- `VetMap/Models/PetCare.swift`
- `VetMap/Services/PetCareStore.swift`
- `VetMap/Services/PetCareNotifications.swift`
- `VetMap/Views/PetCare/PetCareHomeView.swift`
- `VetMap/Views/PetCare/PetVisitsView.swift`
- `VetMap/Views/PetCare/PetExpensesView.swift`
- `VetMap/Views/PetCare/PetRemindersView.swift`

Parent owns Xcode project registration, ProfileTab navigation, auth integration, Firestore rules, callable deployment and string catalog merge. `PetCareHomeView()` is the public navigation entry. `PetCareStore.shared.resetSession()` clears listeners, arrays and local care alerts for explicit auth/account deletion cleanup. The store also observes Firebase Auth directly.

## Source flows

- Multiple private pet profiles with species, optional actual/estimated birth date, optional weight, owner-entered allergies/medication, usual clinic.
- Owner-confirmed profile deletion through `deletePetProfile` callable; no direct parent-document deletion. Client filters deletion-in-progress profiles before decoding.
- Planned/completed visits with preparation questions and post-visit notes; explicit selected-content ShareLink preview. No automatic public review/quote creation.
- Separate HKD ledger using integer cents, optional actual amount, month/year estimated and actual totals; records without actual amounts excluded from actual totals.
- Local reminders with explicit per-account/device opt-in and system permission, complete, postpone to a user-picked date, cancel, daily/weekly/monthly repeats. Completion uses a Firestore transaction to avoid creating duplicate next occurrences when family members complete concurrently. The completing account and time remain in the record.
- Device notifications contain generic copy, not pet names, medications or health details. Each selected pet schedules at most the next 20 future active reminders. Recurrence creates the next item after completion; this is not an autonomous medical schedule.
- Notification scheduling now captures account, pet and request generations across permission and scheduling awaits. Account changes invalidate synchronously before cleanup starts; membership removal invalidates that pet synchronously. Stale scheduling completions remove only their unique request, so they cannot re-add an old account's notification or remove a newer request with the same reminder ID. Non-repeating time-interval triggers preserve the intended future instant without interpreting date components in a changed time zone. This source change has not been executed or validated.
- Family sharing links use parent-owned `PetCareSharingView(petID:ownerID:memberIDs:editorIDs:)` and `JoinPetCareSharingView()`. Home refreshes when `.petCareSharingDidChange` is posted.
- Account-generation and listener-generation checks reject stale callbacks. Cached-only private snapshots are not displayed before current server authorisation; record views/editors hide when account, pet selection or membership changes.

## Boundaries

- No builds, compiler parsing, tests, simulator, real-device checks, acceptance, deployment, production writes, commits or pushes were performed by this worker, as requested.
- These are unvalidated source changes, not proof of runtime readiness.
- Firebase rules and `asia-east1` callable functions must be deployed and verified in a separately authorised round before cloud-backed care works. Errors are surfaced rather than using a fake local-success path.
- Local reminder delivery is not push or background cross-device sync. Open each pet's reminder page after remote changes to refresh this device's scheduled notifications. OS notification limits and real-device behaviour remain unverified.
- Private photo and visit-document attachments are not implemented in this tranche. They need authenticated Storage access, upload/download lifecycle, deletion and device verification; no insecure public download links were introduced.
- `docs/next-release/pet-care-localizations.json` supplies all source keys in zh-Hant-HK, zh-Hans and English for parent integration. Catalog extraction/placeholder compatibility has not been compiled or validated.
