import test from 'node:test';
import assert from 'node:assert/strict';
import {buildWrites} from './apply_hk_clinic_reconciliation_v4.mjs';
import {manifest,plan,project,parseWeek} from './apply_hk_clinic_hours_v6.mjs';

const fixtures = () => manifest.entries.map(({id,name,phone,address,updateTime})=>({
  id,updateTime,fields:{id,name,phone,address,catalogRegion:'HK',status:'approved',openingHours:{}}
}));

test('146 reviewed; exact single-field masks, preconditions and idempotence',()=>{
  const docs=fixtures();
  const {pending,held}=plan(docs);
  assert.equal(held.length,21);
  assert.equal(pending.length,125);
  for (const w of buildWrites(pending)) {
    const d=docs.find(x=>w.update.name.endsWith('/clinics/'+x.id));
    assert.equal(d.updateTime,w.currentDocument.updateTime);
    assert.equal(w.updateMask.fieldPaths.length,1);
    assert.deepEqual(w.updateMask.fieldPaths,Object.keys(w.update.fields));
    assert(!held.includes(d.id));
  }
  for (const d of docs) Object.assign(d.fields,project(manifest.entries.find(e=>e.id===d.id)));
  assert.equal(plan(docs).pending.length,0);
  docs[0].fields.openingHours['注意']='changed';
  assert.throws(()=>plan(docs),/drift/);
});

test('never promote Maps, home visits, or restricted consultations to automatic filters',()=>{
  for (const e of manifest.entries) {
    const p=project(e);
    if (e.kind==='hold') assert.equal(p,null);
    else if (e.kind==='official') {
      assert(p.availability.sourceURL.startsWith('https://'));
      assert.equal(p.availability.is24Hours,e.hours==='24');
      assert.equal(Object.keys(p.availability.weeklyHours).length,e.hours==='24'?0:7);
    } else {
      assert.deepEqual(Object.keys(p),['openingHours']);
      assert.match(p.openingHours['參考資料'],/2026-12-13/);
      if (e.kind==='maps') assert.match(p.openingHours['參考資料'],/Google Maps/);
    }
  }
});

test('reject stale identity, existing hours or concurrent edits',()=>{
  for (const change of [{phone:'different'},{status:'suspended'},{catalogRegion:'other'},
    {availability:{expiresAt:'2027-01-01'}},{openingHours:{old:'keep'}}]) {
    const ds=fixtures(); Object.assign(ds[0].fields,change);
    assert.throws(()=>plan(ds));
  }
  const ds=fixtures(); ds[0].updateTime='changed';
  assert.throws(()=>plan(ds),/changed since review/);
});

test('check full weeks, midnight, lunch and closures',()=>{
  for(const spec of ['123:0900-1800','0900-0900','0900-2460','1800-0900','0900-1200,1100-1300','1234567:0900-1900 1:-','-']) {
    assert.throws(()=>parseWeek(spec));
  }
  assert.equal(parseWeek('1000-0000').sun[0].closesAt,'00:00');
  const green=manifest.entries.filter(e=>e.name==='綠十字寵物診所').map(e=>project(e).availability);
  assert.deepEqual(green.map(g=>g.weeklyHours.wed[0].opensAt),['12:00','09:00']);
  assert.deepEqual(green.map(g=>g.weeklyHours.mon[1].opensAt),['14:00','15:00']);
});
