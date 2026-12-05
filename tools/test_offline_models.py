import hashlib
import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
from zipfile import ZipFile

import offline_models as models


class OfflineModelTest(unittest.TestCase):
    def setUp(self):
        workspace = tempfile.TemporaryDirectory()
        self.addCleanup(workspace.cleanup)
        self.root = Path(workspace.name)
        self.lock = self.root / models.LOCK
        self.lock.parent.mkdir()
        self.data = json.loads((models.ROOT / models.LOCK).read_bytes())
        self.contents = {}
        for pack in [*self.data['packs'].values(), self.data['onnxRuntime']]:
            for entry in pack.get('files', []) + pack['notices']:
                name = entry['path']
                content = name.encode()
                self.contents[name] = content
                entry.update(size=len(content), sha256=hashlib.sha256(content).hexdigest())
                path = self.root / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(content)
        self.write_lock()

    def write_lock(self):
        self.lock.write_text(json.dumps(self.data), encoding='utf-8')

    def package(self, *, extra=None, change=None):
        apk = self.root / 'app.apk'
        with ZipFile(apk, 'w') as archive:
            archive.write(self.lock, models.APK_PREFIX + models.LOCK)
            for path, contents in self.contents.items():
                archive.writestr(models.APK_PREFIX + path, b'corrupt' if path == change else contents)
            if extra:
                archive.writestr(extra, b'unexpected')
        return apk

    def test_reuses_verified_file_and_repairs_same_length_corruption(self):
        name = 'assets/ocr/models/det.onnx'
        path = self.root / name
        with patch.object(models, 'fetch', side_effect=lambda path, _: path.write_bytes(self.contents[name])) as fetch:
            models.stage(self.root)
            fetch.assert_not_called()
            path.write_bytes(b'x' * len(self.contents[name]))
            models.stage(self.root)
            fetch.assert_called_once()
        self.assertEqual(path.read_bytes(), self.contents[name])

    def test_correct_apk_and_model_notice_are_verified(self):
        models.verify_apk(self.package(), self.root)
        with self.assertRaisesRegex(ValueError, 'RussianDocsOCR-NOTICE'):
            models.verify_apk(self.package(change='assets/ocr/models/RussianDocsOCR-NOTICE.txt'), self.root)

    def test_legacy_and_undeclared_assets_are_rejected(self):
        for name, error in [
            ('lib/arm64-v8a/libtesseract.so', 'legacy'),
            ('lib/arm64-v8a/libsherpa-onnx-cxx-api.so', 'unused Sherpa'),
            (models.APK_PREFIX + 'assets/ocr/models/obsolete.onnx', 'undeclared'),
        ]:
            with self.subTest(name=name):
                with self.assertRaisesRegex(ValueError, error):
                    models.verify_apk(self.package(extra=name), self.root)

    def test_pack_requires_a_compatible_adapter_and_attribution(self):
        pack = self.data['packs']['dictation']
        pack['format'] = 'different-asr'
        self.write_lock()
        with self.assertRaisesRegex(ValueError, 'Incompatible'):
            models.load_lock(self.root)
        pack['format'] = 'sherpa-nemo-ctc-16k-64'
        pack['notices'] = []
        self.write_lock()
        with self.assertRaisesRegex(ValueError, 'license'):
            models.load_lock(self.root)

    def test_exports_each_model_with_its_contract_and_notices(self):
        destination = self.root / 'packs'
        models.export_packs(destination, self.root)
        for key, pack in self.data['packs'].items():
            with ZipFile(destination / f'Omnialldoc-{key}-model.zip') as archive:
                descriptor = json.loads(archive.read('model-pack.json'))
                self.assertEqual(descriptor, {'schema': 1, 'id': key, 'pack': pack})
                for group, items in [('files', pack['files']), ('licenses', pack['notices'])]:
                    for item in items:
                        path = item['path']
                        self.assertEqual(archive.read(f'{group}/{Path(path).name}'), self.contents[path])
