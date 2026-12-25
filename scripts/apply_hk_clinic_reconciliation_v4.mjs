import {createHash} from "node:crypto";
import {chmod, mkdir, readFile, writeFile} from "node:fs/promises";
import path from "node:path";
import {fileURLToPath} from "node:url";

const ROOT = "https://firestore.googleapis.com/v1/projects/vetmap-app/databases/(default)/documents";
const MANIFEST_PATH = "catalog/hk_clinic_reconciliation_v4.json";
const WEEKDAYS = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"];
const MAX_WINDOW_MS = 100 * 24 * 60 * 60 * 1000;
const TIMESTAMP_KEYS = new Set(["verifiedAt", "expiresAt", "updatedAt", "closedAt"]);
const DOUBLE_KEYS = new Set(["latitude", "longitude"]);
const INTEGER_KEYS = new Set(["schemaVersion"]);

function assert(cond, message) {
  if (!cond) throw new Error(`v4 reconciliation: ${message}`);
}

export function parseOptions(args) {
  let apply = false;
  let backupPath;
  for (let i = 0; i < args.length; i += 1) {
    if (args[i] === "--apply" && !apply) {
      apply = true;
    } else if (args[i] === "--backup" && !backupPath && args[i + 1] && !args[i + 1].startsWith("--")) {
      backupPath = args[++i];
    } else {
      throw new Error("Usage: apply_hk_clinic_reconciliation_v4.mjs [--apply] [--backup PATH]");
    }
  }
  return {apply, backupPath};
}

function norm(v) {
  if (Array.isArray(v)) return v.map(norm);
  if (v && typeof v === "object") {
    return Object.fromEntries(Object.keys(v).sort().map((k) => [k, norm(v[k])]));
  }
  return v;
}

export function sameJSON(a, b) {
  return JSON.stringify(norm(a)) === JSON.stringify(norm(b));
}

function assertHTTPS(value, label) {
  let url;
  try {
    url = new URL(value);
  } catch {
    throw new Error(`v4 reconciliation: invalid URL for ${label}`);
  }
  assert(url.protocol === "https:" && url.hostname.length > 0, `URL must be HTTPS for ${label}`);
}

function assertCoordinate(coord, label) {
  assert(coord && typeof coord === "object", `${label} coordinate missing`);
  assert(Number.isFinite(coord.latitude) && coord.latitude >= 22.1 && coord.latitude <= 22.6, `${label} latitude out of HK bounds`);
  assert(Number.isFinite(coord.longitude) && coord.longitude >= 113.8 && coord.longitude <= 114.5, `${label} longitude out of HK bounds`);
}

function parseMinutes(hhmm, label) {
  assert(typeof hhmm === "string" && /^([01]\d|2[0-3]):[0-5]\d$/.test(hhmm), `${label} invalid HH:mm (${hhmm})`);
  const [h, m] = hhmm.split(":").map(Number);
  return h * 60 + m;
}

function validateWeeklyHours(weeklyHours, clinicID) {
  assert(weeklyHours && typeof weeklyHours === "object" && !Array.isArray(weeklyHours), `${clinicID} weeklyHours must be object`);
  const keys = Object.keys(weeklyHours);
  assert(keys.length === 7 && WEEKDAYS.every((d) => Object.hasOwn(weeklyHours, d)), `${clinicID} weeklyHours must include all 7 weekday keys`);

  const segments = [];
  for (let dayIndex = 0; dayIndex < WEEKDAYS.length; dayIndex += 1) {
    const day = WEEKDAYS[dayIndex];
    const intervals = weeklyHours[day];
    assert(Array.isArray(intervals), `${clinicID} ${day} intervals must be array`);
    for (const item of intervals) {
      const opens = parseMinutes(item.opensAt, `${clinicID}.${day}.opensAt`);
      const closes = parseMinutes(item.closesAt, `${clinicID}.${day}.closesAt`);
      assert(opens !== closes, `${clinicID}.${day} interval has zero duration`);
      const start = dayIndex * 1440 + opens;
      const end = dayIndex * 1440 + closes + (closes < opens ? 1440 : 0);
      if (end <= 7 * 1440) {
        segments.push([start, end]);
      } else {
        segments.push([start, 7 * 1440], [0, end - 7 * 1440]);
      }
    }
  }
  segments.sort((a, b) => a[0] - b[0] || a[1] - b[1]);
  for (let i = 1; i < segments.length; i += 1) {
    assert(segments[i][0] >= segments[i - 1][1], `${clinicID} overlapping weeklyHours intervals`);
  }
}

