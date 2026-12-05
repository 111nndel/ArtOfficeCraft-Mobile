import hashlib
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
from zipfile import ZipFile

import stage_pdf_ocr as ocr


class OcrStagingTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.data = b'test model'
        self.alphabet = b'a\nb\n'
        alphabet = self.root / 'assets/ocr/models/rec.txt'
        alphabet.parent.mkdir(parents=True)
        alphabet.write_bytes(self.alphabet)
        manifest = [('det.onnx', 'https://example.test/ocr', len(self.data),
                     hashlib.sha256(self.data).hexdigest())]
        configuration = patch.multiple(
            ocr, ROOT=self.root, FILES=manifest,
            ALPHABET_DIGEST=hashlib.sha256(self.alphabet).hexdigest(),
        )
        configuration.start()
        self.addCleanup(configuration.stop)

    def test_reuses_verified_file_and_repairs_corrupt_copy(self):
        with patch.object(ocr, 'fetch', return_value=self.data) as fetch:
            ocr.stage()
            ocr.stage()
            self.assertEqual(fetch.call_count, 1)
            model = self.root / 'assets/ocr/models/det.onnx'
            model.write_bytes(b'x' * len(self.data))
            ocr.stage()
            self.assertEqual(fetch.call_count, 2)
            self.assertEqual(model.read_bytes(), self.data)

    def test_verifies_apk_models_and_rejects_legacy_assets(self):
        apk = self.root / 'app.apk'
        prefix = 'assets/flutter_assets/assets/ocr/'
        with ZipFile(apk, 'w') as archive:
            archive.writestr(prefix + 'models/det.onnx', self.data)
            archive.writestr(prefix + 'models/rec.txt', self.alphabet)
        ocr.verify_apk(apk)
        with ZipFile(apk, 'a') as archive:
            archive.writestr('lib/arm64-v8a/libtesseract.so', b'')
        with self.assertRaisesRegex(ValueError, 'legacy'):
            ocr.verify_apk(apk)
