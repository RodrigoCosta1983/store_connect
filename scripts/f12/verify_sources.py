"""Read-only offline source/reference verification. No build, SDK or network."""
from pathlib import Path
import hashlib
import json

ROOT = Path(__file__).resolve().parents[2]
sha = lambda b: hashlib.sha256(b).hexdigest()

def load(p):
    return json.loads((ROOT / p).read_text(encoding='utf-8-sig'))

index = load('deploy/f12/reference-index.json')
checked = {}
for name in index['references']:
    manifest = load('deploy/f12/' + name + '/source-manifest.json')
    for logical, entry in manifest['files'].items():
        source = (ROOT / entry['source']).resolve()
        assert source.is_relative_to(ROOT), 'Reference outside checkout'
        assert sha(source.read_bytes()) == entry['sha256'], entry['source']
        assert not any(p in {'build', '.dart_tool', '.gradle', 'node_modules'} for p in Path(logical).parts)
        assert Path(logical).name not in {'key.properties', 'local.properties'}
    checked[name] = len(manifest['files'])

prod = load('deploy/f12/prod56/android/source-manifest.json')
for logical, entry in prod['files'].items():
    if logical.startswith('lib/'):
        assert sha((ROOT / logical).read_bytes()) == entry['sha256'], 'Active source differs from compiled PROD56: ' + logical
assert sha((ROOT / 'pubspec.lock').read_bytes()) == '00222efda04c56ec1f9d36e9e7c1e555a9da8e66987b95249f662c33c242cf77'
scope = (ROOT / 'lib/services/f12a_scope.dart').read_text(encoding='utf8')
assert "const f12AFarmaStore = 'MKbZSI6ncHYZAEmFvCv9'" in scope
assert "projectId == 'store-connect-app'" in scope
assert 'candidateEnabled && !isWeb && platform == TargetPlatform.android' in scope
assert 'storeId == f12AFarmaStore' in scope
assert 'yeq1EoG6PNUseAEojwa8' not in scope
helper = load('deploy/f12/CUPOM_HELPER_PROVENANCE.json')
assert sha((ROOT / helper['restoredPath']).read_bytes()) == helper['sha256']
for entry in helper['transitiveSupport']:
    assert sha((ROOT / entry['path']).read_bytes()) == entry['sha256']
for flavor in ('prod', 'hml'):
    scanner = (ROOT / f'android/app/src/{flavor}/kotlin/com/storeeconnect/app/ProductCodeScannerPlatform.kt').read_text(encoding='utf8')
    for name in ('CODE_128', 'QR_CODE', 'EAN_13', 'EAN_8', 'UPC_A', 'UPC_E'):
        assert scanner.count('Barcode.FORMAT_' + name) == 2, (flavor, name)
print(json.dumps({'status': 'PASS_F12_REFERENCES', 'references': checked,
                  'activeProd56SourcesExact': True, 'rolloutNominalPreserved': True,
                  'scannerSixFormatsPreserved': True, 'receiptHelperProvenance': True,
                  'builds': 0, 'remoteActions': 0}, indent=2))
