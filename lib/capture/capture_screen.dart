import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../native/document_backend.dart' show NativeDocumentKind;
import '../platform/application_storage.dart';
import '../platform/bundled_pdf_image_ocr.dart';
import '../platform/document_files.dart';
import '../workspace/editor_kind.dart';
import 'capture_data.dart';
import 'capture_platform.dart';
import 'russian_docs_client.dart';

class CaptureScreen extends StatefulWidget {
  const CaptureScreen({
    super.key,
    required this.source,
    required this.storage,
    required this.openFile,
    this.recoveredPhoto,
  });

  final CaptureSource source;
  final ApplicationStorage storage;
  final Future<void> Function(EditorKind kind, Uint8List bytes, String name)
  openFile;
  final Uint8List? recoveredPhoto;

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen>
    with WidgetsBindingObserver {
  final _text = TextEditingController();
  List<CaptureField> _fields = [];
  Uint8List? _photo;
  String? _status, _error;
  String _language = 'ru-RU';
  String? _server;
  String? _apiKey;
  String? _automaticText;
  bool _listening = false;
  bool get _speech => widget.source == CaptureSource.speech;
  bool get _busy => _status != null;
  bool get _hasResult => _fields.isNotEmpty || _text.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _speech) return;
      if (widget.recoveredPhoto case final Uint8List photo) {
        _run('Распознаём фото…', () => _recognizePhoto(photo));
      } else {
        _pick(widget.source);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _listening) {
      unawaited(_cancelSpeech());
    }
  }

  Future<void> _cancelSpeech() async {
    try {
      await captureChannel.invokeMethod<void>('cancel');
    } on PlatformException {
      // The session can already be closed by Android.
    } on MissingPluginException {
      // Dictation is available through the Android platform channel only.
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_listening) unawaited(_cancelSpeech());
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
            PlatformException(code: 'PERMISSION') =>
              'Разрешите доступ к микрофону в Android.',
            PlatformException(code: 'LANGUAGE') =>
              'Установите офлайн-язык распознавания в Android.',
            PlatformException(code: 'NO_SPEECH' || 'TIMEOUT') =>
              'Речь не распознана. Попробуйте ещё раз.',
            PlatformException(code: 'UNAVAILABLE') ||
            MissingPluginException() =>
              'Офлайн-диктовка недоступна на этом устройстве.',
            FormatException(:final message) => message,
            _ => 'Не удалось выполнить действие. Проверьте фото, сервис или разрешения.',
          },
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _status = null;
          _listening = false;
        });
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
      _text.clear();
    });
    final result = await bundledPdfImageOcr(widget.storage).recognize(photo);
    if (!mounted) return;
    _text.text = result.text.trim();
    _automaticText = _text.text;
    if (_text.text.isEmpty) {
      throw const FormatException(
        'Текст не распознан. Попробуйте фото с лучшим освещением.',
      );
    }
  }

  Future<void> _listen() => _run('Слушаю…', () async {
    setState(() => _listening = true);
    final result = await captureChannel.invokeMethod<String>('listen', {
      'language': _language,
    });
    if (mounted && result != null && result.trim().isNotEmpty) {
      _text.text = [
        if (_text.text.isNotEmpty) _text.text,
        result.trim(),
      ].join('\n');
    }
  });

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

  CaptureData get _data =>
      CaptureData(text: _text.text, fields: List.of(_fields));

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

  Future<void> _saveHtml() {
    final language = Localizations.localeOf(context).languageCode;
    final title = tr(context, 'Результат распознавания');
    return _run('Создаём файл…', () async {
      final template = await rootBundle.loadString(
        'assets/capture/record.html',
      );
      final html = _data.html(template, title: title, language: language);
      if (!mounted) return;
      await MobileDocumentFiles.saveData(
        bytes: Uint8List.fromList(utf8.encode(html)),
        name: '$title.html',
        mimeType: 'text/html',
      );
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: UiText(_speech ? 'Диктовка' : 'Сканирование')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_speech)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (locale, label) in [
                  ('ru-RU', 'Русский'),
                  ('en-US', 'English'),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: _language == locale,
                    onSelected: _busy
                        ? null
                        : (_) => setState(() => _language = locale),
                  ),
                FilledButton.icon(
                  onPressed: _listening
                      ? () async {
                          try {
                            await captureChannel.invokeMethod<void>('stop');
                          } on PlatformException {
                            await _cancelSpeech();
                          }
                        }
                      : _busy
                      ? null
                      : _listen,
                  icon: Icon(_listening ? Icons.stop : Icons.mic_none),
                  label: UiText(
                    _listening ? 'Завершить диктовку' : 'Начать диктовку',
                  ),
                ),
              ],
            )
          else ...[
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
                if (_photo != null)
                  FilledButton.tonalIcon(
                    onPressed: _busy ? null : _structured,
                    icon: const Icon(Icons.badge_outlined),
                    label: const UiText('Поля документов РФ'),
                  ),
              ],
            ),
          ],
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
                  labelText: field.label,
                  helperText: field.confidence != null && field.confidence! < .8
                      ? tr(context, 'Проверьте распознанное поле')
                      : null,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (text) => _fields[index] = CaptureField(
                  field.label,
                  text,
                  confidence: field.confidence,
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
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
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
              OutlinedButton(
                onPressed: _busy || !_hasResult ? null : _saveHtml,
                child: const UiText('Сохранить HTML'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