export function validateReconciliationV4(manifest, now = new Date()) {
  assert(manifest && typeof manifest === "object", "manifest missing");
  assert(manifest.schemaVersion === 1, "schemaVersion must be 1");
  assert(typeof manifest.migrationId === "string" && /^hk-clinic-hours-[A-Za-z0-9][A-Za-z0-9-]*[A-Za-z0-9]$/.test(manifest.migrationId), "unsafe migrationId");
  assert(manifest.catalogRegion === "HK", "catalogRegion must be HK");
  assert(manifest.timeZoneIdentifier === "Asia/Hong_Kong", "timeZoneIdentifier must be Asia/Hong_Kong");

  const verifiedAt = new Date(manifest.verifiedAt);
  const expiresAt = new Date(manifest.expiresAt);
  assert(Number.isFinite(verifiedAt.getTime()) && Number.isFinite(expiresAt.getTime()), "invalid timestamps");
  assert(verifiedAt < expiresAt, "verifiedAt must be before expiresAt");
  assert(expiresAt.getTime() - verifiedAt.getTime() <= MAX_WINDOW_MS, "verification window exceeds 100 days");
  assert(now < expiresAt, "manifest verification window is already expired");

  for (const field of ["closures", "contactCorrections", "availabilityRenewals", "holds"]) {
    assert(Array.isArray(manifest[field]) && manifest[field].length > 0, `${field} must be non-empty array`);
  }

  const seenIDs = (items, label) => {
    const ids = new Set();
    for (const item of items) {
      assert(typeof item.clinicID === "string" && item.clinicID.length > 0, `${label} missing clinicID`);
      assert(!ids.has(item.clinicID), `${label} duplicate clinicID: ${item.clinicID}`);
      assert(typeof item.expectedName === "string" && item.expectedName.length > 0, `${label} missing expectedName: ${item.clinicID}`);
      ids.add(item.clinicID);
    }
    return ids;
  };

  const closureIDs = seenIDs(manifest.closures, "closures");
  const contactIDs = seenIDs(manifest.contactCorrections, "contactCorrections");
  const renewalIDs = seenIDs(manifest.availabilityRenewals, "availabilityRenewals");
  const holdIDs = seenIDs(manifest.holds, "holds");

  for (const id of holdIDs) {
    assert(!closureIDs.has(id) && !contactIDs.has(id) && !renewalIDs.has(id), `hold overlaps update target: ${id}`);
  }

  for (const closure of manifest.closures) {
    assert(closure.expectedStatus === "approved" && closure.newStatus === "closed", `invalid closure status transition for ${closure.clinicID}`);
    assert(Number.isFinite(new Date(closure.closedAt).getTime()), `invalid closedAt for ${closure.clinicID}`);
    assertHTTPS(closure.closureSourceURL, `closure ${closure.clinicID}`);
  }

  for (const corr of manifest.contactCorrections) {
    assert(typeof corr.newAddress === "string" && corr.newAddress.trim().length > 0, `empty newAddress for ${corr.clinicID}`);
    assertCoordinate(corr.newCoordinate, `contactCorrection ${corr.clinicID}`);
    assertHTTPS(corr.sourceURL, `contactCorrection ${corr.clinicID}`);
  }

  let twentyFourHourCount = 0;
  let conditionalNightCount = 0;
  let scheduledCount = 0;

  for (const item of manifest.availabilityRenewals) {
    assert(typeof item.is24Hours === "boolean" && typeof item.offersNightService === "boolean", `boolean flags required for ${item.clinicID}`);
    assert(typeof item.sourceName === "string" && item.sourceName.trim().length > 0, `sourceName required for ${item.clinicID}`);
    assert(typeof item.serviceNote === "string" && item.serviceNote.trim().length > 0, `serviceNote required for ${item.clinicID}`);
    assertHTTPS(item.sourceURL, `availability ${item.clinicID}`);
    if (item.is24Hours) {
      assert(item.offersNightService === true, `24h clinic must offer night service: ${item.clinicID}`);
      assert(typeof item.displayLabel === "string" && item.displayLabel.trim().length > 0, `24h clinic needs displayLabel: ${item.clinicID}`);
      assert(item.weeklyHours && typeof item.weeklyHours === "object" && Object.keys(item.weeklyHours).length === 0, `24h clinic must have empty weeklyHours: ${item.clinicID}`);
      twentyFourHourCount += 1;
    } else {
      validateWeeklyHours(item.weeklyHours, item.clinicID);
      if (item.offersNightService) {
        conditionalNightCount += 1;
      } else {
        scheduledCount += 1;
      }
    }
  }

  return {
    closureCount: manifest.closures.length,
    contactCorrectionCount: manifest.contactCorrections.length,
    availabilityRenewalCount: manifest.availabilityRenewals.length,
    twentyFourHourCount,
    conditionalNightCount,
    scheduledCount,
    holdCount: manifest.holds.length,
  };
}

