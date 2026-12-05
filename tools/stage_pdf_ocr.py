"""Stage and check the immutable assets for on-device image OCR."""

import hashlib
import os
import tempfile
import time
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PADDLE = 'https://huggingface.co/PaddlePaddle'
RDOCS = 'https://github.com/protei300/RussianDocsOCR/releases/download/models-v4'

# APK paths below are relative to the Flutter asset directory.
FILES = (
    ('det.onnx', f'{PADDLE}/PP-OCRv5_mobile_det_onnx/resolve/e6f4fa85f00e168c862bc462aebca69eef9b3d3d/inference.onnx', 4826518,
     'a431985659dc921974177a95adcfbb90fd9e51989a5e04d70d0b75f597b6e61d'),
    ('rec.onnx', f'{PADDLE}/eslav_PP-OCRv5_mobile_rec_onnx/resolve/9a32171fc5718746875e1a261818884517975013/inference.onnx', 7887627,
     'b3018ef2b09a0250b6e0c8e871c927098363e5fd4df890cc68e8358eb0aaf1bd'),
    ('mrz.onnx', f'{RDOCS}/OCR__latin_accurate__ONNX__model.onnx', 21630958,
     'b496bff0c31535e91bab5c718f74e05ea4704ababea7208ce948dc272d4d865e'),
    ('mrz.json', f'{RDOCS}/OCR__latin_accurate__ONNX__model.json', 725,
     '383713c6cc317a50f2d8116237666d1e99a84303f3c0f64597a991b101c86c9a'),
    ('PaddleOCR.txt', 'https://raw.githubusercontent.com/PaddlePaddle/PaddleOCR/v3.3.2/LICENSE', 11376,
     '3840c5c0c61c294264d2dd77b8777be6ddd90121ef4e0e64abcd22edea581d6e'),
    ('RussianDocsOCR.txt', 'https://raw.githubusercontent.com/protei300/RussianDocsOCR/8dcd35a0406dd94d3ea2f1a54a60398ddec07025/LICENSE', 1128,
     'c74056b49fd0093c819e4e6e3322fc86621cff04a86fe18443801d2ec56575a1'),
)
ALPHABET_DIGEST = '3e95f1581557162870cacdba5af91a4c6be2890710d395b0c3c7578e7ee5e6eb'


def checked(data, size, digest):
    return len(data) == size and hashlib.sha256(data).hexdigest() == digest


def fetch(name, url, size, digest):
    for attempt in range(3):
        try:
            with urllib.request.urlopen(url, timeout=60) as response:
                data = response.read(size + 1)
            if checked(data, size, digest):
                return data
        except OSError:
            if attempt == 2:
                raise
        if attempt < 2:
            time.sleep(2 ** attempt)
    raise ValueError(f'OCR input failed hash or size verification: {name}')


def stage():
    directory = ROOT / 'assets/ocr/models'
    directory.mkdir(parents=True, exist_ok=True)
    for name, url, size, digest in FILES:
        path = directory / name
        if path.is_file() and path.stat().st_size == size:
            if checked(path.read_bytes(), size, digest):
                continue
        data = fetch(name, url, size, digest)
        with tempfile.NamedTemporaryFile(dir=directory, delete=False) as out:
            pending = Path(out.name)
            out.write(data)
        try:
            os.replace(pending, path)
        finally:
            pending.unlink(missing_ok=True)
    if hashlib.sha256((ROOT / 'assets/ocr/models/rec.txt').read_bytes()).hexdigest() != ALPHABET_DIGEST:
        raise ValueError('Unexpected PaddleOCR alphabet')
    print('Pinned offline OCR inputs verified')


def verify_apk(apk):
    prefix = 'assets/flutter_assets/assets/ocr/'
    with zipfile.ZipFile(apk) as archive:
        for name, _, size, digest in FILES:
            if not checked(archive.read(prefix + 'models/' + name), size, digest):
                raise ValueError(f'Unexpected OCR asset in APK: {name}')
        if hashlib.sha256(archive.read(prefix + 'models/rec.txt')).hexdigest() != ALPHABET_DIGEST:
            raise ValueError('Unexpected OCR alphabet in APK')
        if any('tesseract' in name.lower() or name.endswith('.traineddata') for name in archive.namelist()):
            raise ValueError('APK contains legacy OCR files')


if __name__ == '__main__':
    stage()
