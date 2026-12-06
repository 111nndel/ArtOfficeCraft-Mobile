"""Sign an independently installable QA APK with a disposable key."""
import os
from pathlib import Path
import re
import subprocess
from tempfile import TemporaryDirectory

from package_candidate import (
    file_sha256,
    verify,
    verify_models,
    verify_release_manifest,
    verify_scan_runtime,
    export_packs,
    verify_update_permissions,
)

SOURCE = Path('build/app/outputs/flutter-apk/app-arm64-v8a-release.apk')
PACKAGE = 'ai.artofficecraft.artofficecraft_mobile'


def main():
    sdk = Path(os.environ['ANDROID_HOME']) / 'build-tools' / '36.0.0'
    badging = subprocess.check_output([sdk / 'aapt', 'dump', 'badging', SOURCE], text=True)
    verify_release_manifest(badging)
    version = re.search(r"versionName='([0-9]+\.[0-9]+\.[0-9]+)'", badging)
    if (not version or f"package: name='{PACKAGE}.qa4'" not in badging
            or "application-label:'Omnialldoc QA 4'" not in badging
            or f"launchable-activity: name='{PACKAGE}.MainActivity'" not in badging
            or not re.search(r"^native-code: 'arm64-v8a'\s*$", badging, re.M)):
        raise ValueError('Unexpected identity or launch activity for the ARM64 QA APK')

    permissions = subprocess.check_output([sdk / 'aapt', 'dump', 'permissions', SOURCE], text=True)
    verify_update_permissions(permissions)
    manifest = subprocess.check_output(
        [sdk / 'aapt', 'dump', 'xmltree', SOURCE, 'AndroidManifest.xml'], text=True,
    )
    if f'"{PACKAGE}.qa4.updates"' not in manifest:
        raise ValueError('The QA update provider must have its own authority')

    target = Path('build/device-qa') / f'Omnialldoc-{version[1]}-QA4-arm64.apk'
    target.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(prefix='omni-device-qa-') as private:
        key = Path(private) / 'qa.p12'
        subprocess.run([
            'keytool', '-genkeypair', '-storetype', 'PKCS12', '-keystore', key,
            '-alias', 'device-qa', '-storepass', 'android', '-keyalg', 'RSA',
            '-keysize', '2048', '-validity', '365', '-dname', 'CN=Omnialldoc Device QA',
        ], check=True)
        subprocess.run([
            sdk / 'apksigner', 'sign', '--ks', key, '--ks-key-alias', 'device-qa',
            '--ks-pass', 'pass:android', '--out', target, SOURCE,
        ], check=True)
        export_packs(target.parent, only='scan')
        model = target.parent / 'Omnialldoc-scan-model.zip'
        credentials = ['-keystore', key, '-storepass', 'android']
        subprocess.run([
            'jarsigner', *credentials, '-sigalg', 'SHA256withRSA', '-digestalg',
            'SHA-256', model, 'device-qa',
        ], check=True)
        subprocess.run([
            'jarsigner', '-verify', '-strict', *credentials, model, 'device-qa',
        ], check=True)
        if model.stat().st_size >= 2 * 1024 ** 3:
            raise ValueError('The signed scan pack exceeds the artifact size limit')
    subprocess.run([sdk / 'apksigner', 'verify', '--verbose', '--print-certs', target], check=True)
    subprocess.run([sdk / 'zipalign', '-c', '-P', '16', '4', target], check=True)
    verify(target)
    verify_models(target)
    verify_scan_runtime(target, 'arm64-v8a')
    with Path(os.environ['GITHUB_OUTPUT']).open('a') as output:
        print(f'apk={target.as_posix()}', file=output)
        print(f'scan={model.as_posix()}', file=output)
    with Path(os.environ['GITHUB_STEP_SUMMARY']).open('a') as summary:
        for asset in (target, model):
            print(f'SHA-256 for `{asset.name}`\n\n`{file_sha256(asset)}`\n', file=summary)


if __name__ == '__main__':
    main()
