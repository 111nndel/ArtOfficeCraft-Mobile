import 'dart:io';

bool get isDesktopBundle => Platform.isWindows || Platform.isLinux;

/// Only the application's own executable determines its bundle locations.
Uri get desktopBundleRoot => File(Platform.resolvedExecutable).uri.resolve('.');

Uri get desktopAssets => desktopBundleRoot.resolve('data/flutter_assets/');

String get desktopOnnxRuntime => desktopBundleRoot
    .resolve(Platform.isWindows ? 'onnxruntime.dll' : 'lib/libonnxruntime.so')
    .toFilePath();
