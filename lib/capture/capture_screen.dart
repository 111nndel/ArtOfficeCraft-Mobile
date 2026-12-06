import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../native/document_backend.dart' show NativeDocumentKind;
import '../platform/application_storage.dart';
import '../platform/document_files.dart';
import '../ui/plain_text_actions.dart';
import '../workspace/editor_kind.dart';
import 'capture_data.dart';
import 'capture_platform.dart';
import 'document_camera.dart';
import 'document_scan.dart';

class CaptureScreen extends StatefulWidget {
  const CaptureScreen({
    super.key,
    required this.storage,
    required this.openFile,
    this.recoveredPhoto,
    this.recognize,
    this.saveData = MobileDocumentFiles.saveData,
  });

  final ApplicationStorage storage;
  final Future<void> Function(EditorKind kind, Uint8List bytes, String name)
  openFile;
  final Uint8List? recoveredPhoto;
  final Future<CaptureData> Function(Uint8List photo)? recognize;
  final SaveDocumentData saveData;

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen> {
  final _text = TextEditingController();
  List<CaptureField> _fields = [];
  Uint8List? _photo;
  String? _status, _error;
  bool _showFields = false, _takingPhoto = false;
  CaptureData _scanResult = const CaptureData();
  late bool _showCamera = widget.recoveredPhoto == null;
  bool get _busy => _status != null;
  bool get _hasResult => _showFields
      ? _fields.any((field) => field.value.trim().isNotEmpty)
      : _text.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (widget.recoveredPhoto case final Uint8List photo) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scan(photo);
      });
    }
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
            _ => 'Не удалось выполнить действие. Повторите попытку.',
          },
        );
      }
    } finally {
      if (mounted) {
        setState(() => _status = null);
      }
    }
  }

  Future<void> _pick() => _run('Открываем фотографии…', () async {
    final photo = await pickCapturePhoto();
    if (mounted && photo != null) {
      setState(() => _status = 'Распознаём фото…');
      await _recognizePhoto(photo);
    }
  });

  Future<void> _scan(Uint8List photo) =>
      _run('Распознаём фото…', () => _recognizePhoto(photo));

  Future<void> _recognizePhoto(Uint8List photo) async {
    if (_showCamera) {
      setState(() => _showCamera = false);
      // Dispose the platform camera view before starting the large OCR models.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    }
    final recognize =
        widget.recognize ?? DocumentScanner(widget.storage).recognize;
    final result = await recognize(photo);
    if (!mounted) return;
    if (result.text.isEmpty) {
      throw const FormatException(
        'Текст не распознан. Попробуйте фото с лучшим освещением.',
      );
    }
    setState(() {
      _photo = photo;
      _scanResult = result;
      _fields = [...result.fields];
      _showFields = false;
      _text.text = result.text;
    });
  }

  CaptureData get _data => _showFields
      ? CaptureData(
          fields: [
            for (final field in _fields)
              if (field.value.trim().isNotEmpty)
                CaptureField(tr(context, field.label), field.value),
          ],
        )
      : CaptureData(
          text: _text.text,
          sheetRows: _text.text == _scanResult.text
              ? _scanResult.sheetRows
              : const [],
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
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        children: [
          ListTile(
            title: UiText(
              'Сканирование',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            trailing: IconButton(
              tooltip: tr(context, 'Закрыть'),
              onPressed: () => Navigator.maybePop(context),
              icon: const Icon(Icons.close),
            ),
          ),
          Expanded(child: _showCamera ? _cameraPanel() : _review()),
        ],
      ),
    ),
  );

  Widget _cameraPanel() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
    child: Column(
      children: [
        Expanded(
          child: DocumentCamera(
            onPhoto: _scan,
            enabled: !_busy,
            onTakingChanged: (taking) => setState(() => _takingPhoto = taking),
          ),
        ),
        if (_status case final String status) UiText(status),
        if (_error case final String error) _errorMessage(error),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            TextButton.icon(
              onPressed: _busy || _takingPhoto ? null : _pick,
              icon: const Icon(Icons.photo_library_outlined),
              label: const UiText('Выбрать фото'),
            ),
            if (_photo != null)
              TextButton(
                onPressed: _busy || _takingPhoto
                    ? null
                    : () => setState(() => _showCamera = false),
                child: const UiText('К результату'),
              ),
          ],
        ),
      ],
    ),
  );

  Widget _errorMessage(String error) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: UiText(
      error,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );

  Widget _review() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      if (_photo case final Uint8List photo)
        Image.memory(photo, height: 180, fit: BoxFit.contain, cacheHeight: 480),
      if (!_busy) ...[
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            TextButton.icon(
              onPressed: () => setState(() {
                _showCamera = true;
                _error = null;
              }),
              icon: const Icon(Icons.photo_camera_outlined),
              label: const UiText('Открыть камеру'),
            ),
            TextButton.icon(
              onPressed: _pick,
              icon: const Icon(Icons.photo_library_outlined),
              label: const UiText('Выбрать фото'),
            ),
          ],
        ),
      ],
      if (_fields.isNotEmpty) ...[
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: UiText('Текст')),
              ButtonSegment(value: true, label: UiText('Поля документа')),
            ],
            selected: {_showFields},
            onSelectionChanged: _busy
                ? null
                : (selection) => setState(() {
                    _showFields = selection.single;
                    _error = null;
                  }),
          ),
        ),
      ],
      if (_status case final String status) ...[
        const SizedBox(height: 12),
        const LinearProgressIndicator(),
        UiText(status),
      ],
      if (_error case final String error) _errorMessage(error),
      const SizedBox(height: 16),
      if (_showFields)
        for (final (index, field) in _fields.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextFormField(
              key: ValueKey((index, field.label, _fields)),
              initialValue: field.value,
              readOnly: _busy,
              minLines: 1,
              maxLines: 3,
              maxLength: 4096,
              decoration: InputDecoration(
                labelText: tr(context, field.label),
                counterText: '',
                helperMaxLines: 2,
                helperText: field.needsReview
                    ? tr(context, 'Проверьте распознанное поле')
                    : null,
                border: const OutlineInputBorder(),
              ),
              onChanged: (text) => setState(() {
                _fields[index] = CaptureField(
                  field.label,
                  text,
                  needsReview: field.needsReview,
                );
              }),
            ),
          ),
      if (!_showFields && _photo != null)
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
            counterText: '',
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
  );
}
