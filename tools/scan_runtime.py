"""Build Android ONNX Runtime Java bindings for document layout."""

import argparse
import os
import platform
import re
import shutil
import struct
import subprocess
import tempfile
from pathlib import Path
from zipfile import ZipFile

from offline_models import fetch, matches

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / 'android/app/build/scan-runtime'
ORT_SOURCE = 'https://github.com/csukuangfj/onnxruntime.git'
ORT_COMMIT = '33ca9628233dc8f002435e868d4c2e9f82766ca1'
ORT_VERSION = '1.28.2'
ORT_ARCHIVE = {
    'url': 'https://github.com/csukuangfj/onnxruntime-libs/releases/download/v1.28.2/onnxruntime-android-1.28.2.zip',
    'size': 33765715,
    'sha256': '01518867f78241138b6aa25925802e843a4fa9085af8d303d49e35bbb52aff4d',
}
NDK_VERSION = '28.2.13676358'
TARGETS = {'arm64-v8a': 'aarch64-linux-android', 'x86_64': 'x86_64-linux-android'}
ORT_PATHS = (
    'java/src/main', 'include/onnxruntime/core/session', 'include/onnxruntime/core/providers',
)


def output(command, **kwargs):
    return subprocess.check_output(command, text=True, **kwargs).strip()


def source_checkout(parent, name, origin, commit, directories, existing=None):
    directory = existing or parent / name
    if existing is None and not directory.exists():
        with tempfile.TemporaryDirectory(dir=parent) as temporary:
            checkout = Path(temporary) / name
            subprocess.run(['git', 'init', '-q', checkout], check=True)
            subprocess.run(['git', 'remote', 'add', 'origin', origin], cwd=checkout, check=True)
            subprocess.run(['git', 'sparse-checkout', 'set', *directories], cwd=checkout, check=True)
            subprocess.run(['git', 'fetch', '--depth=1', '--filter=blob:none', 'origin', commit],
                           cwd=checkout, check=True)
            subprocess.run(['git', 'checkout', '--detach', 'FETCH_HEAD'], cwd=checkout, check=True)
            checkout.rename(directory)
    if output(['git', 'rev-parse', 'HEAD'], cwd=directory) != commit:
        raise ValueError(f'{name} source revision mismatch')
    if output(['git', 'status', '--porcelain', '--untracked-files=no'], cwd=directory):
        raise ValueError(f'{name} source contains tracked modifications')
    return directory


def verified_file(path, spec):
    if path.is_file():
        with path.open('rb') as stream:
            if matches(stream, spec['size'], spec['sha256']):
                return path
    fetch(path, spec)
    return path


def ndk_tools(ndk):
    revision = (ndk / 'source.properties').read_text()
    if not re.search(rf'^Pkg.Revision\s*=\s*{re.escape(NDK_VERSION)}$', revision, re.M):
        raise ValueError(f'Expected Android NDK {NDK_VERSION}')
    host = {'Linux': 'linux-x86_64', 'Darwin': 'darwin-x86_64',
            'Windows': 'windows-x86_64'}[platform.system()]
    return ndk / 'toolchains/llvm/prebuilt' / host


def tool(binaries, name):
    return binaries / (name + '.exe' if platform.system() == 'Windows' else name)


def build_jni(build, ndk, archive, ort, abis):
    llvm = ndk_tools(ndk)
    java = ort / 'java/src/main'
    jni = java / 'native'
    with tempfile.TemporaryDirectory(dir=build) as temporary:
        work = Path(temporary)
        headers = work / 'headers'
        classes = work / 'classes'
        headers.mkdir()
        classes.mkdir()
        (headers / 'onnxruntime_config.h').write_text(
            f'#pragma once\n#define ORT_VERSION "{ORT_VERSION}"\n', encoding='ascii',
        )
        sources = sorted([*(java / 'java').rglob('*.java'), *(java / 'android').rglob('*.java')])
        # An argument file also keeps Windows builds below the command length limit.
        args = work / 'javac.args'
        args.write_text('\n'.join(f'"{path.as_posix()}"' for path in sources), encoding='utf-8')
        # Use upstream's Java 8 API signatures, including Buffer.rewind() on Android.
        subprocess.run([
            'java', '-m', 'jdk.compiler/com.sun.tools.javac.Main',
            '--release', '8', '-g:none', '-h', headers, '-d', classes, '@' + str(args),
        ], check=True)
        library = build / 'onnxruntime-java.jar'
        subprocess.run(['java', '-m', 'jdk.jartool/sun.tools.jar.Main', '--create',
                        '--file', work / library.name, '-C', classes, '.'], check=True)
        native = [path for path in sorted(jni.glob('*.c')) if 'OrtTrainingSession' not in path.name]
        with ZipFile(archive) as package:
            for abi in abis:
                bundled = work / abi / 'libonnxruntime.so'
                bundled.parent.mkdir()
                with package.open(f'jni/{abi}/{bundled.name}') as source, bundled.open('wb') as target:
                    shutil.copyfileobj(source, target)
                bridge = work / abi / 'libonnxruntime4j_jni.so'
                subprocess.run([
                    tool(llvm / 'bin', 'clang'), '--target=' + TARGETS[abi] + '24',
                    '--sysroot=' + str(llvm / 'sysroot'), '-std=c11', '-D_GNU_SOURCE',
                    '-fPIC', '-O2', '-shared', '-fvisibility=hidden',
                    '-I', ort / 'include', '-I', ort / 'include/onnxruntime/core/session',
                    '-I', headers,
                    '-Wl,--no-undefined,-z,max-page-size=16384',
                    *native, bundled, '-ldl', '-lm', '-o', bridge,
                ], check=True)
                elf = output([tool(llvm / 'bin', 'llvm-readelf'), '--dyn-syms', '--wide', bridge])
                if f'OrtGetApiBase@VERS_{ORT_VERSION}' not in elf:
                    raise ValueError(f'{abi} JNI resolved an unexpected ONNX Runtime ABI')
                dependencies = output([tool(llvm / 'bin', 'llvm-readelf'), '--dynamic', bridge])
                if '(NEEDED)' not in dependencies or '[libonnxruntime.so]' not in dependencies:
                    raise ValueError(f'{abi} JNI must use the shared application runtime')
                destination = build / 'jniLibs' / abi / bridge.name
                destination.parent.mkdir(parents=True, exist_ok=True)
                bridge.replace(destination)
                print(f'{abi}: Java JNI linked to ONNX Runtime {ORT_VERSION}')
        (work / library.name).replace(library)