export function expectedAvailability(manifest, clinic) {
  return {
    schemaVersion: manifest.schemaVersion,
    migrationId: manifest.migrationId,
    timeZoneIdentifier: manifest.timeZoneIdentifier,
    weeklyHours: clinic.weeklyHours,
    is24Hours: clinic.is24Hours,
    offersNightService: clinic.offersNightService,
    displayLabel: clinic.displayLabel,
    serviceNote: clinic.serviceNote,
    sourceURL: clinic.sourceURL,
    sourceName: clinic.sourceName,
    verifiedAt: new Date(manifest.verifiedAt).toISOString(),
    expiresAt: new Date(manifest.expiresAt).toISOString(),
  };
}

export function analyzeInventory(documents, manifest, phase = "pre") {
  const byID = new Map();
  for (const doc of documents) {
    assert(!byID.has(doc.id), `duplicate document: ${doc.id}`);
    byID.set(doc.id, doc);
  }

  for (const hold of manifest.holds) {
    const doc = byID.get(hold.clinicID);
    assert(doc, `hold clinic missing: ${hold.clinicID}`);
    assert(doc.fields.name === hold.expectedName, `hold clinic name drift: ${hold.clinicID}`);
    assert(doc.fields.status === "approved", `hold clinic must remain approved: ${hold.clinicID}`);
  }

  const planByID = new Map();
  const ensureTarget = (clinicID, expectedName) => {
    const doc = byID.get(clinicID);
    assert(doc, `target clinic missing: ${clinicID}`);
    assert(doc.updateTime && doc.raw?.updateTime === doc.updateTime, `target updateTime missing: ${clinicID}`);
    assert(doc.fields.name === expectedName, `target name drift for ${clinicID}: got ${doc.fields.name}`);
    if (!planByID.has(clinicID)) {
      planByID.set(clinicID, {doc, fields: {}, mask: new Set(), changed: false});
    }
    return planByID.get(clinicID);
  };

  for (const closure of manifest.closures) {
    const entry = ensureTarget(closure.clinicID, closure.expectedName);
    const closedAtISO = new Date(closure.closedAt).toISOString();
    const isAlreadyClosed = entry.doc.fields.status === closure.newStatus
      && entry.doc.fields.closedAt === closedAtISO
      && entry.doc.fields.closureSourceURL === closure.closureSourceURL;
    if (phase === "post") {
      assert(isAlreadyClosed, `post-state closure incomplete: ${closure.clinicID}`);
    } else {
      assert(isAlreadyClosed || entry.doc.fields.status === closure.expectedStatus, `unexpected pre-state status for ${closure.clinicID}: ${entry.doc.fields.status}`);
    }
    entry.fields.status = closure.newStatus;
    entry.fields.closedAt = closedAtISO;
    entry.fields.closureSourceURL = closure.closureSourceURL;
    entry.mask.add("status");
    entry.mask.add("closedAt");
    entry.mask.add("closureSourceURL");
    if (!isAlreadyClosed) entry.changed = true;
  }

  for (const corr of manifest.contactCorrections) {
    const entry = ensureTarget(corr.clinicID, corr.expectedName);
    assert(entry.doc.fields.status === "approved", `contact correction target must be approved: ${corr.clinicID}`);
    const phoneMatch = !corr.newPhone || entry.doc.fields.phone === corr.newPhone;
    const addrMatch = entry.doc.fields.address === corr.newAddress;
    const coordMatch = sameJSON(entry.doc.fields.coordinate, corr.newCoordinate);
    const isAlreadyCorrected = phoneMatch && addrMatch && coordMatch;
    if (phase === "post") {
      assert(isAlreadyCorrected, `post-state contact correction incomplete: ${corr.clinicID}`);
    } else if (!isAlreadyCorrected) {
      if (corr.expectedPhone) {
        assert(entry.doc.fields.phone === corr.expectedPhone, `unexpected pre-state phone for ${corr.clinicID}: ${entry.doc.fields.phone}`);
      }
      if (corr.expectedAddress) {
        assert(entry.doc.fields.address === corr.expectedAddress, `unexpected pre-state address for ${corr.clinicID}: ${entry.doc.fields.address}`);
      }
    }
    if (corr.newPhone) {
      entry.fields.phone = corr.newPhone;
      entry.mask.add("phone");
    }
    entry.fields.address = corr.newAddress;
    entry.fields.coordinate = corr.newCoordinate;
    entry.mask.add("address");
    entry.mask.add("coordinate");
    if (!isAlreadyCorrected) entry.changed = true;
  }

  for (const renewal of manifest.availabilityRenewals) {
    const entry = ensureTarget(renewal.clinicID, renewal.expectedName);
    assert(entry.doc.fields.status === "approved", `availability renewal target must be approved: ${renewal.clinicID}`);
    const expectedAvail = expectedAvailability(manifest, renewal);
    const isExactAvail = sameJSON(entry.doc.fields.availability, expectedAvail);
    if (phase === "post") {
      assert(isExactAvail, `post-state availability incomplete: ${renewal.clinicID}`);
    }
    entry.fields.availability = expectedAvail;
    entry.mask.add("availability");
    if (!isExactAvail) entry.changed = true;
  }

  const updatedAtISO = new Date(manifest.verifiedAt).toISOString();
  const targets = [...planByID.values()].map((entry) => {
    if (entry.doc.fields.updatedAt !== updatedAtISO) {
      entry.fields.updatedAt = updatedAtISO;
      entry.mask.add("updatedAt");
    } else {
      entry.fields.updatedAt = updatedAtISO;
      entry.mask.add("updatedAt");
    }
    return {
      id: entry.doc.id,
      updateTime: entry.doc.updateTime,
      raw: entry.doc.raw,
      fields: entry.fields,
      fieldPaths: [...entry.mask].sort(),
      changed: entry.changed,
    };
  });

  const pendingTargets = targets.filter((t) => t.changed);
  return {
    targets,
    pendingTargets,
    allApplied: pendingTargets.length === 0,
  };
}

