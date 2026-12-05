import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

Future<ui.Image> drawScanFixture() async {
  const width = 1000, height = 440;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..drawColor(Colors.white, BlendMode.src);
  final painter = TextPainter(
    text: const TextSpan(
      text: 'ПРОВЕРКА ТЕКСТА\nOFFLINE TEST',
      style: TextStyle(fontFamily: 'Roboto', fontSize: 64, color: Colors.black),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  painter.paint(canvas, const Offset(60, 100));
  painter.dispose();
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  picture.dispose();
  return image;
}


void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Export synthetic Android raster fixture', (tester) async {
    final image = await drawScanFixture();
    try {
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      binding.reportData = {
        'fixture': base64Encode(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        ),
      };
    } finally {
      image.dispose();
    }
  });
}
