import assert from "node:assert/strict";
import {mkdtemp, readFile, stat} from "node:fs/promises";
import {tmpdir} from "node:os";
import path from "node:path";
import test from "node:test";
import {
  buildWrites,
  parseOptions,
  runMigration,
  validateReconciliationV4,
  writeBackupFile,
} from "./apply_hk_clinic_reconciliation_v4.mjs";

const clone = (v) => JSON.parse(JSON.stringify(v));

async function loadManifest() {
  const raw = await readFile(new URL("../catalog/hk_clinic_reconciliation_v4.json", import.meta.url), "utf8");
  return JSON.parse(raw);
}

function makeFakeInventory(manifest) {
  const docs = new Map();
  const ensure = (id, name) => {
    if (!docs.has(id)) {
      docs.set(id, {
        id,
        updateTime: "2026-07-29T16:30:18.000Z",
        fields: {name, status: "approved", catalogRegion: "HK", region: "HK"},
        raw: {name: `projects/vetmap-app/databases/(default)/documents/clinics/${id}`, updateTime: "2026-07-29T16:30:18.000Z"},
      });
    }
    return docs.get(id);
  };
  for (const c of manifest.closures) {
    ensure(c.clinicID, c.expectedName).fields.status = c.expectedStatus;
  }
  for (const c of manifest.contactCorrections) {
    const d = ensure(c.clinicID, c.expectedName);
    if (c.expectedPhone) d.fields.phone = c.expectedPhone;
    if (c.expectedAddress) d.fields.address = c.expectedAddress;
  }
  for (const r of manifest.availabilityRenewals) {
    ensure(r.clinicID, r.expectedName);
  }
  for (const h of manifest.holds) {
    ensure(h.clinicID, h.expectedName);
  }
  return [...docs.values()];
}

test("real hk_clinic_reconciliation_v4.json passes validation with expected counts", async () => {
  const manifest = await loadManifest();
  const summary = validateReconciliationV4(manifest, new Date("2026-11-27T04:00:00+08:00"));
  assert.deepEqual(summary, {
    closureCount: 1,
    contactCorrectionCount: 2,
    availabilityRenewalCount: 30,
    twentyFourHourCount: 13,
    conditionalNightCount: 1,
    scheduledCount: 16,
    holdCount: 4,
  });
});

test("rejects overlong window, bad coordinate, and hold overlap", async () => {
  const base = await loadManifest();

  const overlong = clone(base);
  overlong.expiresAt = "2027-04-01T00:00:00+08:00";
  assert.throws(() => validateReconciliationV4(overlong, new Date("2026-11-27T04:00:00+08:00")), /exceeds 100 days/);

  const badCoord = clone(base);
  badCoord.contactCorrections[0].newCoordinate.latitude = 25.0;
  assert.throws(() => validateReconciliationV4(badCoord, new Date("2026-11-27T04:00:00+08:00")), /latitude out of HK bounds/);

  const overlap = clone(base);
  overlap.holds[0].clinicID = overlap.availabilityRenewals[0].clinicID;
  assert.throws(() => validateReconciliationV4(overlap, new Date("2026-11-27T04:00:00+08:00")), /hold overlaps update target/);
});

