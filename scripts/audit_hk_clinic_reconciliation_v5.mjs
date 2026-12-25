// Read-only, no admin token. Run from the repository root. The optional
// Swift check uses only the macOS command-line interpreter, not a device.
import fs from 'node:fs';
import assert from 'node:assert/strict';
import {spawnSync} from 'node:child_process';
import {manifest,project,stats} from './apply_hk_clinic_reconciliation_v5.mjs';

function decode(v) {
  const [[k,value]]=Object.entries(v);
  if (k==='mapValue') return Object.fromEntries(Object.entries(value.fields??{}).map(([key,x])=>[key,decode(x)]));
  if (k==='arrayValue') return (value.values??[]).map(decode);
  if (k==='timestampValue') return new Date(value).toISOString();
  if (k==='integerValue') return Number(value);
  return value;
}

const key=fs.readFileSync('VetMap/GoogleService-Info.plist','utf8').match(/<key>API_KEY<\/key>\s*<string>([^<]+)/)[1];
const response=await fetch('https://firestore.googleapis.com/v1/projects/vetmap-app/databases/(default)/documents:runQuery',{
  method:'POST',headers:{'content-type':'application/json','x-goog-api-key':key},
  body:JSON.stringify({structuredQuery:{from:[{collectionId:'clinics'}],where:{fieldFilter:{
    field:{fieldPath:'status'},op:'EQUAL',value:{stringValue:'approved'},
  }}}}),signal:AbortSignal.timeout(30000),
});
assert.equal(response.status,200);
const rows=await response.json();
const data=rows.filter(r=>r.document && !r.document.name.endsWith('/vetmap-demo-clinic')).map(r=>{
  const f=decode({mapValue:r.document});
  assert.equal(f.id,r.document.name.split('/').at(-1));
  return f;
});
const idx=new Map(data.map(f=>[f.id,f]));
assert.equal(idx.size,data.length);
assert(!idx.has('clinic-hk-vetmap-vet-019'),'Zodiac unexpectedly public');
for (const e of [...manifest.add,...manifest.edits]) {
  const f=idx.get(e.id),expected=project(e);
  if (['needs_review','suspended'].includes(expected.status)) {
    assert(!f,e.id+' unexpectedly public');
    continue;
  }
  assert(f,e.id+' missing');
  for (const [k,v] of Object.entries(expected)) assert.deepEqual(f[k],v,e.id+' '+k);
}
console.log({readTime:rows.at(-1).readTime,publicCount:rows.length,...stats(data)});

if (process.argv.includes('--swift-snapshot')) {
  const src=['ClinicCoordinate','VetClinic','ClinicSearchFilter']
    .map(f=>fs.readFileSync('VetMap/Models/'+f+'.swift','utf8')).join('\n');
  const encoded=Buffer.from(JSON.stringify(data,(_,v)=>typeof v==='string' && /^\d{4}-\d\d-\d\dT/.test(v)
    ? v.replace(/\.\d+Z$/,'Z') : v)).toString('base64');
  const checks=`
let decoder = JSONDecoder()
decoder.dateDecodingStrategy = .iso8601
let clinics = try decoder.decode([VetClinic].self, from:Data(base64Encoded:"${encoded}")!)
let byID = Dictionary(uniqueKeysWithValues: clinics.map{ ($0.id,$0) })
func hk(_ t: String) -> Date { ISO8601DateFormatter().date(from:"2026-12-"+t+":00+08:00")! }
let probe = hk("14T00:00")
let effective = clinics.filter{$0.hasCurrentAvailability(at:probe)}
let mapped = clinics.filter{$0.hasReliableHongKongCoordinate}
var filter = ClinicSearchFilter()
filter.availability = .openNow
let midnight = filter.results(from: clinics, at: probe)
precondition(clinics.count == 201 && effective.count == 55 && mapped.count == 200)
precondition(midnight.count == 19 && midnight.allSatisfy{$0.hasReliableHongKongCoordinate && $0.availability?.is24Hours == true})
func check(_ id:String, _ time:String, _ open:Bool) {
    precondition(byID["hk-clinic-"+id]!.isOpen(at:hk(time)) == open, id+" "+time)
}
check("ntn","14T23:59",true)
check("ntn","15T00:00",false)
check("pvh","14T21:59",true)
check("pvh","14T22:00",false)
check("spca-mui-wo","14T12:59",true)
check("spca-mui-wo","14T13:00",false)
check("spca-mui-wo","14T14:00",true)
check("spca-mui-wo","15T14:00",false)
check("pets-central-ma-wan","14T12:00",false)
check("pets-central-ma-wan","16T12:00",true)
check("royal-tin-hau","14T12:00",false)
print("Swift decoded",clinics.count,"mapped",mapped.count,"current",effective.count,"midnight",midnight.count,"11 boundary checks passed")
`;
  const proc=spawnSync('xcrun',['swift','-'],{input:src+'\n'+checks,encoding:'utf8',
    env:{...process.env,DEVELOPER_DIR:'/Applications/Xcode.app/Contents/Developer'},maxBuffer:3000000});
  if (proc.status!==0) throw new Error(proc.error?.message??proc.stderr.slice(0,700));
  console.log(proc.stdout.trim());
}
