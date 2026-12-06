"""Regression for release shrinkers dropping JNI-only ONNX Runtime classes."""
import struct
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from zipfile import ZipFile

from scan_runtime import dex_classes, verify_apk


def dex_fixture(descriptors, defined):
    # Minimal DEX tables for the structural verifier. Some strings/types can
    # remain referenced even after the class definition was stripped by R8.
    strings_off = 112
    types_off = strings_off + 4 * len(descriptors)
    classes_off = types_off + 4 * len(descriptors)
    data = bytearray(classes_off + 32 * len(defined))
    data[:8] = b'dex\n035\0'
    struct.pack_into('<4I', data, 56, len(descriptors), strings_off,
                     len(descriptors), types_off)
    struct.pack_into('<2I', data, 96, len(defined), classes_off)
    for i, name in enumerate(descriptors):
        struct.pack_into('<I', data, strings_off + 4 * i, len(data))
        struct.pack_into('<I', data, types_off + 4 * i, i)
        data.extend(bytes([len(name)]) + name + b'\0')
    for i, descriptor in enumerate(defined):
        struct.pack_into('<I', data, classes_off + 32 * i,
                         descriptors.index(descriptor))
    return bytes(data)


class ScanRuntimeTest(unittest.TestCase):
    tensor = b'Lai/onnxruntime/TensorInfo;'
    value = b'Lai/onnxruntime/OnnxValue;'

    def test_only_defined_classes_count(self):
        dex = dex_fixture([self.tensor, self.value], [self.value])
        self.assertEqual(set(dex_classes(dex)), {self.value})

    def test_release_apk_rejects_missing_jni_classes_and_accepts_kept_classes(self):
        with TemporaryDirectory() as tmp:
            apk = Path(tmp) / 'release.apk'
            for defined in ([self.value], [self.value, self.tensor]):
                with ZipFile(apk, 'w') as archive:
                    archive.writestr('lib/arm64-v8a/libonnxruntime.so', b'ort')
                    archive.writestr(
                        'lib/arm64-v8a/libonnxruntime4j_jni.so',
                        b'ai/onnxruntime/TensorInfo\0ai/onnxruntime/OnnxValue\0',
                    )
                    archive.writestr('classes.dex',
                                     dex_fixture([self.tensor, self.value], defined))
                if self.tensor not in defined:
                    with self.assertRaisesRegex(ValueError, 'TensorInfo'):
                        verify_apk(apk, 'arm64-v8a')
                else:
                    verify_apk(apk, 'arm64-v8a')


if __name__ == '__main__':
    unittest.main()