export function encodeFirestoreValue(value, key = "") {
  if (TIMESTAMP_KEYS.has(key)) return {timestampValue: new Date(value).toISOString()};
  if (DOUBLE_KEYS.has(key)) return {doubleValue: Number(value)};
  if (INTEGER_KEYS.has(key)) return {integerValue: String(value)};
  if (value === null) return {nullValue: null};
  if (typeof value === "boolean") return {booleanValue: value};
  if (typeof value === "string") return {stringValue: value};
  if (typeof value === "number") return Number.isInteger(value) ? {integerValue: String(value)} : {doubleValue: value};
  if (Array.isArray(value)) return {arrayValue: {values: value.map((item) => encodeFirestoreValue(item))}};
  return {
    mapValue: {
      fields: Object.fromEntries(Object.entries(value).map(([k, v]) => [k, encodeFirestoreValue(v, k)])),
    },
  };
}

export function buildWrites(pendingTargets) {
  return pendingTargets.map((target) => ({
    update: {
      name: `projects/vetmap-app/databases/(default)/documents/clinics/${target.id}`,
      fields: Object.fromEntries(
        Object.entries(target.fields).map(([k, v]) => [k, encodeFirestoreValue(v, k)]),
      ),
    },
    updateMask: {fieldPaths: target.fieldPaths},
    currentDocument: {updateTime: target.updateTime},
  }));
}

export async function writeBackupFile(docs, file) {
  const payload = `${JSON.stringify({documents: docs}, null, 2)}\n`;
  await mkdir(path.dirname(file), {recursive: true});
  await writeFile(file, payload, {encoding: "utf8", mode: 0o600});
  await chmod(file, 0o600);
  return {path: file, sha256: createHash("sha256").update(payload).digest("hex")};
}

