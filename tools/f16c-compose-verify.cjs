const fs=require('fs'),path=require('path'),crypto=require('crypto'),assert=require('assert/strict');
const root=path.resolve(__dirname,'..'),sha=b=>crypto.createHash('sha256').update(b).digest('hex');
const baseline=JSON.parse(fs.readFileSync(root+'/deploy/f11/prod/web/source-manifest.json'));
const read=f=>fs.readFileSync(root+'/'+f);
for(const f of ['lib/screens/cart/cart_screen.dart','lib/services/variant_sale.dart','lib/providers/cash_flow_provider.dart','pubspec.yaml','pubspec.lock','web/index.html']){
 const e=baseline.files[f];assert.ok(e,f);let b=read(f);if(sha(b)!==e.sha256)b=Buffer.from(b.toString().replace(/\r\n/g,'\n'));assert.equal(sha(b),e.sha256,'PROD preservation '+f);
}
const original=require('child_process').execFileSync('git',['show','HEAD:'+baseline.files['lib/screens/finance/manual_cash_screen.dart'].source],{cwd:root}).toString().replace(/\r\n/g,'\n');
assert.equal(read('lib/screens/finance/legacy_manual_cash_screen.dart').toString().replace(/\r\n/g,'\n'),original.replaceAll('ManualCashScreen','LegacyManualCashScreen'));
const sale=read(baseline.files['lib/screens/sales/new_sale_screen.dart'].source).toString().replace(/\r\n/g,'\n');
assert.equal(read('lib/screens/sales/new_sale_screen.dart').toString().replace(/\r\n/g,'\n'),sale.replace('_waitingSalesCountStream = Stream<int>.value(0);','_waitingSalesCountStream = Stream<int>.value(0).asBroadcastStream();'));
const rules=read('deploy/f16/prod/firestore.rules').toString();
assert.equal((rules.match(/subcollection != 'cashChecks'/g)||[]).length,3);
assert.ok(rules.includes('match /f15Admission/'));assert.ok(rules.includes('pixDeltaAllowed'));
const visited=new Set();function scan(f){if(visited.has(f))return;visited.add(f);const code=read(f).toString();for(const directive of code.matchAll(/(?:import|export|part)\s+([^;]+);/g))for(const m of directive[1].matchAll(/['"]([^'"]+)['"]/g)){let dep;if(m[1].startsWith('package:store_connect/'))dep='lib/'+m[1].slice('package:store_connect/'.length);else if(m[1].includes(':'))continue;else dep=path.posix.normalize(path.posix.join(path.posix.dirname(f),m[1]));assert.ok(fs.existsSync(root+'/'+dep),'missing '+dep);scan(dep);}}
scan('lib/main_prod.dart');
const exportsCode=read('deploy/f16/prod/functions/index.js').toString();assert.equal((exportsCode.match(/exports\./g)||[]).length,3);
const files=new Set([...Object.keys(baseline.files),...visited]);
function collect(dir){for(const e of fs.readdirSync(root+'/'+dir,{withFileTypes:true})){const f=dir+'/'+e.name;if(e.isDirectory())collect(f);else files.add(f);}}
collect('lib');collect('web');collect('assets');collect('deploy/f16/prod');for(const f of ['tools/f16c-f15-prod-admission.cjs','tools/f16c-prod-adaptation.test.cjs','tools/f16c-backend-boundary.test.cjs','tools/f16c-compose-verify.cjs'])files.add(f);
for(const f of ['assets/images/f15_roboto-regular.ttf','assets/images/f15_roboto-bold.ttf','assets/images/f15_roboto_license.txt'])files.add(f);
for(const f of ['tools/f16c2-rules.test.cjs','test/f16c2_web_integration_test.dart','deploy/f16/emulator.json'])files.add(f);
for(const f of ['lib/services/cash_management.dart','lib/services/cash_management_reader.dart','lib/services/cash_management_pdf.dart','lib/services/cash_check_service.dart','lib/services/f15_admission.dart','lib/screens/finance/legacy_manual_cash_screen.dart','lib/widgets/cash_check_panel.dart','lib/widgets/cash_management_widgets.dart'])assert.ok(files.has(f),'financial manifest omission '+f);
const output={state:'LOCAL_SOURCE_CANDIDATE_NOT_BUILT',prodWebVersion:'cd8adcfe5530718b',hmlReference:'56ac2bc987f92cba32659502558380e85f4a5774',functions:['getF15AdmissionV1','getCashDayStateV1','recordCashCheckV1'],requiredEnvironment:{F15_CASH_PROJECT:'store-connect-app'},backendCodebase:'default; selective endpoints only',webEntrypoint:'lib/main_prod.dart',android:'no Android build prepared; existing clients untouched',checks:{checkoutPreserved:true,legacyMovementsPreserved:true,bug001Minimal:true,relativeDependenciesResolved:visited.size},files:[...files].sort().map(f=>({path:f,sha256:sha(read(f))}))};
fs.writeFileSync(root+'/deploy/f16/CANDIDATE_MANIFEST.json',JSON.stringify(output,null,2)+'\n');
console.log(JSON.stringify({status:'PASS',files:output.files.length,checks:output.checks}));
