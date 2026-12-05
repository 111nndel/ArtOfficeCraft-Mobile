import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import 'word_dictation_input.dart';

class WordDictationDialog extends StatefulWidget {
  const WordDictationDialog({super.key, required this.input});

  final WordDictationInput input;

  @override
  State<WordDictationDialog> createState() => _WordDictationDialogState();
}

class _WordDictationDialogState extends State<WordDictationDialog>
    with WidgetsBindingObserver {
  final _text = TextEditingController();
  String? _partial, _error;
  bool _listening = false, _stopping = false, _readyToSpeak = false;
  bool _checking = true, _installed = false;
  String? _modelName;
  int? _modelBytes, _preparationProgress;

  bool get _working => _checking || _listening;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_checkModel());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _readyToSpeak && _listening) {
      widget.input.stop();
    }
  }

  Future<void> _checkModel() async {
    try {
      final status = await widget.input.status();
      _modelName = status.modelName;
      _modelBytes = status.modelBytes;
      _installed = status.installed;
    } catch (_) {
      _error = 'Не удалось проверить модель диктовки.';
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _changeModel({required bool install}) async {
    if (_working) return;
    setState(() {
      _checking = true;
      _error = null;
      _preparationProgress = install ? 0 : null;
    });
    try {
      if (install) {
        await widget.input.install((progress) {
          final percent = progress == null ? null : (progress * 100).round();
          if (mounted && _preparationProgress != percent) {
            setState(() => _preparationProgress = percent);
          }
        });
        _installed = true;
      } else {
        await widget.input.remove();
        final status = await widget.input.status();
        _modelName = status.modelName;
        _modelBytes = status.modelBytes;
        _installed = status.installed;
      }
    } catch (_) {
      _error = install
          ? 'Не удалось подготовить модель диктовки. Проверьте свободное место.'
          : 'Не удалось удалить модель диктовки.';
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _listen() async {
    if (_working || !_installed) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _listening = true;
      _readyToSpeak = false;
      _error = null;
    });
    try {
      final recognized = await widget.input.listen(
        onReady: () {
          if (mounted) setState(() => _readyToSpeak = true);
        },
        onPartial: (text) {
          if (mounted && _partial != text) setState(() => _partial = text);
        },
      );
      if (!mounted || recognized == null) return;
      final text = recognized.trim();
      if (text.isEmpty) {
        setState(() => _error = 'Речь не распознана. Попробуйте ещё раз.');
        return;
      }
      final joined = [
        if (_text.text.isNotEmpty) _text.text.trimRight(),
        text,
      ].where((part) => part.isNotEmpty).join(' ');
      _text.value = TextEditingValue(
        text: joined,
        selection: TextSelection.collapsed(offset: joined.length),
      );
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _error = switch (error) {
          WordDictationFailure.microphonePermission =>
            'Разрешите доступ к микрофону.',
          WordDictationFailure.microphoneFormat =>
            'Микрофон вернул неподдерживаемый формат звука.',
          _ => 'Офлайн-диктовка недоступна на этом устройстве.',
        },
      );
    } finally {
      if (mounted) {
        setState(() {
          _listening = false;
          _stopping = false;
          _partial = null;
        });
      }
    }
  }

  void _stop() {
    setState(() => _stopping = true);
    widget.input.stop();
  }

  Future<void> _releaseInput() async {
    try {
      await widget.input.close();
    } catch (_) {
      // The recording dialog is already closed.
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_releaseInput());
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const UiText('Диктовка'),
    content: SizedBox(
      width: 440,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_modelName case final String name) UiText('$name · офлайн'),
          if (!_installed && _modelBytes != null)
            UiText(
              'Для подготовки требуется ${(_modelBytes! / 1000000).ceil()} МБ свободного места.',
            ),
          if (_checking) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: _preparationProgress == null
                  ? null
                  : _preparationProgress! / 100,
            ),
          ],
          if (_installed && !_working)
            TextButton(
              onPressed: () => _changeModel(install: false),
              child: const UiText('Освободить место диктовки'),
            ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('word-dictation-text'),
            controller: _text,
            readOnly: _working,
            minLines: 2,
            maxLines: 6,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: tr(context, 'Распознанный текст'),
              border: const OutlineInputBorder(),
              counterText: '',
            ),
          ),
          if (_listening) ...[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: _partial?.isNotEmpty == true
                  ? Text(
                      _partial!.characters.takeLast(180).toString(),
                      key: const Key('word-dictation-partial'),
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                    )
                  : UiText(
                      _stopping
                          ? 'Завершаем диктовку…'
                          : _readyToSpeak
                          ? 'Слушаю…'
                          : 'Подготавливаем модель и микрофон…',
                    ),
            ),
          ],
          if (_text.text.length > 32000)
            const UiText(
              'Текст слишком длинный для одного абзаца. Скопируйте его или сократите перед вставкой.',
            ),
          if (_error case final String error) ...[
            const SizedBox(height: 8),
            UiText(
              error,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const UiText('Отмена'),
      ),
      if (!_installed)
        FilledButton.tonalIcon(
          onPressed: _working ? null : () => _changeModel(install: true),
          icon: const Icon(Icons.mic_none),
          label: const UiText('Подготовить диктовку'),
        )
      else
        TextButton.icon(
          onPressed: _checking || _stopping
              ? null
              : _listening
              ? _stop
              : _listen,
          icon: Icon(_listening ? Icons.stop : Icons.mic_none),
          label: UiText(_listening ? 'Завершить диктовку' : 'Начать диктовку'),
        ),
      FilledButton(
        onPressed:
            _working || _text.text.trim().isEmpty || _text.text.length > 32000
            ? null
            : () => Navigator.pop(context, _text.text.trim()),
        child: const UiText('Вставить'),
      ),
    ],
  );
}