export async function runMigration({options, readJSON, listClinics, writeBackup, commit, now = new Date()}) {
  const manifest = await readJSON(MANIFEST_PATH);
  const summary = validateReconciliationV4(manifest, now);
  const before = analyzeInventory(await listClinics(), manifest, "pre");
  const backup = await writeBackup(before.targets.map((t) => t.raw));
  assert(backup?.path && /^[a-f0-9]{64}$/.test(backup.sha256 ?? ""), "backup must have path and SHA-256");

  const baseOutput = {
    mode: options.apply ? "apply" : "dry-run",
    migrationId: manifest.migrationId,
    expiresAt: manifest.expiresAt,
    productionApplied: false,
    alreadyApplied: before.allApplied,
    targetCount: before.targets.length,
    writeCount: before.pendingTargets.length,
    backupPath: backup.path,
    backupSHA256: backup.sha256,
    postVerified: false,
    ...summary,
  };

  if (!options.apply) {
    return baseOutput;
  }

  if (!before.allApplied) {
    const response = await commit({writes: buildWrites(before.pendingTargets)});
    assert(response?.ok, `atomic Firestore commit failed: HTTP ${response?.status ?? "unknown"}`);
  }

  const after = analyzeInventory(await listClinics(), manifest, "post");
  assert(after.allApplied, "post-state verification failed");
  return {
    ...baseOutput,
    productionApplied: true,
    postVerified: true,
  };
}

function decode(v) {
  if (!v || typeof v !== "object") throw new Error("Unsupported Firestore value");
  if ("nullValue" in v) return null;
  if ("booleanValue" in v) return v.booleanValue;
  if ("integerValue" in v) return Number(v.integerValue);
  if ("doubleValue" in v) return v.doubleValue;
  if ("timestampValue" in v) return new Date(v.timestampValue).toISOString();
  if ("stringValue" in v) return v.stringValue;
  if ("bytesValue" in v) return v.bytesValue;
  if ("referenceValue" in v) return v.referenceValue;
  if ("geoPointValue" in v) return v.geoPointValue;
  if ("arrayValue" in v) return (v.arrayValue.values ?? []).map(decode);
  if ("mapValue" in v) return Object.fromEntries(Object.entries(v.mapValue.fields ?? {}).map(([k, x]) => [k, decode(x)]));
  throw new Error("Unsupported Firestore value");
}

export async function listFirestoreClinics({fetchImpl, token}) {
  const docs = [];
  let pageToken = "";
  do {
    const url = new URL(`${ROOT}/clinics`);
    url.searchParams.set("pageSize", "1000");
    if (pageToken) url.searchParams.set("pageToken", pageToken);
    const res = await fetchImpl(url, {headers: {authorization: `Bearer ${token}`}});
    assert(res.ok, `authoritative inventory failed: HTTP ${res.status}`);
    const body = await res.json();
    docs.push(...(body.documents ?? []).map((raw) => ({
      id: raw.name.split("/").at(-1),
      updateTime: raw.updateTime,
      fields: Object.fromEntries(Object.entries(raw.fields ?? {}).map(([k, v]) => [k, decode(v)])),
      raw,
    })));
    pageToken = body.nextPageToken ?? "";
  } while (pageToken);
  return docs;
}

async function main() {
  const options = parseOptions(process.argv.slice(2));
  const token = process.env.FIREBASE_ACCESS_TOKEN;
  assert(token, "set FIREBASE_ACCESS_TOKEN for authenticated dry-run/apply inventory");
  const readJSON = (p) => readFile(new URL(`../${p}`, import.meta.url), "utf8").then(JSON.parse);
  const backup = options.backupPath ?? `build/backups/firestore-before-hk-clinic-reconciliation-v4-${new Date().toISOString().replaceAll(":", "-")}.json`;
  const result = await runMigration({
    options,
    readJSON,
    listClinics: () => listFirestoreClinics({fetchImpl: fetch, token}),
    writeBackup: (docs) => writeBackupFile(docs, backup),
    commit: async ({writes}) => {
      const res = await fetch(`${ROOT}:commit`, {
        method: "POST",
        headers: {authorization: `Bearer ${token}`, "content-type": "application/json"},
        body: JSON.stringify({writes}),
      });
      if (!res.ok) {
        const errBody = await res.text();
        throw new Error(`commit HTTP ${res.status}: ${errBody}`);
      }
      return res;
    },
  });
  console.log(JSON.stringify(result, null, 2));
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  main().catch((error) => {
    console.error(error.message);
    process.exitCode = 1;
  });
}
