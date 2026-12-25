import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {readFileSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {encodeFirestoreValue, listFirestoreClinics, sameJSON, writeBackupFile} from './apply_hk_clinic_reconciliation_v4.mjs';

const root = 'projects/vetmap-app/databases/(default)/documents';
const api = 'https://firestore.googleapis.com/v1/' + root;
const id = 'hk-clinics-v5-2026-12-13';
const days = ['sun','mon','tue','wed','thu','fri','sat'];
const held = 'clinic-hk-vetmap-vet-041';
const sourceNames = {ALS:'香港政府地址查詢服務',GeoInfo:'香港地政總署地理資訊地圖',Clinic:'診所官方網頁內嵌地圖'};
export const manifest = JSON.parse(readFileSync(new URL('../catalog/hk_clinic_reconciliation_v5.json',import.meta.url)));
const dates = new Set(['approvedAt','createdAt','coordinateVerifiedAt','catalogCheckedAt']);
const encode = (k,v) => dates.has(k) ? {timestampValue:v} : encodeFirestoreValue(v,k);

function schedule(entry, name, m) {
  const always = entry.hours === '24h';
  const rules = typeof entry.hours === 'string' ? {'0123456':entry.hours} : entry.hours;
  const weeklyHours = {};
  if (!always) {
    for (const day of days) weeklyHours[day] = [];
    for (const [indices, intervals] of Object.entries(rules)) {
      assert.match(indices,/^[0-6]+$/);
      for (const index of indices) {
        const day = weeklyHours[days[index]];
        assert.equal(day.length,0);
        for (const interval of intervals.split(',')) {
          assert.match(interval,/^([01]\d|2[0-3]):[0-5]\d-([01]\d|2[0-3]):[0-5]\d$/);
          const [opensAt,closesAt] = interval.split('-');
          assert(opensAt < closesAt || closesAt === '00:00' && opensAt !== '00:00');
          if (day.length) assert(day.at(-1).closesAt !== '00:00' && day.at(-1).closesAt <= opensAt);
          day.push({opensAt,closesAt});
        }
      }
    }
    assert(Object.values(weeklyHours).some(a=>a.length));
  }
  return {
    schemaVersion:1, migrationId:'hk-clinic-hours-v5-2026-12-13', timeZoneIdentifier:'Asia/Hong_Kong',
    verifiedAt:m.verifiedAt, expiresAt:m.expiresAt, weeklyHours, is24Hours:always,
    offersNightService:always || entry.night === true, displayLabel:always ? '24 小時急症' : '',
    sourceURL:entry.sources[0], sourceName:name+' 官方網站',
    serviceNote:entry.note ?? (always ? '24小時急症，普通門診及專科請先致電確認。' : '公眾假期或特別安排可能有變，出發前請先致電確認。'),
  };
}

export function project(entry,m=manifest) {
  const {change,before,geo,sources}=entry;
  assert(sources.length && sources.every(s=>new URL(s).protocol==='https:'));
  const fields={...change,catalogUpdateId:id,catalogCheckedAt:m.verifiedAt,catalogSources:sources,updatedAt:m.verifiedAt};
  const allowed = entry.id===held ? ['status','catalogHoldReason'] : ['name','address','phone','district'];
  assert(Object.keys(change).every(k=>allowed.includes(k)), 'unexpected field');
  if (entry.id===held) {
    assert(before && !geo && !entry.hours && change.status==='needs_review' && change.catalogHoldReason);
    return fields;
  }
  const {name,address,phone,district}={...before,...change};
  assert(name?.trim() && address?.trim() && /^\d{4} \d{4}$/.test(phone));
  if (!before) {
    assert(district?.endsWith('區') && geo);
    Object.assign(fields,{
      id:entry.id,status:'approved',catalogRegion:'HK',region:'HK',migrationId:id,
      sourceName:new URL(sources[0]).hostname,sourceURL:sources[0],
      sourceRecordIDs:[entry.id],verifiedAt:m.verifiedAt,expiresAt:m.expiresAt,
      authorId:'vetmap-curation',reportedBy:'vetmap-catalog',verified:false,
      createdAt:m.verifiedAt,approvedAt:m.verifiedAt,openingHours:{},
      images:[],services:[],tags:[],avgRating:0,reviewCount:0,priceLevel:0,
    });
  }
  if (geo) {
    const [provider,reference,latitude,longitude]=geo;
    assert(Object.hasOwn(sourceNames,provider) && reference.trim());
    assert(Number.isFinite(latitude) && latitude>=22.1 && latitude<=22.6);
    assert(Number.isFinite(longitude) && longitude>=113.8 && longitude<=114.5);
    Object.assign(fields,{coordinate:{latitude,longitude},coordinateSource:sourceNames[provider],
      coordinateReference:reference,coordinateVerifiedAt:m.verifiedAt});
    if (before?.coordinate) fields.coordinateMatchScore=null; // old geocode's score no longer applies
  }
  if (entry.id==='hk-clinic-npv-np') {
    const notice=entry.suspension;
    assert(!entry.hours && notice?.reason && new URL(notice.source).origin==='https://www.npv.org.hk');
    fields.status='suspended';
    fields.catalogHoldReason=notice.reason;
    fields.catalogSources=[notice.source,...sources];
    fields.updatedAt=notice.updatedAt;
  }
  if (entry.hours) fields.availability=schedule(entry,name,m);
  return fields;
}

export function plan(docs,m=manifest,now=Date.now()) {
  assert.equal(m.migrationId,id);
  assert(Date.parse(m.verifiedAt)<=now && now<Date.parse(m.expiresAt));
  assert(Date.parse(m.expiresAt)-Date.parse(m.verifiedAt)<=100*86400000);
  const byID=new Map(docs.map(d=>[d.id,d]));
  assert.equal(byID.size,docs.length);
  const updates=new Map(),writes=[],backup=[];
  for (const entry of [...m.edits,...m.add]) {
    const key=entry.id, old=byID.get(key), b=entry.before;
    assert.match(key,b ? /^clinic-hk-vetmap-vet-\d{3}$/ : /^hk-clinic-[a-z0-9-]+$/);
    assert(!updates.has(key),'duplicate ID');
    const fields=project(entry,m);
    updates.set(key,fields);
    if (old?.fields.catalogUpdateId===id) {
      assert(Object.entries(fields).every(([k,v])=>sameJSON(old.fields[k],v)), 'post-state drift '+key);
      continue;
    }
    if (b) {
      assert(old && old.fields.status==='approved' && old.fields.catalogRegion==='HK'
        && old.fields.id===key && old.fields.reportedBy==='vetmap-catalog', 'unexpected record '+key);
      assert.equal(old.updateTime,b.updateTime,'concurrent change '+key);
      for(const f of ['name','address','phone','coordinate']) assert(sameJSON(old.fields[f]??null,b[f]),'unexpected '+key+' '+f);
      if (key===held || fields.name!==undefined) assert.equal(old.fields.reviewCount,0);
      backup.push(old.raw);
    } else {
      assert(!old,'ID already exists '+key);
    }
    const update={name:root+'/clinics/'+key,fields:Object.fromEntries(Object.entries(fields).map(([k,v])=>[k,encode(k,v)]))};
    writes.push(b ? {update,updateMask:{fieldPaths:Object.keys(fields).sort()},currentDocument:{updateTime:b.updateTime}}
      : {update,currentDocument:{exists:false}});
  }
  const final=new Map(docs.map(d=>[d.id,d.fields]));
  for (const [key,fields] of updates) final.set(key,{...final.get(key),...fields});
  const active=[...final.values()].filter(f=>f.status==='approved' && f.id!=='vetmap-demo-clinic');
  for (const {id:key} of m.add) {
    const f=final.get(key);
    if(f.status!=='approved') continue;
    for (const other of active) {
      if (other.id===key) continue;
      assert(other.name!==f.name && other.address!==f.address,'duplicate business '+key);
      assert(!other.phone.replace(/\D/g,'').includes(f.phone.replace(/\D/g,'')),'phone clash '+key);
    }
  }
  return {writes,backup,active,updates};
}

export function stats(docs,now=Date.now()){
  const mapped=docs.filter(f=>f.coordinate?.latitude>=22.1 && f.coordinate.latitude<=22.6 &&
    f.coordinate.longitude>=113.8 && f.coordinate.longitude<=114.5);
  const current=docs.filter(f=>Date.parse(f.availability?.verifiedAt)<=now && Date.parse(f.availability?.expiresAt)>now);
  return {active:docs.length,mapped:mapped.length,unmapped:docs.filter(f=>!mapped.includes(f)).map(f=>f.name),
    distinctPoints:new Set(mapped.map(f=>f.coordinate.latitude+','+f.coordinate.longitude)).size,
    currentHours:current.length,allDay:current.filter(f=>f.availability.is24Hours).length};
}

async function main(){
  const args=process.argv.slice(2);
  assert(!args.length || (args.length===2 && args[0]==='--apply' && /^[a-f0-9]{64}$/.test(args[1])));
  const token=process.env.FIREBASE_ACCESS_TOKEN;
  assert(token,'Missing Firebase token');
  const inventory=()=>listFirestoreClinics({fetchImpl:fetch,token});
  const docs=await inventory();
  const {writes,backup,active}=plan(docs);
  const hash=createHash('sha256').update(JSON.stringify(writes)).digest('hex');
  console.log({writes:writes.length,hash,projected:stats(active)});
  if (!args.length || !writes.length) return;
  assert.equal(hash,args[1],'not the reviewed plan');
  assert.equal(writes.length,50);
  assert.equal(backup.length,25);
  const file='build/backups/before-'+id+'-'+Date.now()+'.json';
  const saved=await writeBackupFile(backup,file);
  assert.equal(createHash('sha256').update(readFileSync(file)).digest('hex'),saved.sha256);
  console.log(saved);
  const res=await fetch(api+':commit',{method:'POST',headers:{authorization:'Bearer '+token,'content-type':'application/json'},
    body:JSON.stringify({writes}),signal:AbortSignal.timeout(30000)});
  assert(res.ok,'commit HTTP '+res.status);
  const result=await res.json();
  console.log({commitTime:result.commitTime,results:result.writeResults.length});
  assert.equal(result.writeResults.length,writes.length);
  const after=plan(await inventory());
  assert.equal(after.writes.length,0);
  console.log({verified:stats(after.active)});
}
if (process.argv[1]===fileURLToPath(import.meta.url)) main().catch(e=>{console.error(e.message);process.exitCode=1});
