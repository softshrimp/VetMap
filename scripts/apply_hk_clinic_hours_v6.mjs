import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {readFileSync} from 'node:fs';
import {execFileSync} from 'node:child_process';
import {pathToFileURL} from 'node:url';
import {listFirestoreClinics, buildWrites, expectedAvailability, writeBackupFile} from './apply_hk_clinic_reconciliation_v4.mjs';

const bytes = readFileSync(new URL('../catalog/hk_clinic_hours_v6.json', import.meta.url));
export const digest = createHash('sha256').update(bytes).digest('hex');
export const manifest = JSON.parse(bytes);
const days = ['mon','tue','wed','thu','fri','sat','sun'];
const date = manifest.verifiedAt.slice(0,10);

function clock(s) {
  assert.match(s, /^(?:[01]\d|2[0-3])[0-5]\d$/);
  return s.slice(0,2) + ':' + s.slice(2);
}

// ISO weekday digits, inclusive opening and exclusive closing. Only midnight may wrap.
export function parseWeek(spec) {
  const week = {};
  for (const group of spec.split(' ')) {
    const parts = group.includes(':') ? group.split(':') : ['1234567', group];
    assert.equal(parts.length,2);
    const [indices, times] = parts;
    assert.match(indices,/^[1-7]+$/);
    let previous = '';
    const ranges = times === '-' ? [] : times.split(',').map(pair => {
      assert.match(pair,/^\d{4}-\d{4}$/);
      const [opensAt, closesAt] = pair.split('-').map(clock);
      const end = closesAt === '00:00' ? '24:00' : closesAt;
      assert(opensAt >= previous && opensAt < end && opensAt !== closesAt, pair);
      previous = end;
      return {opensAt,closesAt};
    });
    for (const digit of indices) {
      const day = days[Number(digit)-1];
      assert(!Object.hasOwn(week,day), 'duplicate day');
      week[day] = ranges;
    }
  }
  assert.equal(Object.keys(week).length,7);
  assert(Object.values(week).flat().length);
  return week;
}

export function project(e) {
  if (e.kind === 'hold') {
    assert(e.reason && !e.hours && !e.summary);
    return null;
  }
  assert(['official','maps','limited'].includes(e.kind));
  if (e.kind === 'maps') assert.match(e.mapsURL,/^https:\/\/www\.google\.com\/maps\?cid=\d+$/);
  else assert(new URL(e.site).protocol === 'https:' && !/google\.|facebook\.|instagram\./i.test(e.site));
  if (e.kind === 'official') {
    const allDay = e.hours === '24';
    assert(typeof e.night === 'boolean' && (!allDay || e.night));
    return {availability:expectedAvailability(manifest,{
      weeklyHours:allDay ? {} : parseWeek(e.hours),
      is24Hours:allDay, offersNightService:e.night,
      displayLabel:allDay ? '24 小時' : '',
      serviceNote:e.note || '一般營業時間；假期及接診安排請先致電確認。',
      sourceName:e.name+'官網', sourceURL:e.site,
    })};
  }
  // The released client's automatic filters describe availability as official.
  // Use its display-only fallback for Maps and non-walk-in/ambiguous services.
  const maps = e.kind === 'maps';
  const openingHours = {'參考資料': (maps ? 'Google Maps' : '診所官網')+' · '+date};
  if (maps) {
    const week = parseWeek(e.hours);
    const groups = new Map();
    for (const [idx,day] of days.entries()) {
      const label = week[day].map(r => r.opensAt+'–'+r.closesAt).join('、') || '休息';
      if (!groups.has(label)) groups.set(label,[]);
      groups.get(label).push(idx);
    }
    for (const [label,indices] of groups) {
      const key = indices.length === 7 ? '每日' : '週'+indices.map(i=>'一二三四五六日'[i]).join('、');
      openingHours[key] = label;
    }
  } else {
    assert(e.summary && e.note && !e.hours);
    openingHours['時段'] = e.summary;
  }
  openingHours['注意'] = e.note || '僅供參考，出發前請先致電。';
  return {openingHours};
}

