import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'capture_data.dart';

final _heading = RegExp(r'[PР][NHН][RК][UVУ][S5](?=[A-ZА-ЯЁ0-9<])');
final _numberLine = RegExp(
  r'^(\d{10}RUS\d{7}[MF])<{2,10}(\d{13})<{0,2}(\d{2})$',
);
final _letters = RegExp(r'^[' + _cler + r'<]+$');
final _separator = RegExp(r'<+');
const _cler = 'ABVGDE2JZIQKLMNOPRSTUFHC34WXY9678';
const _cyrillic = 'АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ';

bool looksLikeRussianPassport(String text) {
  final compact = text.toUpperCase().replaceAll(RegExp(r'\s+'), '');
  if (!compact.contains('<<')) return false;
  return _heading.hasMatch(compact) ||
      (RegExp(r'<{4,}').hasMatch(compact) &&
          RegExp(r'\d{8,}').hasMatch(compact));
}

/// The lower line of the domestic passport is accepted only when all of
/// its printed control digits agree, including the composite digit.
List<CaptureField> parseRussianPassportMrz(String text) {
  final lines = [
    for (final line in text.toUpperCase().split('\n'))
      line.replaceAll(RegExp(r'\s+'), ''),
  ];
  // The format fixes where the filler characters go. OCR often merges
  // adjacent fillers, but named fields and all check digits must be present.
  final candidates = lines
      .map(_numberLine.firstMatch)
      .nonNulls
      .map((match) => '${match[1]}<<<<<<<${match[2]}<${match[3]}')
      .where((line) {
        return _check(line.substring(0, 9), line[9]) &&
            _check(line.substring(13, 19), line[19]) &&
            _check(line.substring(28, 42), line[42]) &&
            _check(
              line.substring(0, 10) +
                  line.substring(13, 20) +
                  line.substring(21, 43),
              line[43],
            );
      })
      .toSet();
  if (candidates.length != 1) return const [];

  final line = candidates.single;
  final birth = _date(line.substring(13, 19));
  final issue = _date(line.substring(29, 35));
  if (birth == null || issue == null) return const [];
  final subdivision = line.substring(35, 41);
  // The name line has no checksum. Explicitly show it as a field to verify.
  final names = lines
      .where((part) => part.startsWith('PNRUS') && part.length <= 44)
      .map((part) => _name(part.substring(5).split(RegExp(r'<{3,}')).first))
      .nonNulls
      .toSet();
  return [
    CaptureField(
      'ФИО',
      names.length == 1 ? names.single : '',
      needsReview: true,
    ),
    CaptureField('Серия', line.substring(0, 3) + line[28]),
    CaptureField('Номер', line.substring(3, 9)),
    CaptureField('Дата рождения', birth),
    CaptureField('Дата выдачи', issue),
    CaptureField(
      'Код подразделения',
      '${subdivision.substring(0, 3)}-${subdivision.substring(3)}',
    ),
  ];
}

bool _check(String data, String digit) {
  const weights = [7, 3, 1];
  var sum = 0;
  for (final (index, value) in data.codeUnits.indexed) {
    sum += (value == 60 ? 0 : value - 48) * weights[index % 3];
  }
  return sum % 10 == int.parse(digit);
}

String? _date(String yymmdd) {
  final yy = yymmdd.substring(0, 2);
  final mm = yymmdd.substring(2, 4);
  final dd = yymmdd.substring(4);
  final month = int.parse(mm);
  final day = int.parse(dd);
  final calendar = DateTime.utc(2000 + int.parse(yy), month, day);
  if (calendar.month != month || calendar.day != day) return null;
  // MRZ stores two year digits and has no unambiguous century marker.
  return '$dd.$mm.$yy';
}

String? _name(String data) {
  data = data.replaceAll('0', 'O').replaceAll('1', 'I').replaceAll('5', 'S');
  if (!_letters.hasMatch(data) || !data.contains('<<')) return null;
  final parts = data
      .split(_separator)
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.length < 2) return null;
  return parts
      .map(
        (part) => part.split('').map((c) => _cyrillic[_cler.indexOf(c)]).join(),
      )
      .join(' ');
}

/// Try the lower strip of a portrait photo from a full spread or a close-up.
/// The app's OCR adapter owns the models and never sends this crop to a server.
Future<List<CaptureField>> recognizeRussianPassportPhoto(
  Uint8List png,
  Future<String> Function(Uint8List) recognize,
) async {
  final codec = await ui.instantiateImageCodec(png);
  try {
    final frame = await codec.getNextFrame();
    try {
      final source = frame.image;
      final results = <List<CaptureField>>[];
      for (final (top, scale) in [(.81, 2), (.85, 3), (.70, 2)]) {
        final crop = ui.Rect.fromLTRB(
          (.015 * source.width).roundToDouble(),
          (top * source.height).roundToDouble(),
          (.985 * source.width).roundToDouble(),
          (.966 * source.height).roundToDouble(),
        );
        if (crop.width < 1 || crop.height < 1) continue;
        final width = math.min(2600, (crop.width * scale).round());
        final height = math.max(1, (crop.height * width / crop.width).round());
        if (height > 1500 || width * height > 4200000) continue;
        final recorder = ui.PictureRecorder();
        ui.Canvas(recorder).drawImageRect(
          source,
          crop,
          ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
          ui.Paint()..filterQuality = ui.FilterQuality.high,
        );
        final picture = recorder.endRecording();
        try {
          final strip = await picture.toImage(width, height);
          try {
            final bytes = await strip.toByteData(
              format: ui.ImageByteFormat.png,
            );
            if (bytes == null) continue;
            final result = parseRussianPassportMrz(
              await recognize(
                bytes.buffer.asUint8List(
                  bytes.offsetInBytes,
                  bytes.lengthInBytes,
                ),
              ),
            );
            if (result.isNotEmpty) {
              results.add(result);
              if (result.any(
                (field) => field.label == 'ФИО' && field.value.isNotEmpty,
              )) {
                break;
              }
            }
          } finally {
            strip.dispose();
          }
        } finally {
          picture.dispose();
        }
      }
      if (results.isEmpty) return const [];
      final numeric = results.first
          .where((field) => field.label != 'ФИО')
          .map((field) => field.value)
          .join('|');
      for (final result in results.skip(1)) {
        if (result
                .where((field) => field.label != 'ФИО')
                .map((field) => field.value)
                .join('|') !=
            numeric) {
          return const [];
        }
      }
      return results.last;
    } finally {
      frame.image.dispose();
    }
  } finally {
    codec.dispose();
  }
}
