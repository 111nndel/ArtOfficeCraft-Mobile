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
import 'structured_ocr.dart';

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
    closeStructuredOcr().ignore();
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
            _ =>
              'Не удалось выполнить действие. Проверьте фото или разрешения.',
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
      _text.clear();
    });
    final result = await bundledPdfImageOcr(widget.storage).recognize(photo);
    if (!mounted) return;
    final text = result.text.trim();
    _text.text = text;
    if (looksLikePassport(text)) {
      await _recognizePassport(photo);
      return;
    }
    if (_text.text.isEmpty) {
      throw const FormatException(
        'Текст не распознан. Попробуйте фото с лучшим освещением.',
      );
    }
  }

  Future<void> _recognizeDocumentFields(Uint8List photo) async {
    final structured = await readStructuredDocument(photo);
    if (!mounted) return;
    if (structured == null) {
      await _recognizePassport(photo, fromDocumentFields: true);
      return;
    }
    setState(() {
      _fields = structured.fields;
      _text.clear();
    });
  }

  Future<void> _recognizePassport(
    Uint8List photo, {
    bool fromDocumentFields = false,
  }) async {
    final ocr = bundledPdfImageOcr(widget.storage);
    final fields = await recognizePassportPhoto(photo, ocr.recognizeMrz);
    if (!mounted) return;
    if (fields.isEmpty) {
      if (fromDocumentFields && !looksLikePassport(_text.text)) {
        throw const FormatException(
          'Поля документа не распознаны. Попробуйте снять документ целиком, без бликов.',
        );
      }
      throw const FormatException(
        'Машиночитаемая строка паспорта не прошла проверку. Снимите нижние две строки прямо, без бликов.',
      );
    }
    setState(() {
      _fields = fields;
      _text.clear();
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
                          () => _recognizeDocumentFields(photo),
                        ),
                  icon: const Icon(Icons.badge_outlined),
                  label: const UiText('Поля документа'),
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
                  helperText: field.needsReview
                      ? tr(context, 'Проверьте распознанное поле')
                      : null,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (text) => _fields[index] = CaptureField(
                  field.label,
                  text,
                  needsReview: field.needsReview,
                ),
              ),
            ),
          if (_fields.isEmpty || _text.text.isNotEmpty)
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