def dex_classes(data):
    """Read defined DEX class descriptors, not merely referenced strings."""
    if data[:4] != b'dex\n' or len(data) < 112:
        raise ValueError('Invalid APK DEX header')

    def uint(offset):
        return struct.unpack_from('<I', data, offset)[0]

    strings_size, strings_off, types_size, types_off = struct.unpack_from('<4I', data, 56)
    classes_size, classes_off = struct.unpack_from('<2I', data, 96)
    for table_size, table_off, entry_size in (
        (strings_size, strings_off, 4), (types_size, types_off, 4),
        (classes_size, classes_off, 32),
    ):
        if table_off + table_size * entry_size > len(data):
            raise ValueError('Invalid APK DEX table')

    for index in range(classes_size):
        type_id = uint(classes_off + index * 32)
        if type_id >= types_size:
            raise ValueError('Invalid APK DEX class type')
        string_id = uint(types_off + type_id * 4)
        if string_id >= strings_size:
            raise ValueError('Invalid APK DEX class descriptor')
        offset = uint(strings_off + string_id * 4)
        # Skip the ULEB128 UTF-16 length preceding the MUTF-8 descriptor.
        for _ in range(5):
            if offset >= len(data):
                raise ValueError('Invalid APK DEX descriptor')
            byte = data[offset]
            offset += 1
            if not byte & 0x80:
                break
        else:
            raise ValueError('Invalid APK DEX string length')
        end = data.find(b'\0', offset)
        if end < 0:
            raise ValueError('Unterminated APK DEX descriptor')
        yield data[offset:end]


def verify_apk(apk, abi):
    with ZipFile(apk) as package:
        names = package.namelist()
        for name in ('libonnxruntime.so', 'libonnxruntime4j_jni.so'):
            if names.count(f'lib/{abi}/{name}') != 1:
                raise ValueError(f'Expected one {name} for {abi}')
        if any(name.startswith('assets/structured-ocr/') or name.endswith('/libopencv_java4.so')
               for name in names):
            raise ValueError('APK contains the old document scanner')

        # Native code uses hard-coded binary class names (FindClass and JNI
        # constructor signatures). R8 must not rename or remove these classes.
        jni = package.read(f'lib/{abi}/libonnxruntime4j_jni.so')
        required = {b'L' + name + b';' for name in
                    re.findall(rb'ai/onnxruntime/[A-Za-z0-9_$]+', jni)}
        if b'Lai/onnxruntime/TensorInfo;' not in required:
            raise ValueError('Cannot identify the ONNX Runtime JNI class ABI')
        defined = set()
        for name in names:
            if re.fullmatch(r'classes(?:[0-9]+)?\.dex', name):
                defined.update(dex_classes(package.read(name)))
        missing = required - defined
        if missing:
            readable = ', '.join(name.decode('ascii') for name in sorted(missing))
            raise ValueError(f'ONNX Runtime JNI classes removed or renamed: {readable}')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--ndk', type=Path)
    parser.add_argument('--abi', action='append', choices=TARGETS)
    parser.add_argument('--ort-source', type=Path)
    parser.add_argument('--ort-archive', type=Path)
    args = parser.parse_args()
    if args.ndk is None:
        sdk = os.environ.get('ANDROID_HOME') or os.environ.get('ANDROID_SDK_ROOT')
        if not sdk:
            parser.error('Pass --ndk or set ANDROID_HOME to the Android SDK')
        args.ndk = Path(sdk) / 'ndk' / NDK_VERSION

    BUILD.mkdir(parents=True, exist_ok=True)
    ort = source_checkout(BUILD, 'onnxruntime', ORT_SOURCE, ORT_COMMIT, ORT_PATHS, args.ort_source)
    archive = verified_file(args.ort_archive or BUILD / 'onnxruntime-android.zip', ORT_ARCHIVE)
    build_jni(BUILD, args.ndk, archive, ort, args.abi or list(TARGETS))


if __name__ == '__main__':
    main()
