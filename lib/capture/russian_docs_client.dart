import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'capture_data.dart';

Uri russianDocsServer(String input) {
  final uri = Uri.tryParse(input.trim());
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment ||
      (uri.path.isNotEmpty && uri.path != '/')) {
    throw const FormatException('Введите HTTPS-адрес сервера без пути.');
  }
  return uri;
}

List<CaptureField> parseRussianDocsResponse(Object? response) {
  if (response case {'stored': false, 'fields': final List fields}) {
    if (fields.length > 128) {
      throw const FormatException('Слишком много полей.');
    }
    final result = <CaptureField>[];
    for (final item in fields) {
      if (item case {
        'name': String name,
        'display': String display,
        'value': String value,
      }) {
        if (value.trim().isEmpty ||
            value.length > 4096 ||
            value.contains('\u0000')) {
          continue;
        }
        final normalized = item['normalized'];
        final confidence = item['conf'];
        final label = _fieldNames[name] ?? display;
        if (label.trim().isEmpty || label.length > 128) continue;
        result.add(
          CaptureField(
            label,
            name.toLowerCase().endsWith('date') &&
                    normalized is String &&
                    normalized.isNotEmpty &&
                    normalized.length <= 4096 &&
                    !normalized.contains('\u0000')
                ? normalized
                : value,
            confidence: confidence is num && confidence >= 0 && confidence <= 1
                ? confidence.toDouble()
                : null,
          ),
        );
      }
    }
    if (result.isNotEmpty) return result;
    throw const FormatException('Сервис не распознал поля документа.');
  }
  throw const FormatException('Сервис вернул неподдерживаемый ответ.');
}

const _fieldNames = {
  'Last_name_ru': 'Фамилия',
  'First_name_ru': 'Имя',
  'Middle_name_ru': 'Отчество',
  'Birth_date': 'Дата рождения',
  'Birth_place_ru': 'Место рождения',
  'Issue_date': 'Дата выдачи',
  'Expiry_date': 'Срок действия',
  'Licence_number': 'Номер документа',
  'Department_code': 'Код подразделения',
};

Future<List<CaptureField>> recognizeRussianDocument(
  Uri server,
  String key,
  Uint8List image,
) async {
  final uri = russianDocsServer(server.toString());
  if (key.isEmpty ||
      key.length > 4096 ||
      key.codeUnits.any((c) => c < 33 || c > 126)) {
    throw const FormatException('Введите ключ доступа RussianDocsOCR.');
  }
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    Future<Object?> request(String path, {Uint8List? png}) async {
      final request = await client.openUrl(
        png == null ? 'GET' : 'POST',
        uri.resolve(path),
      );
      request.followRedirects = false;
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (png != null) {
        request.headers.set('X-API-Key', key);
        request.headers.contentType = ContentType('image', 'png');
        request.contentLength = png.length;
        request.add(png);
      }
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw FormatException(switch (response.statusCode) {
          401 || 403 => 'Сервис отклонил ключ доступа.',
          503 => 'Движок ещё загружается или занят.',
          _ => 'Сервис не смог обработать запрос.',
        });
      }
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response) {
        if (bytes.length + chunk.length > 1024 * 1024) {
          throw const FormatException('Ответ сервиса слишком большой.');
        }
        bytes.add(chunk);
      }
      return jsonDecode(utf8.decode(bytes.takeBytes()));
    }

    final config = await request('/api/v1/auth/config')
        .timeout(const Duration(seconds: 15));
    if (config case {'processing_mode': 'memory'}) {
      final result = await request(
        '/api/v1/recognize',
        png: image,
      ).timeout(const Duration(seconds: 90));
      return parseRussianDocsResponse(result);
    }
    throw const FormatException('Включите на сервере PROCESSING_MODE=memory.');
  } finally {
    client.close(force: true);
  }
}
