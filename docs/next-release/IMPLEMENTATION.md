# VetMap next release — source implementation

## Scope and explicit gates (2026-10-13)

The user accepted the broader next-release plan, requested multiple implementation
agents without Advisor, and explicitly deferred acceptance because this Mac has
limited resources. No build, test suite, app run, simulator/device, screenshot,
rules/functions deployment, upload or submission was performed in this round.
Source changes are candidates, not verified release artifacts. One discovery
worker ran `swiftc -frontend -parse` despite the explicit no-parsing instruction
and reported exit 0; this exception was disclosed to the user, is not accepted as
build/runtime evidence, and further checks were stopped. The parent did not run
an independent reviewer or compiler. A broad `git diff --stat` inventory stalled
and was cancelled; no full-diff acceptance is claimed.

Existing uncommitted changes, production Firebase configuration, authentication,
community contributions, moderation and messaging must be preserved. The current
local-build policy supersedes the historical Cloud-only policy; no build is
authorized by this round's deferred acceptance.

## Implementation lanes

| Lane | Scope | State |
| --- | --- | --- |
| Clinic discovery | Three-clinic comparison, urgent context, offline contact cards | Source implemented |
| Private pet care | Profiles, visits/preparation, expenses, local reminders | Source implemented |
| Private attachments | Authenticated photo/PDF upload, preview, explicit share and deletion | Source implemented |
| Community workflows | Device drafts/read markers/mute, clinic cards, own contributions | Source implemented |
| Family sharing | One-use invitations, view/edit access, revocation/leave, owner deletion | Source implemented; backend not deployed |
| Directory maintenance | Missing/expired/expiring queue, official-source links, append-only draft revisions | Partial source implemented; live publication/holiday exceptions not implemented |
| Integration | Profile/admin entry points, 23 new Swift files registered, 369 new catalog keys, access rules | Source integrated; unvalidated |

Four implementation workers were used with disjoint ownership; the parent handled
integration, backend contracts and maintenance. No Advisor lane was used.
The SwiftUI skill informed small view sections, stable identities, account-scoped
state and three-language copy; it was not treated as evidence of SDK compatibility.

## Source handoff

- `VetMap/Views/TabViews/ProfileTab.swift`: care, contributions and offline contacts.
- `VetMap/Views/PetCare/`: profile, visits/share selection, expenses, reminders and
  family access; `VetMap/Views/PetAttachments/` supplies private files.
- `VetMap/Views/Clinics/`: comparison and saved public contact snapshots.
- `VetMap/Views/Chat/`: device-scoped drafts, unread conversations, mute and contact cards.
- `VetMap/Views/Admin/ClinicMaintenanceView.swift`: metadata health and draft workflow.
- `FirestoreRules.rules`, `StorageRules.rules`, `firestore.indexes.json`: new private
  collections/storage and maintenance drafts. These files have not been deployed.
- `functions/pet-sharing.js`: `createPetInvite`, `inspectPetInvite`, `acceptPetInvite`,
  `revokePetInvite`, `changePetMember`, `deletePetProfile`, region `asia-east1`.
- `functions/purge-user-data.js`: owned pet subtree/file deletion, shared membership
  removal and authorship anonymisation; existing account deletion remains separate.
- `VetMap/Localizable.xcstrings`: merged English, Simplified Chinese and Hong Kong
  Traditional Chinese source copy. Extraction/placeholder rendering is unverified.

Original dirty scheme, UI tests, build/export scripts, autonomy log and unrelated
deletions were not edited. No commit, push, version bump, icon replacement or ASC
state change was made. Existing production connection and community access remain.

## Data boundaries

- New private pet data uses `petProfiles/{petID}` with owner/member/editor IDs.
  Visit, expense and reminder subcollections inherit access to that specific pet.
  New profiles are private to their owner. They are never public quotes/reviews.
- Adding code is not production activation. New rules and callable functions must
  be reviewed and deployed in a later authorized, verified step before cloud
  features are available. Permission/network failures must be visible to users.
- Local reminders are device notifications, not medical recommendations or remote
  push. No inferred medication doses or care intervals.
- Device-scoped messaging preferences are not advertised as server delivery or
  background notification controls.
- Emergency contact snapshots retain their save date and never claim current
  opening status while offline.
- Private attachments are at most 10 MiB, use authenticated Storage reads rather
  than shareable download-token URLs, and preview in protected temporary files.
  Users are warned that separately exported copies cannot be remotely revoked.
- Sharing codes expire after 24 hours, are single-use, store only a hash server-side,
  and are limited to one current invitation per pet and ten members per pet.
- Maintenance revisions are drafts only, not live change history. Saving one never
  extends source validity or updates public clinic availability.

## Remaining implementation / activation (not claimed complete)

- Remote chat push and automatic background cross-device reminder reconciliation.
  Current unread/draft/mute state is explicitly device-local; care notifications
  are refreshed while the app is used and require device permission.
- Pet profile avatar selection; photos are currently available as private attachments.
- Admin-friendly schedule forms, per-date holiday overrides, broken-link checking,
  audited live publication and live rollback. Current maintenance drafts deliberately
  cannot publish, and stale hours remain unknown under the existing urgent rules.
- Optional broader-plan items: grouped favourites/private clinic notes, map clustering,
  clinic web/universal-link/QR sharing, widgets/shortcuts and finer service filters.
- Production activation: rules/index/function review, Storage availability and
  cross-product Firestore access permissions, deployment plus readback are separate
  gates. No fake local-success fallback masks an undeployed backend.
- No new verified hours, prices or clinical facts were collected or published here.

## Deferred acceptance checklist

- Compile on the supported official local Xcode and run unit/UI/rules tests.
- Account switch/sign-out/deletion, sharing/revocation and permission-denied cases.
- Midnight/overnight/holiday/expired-hour urgent-mode regression cases.
- Reminder permission denial, completion/snooze/cancel, repeat and sign-out cleanup.
- VoiceOver, Dynamic Type, iPhone/iPad layout, and all three localizations.
- Install/upgrade in place on the authorized device and perform real workflows.
- Deploy only explicitly authorized backend changes, then confirm readback.
- Release metadata/screenshots and App Review are separate future gates.
