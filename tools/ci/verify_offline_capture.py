"""Run the offline scanner and microphone scenarios on a disposable emulator."""
import os
from pathlib import Path
import re
import subprocess

import run_android_checks as qa


def main():
    adb = Path(os.environ['ANDROID_HOME']) / 'platform-tools/adb'
    devices = subprocess.check_output([adb, 'devices'], text=True, timeout=15)
    device, = re.findall(r'^(emulator-\d+)\s+device$', devices, re.MULTILINE)
    output = Path('build/android-qa')
    output.mkdir(parents=True, exist_ok=True)
    manifest = Path('android/app/src/debug/AndroidManifest.xml')
    try:
        with qa.test_manifest(manifest), qa.emulator_onnx_runtime():
            qa.dictation_check(device, [str(adb), '-s', device], output)
    finally:
        for name in ('gigaam-build.log', 'gigaam-microphone.log'):
            log = output / name
            if log.exists():
                print(log.read_text(errors='replace')[-16000:], flush=True)


if __name__ == '__main__':
    main()
