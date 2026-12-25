# Private pet care source contract

Implementation candidate only. User deferred build, parsing, tests, device checks and acceptance on 2026-10-13. Do not deploy as validated.

## Firestore

`petProfiles/{id}`: `id`, `ownerId`, `memberIds: [String]`, `editorIds: [String]`, `name: String`, `species: String` (`dog`, `cat`, `rabbit`, `bird`, `reptile`, `other`), optional `birthDate: Timestamp`, `birthDateIsEstimated: Bool`, optional `weightKilograms: Double`, `allergies: String`, `medications: String`, `usualClinic: String`, `createdAt: Timestamp`, `updatedAt: Timestamp`.

Creation requires owner == caller and membership/editor arrays exactly [caller]. Profile client edits update only profile fields and updatedAt, never membership or owner. Sharing is handled separately by parent-owned callable functions.

Each subcollection document includes `id`, `createdBy`, `updatedBy`, `createdAt`, `updatedAt`.

- `visits/{id}`: `date: Timestamp`, `clinicName: String`, `reason: String`, `questions: String`, `notes: String`, `status: String` (`planned`, `completed`).
- `expenses/{id}`: `date: Timestamp`, `title: String`, `category: String` (`consultation`, `medicine`, `food`, `care`, `insurance`, `other`), `estimatedCents: Int`, optional `actualCents: Int`, `currency: String` fixed `HKD`, `notes: String`.
- `reminders/{id}`: `title: String`, `notes: String`, `dueAt: Timestamp`, `repeatRule: String` (`none`, `daily`, `weekly`, `monthly`), `status: String` (`active`, `completed`, `cancelled`), optional `completedAt: Timestamp`, optional `completedBy: String`.

Reads require membership; writes require edit membership; owner/membership changes require server-controlled functions. Child creation fixes createdBy == caller; updates preserve createdBy and createdAt and set updatedBy == caller. Records do not write to public quotes/reviews. Parent account deletion must remove owned pet trees and remove a departing member from shared pets.

## Client interfaces

`PetCareHomeView()` is the navigation entry. `PetCareStore.shared` is MainActor ObservableObject; observes Auth itself, clears data and listeners on account change. `PetProfile.canEdit(userID:)` / `isOwner(userID:)` expose member rights. Sharing worker may provide `PetCareSharingView(pet: PetProfile)`; parent can wire that link in the pet detail page once available.

Integration is now wired to `PetCareSharingView(petID:ownerID:memberIDs:editorIDs:)` and `JoinPetCareSharingView()`. Home listens for `Notification.Name.petCareSharingDidChange`. `PetCareStore.shared.resetSession()` is available for explicit auth/account-deletion cleanup. Owner-confirmed profile deletion calls `deletePetProfile({petID})` in `asia-east1`; the client never directly deletes a profile document. Profiles with `deletionRequestedAt` present are hidden before decoding.

Local notifications contain generic copy, no pet name, medication or medical detail. They are device-local (not push), only scheduled after a confirmed Firestore write/read, and are removed on account change. No medical schedules or doses are inferred. Users must grant notification permission; saved reminders can exist without alerts and the UI distinguishes those states.

Photo/document upload is not part of this first source tranche: private Storage ACL and storage lifecycle must be implemented before adding attachments; no public download links or embedded private blobs are used.
