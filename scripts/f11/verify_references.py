"""Offline F11 source-reference check. No build, SDK, credentials, network or writes."""
from pathlib import Path
import hashlib
import json

ROOT = Path(__file__).resolve().parents[2]
sha = lambda data: hashlib.sha256(data).hexdigest()
def load(path):
    return json.loads((ROOT / path).read_text(encoding="utf-8-sig"))

def source(entry):
    path = (ROOT / entry["source"]).resolve()
    assert path.is_relative_to(ROOT), "Reference escapes checkout"
    data = path.read_bytes()
    if sha(data) != entry["sha256"]:
        assert not entry["source"].startswith("deploy/f11/"), "Override bytes changed"
        data = data.replace(b"\r\n", b"\n")
    assert sha(data) == entry["sha256"], entry["source"]
    return data

references = load("deploy/f11/reference-index.json")
checked = {}
for name in references["references"]:
    manifest = load("deploy/f11/" + name + "/source-manifest.json")
    for path, entry in manifest["files"].items():
        assert not any(part in {"build", ".dart_tool", ".gradle", "node_modules"} for part in Path(path).parts)
        assert Path(path).name not in {"key.properties", "local.properties"}
        source(entry)
    checked[name] = len(manifest["files"])

android = load("deploy/f11/prod/android/source-manifest.json")
web = load("deploy/f11/prod/web/source-manifest.json")
helper = "lib/services/prod_f10_target.dart"
assert sha(source(android["files"][helper])) == "30b44aa1f67767fd486d5a71af77c299b3dc7596da69e1cd94ba4e44508819cd"
for symbol in (b"isF10AndroidCandidate", b"isF10OnlineStore", b"requireAndroidF10Admission"):
    assert symbol in source(android["files"][helper])
    assert symbol not in source(web["files"][helper])
for name in references["unpublishedResolverExcluded"]:
    assert not (ROOT / name).exists(), "Unpublished resolver must not become a root feature"
for key in ("prod/web", "hml/web"):
    manifest = load("deploy/f11/" + key + "/source-manifest.json")
    assert b"qrLayoutModulePoints" in source(manifest["files"]["lib/services/product_label_document.dart"])
historical = load("deploy/f11/hml/android/source-manifest.json")
assert not historical["enlargedQr"]
assert b"qrLayoutModulePoints" not in source(historical["files"]["lib/services/product_label_document.dart"])
assert sha(source(android["files"]["pubspec.lock"])) == "00222efda04c56ec1f9d36e9e7c1e555a9da8e66987b95249f662c33c242cf77"
tests = load("deploy/f11/tests/source-manifest.json")
for name, digest in tests["hml"].items():
    assert sha((ROOT / "deploy/f11/tests/hml" / name).read_bytes()) == digest
assert sha((ROOT / tests["prodPromotion"]["path"]).read_bytes()) == tests["prodPromotion"]["sha256"]
print(json.dumps({"status": "PASS_F11_REFERENCES", "references": checked, "approvedTestSources": 8,
                  "helperPlatformsSeparated": True, "binaryReproducibilityPromised": False,
                  "builds": 0, "remoteActions": 0}, indent=2))
