import 'dart:math' as math;
import 'dart:typed_data' show Float64List;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:llamadart/llamadart.dart';

import '../native/pdf_page_renderer.dart';
import '../platform/application_storage.dart';
import '../platform/offline_models.dart';
import 'capture_data.dart';
import 'passport_mrz.dart';

const scanModelId = 'scan';
const scanModelFormat = 'paddle-vl18-layout-gguf';
const _capture = MethodChannel('omni/capture');

/// Report the failed OCR stage without printing document text or file paths.
Future<T> _scanStage<T>(String message, Future<T> Function() task) async {
  try {
    return await task();
  } catch (error) {
    final code =
        error is PlatformException &&
            RegExp(r'^DOCUMENT_LAYOUT(?:_[A-Z]+)?$').hasMatch(error.code)
        ? error.code
        : error.runtimeType.toString();
    throw FormatException('$message ($code).');
  }
}

class DocumentScanner {
  const DocumentScanner(this.storage);

  final ApplicationStorage storage;
  static Future<void> _pending = Future.value();

  Future<CaptureData> recognize(Uint8List png) async {
    final blocks = await _scan(png);
    final text = blocks.map((block) => block.text).join('\n\n');
    return CaptureData(
      text: text,
      fields: documentFields(text),
      sheetRows: [
        for (final block in blocks)
          if (block.rows.isNotEmpty)
            ...block.rows
          else
            for (final line in block.text.split('\n'))
              if (line.trim().isNotEmpty) [line],
      ],
    );
  }

  Future<PdfOcrResult> recognizePdf(Uint8List png) async {
    final blocks = await _scan(png);
    return (
      text: blocks.map((block) => block.text).join('\n\n'),
      words: blocks.expand(_pdfLines).toList(),
    );
  }

  Future<List<_Block>> _scan(Uint8List png) async {
    final previous = _pending;
    final request = previous.then((_) => _scanPage(png));
    _pending = request.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return request;
  }

  Future<List<_Block>> _scanPage(Uint8List png) async {
    final models = await loadOfflineModels();
    final pack = models.requirePack(scanModelId, scanModelFormat);
    final model = await installedOfflineModel(
      await storage.workspaceDirectory(),
      scanModelId,
      pack,
    );
    if (model == null) {
      throw const FormatException(
        'Установите PaddleOCR-VL-1.8 в настройках «Офлайн-модели».',
      );
    }
    final detections = await _scanStage(
      'Не удалось определить структуру документа',
      () => _capture.invokeListMethod<Map<Object?, Object?>>('documentLayout', {
        'photo': png,
        'revision': model.directory.path.split('/').last,
      }),
    );
    final regions = [
      for (final record in detections ?? const <Map<Object?, Object?>>[])
        if (record case {'label': final String label, 'quad': final List quad}
            when quad.length == 8)
          _Region(label, [
            for (var index = 0; index < 8; index += 2)
              ui.Offset(
                (quad[index] as num).toDouble(),
                (quad[index + 1] as num).toDouble(),
              ),
          ]),
    ];
    final codec = await ui.instantiateImageCodec(png);
    try {
      final frame = await codec.getNextFrame();
      try {
        return await _readRegions(frame.image, regions, model.files.path);
      } finally {
        frame.image.dispose();
      }
    } finally {
      codec.dispose();
    }
  }

  Future<List<_Block>> _readRegions(
    ui.Image page,
    List<_Region> regions,
    String directory,
  ) async {
    final engine = await _scanStage(
      'Не удалось загрузить модель распознавания',
      () => LlamaEngine.load(
        LlamaModel(
          ModelSource.path('$directory/recognizer.gguf'),
          projector: ModelSource.path('$directory/projector.gguf'),
        ),
        params: const ModelParams(device: ComputeDevice.cpu, contextSize: 8192),
      ),
    );
    try {
      final blocks = <_Block>[];
      var characters = 0;
      for (final region in [...regions, _Region.page]) {
        if (region == _Region.page && blocks.isNotEmpty) break;
        final table = region.label == 'table';
        final prompt = switch (region.label) {
          'table' => 'Table Recognition:',
          'display_formula' => 'Formula Recognition:',
          'seal' => 'Seal Recognition:',
          _ => 'OCR:',
        };
        final png = await region.render(page);
        if (png == null) continue;
        final result = await _scanStage(
          'Не удалось распознать текст документа',
          () => ChatSession(engine)
              .create(
                [LlamaImageContent(bytes: png), LlamaTextContent(prompt)],
                enableThinking: false,
                params: const GenerationParams(temp: 0, maxTokens: 2048),
              )
              .collect(),
        );
        if (result.finishReason == LlamaFinishReason.length) {
          throw const FormatException(
            'Распознано слишком много текста. Снимите документ по частям.',
          );
        }
        final output = result.text.trim();
        if (output.isEmpty) continue;
        final rows = table ? parsePaddleTable(output) : const <List<String>>[];
        final text = rows.isEmpty
            ? output
            : rows.map((row) => row.join('\t')).join('\n');
        characters += text.length + 2;
        if (characters > 32000) {
          throw const FormatException(
            'Распознано слишком много текста. Снимите документ по частям.',
          );
        }
        blocks.add((text: text, rect: region.bounds, rows: rows));
      }
      return blocks;
    } finally {
      await engine.dispose();
    }
  }
}

