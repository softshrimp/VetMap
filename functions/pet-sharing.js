"use strict";

const {createHash, randomBytes, timingSafeEqual} = require("node:crypto");
const {HttpsError} = require("firebase-functions/v2/https");
const {FieldValue, Timestamp} = require("firebase-admin/firestore");

const MAX_MEMBERS = 10;
const INVITE_LIFETIME_MS = 24 * 60 * 60 * 1000;

function userID(request) {
  if (!request.auth?.uid) {
    throw new HttpsError("unauthenticated", "Sign in to manage pet sharing.");
  }
  return request.auth.uid;
}

function documentID(value) {
  if (typeof value !== "string" ||
      !/^[A-Za-z0-9][A-Za-z0-9._-]{0,199}$/.test(value)) {
    throw new HttpsError("invalid-argument", "Invalid pet identifier.");
  }
  return value;
}

function activeProfile(snapshot) {
  if (!snapshot.exists || snapshot.data().deletionRequestedAt) {
    throw new HttpsError("not-found", "The pet is no longer available.");
  }
  return snapshot.data();
}

function ownedProfile(snapshot, uid) {
  const pet = activeProfile(snapshot);
  if (pet.ownerId !== uid) {
    throw new HttpsError("permission-denied", "Only the owner can manage sharing.");
  }
  return pet;
}

function invitationParts(value) {
  if (typeof value !== "string" || value.length > 300) {
    throw new HttpsError("invalid-argument", "Invalid invitation.");
  }
  // IDs may contain periods; the final period separates the random secret.
  const separator = value.lastIndexOf(".");
  const petID = documentID(value.slice(0, separator));
  const secret = value.slice(separator + 1);
  if (separator < 1 || !/^[a-f0-9]{64}$/.test(secret)) {
    throw new HttpsError("invalid-argument", "Invalid invitation.");
  }
  return {petID, secret};
}

function tokenHash(secret) {
  return createHash("sha256").update(secret, "utf8").digest("hex");
}

function validInvitation(snapshot, secret, pet, now) {
  if (!snapshot.exists) {
    throw new HttpsError("failed-precondition", "This invitation has expired or was revoked.");
  }
  const invite = snapshot.data();
  const expected = Buffer.from(invite.tokenHash || "", "hex");
  const supplied = Buffer.from(tokenHash(secret), "hex");
  if (expected.length !== supplied.length ||
      !timingSafeEqual(expected, supplied) ||
      !invite.expiresAt || invite.expiresAt.toMillis() <= now ||
      invite.ownerId !== pet.ownerId ||
      !["viewer", "editor"].includes(invite.role)) {
    throw new HttpsError("failed-precondition", "This invitation has expired or was revoked.");
  }
  return invite;
}

async function createPetInvite({db, request, now = Date.now()}) {
  const uid = userID(request);
  const petID = documentID(request.data?.petID);
  const role = request.data?.role;
  if (!["viewer", "editor"].includes(role)) {
    throw new HttpsError("invalid-argument", "Choose view or edit access.");
  }
  const petRef = db.collection("petProfiles").doc(petID);
  const inviteRef = db.collection("petShareInvites").doc(petID);
  const secret = randomBytes(32).toString("hex");
  const expiresAt = Timestamp.fromMillis(now + INVITE_LIFETIME_MS);
  await db.runTransaction(async (transaction) => {
    const pet = ownedProfile(await transaction.get(petRef), uid);
    const previous = await transaction.get(inviteRef);
    if ((pet.memberIds || []).length >= MAX_MEMBERS) {
      throw new HttpsError("resource-exhausted", "This pet already has ten family members.");
    }
    if (previous.exists && previous.data().createdAt?.toMillis() > now - 60000) {
      throw new HttpsError("resource-exhausted", "Wait one minute before creating another invitation.");
    }
    transaction.set(inviteRef, {
      petID, ownerId: uid, role, tokenHash: tokenHash(secret),
      createdAt: Timestamp.fromMillis(now), expiresAt,
    });
  });
  // The secret is returned only to the owner. It is never stored in clear text.
  return {code: `${petID}.${secret}`, role, expiresAt: expiresAt.toMillis()};
}

