# Messaging and contribution source changes

Implementation only. No build, parse, tests, simulator, physical-device run, screenshots, deployment, commit or push were performed for this work, as requested.

## Integration owned by parent

- Register new app sources: `Services/ChatDevicePreferencesStore.swift`, `Services/MyContributionsStore.swift`, `Views/Chat/ChatClinicPicker.swift`, `Views/Profile/MyContributionsView.swift`.
- Add `MyContributionsView()` navigation from the signed-in profile.
- Merge `community-localizations.json` into the app target's `VetMap/Localizable.xcstrings`.
- On successful account deletion, before resetting the active auth user, call `try ChatDevicePreferencesStore.shared.removeAccount(userID: deletedUserID)` and surface/log any cleanup failure. Ordinary sign-out deliberately retains same-account device-only drafts; `ChatStore.resetSession()` clears all active in-memory preferences.

## Data boundary

- Existing `conversations` and `messages` Firestore writes/schema remain unchanged. A clinic contact card is ordinary text (name, address, phone and a call-to-confirm reminder), added to a draft before explicit send. It carries no claimed live opening status and creates no recipient or content bypass.
- Device-only drafts, retry text, last-read message metadata and mute preferences live in Application Support/VetMap/ChatPreferences, one base64url-encoded UID filename per account. Writes are atomic, iOS complete file-protected and excluded from backup. No cloud preference sync or push notification delivery is implemented.
- Muting hides unread indicators and excludes that conversation from the unread-only filter on this device. It does not suppress server messages or alter block/report rules. Unread is a conversation indicator, not a message count.
- `MyContributionsStore` reads the existing `submissions` collection with `authorId == uid` and `reports` with `reporterId == uid`. Existing own-record read rules support these queries; no new backend contract or composite index is required. Results are owner/generation guarded, server-only and are not copied to a new local cache.
- Follow-up opens the existing support email with a reference ID only; it neither rewrites the moderation queue nor promises a moderator reason. Related clinic navigation resolves the current public clinic collection and moderation removals.

## Deferred acceptance cases

Account A to B and sign-out during load/send; device locking and protected-file errors; failed send with a newly typed draft; kill/reopen draft recovery; opening unread conversations; mute/unmute and filter; blocked recipient; maximum message length; stale/deleted clinic contact card; all contribution statuses and backend read denial; VoiceOver/Dynamic Type and all three locales. Remote push remains a separate authorized setup/deployment task.
