"""Package the pinned GigaAM speech model for use on a fresh offline install."""

import hashlib
import os
import tempfile
import time
import urllib.request
from pathlib import Path
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
ASSETS = 'assets/dictation/gigaam'
ORIGIN = ('https://huggingface.co/ai-babai/gigaam-v4-onnx/resolve/'
          'd39e2a200f596315acef7003d246b65a73e9a327/ctc-e2e')
FILES = (
    ('model.int8.onnx', 242080937, '0f61ec8ca69517cb68e24531c5000053b80ab84cf7071cc294571edfae493462'),
    ('tokens.txt', 843, 'c6a37fab667d53c37e66835c90083808daa116c3993c5e93ce518b5a3896de6e'),
)


def verify_apk(apk):
    with ZipFile(apk) as archive:
        for name, size, digest in FILES:
            with archive.open(f'assets/flutter_assets/{ASSETS}/{name}') as stream:
                if archive.getinfo(stream.name).file_size != size or hashlib.file_digest(stream, 'sha256').hexdigest() != digest:
                    raise ValueError(f'Unexpected GigaAM asset in APK: {name}')


def stage():
    directory = ROOT / ASSETS
    directory.mkdir(parents=True, exist_ok=True)
    for name, size, digest in FILES:
        path = directory / name
        if path.is_file() and path.stat().st_size == size:
            with path.open('rb') as stream:
                if hashlib.file_digest(stream, 'sha256').hexdigest() == digest:
                    continue
        for attempt in range(3):
            pending = None
            try:
                with tempfile.NamedTemporaryFile(dir=directory, delete=False) as out:
                    pending = Path(out.name)
                    remaining = size
                    hashed = hashlib.sha256()
                    with urllib.request.urlopen(f'{ORIGIN}/{name}', timeout=90) as response:
                        while chunk := response.read(1024 * 1024):
                            remaining -= len(chunk)
                            if remaining < 0:
                                raise ValueError(f'Oversized GigaAM input: {name}')
                            hashed.update(chunk)
                            out.write(chunk)
                if remaining != 0 or hashed.hexdigest() != digest:
                    raise ValueError(f'Unexpected GigaAM input: {name}')
                os.replace(pending, path)
                break
            except (OSError, ValueError):
                if attempt == 2:
                    raise
                time.sleep(2 ** attempt)
            finally:
                if pending is not None:
                    pending.unlink(missing_ok=True)
    print('Pinned offline GigaAM inputs verified')


if __name__ == '__main__':
    stage()
