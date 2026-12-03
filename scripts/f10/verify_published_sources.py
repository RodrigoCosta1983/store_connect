"""Offline source/recovery verification. No deploy, SDK resolution or business IO."""
import pathlib,json,hashlib,zipfile,io,argparse
repo=pathlib.Path(__file__).resolve().parents[2]
sha=lambda b:hashlib.sha256(b).hexdigest()
parser=argparse.ArgumentParser();parser.add_argument('--check-private-aab',action='store_true');args=parser.parse_args()
results={}
for env in ['prod','hml']:
 base=repo/'deploy/f10'/env;m=json.loads((base/'source-manifest.json').read_text(encoding='utf8'));metadata=m['zipMetadata'];published=(base/'published-source.zip').read_bytes()
 assert m['project']==('store-connect-app' if env=='prod' else 'store-connect-hml')
 assert sha(published)==m['artifactSha256']
 with zipfile.ZipFile(io.BytesIO(published)) as z:
  assert z.testzip() is None and set(z.namelist())==set(m['files'])
  for e in metadata['entries']:
   b=(base/'functions'/e['name']).read_bytes();assert sha(b)==m['files'][e['name']]==e['sha256'],e['name'];assert b==z.read(e['name'])
 results[env]={'files':len(m['files']),'sourceAndOriginalPublishedZip':'PASS','sha256':m['artifactSha256']}
rules=json.loads((repo/'deploy/f10/rules-manifest.json').read_text(encoding='utf8'))
for env in ['prod','hml']:
 assert sha((repo/'deploy/f10'/rules[env]['path']).read_bytes())==rules[env]['sha256']
 record=json.loads((repo/'deploy/f10'/env/'runtime-record.json').read_text(encoding='utf8'));envs=[v['F10Environment'] for v in record['functions'].values()] if env=='prod' else [record['F10Environment']]
 for variables in envs:
  assert variables['F10_PILOT_PROJECT']==record['project'] and variables['F10_INDEPENDENT_PROJECT']==record['project']
  assert variables['F10_CATALOG_RULES_SHA256']==rules[env]['sha256']
  assert variables['F10_PILOT_WRITES']==variables['F10_INDEPENDENT_WRITES']=='disabled'
  assert variables['F10_ANDROID_ONLINE_RELEASE_SHA256']==results[env]['sha256']
app=json.loads((repo/'docs/releases/f10/app-source-manifest.json').read_text(encoding='utf8'));assert len(app['dartFilesNormalizedLF'])==200
for name,digest in app['dartFilesNormalizedLF'].items():assert sha((repo/name).read_bytes().decode('utf-8-sig').replace('\r\n','\n').encode())==digest,name
for name,digest in app['binaryAssets'].items():assert sha((repo/name).read_bytes())==digest,name
for name,digest in app['configurationNormalizedLF'].items():assert sha((repo/name).read_bytes().decode('utf-8-sig').replace('\r\n','\n').encode())==digest,name
web=json.loads((repo/'deploy/f10/web-reference/source-manifest.json').read_text(encoding='utf8'))
for name,digest in web['dartNormalizedLF'].items():
 override=repo/'deploy/f10/web-reference/overrides'/name;source=override if override.is_file() else repo/name
 assert sha(source.read_bytes().decode('utf-8-sig').replace('\r\n','\n').encode())==digest,'Published Web reference '+name
for name,digest in web['shellFiles'].items():assert sha((repo/name).read_bytes())==digest,name
results['webReference']={'dartFiles':len(web['dartNormalizedLF']),'historicalOverrides':len(web['overrides']),'shellFiles':len(web['shellFiles']),'recordedCompiledMainSha256':web['publishedMainDartJsSha256']}
if args.check_private_aab:
 artifact=json.loads((repo/'docs/releases/f10/android-aab-1.0.9+53.json').read_text(encoding='utf8'));p=repo/artifact['privateRelativePath'];assert p.stat().st_size==artifact['bytes'] and sha(p.read_bytes())==artifact['sha256'];results['privateAabSha256']='PASS'
print(json.dumps({'status':'PASS','results':results,'dartFiles':200,'assets':len(app['binaryAssets']),'remoteCalls':0,'builds':0,'businessWrites':0},ensure_ascii=False))
