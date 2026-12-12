"""Verify an ordinary offline APK and prepare data for the isolated signing job."""
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from verify_android_apk import verify, verify_release_manifest, verify_update_permissions
from offline_models import LOCK as OFFLINE_MODELS_LOCK, export_packs, verify_apk as verify_models


from structured_ocr import verify_apk as verify_structured_ocr


def file_sha256(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def release_tag(ref, version):
    if ref.startswith('refs/tags/'):
        tag = ref.removeprefix('refs/tags/')
    elif ref.startswith('refs/heads/codex/release-'):
        tag = ref.removeprefix('refs/heads/codex/release-')
    else:
        return ''
    if not re.fullmatch('v' + re.escape(version) + r'-alpha\.[0-9]+', tag):
        raise ValueError('Release ref must match the application version')
    return tag


def main():
    apk = Path('build/app/outputs/flutter-apk/app-arm64-v8a-release.apk')
    report = verify(apk)
    libraries = {item['path'] for item in report['libraries']}
    required = {
        'lib/arm64-v8a/libsherpa-onnx-c-api.so',
        'lib/arm64-v8a/libonnxruntime.so',
    }
    if not required.issubset(libraries):
        raise ValueError('Missing GigaAM runtime libraries: ' + ', '.join(sorted(required - libraries)))
    verify_models(apk)
    verify_structured_ocr(apk, 'arm64-v8a')
    if apk.stat().st_size > 768 * 1024 * 1024:
        raise ValueError('APK exceeds the app updater limit')
    report['structuredOcrAssetsVerified'] = True
    report['gigaAmRuntimeVerified'] = True
    report['gigaAmAssetsVerified'] = True
    report['pdfOcrAssetsVerified'] = True
    sdk = Path(os.environ['ANDROID_HOME']) / 'build-tools' / '36.0.0'
    permissions = subprocess.check_output([str(sdk / 'aapt'), 'dump', 'permissions', str(apk)], text=True)
    verify_update_permissions(permissions)
    subprocess.run([str(sdk / 'zipalign'), '-c', '-P', '16', '4', str(apk)], check=True)
    identity = subprocess.check_output([str(sdk / 'aapt'), 'dump', 'badging', str(apk)], text=True)
    verify_release_manifest(identity)
    report['nonDebuggable'] = True
    version = re.search(r'^version: ([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)$', Path('pubspec.yaml').read_text(), re.M)
    if version is None:
        raise ValueError('Unsupported pubspec version')
    name, base = version.groups()
    if f"name='ai.artofficecraft.artofficecraft_mobile'" not in identity or f"versionName='{name}'" not in identity or f"versionCode='{2000 + int(base)}'" not in identity:
        raise ValueError('Unexpected Android application identity')
    tag = release_tag(os.environ.get('GITHUB_REF', ''), name)
    dest = Path('build/apk-candidate')
    dest.mkdir(parents=True, exist_ok=True)
    export_packs(dest)
    shutil.copy2(apk, dest / apk.name)
    shutil.copy2('assets/legal/rust-licenses.json', dest / 'rust-licenses.json')
    pins = json.loads(Path('upstream/engines.lock.json').read_text())
    models = json.loads(Path(OFFLINE_MODELS_LOCK).read_bytes())
    metadata = dict(sourceCommit=os.environ['GITHUB_SHA'], version=name,
                    versionCode=2000 + int(base), workflowRun=os.environ['GITHUB_RUN_ID'],
                    sha256BeforeSigning=file_sha256(apk),
                    engines=pins['engines'], offlineModels=models['packs'],
                    onnxRuntime=models['onnxRuntime'],
                    checks=report, updatePermissionsVerified=True,
                    documentProcessing='on-device image OCR and dictation; bundled models',
                    flutter='3.47.9', dart='3.13.7', rust='1.99.1', ndk='28.2.13676358')
    (dest / 'build-info.json').write_text(json.dumps(metadata, indent=2) + '\n')
    (dest / 'verification.json').write_text(json.dumps(report, indent=2) + '\n')
    (dest / 'permissions.txt').write_text(permissions)
    # Use the exact alpha tag first, then the canonical version notes.
    # Reject non-English notes instead of publishing inconsistent release text.
    from rewrite_release_metadata import notes_for
    current_tag = tag or f'v{name}-alpha.1'
    notes = notes_for(current_tag)
    release_url = (f'https://github.com/{os.environ["GITHUB_REPOSITORY"]}'
                   f'/releases/download/{current_tag}')
    download = ('## Download\n\n'
                f'- [Android ARM64 preview APK]({release_url}/Omnialldoc-{name}-arm64-preview.apk)\n'
                f'- [Windows x64 portable ZIP]({release_url}/Omnialldoc-Windows-x64.zip)\n'
                f'- [Linux x64 portable archive]({release_url}/Omnialldoc-Linux-x64.tar.gz)\n'
                '- See `SHA256SUMS.txt` for the download checksums.\n\n')
    notes = notes.replace('## Known Limitations', download + '## Known Limitations', 1)
    notes += ('\n\n## Build & Verification\n\n'
              '- Flutter unit/widget tests, Rust tests and APK package checks passed.\n'
              '- The published APK uses Flutter release mode with Android debugging disabled.\n'
              '- Publication requires Android 16 emulator and ordinary-app checks in the same run; '
              'this build alone does not prove complete editor fidelity.\n'
              '- The existing development preview signing certificate is used.\n'
              f'- Source commit: `{os.environ["GITHUB_SHA"]}`.\n'
              f'- [GitHub Actions build logs](https://github.com/{os.environ["GITHUB_REPOSITORY"]}'
              f'/actions/runs/{os.environ["GITHUB_RUN_ID"]}).\n')
    (dest / 'release-notes.md').write_text(notes, encoding='utf-8')
    print(json.dumps(metadata, indent=2))


if __name__ == '__main__':
    main()