typedef _Block = ({String text, ui.Rect rect, List<List<String>> rows});

Iterable<PdfOcrWord> _pdfLines(_Block block) sync* {
  if (block.rect.isEmpty) return;
  final lines = [
    for (final line in block.text.split('\n'))
      if (line.trim().isNotEmpty) line.trim().replaceAll(RegExp(r'\s+'), ' '),
  ];
  if (lines.isEmpty) return;
  final bounds = block.rect;
  final lineHeight = bounds.height / lines.length;
  for (final (index, line) in lines.indexed) {
    // Approximate line bounds inside the detected block. Split long lines to
    // satisfy the PDF text-layer input limit of 1 KiB per positioned string.
    final points = line.runes.toList();
    for (var start = 0; start < points.length; start += 240) {
      final end = math.min(start + 240, points.length);
      final text = String.fromCharCodes(points, start, end);
      if (text.trim().isEmpty) continue;
      yield (
        text: text,
        rect: [
          bounds.left + bounds.width * start / points.length,
          bounds.top + lineHeight * index,
          bounds.left + bounds.width * end / points.length,
          index == lines.length - 1
              ? bounds.bottom
              : bounds.top + lineHeight * (index + 1),
        ],
      );
    }
  }
}

class _Region {
  const _Region(this.label, this.quad);

  static const page = _Region('text', [
    ui.Offset.zero,
    ui.Offset(1, 0),
    ui.Offset(1, 1),
    ui.Offset(0, 1),
  ]);

  final String label;
  final List<ui.Offset> quad;

  ui.Rect get bounds => ui.Rect.fromLTRB(
    quad.map((point) => point.dx).reduce(math.min),
    quad.map((point) => point.dy).reduce(math.min),
    quad.map((point) => point.dx).reduce(math.max),
    quad.map((point) => point.dy).reduce(math.max),
  );

  Future<Uint8List?> render(ui.Image page) async {
    // Arrange the perimeter clockwise, starting at the top-left corner.
    final center = quad.reduce((a, b) => a + b) / 4;
    final points = [
      ...quad,
    ]..sort((a, b) => (a - center).direction.compareTo((b - center).direction));
    final topLeft = points.reduce((a, b) => a.dx + a.dy < b.dx + b.dy ? a : b);
    final start = points.indexOf(topLeft);
    final [a, b, c, d] = [
      for (var i = 0; i < 4; i++)
        ui.Offset(
          points[(start + i) % 4].dx * page.width,
          points[(start + i) % 4].dy * page.height,
        ),
    ];
    final width = math.max((a - b).distance, (c - d).distance);
    final height = math.max((a - d).distance, (b - c).distance);
    if (width < 3 || height < 3) return null;
    final scale = math.min(1.0, 1440 / math.max(width, height));
    final w = math.max(1, (width * scale).round());
    final h = math.max(1, (height * scale).round());
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final target = ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());
    final paint = ui.Paint()..filterQuality = ui.FilterQuality.medium;
    canvas.clipRect(target);
    canvas.drawColor(const ui.Color(0xFFFFFFFF), ui.BlendMode.src);
    final projection = _rectify(a, b, c, d, w, h);
    if (projection == null) {
      canvas.drawImageRect(
        page,
        ui.Rect.fromLTRB(
          bounds.left * page.width,
          bounds.top * page.height,
          bounds.right * page.width,
          bounds.bottom * page.height,
        ),
        target,
        paint,
      );
    } else {
      canvas.transform(projection);
      canvas.drawImage(page, ui.Offset.zero, paint);
    }
    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(w, h);
      try {
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        return png?.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes);
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }
}

// Invert the unit-square-to-quad homography and scale its rows to output pixels.
Float64List? _rectify(
  ui.Offset a,
  ui.Offset b,
  ui.Offset c,
  ui.Offset d,
  int width,
  int height,
) {
  final right = b - c;
  final bottom = d - c;
  final delta = a - b + c - d;
  final cross = right.dx * bottom.dy - right.dy * bottom.dx;
  if (cross.abs() < 0.001) return null;
  final g = (delta.dx * bottom.dy - delta.dy * bottom.dx) / cross;
  final h = (right.dx * delta.dy - right.dy * delta.dx) / cross;
  final u = b * (1 + g) - a;
  final v = d * (1 + h) - a;
  final translation = a;
  final i = v.dy - translation.dy * h;
  final j = translation.dx * h - v.dx;
  final k = v.dx * translation.dy - translation.dx * v.dy;
  final l = translation.dy * g - u.dy;
  final m = u.dx - translation.dx * g;
  final n = translation.dx * u.dy - u.dx * translation.dy;
  final p = u.dy * h - v.dy * g;
  final q = v.dx * g - u.dx * h;
  final r = u.dx * v.dy - v.dx * u.dy;
  final determinant = i * u.dx + j * u.dy + k * g;
  if (determinant.abs() < 0.001) return null;
  return Float64List.fromList([
    i * width / determinant,
    l * height / determinant,
    0,
    p / determinant,
    j * width / determinant,
    m * height / determinant,
    0,
    q / determinant,
    0,
    0,
    1,
    0,
    k * width / determinant,
    n * height / determinant,
    0,
    r / determinant,
  ]);
}
