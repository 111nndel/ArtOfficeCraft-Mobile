import 'dart:io';
import 'dart:typed_data';

import 'package:artofficecraft_mobile/dictation/dictation_spool.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('slow recognition keeps every queued window in order', () async {
    final directory = await Directory.systemTemp.createTemp('dictation-test-');
    final spool = DictationSpool(directory);
    addTearDown(() async {
      if (await directory.exists()) await spool.close();
    });
    final windows = List.generate(
      12,
      (i) => Uint8List.fromList(List.filled(800000, i)),
    );
    final reads = windows.map(spool.stage).toList();
    for (var i = 0; i < reads.length; i++) {
      expect(await reads[i](), windows[i]);
    }
    expect(await directory.list().toList(), isEmpty);
    // Cancel with a pending write: close still waits and removes it.
    spool.stage(windows.first);
    await spool.close();
    expect(await directory.exists(), isFalse);
  });
}
