import os
from pathlib import Path

from run_android_checks import ROOT, dictation_check, emulator_onnx_runtime, run, test_manifest

device = os.environ.get('ANDROID_SERIAL', 'emulator-5554')
adb = [str(Path(os.environ['ANDROID_HOME']) / 'platform-tools/adb'), '-s', device]
manifest = ROOT / 'android/app/src/debug/AndroidManifest.xml'
output = ROOT / 'build/recognition-probe'
with test_manifest(manifest):
    run(['flutter', 'drive', '--debug', '--no-pub', '--disable-dds',
         '--driver=test_driver/ocr_probe.dart', '--target=integration_test/ocr_probe_test.dart',
         '-d', device], output / 'fixture.log')
    assert (output / 'android-fixture.png').is_file()
    with emulator_onnx_runtime():
        dictation_check(device, adb, output)
