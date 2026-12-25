import test from 'node:test';
import assert from 'node:assert/strict';
import {manifest,plan,project} from './apply_hk_clinic_reconciliation_v5.mjs';

const now = Date.parse('2026-12-13T09:00:00Z');
const before = manifest.edits.map(({id,before})=>({
  id,updateTime:before.updateTime,fields:{...before,id,status:'approved',catalogRegion:'HK',reportedBy:'vetmap-catalog',reviewCount:0},
}));
const run=(docs=before,m=manifest)=>plan(docs,m,now);
test('bounded creates and updates; reversible holds, no deletes',()=>{
  const {writes,updates}=run();
  assert.equal(writes.length,50);
  assert.equal(writes.filter(w=>w.currentDocument.exists===false).length,25);
  assert.equal(writes.filter(w=>w.currentDocument.updateTime).length,25);
  assert(writes.every(w=>w.update && !w.delete));
  assert.deepEqual([...updates].filter(([,f])=>f.status==='needs_review').map(([key])=>key),['clinic-hk-vetmap-vet-041']);
  assert.equal(updates.get('hk-clinic-npv-np').status,'suspended');
  assert.equal(run().active.length,48);
  const stale=structuredClone(manifest);
  delete stale.add.find(e=>e.id==='hk-clinic-npv-np').suspension;
  assert.throws(()=>run(before,stale));
  for(const w of writes.filter(w=>w.updateMask)) {
    assert(!w.updateMask.fieldPaths.some(k=>['createdAt','id','reviewCount','avgRating','reportedBy','approvedAt'].includes(k)));
    assert.deepEqual(w.updateMask.fieldPaths,Object.keys(w.update.fields).sort());
  }
});
test('reject unexpected ID, address drift, concurrent edits and same-phone duplicates',()=>{
  const bad=structuredClone(before);
  bad[0].fields.address='elsewhere';
  assert.throws(()=>run(bad),/address/);
  bad[0].updateTime='changed';
  assert.throws(()=>run(bad),/concurrent/);
  const m=structuredClone(manifest);
  m.add[1].id=m.add[0].id;
  assert.throws(()=>run(before,m),/duplicate ID/);
  const conflict={id:'x',fields:{id:'x',phone:manifest.add[0].change.phone,status:'approved'}};
  assert.throws(()=>run([...before,conflict]),/phone clash/);
});
test('published fields can be read back without reapplying; reject partial match',()=>{
  const {updates}=run();
  const after=Array.from(updates,([id,fields])=>({id,fields:{...before.find(d=>d.id===id)?.fields,...fields}}));
  assert.equal(run(after).writes.length,0);
  after[0].fields.coordinate=null;
  assert.throws(()=>run(after),/post-state/);
});
test('unsafe coordinates, missing sources, arbitrary fields, bad hours and expiry are rejected',()=>{
  const item=manifest.add[0];
  for(const changes of [{geo:['ALS','x',0,0]},{sources:[]},{change:{...item.change,reviewCount:99}},
    {hours:'10:00-10:00'},{hours:'09:00-11:00,10:00-13:00'}]) {
    assert.throws(()=>project({...item,...changes}));
  }
  assert.throws(()=>plan(before,manifest,Date.parse(manifest.expiresAt)));
});
test('timestamp types, 24h vs conditional schedules, absent unverified hours',()=>{
  const {writes,updates}=run();
  for (const {update:{fields:f}} of writes) {
    assert(f.updatedAt.timestampValue);
    if(f.createdAt) assert(f.createdAt.timestampValue && f.approvedAt.timestampValue);
    if(f.coordinate) assert(f.coordinate.mapValue.fields.latitude.doubleValue);
    if(f.availability) assert(f.availability.mapValue.fields.expiresAt.timestampValue);
  }
  assert.equal(updates.get('hk-clinic-royal-tin-hau').availability,undefined);
  assert.equal(updates.get('hk-clinic-pvh').availability.weeklyHours.mon[0].closesAt,'22:00');
  assert.equal(updates.get('hk-clinic-ntn').availability.is24Hours,false);
  assert.equal(updates.get('hk-clinic-spca-mui-wo').availability.weeklyHours.thu.length,0);
  assert.equal(updates.get('hk-clinic-spca-cc').availability.weeklyHours.tue.length,2);
  assert.equal(updates.get('hk-clinic-pec-nt').availability.is24Hours,true);
});