export function plan(docs) {
  const index = new Map(docs.map(d=>[d.id,d]));
  const seen = new Set(), pending = [], applied = [], held = [];
  assert.equal(manifest.entries.length,146);
  for (const e of manifest.entries) {
    assert.match(e.id,/^[a-z0-9-]+$/);
    assert(!seen.has(e.id));
    seen.add(e.id);
    const doc = index.get(e.id);
    assert(doc,e.id);
    const f = doc.fields;
    assert(f.status === 'approved' && f.catalogRegion === 'HK',e.id);
    for (const key of ['id','name','address','phone']) assert.equal(f[key],e[key],e.id+' '+key);
    const fields = project(e);
    if (!fields) { held.push(e.id); continue; }
    const [key] = Object.keys(fields);
    if ((key === 'openingHours' && Object.keys(f.openingHours ?? {}).length) ||
        (key === 'availability' && f.availability?.migrationId === manifest.migrationId)) {
      assert.deepEqual(f[key],fields[key],e.id+' drift');
      applied.push(e.id);
      continue;
    }
    assert.equal(doc.updateTime,e.updateTime,e.id+' changed since review');
    assert(!Object.keys(f.openingHours ?? {}).length,e.id);
    assert(!f.availability || Date.parse(f.availability.expiresAt) <= Date.parse(manifest.verifiedAt),e.id);
    pending.push({id:e.id, updateTime:e.updateTime, fields, fieldPaths:[key]});
  }
  return {pending,applied,held};
}

async function main(args) {
  const apply = args[0] === '--apply';
  assert(args.length === 0 || (apply && args.length === 2 && args[1] === digest),'use --apply <reviewed sha256>');
  const token = process.env.FIREBASE_ACCESS_TOKEN ||
    execFileSync('gcloud',['auth','print-access-token'],{encoding:'utf8'}).trim();
  const inventory = () => listFirestoreClinics({fetchImpl:fetch,token});
  const docs = await inventory();
  const {pending,applied,held} = plan(docs);
  const writes = buildWrites(pending);
  console.log({digest,pending:writes.length,applied:applied.length,held:held.length,
    masks:writes.reduce((counts,w)=>{const k=w.updateMask.fieldPaths[0]; counts[k]=(counts[k]??0)+1;return counts;},{})});
  if (!apply || !pending.length) return;
  const age = Date.now() - Date.parse(manifest.verifiedAt);
  assert(age >= 0 && age < 86400000 && !applied.length,'stale or partial batch');
  const ids = new Set(pending.map(e=>e.id));
  const before = docs.filter(d=>ids.has(d.id));
  const backup = await writeBackupFile(before.map(d=>d.raw),
    'build/backups/hk-clinic-hours-v6-'+Date.now()+'.json');
  console.log(backup);
  const res = await fetch('https://firestore.googleapis.com/v1/projects/vetmap-app/databases/(default)/documents:commit',{
    method:'POST',headers:{authorization:'Bearer '+token,'content-type':'application/json'},
    body:JSON.stringify({writes}),
  });
  assert(res.ok,'commit HTTP '+res.status);
  const receipt = await res.json();
  console.log(receipt.commitTime,receipt.writeResults.length);
  assert.equal(receipt.writeResults.length,pending.length);
  const after = await inventory();
  assert.equal(plan(after).pending.length,0);
  const index = new Map(after.map(d=>[d.id,d.fields]));
  for (const d of before) {
    const fields = pending.find(p=>p.id===d.id).fields;
    assert.deepEqual(index.get(d.id),{...d.fields,...fields},d.id+' readback');
  }
  console.log('Verified all updated documents including untouched fields.');
}
if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) await main(process.argv.slice(2));
