"""Stage and audit the same pinned model files the offline app loads."""

import argparse
import hashlib
import json
import os
import re
import tempfile
import time
import urllib.request
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parents[1]
LOCK = 'assets/offline-models.json'
APK_PREFIX = 'assets/flutter_assets/'
MODEL_DIRECTORIES = ('assets/ocr/models/', 'assets/dictation/gigaam/')
PACK_FILES = {
    'scan': ('paddle-vl18-layout-gguf', MODEL_DIRECTORIES[0], {'layout.onnx', 'recognizer.gguf', 'projector.gguf'}),
    'dictation': ('sherpa-nemo-ctc-16k-64', MODEL_DIRECTORIES[1], {'model.int8.onnx', 'tokens.txt'}),
}


def load_lock(root=ROOT):
    lock = json.loads((root / LOCK).read_bytes())
    if lock['schema'] != 1 or set(lock['packs']) != PACK_FILES.keys():
        raise ValueError('Unsupported offline model manifest')
    if not re.fullmatch(r'[a-z0-9][a-z0-9-]*', lock['dictationCache']):
        raise ValueError('Invalid dictation cache directory')

    packs = lock['packs']
    for key, pack in packs.items():
        model_format, directory, names = PACK_FILES[key]
        if pack['format'] != model_format or {item['path'] for item in pack['files']} != {
            directory + name for name in names
        }:
            raise ValueError(f'Incompatible files or model format: {key}')

    if packs['scan'].get('bundled') is not False or packs['dictation'].get('bundled', True) is not True:
        raise ValueError('Scanning weights are distributed as a separate pack')
    entries = {}
    for component in [*packs.values(), lock['onnxRuntime']]:
        name = component['name']
        if not name or component['license'] not in {'MIT', 'Apache-2.0'} or not component['notices']:
            raise ValueError(f'Missing or unreviewed license: {name}')
        if not component['source'].startswith('https://'):
            raise ValueError(f'Missing upstream source: {name}')
        for item in component.get('files', []) + component['notices']:
            path = item['path']
            if (
                path in entries
                or not re.fullmatch(r'assets/(?:ocr/models|dictation/gigaam|legal)/[a-zA-Z0-9][a-zA-Z0-9._-]*', path)
                or not re.fullmatch(r'[0-9a-f]{64}', item['sha256'])
                or not isinstance(item['size'], int)
                or item['size'] <= 0
                or ('url' in item and not item['url'].startswith('https://'))
            ):
                raise ValueError(f'Invalid offline model entry: {path}')
            entries[path] = item
    return entries


def matches(stream, size, digest):
    remaining = size
    hashed = hashlib.sha256()
    while chunk := stream.read(min(1024 * 1024, remaining + 1)):
        remaining -= len(chunk)
        if remaining < 0:
            return False
        hashed.update(chunk)
    return remaining == 0 and hashed.hexdigest() == digest


def fetch(path, item):
    for attempt in range(3):
        pending = None
        try:
            with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as output:
                pending = Path(output.name)
                with urllib.request.urlopen(item['url'], timeout=90) as response:
                    remaining = item['size']
                    while chunk := response.read(min(1024 * 1024, remaining + 1)):
                        remaining -= len(chunk)
                        if remaining < 0:
                            raise ValueError(f'Oversized offline model file: {path.name}')
                        output.write(chunk)
            with pending.open('rb') as stream:
                if not matches(stream, item['size'], item['sha256']):
                    raise ValueError(f'Unexpected offline model file: {path.name}')
            os.replace(pending, path)
            return
        except (OSError, ValueError):
            if attempt == 2:
                raise
            time.sleep(2 ** attempt)
        finally:
            if pending is not None:
                pending.unlink(missing_ok=True)


def stage(root=ROOT, *, include_scan=False):
    entries = load_lock(root)
    for directory in MODEL_DIRECTORIES:
        for path in (root / directory).glob('*'):
            if path.relative_to(root).as_posix() not in entries:
                raise ValueError(f'Undeclared offline model file: {path}')
    for name, item in entries.items():
        if name.startswith(MODEL_DIRECTORIES[0]) and not include_scan:
            continue
        path = root / name
        if path.is_file():
            with path.open('rb') as stream:
                if matches(stream, item['size'], item['sha256']):
                    continue
        if 'url' not in item:
            raise ValueError(f'Invalid checked-in offline model file: {name}')
        path.parent.mkdir(parents=True, exist_ok=True)
        fetch(path, item)
    print('Pinned offline models and notices verified')


def verify_apk(apk, root=ROOT):
    entries = load_lock(root)
    with ZipFile(apk) as archive:
        if archive.read(APK_PREFIX + LOCK) != (root / LOCK).read_bytes():
            raise ValueError('APK contains a different offline model manifest')
        files = archive.namelist()
        if any('tesseract' in name.lower() or name.endswith('.traineddata') for name in files):
            raise ValueError('APK contains legacy OCR files')
        if any(name.endswith('/libsherpa-onnx-cxx-api.so') for name in files):
            raise ValueError('APK contains the unused Sherpa C++ API')
        model_files = [
            name.removeprefix(APK_PREFIX) for name in files
            if name.startswith(tuple(APK_PREFIX + directory for directory in MODEL_DIRECTORIES))
            and not name.endswith('/')
        ]
        expected = {name for name in entries if name.startswith(MODEL_DIRECTORIES[1])}
        if set(model_files) != expected or len(model_files) != len(expected):
            raise ValueError('APK contains missing, duplicate or undeclared model files')
        for name, item in entries.items():
            if name.startswith(MODEL_DIRECTORIES[0]):
                continue
            with archive.open(APK_PREFIX + name) as stream:
                if not matches(stream, item['size'], item['sha256']):
                    raise ValueError(f'Unexpected offline model file in APK: {name}')


def export_packs(destination, root=ROOT, *, only=None):
    entries = load_lock(root)
    lock = json.loads((root / LOCK).read_bytes())
    destination.mkdir(parents=True, exist_ok=True)
    for key, pack in lock['packs'].items():
        if only is not None and key != only:
            continue
        path = destination / f'Omnialldoc-{key}-model.zip'
        with ZipFile(path, 'w', ZIP_DEFLATED, compresslevel=1) as archive:
            archive.writestr('model-pack.json', json.dumps({'schema': 1, 'id': key, 'pack': pack}))
            for group, items in [('files', pack['files']), ('licenses', pack['notices'])]:
                for item in items:
                    source = root / item['path']
                    pinned = entries[item['path']]
                    with source.open('rb') as stream:
                        if not matches(stream, pinned['size'], pinned['sha256']):
                            raise ValueError(f'Model package file changed: {source.name}')
                    archive.write(source, f'{group}/{source.name}')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--verify-apk', type=Path)
    mode.add_argument('--export-packs', type=Path)
    parser.add_argument('--include-scan', action='store_true')
    args = parser.parse_args()
    if args.verify_apk:
        verify_apk(args.verify_apk)
    elif args.export_packs:
        export_packs(args.export_packs)
    else:
        stage(include_scan=args.include_scan)