test("dry-run produces mode-0600 backup without committing; apply writes 31 preconditions and is idempotent", async () => {
  const manifest = await loadManifest();
  const docs = makeFakeInventory(manifest);
  const dir = await mkdtemp(path.join(tmpdir(), "vetmap-v4-"));
  const backupFile = path.join(dir, "backup.json");
  let commits = 0;

  const dry = await runMigration({
    options: parseOptions([]),
    readJSON: async () => manifest,
    listClinics: async () => clone(docs),
    writeBackup: (rawDocs) => writeBackupFile(rawDocs, backupFile),
    commit: async () => { commits += 1; return {ok: true}; },
    now: new Date("2026-11-27T04:00:00+08:00"),
  });
  assert.equal(dry.mode, "dry-run");
  assert.equal(dry.productionApplied, false);
  assert.equal(dry.targetCount, 31);
  assert.equal(dry.writeCount, 31);
  assert.equal(commits, 0);
  const st = await stat(backupFile);
  assert.equal(st.mode & 0o777, 0o600);

  const live = new Map(docs.map((d) => [d.id, clone(d)]));
  const apply = await runMigration({
    options: parseOptions(["--apply"]),
    readJSON: async () => manifest,
    listClinics: async () => [...live.values()],
    writeBackup: (rawDocs) => writeBackupFile(rawDocs, backupFile),
    commit: async ({writes}) => {
      commits += 1;
      assert.equal(writes.length, 31);
      for (const w of writes) {
        const id = w.update.name.split("/").at(-1);
        assert.ok(w.currentDocument.updateTime);
        const doc = live.get(id);
        for (const field of w.updateMask.fieldPaths) {
          assert.ok(Object.hasOwn(w.update.fields, field), `missing field ${field} on ${id}`);
        }
        // Apply decoded fields back into simulated Firestore inventory
        if (id === "clinic-hk-vetmap-vet-019") {
          assert.equal(w.update.fields.status.stringValue, "closed");
          assert.ok(w.update.fields.closedAt.timestampValue);
          doc.fields.status = "closed";
          doc.fields.closedAt = w.update.fields.closedAt.timestampValue;
          doc.fields.closureSourceURL = w.update.fields.closureSourceURL.stringValue;
        }
        if (id === "hk-69dceac485c5cd6a0637") {
          assert.equal(w.update.fields.coordinate.mapValue.fields.latitude.doubleValue, 22.31351);
          doc.fields.phone = "2393 3381";
          doc.fields.address = "香港九龍油麻地上海街375號地下5-7號舖";
          doc.fields.coordinate = {latitude: 22.31351, longitude: 114.16911};
        }
        if (id === "hk-69dcead9f1da3469d949") {
          assert.equal(w.update.fields.coordinate.mapValue.fields.latitude.doubleValue, 22.28);
          doc.fields.address = "香港筲箕灣筲箕灣道260號地下";
          doc.fields.coordinate = {latitude: 22.28, longitude: 114.22523};
        }
        const renewal = manifest.availabilityRenewals.find((r) => r.clinicID === id);
        if (renewal) {
          assert.equal(w.update.fields.availability.mapValue.fields.schemaVersion.integerValue, "1");
          assert.ok(w.update.fields.availability.mapValue.fields.expiresAt.timestampValue);
          doc.fields.availability = {
            schemaVersion: 1,
            migrationId: manifest.migrationId,
            timeZoneIdentifier: manifest.timeZoneIdentifier,
            weeklyHours: renewal.weeklyHours,
            is24Hours: renewal.is24Hours,
            offersNightService: renewal.offersNightService,
            displayLabel: renewal.displayLabel,
            serviceNote: renewal.serviceNote,
            sourceURL: renewal.sourceURL,
            sourceName: renewal.sourceName,
            verifiedAt: new Date(manifest.verifiedAt).toISOString(),
            expiresAt: new Date(manifest.expiresAt).toISOString(),
          };
        }
        doc.fields.updatedAt = new Date(manifest.verifiedAt).toISOString();
      }
      return {ok: true};
    },
    now: new Date("2026-11-27T04:00:00+08:00"),
  });
  assert.equal(apply.productionApplied, true);
  assert.equal(apply.postVerified, true);
  assert.equal(commits, 1);

  const second = await runMigration({
    options: parseOptions(["--apply"]),
    readJSON: async () => manifest,
    listClinics: async () => [...live.values()],
    writeBackup: (rawDocs) => writeBackupFile(rawDocs, backupFile),
    commit: async () => { commits += 1; return {ok: true}; },
    now: new Date("2026-11-27T04:00:00+08:00"),
  });
  assert.equal(second.alreadyApplied, true);
  assert.equal(second.writeCount, 0);
  assert.equal(second.postVerified, true);
  assert.equal(commits, 1);
  assert.ok(Array.isArray(buildWrites([])));
});