async function inspectPetInvite({db, request, now = Date.now()}) {
  userID(request);
  const {petID, secret} = invitationParts(request.data?.code?.trim());
  const pet = activeProfile(await db.collection("petProfiles").doc(petID).get());
  const invite = validInvitation(
      await db.collection("petShareInvites").doc(petID).get(), secret, pet, now,
  );
  return {petID, name: pet.name, role: invite.role, expiresAt: invite.expiresAt.toMillis()};
}

async function acceptPetInvite({db, request, now = Date.now()}) {
  const uid = userID(request);
  const {petID, secret} = invitationParts(request.data?.code?.trim());
  const petRef = db.collection("petProfiles").doc(petID);
  const inviteRef = db.collection("petShareInvites").doc(petID);
  await db.runTransaction(async (transaction) => {
    const pet = activeProfile(await transaction.get(petRef));
    const invite = validInvitation(await transaction.get(inviteRef), secret, pet, now);
    const members = pet.memberIds || [pet.ownerId];
    const editors = pet.editorIds || [pet.ownerId];
    if (members.includes(uid)) {
      throw new HttpsError("already-exists", "You already have access to this pet.");
    }
    if (members.length >= MAX_MEMBERS) {
      throw new HttpsError("resource-exhausted", "This pet already has ten family members.");
    }
    transaction.update(petRef, {
      memberIds: [...members, uid],
      editorIds: invite.role === "editor" ? [...editors, uid] : editors,
      updatedAt: FieldValue.serverTimestamp(),
    });
    transaction.delete(inviteRef);
  });
  return {petID, joined: true};
}

async function revokePetInvite({db, request}) {
  const uid = userID(request);
  const petID = documentID(request.data?.petID);
  await db.runTransaction(async (transaction) => {
    ownedProfile(await transaction.get(db.collection("petProfiles").doc(petID)), uid);
    transaction.delete(db.collection("petShareInvites").doc(petID));
  });
  return {revoked: true};
}

async function changePetMember({db, request}) {
  const uid = userID(request);
  const petID = documentID(request.data?.petID);
  const memberID = documentID(request.data?.memberID);
  const role = request.data?.role;
  if (!["viewer", "editor", "remove"].includes(role)) {
    throw new HttpsError("invalid-argument", "Invalid access level.");
  }
  const petRef = db.collection("petProfiles").doc(petID);
  await db.runTransaction(async (transaction) => {
    const pet = activeProfile(await transaction.get(petRef));
    const selfLeaving = uid === memberID && role === "remove";
    if (pet.ownerId !== uid && !selfLeaving) {
      throw new HttpsError("permission-denied", "Only the owner can change access.");
    }
    if (memberID === pet.ownerId || !(pet.memberIds || []).includes(memberID)) {
      throw new HttpsError("failed-precondition", "The owner's access cannot be removed.");
    }
    const editors = (pet.editorIds || []).filter((id) => id !== memberID);
    transaction.update(petRef, {
      memberIds: role === "remove" ? pet.memberIds.filter((id) => id !== memberID) : pet.memberIds,
      editorIds: role === "editor" ? [...editors, memberID] : editors,
      updatedAt: FieldValue.serverTimestamp(),
    });
  });
  return {updated: true};
}

async function deletePetProfile({db, bucket, request}) {
  const uid = userID(request);
  const petID = documentID(request.data?.petID);
  const petRef = db.collection("petProfiles").doc(petID);
  const shouldDelete = await db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(petRef);
    if (!snapshot.exists) return false; // No unowned orphan-prefix deletion.
    if (snapshot.data().ownerId !== uid) {
      throw new HttpsError("permission-denied", "Only the owner can delete this pet.");
    }
    transaction.update(petRef, {deletionRequestedAt: FieldValue.serverTimestamp()});
    transaction.delete(db.collection("petShareInvites").doc(petID));
    return true;
  });
  if (!shouldDelete) return {deleted: true};
  // Setting deletionRequestedAt first denies other reads/edits during deletion.
  await bucket.deleteFiles({prefix: `petProfiles/${petID}/`, force: true});
  await db.recursiveDelete(petRef);
  return {deleted: true};
}

module.exports = {
  createPetInvite, inspectPetInvite, acceptPetInvite, revokePetInvite,
  changePetMember, deletePetProfile,
};
