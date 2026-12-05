import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../native/document_backend.dart' show NativeDocumentKind;
import '../platform/application_storage.dart';
import '../platform/bundled_pdf_image_ocr.dart';
import '../platform/document_files.dart';
import '../ui/plain_text_actions.dart';
import '../workspace/editor_kind.dart';
import 'capture_data.dart';
import 'capture_platform.dart';
import 'passport_mrz.dart';
import 'russian_docs_client.dart';

class CaptureScreen extends StatefulWidget {
  const CaptureScreen({
    super.key,
    required this.source,
    required this.storage,
    required this.openFile,
    this.recoveredPhoto,
    this.saveData = MobileDocumentFiles.saveData,
  });

  final CaptureSource source;
  final ApplicationStorage storage;
  final Future<void> Function(EditorKind kind, Uint8List bytes, String name)
  openFile;
  final Uint8List? recoveredPhoto;
  final SaveDocumentData saveData;

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen> {
  final _text = TextEditingController();
  List<CaptureField> _fields = [];
  Uint8List? _photo;
  String? _status, _error;
  String? _server;
  String? _apiKey;
  String? _automaticText;
  bool _passportMode = false;
  bool get _busy => _status != null;
  bool get _hasResult => _fields.isNotEmpty || _text.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.recoveredPhoto case final Uint8List photo) {
        _run('Распознаём фото…', () => _recognizePhoto(photo));
      } else {
        _pick(widget.source);
      }
    });
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _run(String status, Future<void> Function() task) async {
    if (_busy) return;
    setState(() {
      _status = status;
      _error = null;
    });
    try {
      await task();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = switch (error) {
            FormatException(:final message) => message,
            _ => 'Не удалось выполнить действие. Проверьте фото, сервис или разрешения.',
          },
        );
      }
    } finally {
      if (mounted) {
        setState(() => _status = null);
      }
    }
  }

  Future<void> _pick(CaptureSource source) async {
    if (_busy) return;
    if (_hasResult) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const UiText('Заменить текущий результат новым фото?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const UiText('Отмена'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const UiText('Продолжить'),
            ),
          ],
        ),
      );
      if (!mounted || replace != true) return;
    }
    await _run('Распознаём фото…', () async {
      final photo = await pickCapturePhoto(source);
      if (mounted && photo != null) await _recognizePhoto(photo);
    });
  }

  Future<void> _recognizePhoto(Uint8List photo) async {
    setState(() {
      _photo = photo;
      _fields = [];
      _automaticText = null;
      _passportMode = false;
      _text.clear();
    });
    final result = await bundledPdfImageOcr(widget.storage).recognize(photo);
    if (!mounted) return;
    _automaticText = result.text.trim();
    if (looksLikeRussianPassport(_automaticText!)) {
      await _recognizePassport(photo);
      return;
    }
    _text.text = _automaticText!;
    if (_text.text.isEmpty) {
      throw const FormatException(
        'Текст не распознан. Попробуйте фото с лучшим освещением.',
      );
    }
  }

  Future<void> _recognizePassport(Uint8List photo) async {
    _passportMode = true;
    final ocr = bundledPdfImageOcr(widget.storage);
    final fields = await recognizeRussianPassportPhoto(photo, ocr.recognizeMrz);
    if (!mounted) return;
    if (fields.isEmpty) {
      if (_text.text == _automaticText) _text.clear();
      throw const FormatException(
        'Машиночитаемая строка паспорта не прошла проверку. Снимите нижние две строки прямо, без бликов.',
      );
    }
    setState(() {
      _fields = fields;
      _text.clear();
    });
  }

  Future<void> _structured() async {
    final photo = _photo;
    if (_busy || photo == null) return;
    var server = _server ?? '';
    var key = _apiKey ?? '';
    final allowed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const UiText('Поля документов РФ'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const UiText(
                'Фото будет отправлено на указанный вами сервер RussianDocsOCR. Требуется HTTPS и режим обработки в памяти.',
              ),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: server,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: tr(context, 'HTTPS-адрес сервера'),
                ),
                onChanged: (value) => server = value,
              ),
              TextFormField(
                initialValue: key,
                obscureText: true,
                enableSuggestions: false,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: tr(context, 'Ключ доступа'),
                ),
                onChanged: (value) => key = value,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const UiText('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const UiText('Отправить и распознать'),
          ),
        ],
      ),
    );
    if (!mounted || allowed != true || !identical(photo, _photo)) return;
    await _run('Распознаём поля…', () async {
      final uri = russianDocsServer(server);
      final fields = await recognizeRussianDocument(uri, key.trim(), photo);
      if (!mounted) return;
      setState(() {
        _server = uri.toString();
        _apiKey = key.trim();
        _fields = fields;
        if (_text.text == _automaticText) _text.clear();
        _automaticText = null;
      });
    });
  }

  CaptureData get _data => CaptureData(
    text: _text.text,
    fields: [
      for (final field in _fields)
        CaptureField(tr(context, field.label), field.value),
    ],
  );

  Future<void> _openOffice(EditorKind kind) {
    final name = '${tr(context, 'Результат распознавания')}.${kind.extension}';
    final field = tr(context, 'Поле');
    final value = tr(context, 'Значение');
    return _run('Создаём файл…', () async {
      final bytes = await _data.createOfficeFile(
        kind == EditorKind.word
            ? NativeDocumentKind.word
            : NativeDocumentKind.grid,
        fieldColumn: field,
        valueColumn: value,
      );
      if (mounted) await widget.openFile(kind, bytes, name);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const UiText('Сканирование')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_photo case final Uint8List photo)
            Image.memory(
              photo,
              height: 180,
              fit: BoxFit.contain,
              cacheHeight: 480,
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _pick(CaptureSource.camera),
                icon: const Icon(Icons.photo_camera_outlined),
                label: const UiText('Снять документ'),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _pick(CaptureSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: const UiText('Выбрать фото'),
              ),
              if (_photo case final Uint8List photo) ...[
                FilledButton.tonalIcon(
                  onPressed: _busy
                      ? null
                      : () => _run(
                          'Распознаём поля…',
                          () => _recognizePassport(photo),
                        ),
                  icon: const Icon(Icons.badge_outlined),
                  label: const UiText('Паспорт РФ'),
                ),
                OutlinedButton(
                  onPressed: _busy ? null : _structured,
                  child: const UiText('Поля через RussianDocsOCR'),
                ),
              ],
            ],
          ),
          if (_status case final String status) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
            UiText(status),
          ],
          if (_error case final String error)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: UiText(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (_passportMode &&
              _fields.isEmpty &&
              _automaticText?.isNotEmpty == true &&
              !_hasResult)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _error = null;
                        _passportMode = false;
                        _text.text = _automaticText!;
                      }),
                child: const UiText('Показать обычный текст'),
              ),
            ),
          const SizedBox(height: 16),
          for (final (index, field) in _fields.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextFormField(
                key: ValueKey((index, field.label, _fields)),
                initialValue: field.value,
                readOnly: _busy,
                maxLength: 4096,
                decoration: InputDecoration(
                  labelText: tr(context, field.label),
                  helperText:
                      field.needsReview ||
                          (field.confidence != null && field.confidence! < .8)
                      ? tr(context, 'Проверьте распознанное поле')
                      : null,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (text) => _fields[index] = CaptureField(
                  field.label,
                  text,
                  confidence: field.confidence,
                  needsReview: field.needsReview,
                ),
              ),
            ),
          if ((!_passportMode && _fields.isEmpty) || _text.text.isNotEmpty)
            TextField(
              key: const Key('capture-reviewed-text'),
              controller: _text,
              readOnly: _busy,
              minLines: 4,
              maxLines: 12,
              maxLength: 32000,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: tr(context, 'Распознанный текст'),
                border: const OutlineInputBorder(),
              ),
            ),
          const SizedBox(height: 16),
          if (_hasResult) ...[
            PlainTextActions(
              text: () => _data.documentText,
              name: "${tr(context, 'Результат распознавания')}.txt",
              saveData: widget.saveData,
              enabled: !_busy,
            ),
            const SizedBox(height: 12),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _busy || !_hasResult
                    ? null
                    : () => _openOffice(EditorKind.excel),
                icon: const Icon(Icons.table_chart_outlined),
                label: const UiText('В Excel'),
              ),
              OutlinedButton(
                onPressed: _busy || !_hasResult
                    ? null
                    : () => _openOffice(EditorKind.word),
                child: const UiText('В Word'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
