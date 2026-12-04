import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import 'android_dictation.dart';

class WordDictationDialog extends StatefulWidget {
  const WordDictationDialog({super.key, required this.language});

  final String language;

  @override
  State<WordDictationDialog> createState() => _WordDictationDialogState();
}

class _WordDictationDialogState extends State<WordDictationDialog>
    with WidgetsBindingObserver {
  final _speech = AndroidDictation();
  final _text = TextEditingController();
  late String _language = widget.language;
  String? _partial, _error;
  bool _listening = false, _stopping = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _listening) {
      unawaited(_speech.cancel());
    }
  }

  Future<void> _listen() async {
    if (_listening) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _listening = true;
      _error = null;
    });
    try {
      final recognized = await _speech.listen(
        language: _language,
        onPartial: (text) {
          if (mounted && _partial != text) setState(() => _partial = text);
        },
      );
      if (!mounted || recognized == null) return;
      final text = recognized.trim();
      if (text.isEmpty) return;
      final joined = [
        if (_text.text.isNotEmpty) _text.text.trimRight(),
        text,
      ].where((part) => part.isNotEmpty).join(' ');
      if (joined.length > 32000) {
        setState(
          () => _error = 'Вставьте готовый фрагмент и продолжите диктовку.',
        );
        return;
      }
      _text.value = TextEditingValue(
        text: joined,
        selection: TextSelection.collapsed(offset: joined.length),
      );
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _error = switch (error) {
          PlatformException(code: 'PERMISSION') =>
            'Разрешите доступ к микрофону в Android.',
          PlatformException(code: 'LANGUAGE') =>
            'Установите офлайн-язык распознавания в Android.',
          PlatformException(code: 'NO_SPEECH' || 'TIMEOUT') =>
            'Речь не распознана. Попробуйте ещё раз.',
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

  Future<void> _stop() async {
    if (!_listening || _stopping) return;
    setState(() => _stopping = true);
    try {
      await _speech.stop();
    } on PlatformException {
      await _speech.cancel();
    } on MissingPluginException {
      await _speech.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_speech.cancel());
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
          Wrap(
            spacing: 8,
            children: [
              for (final (locale, label) in [
                ('ru-RU', 'Русский'),
                ('en-US', 'English'),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _language == locale,
                  onSelected: _listening
                      ? null
                      : (_) => setState(() => _language = locale),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('word-dictation-text'),
            controller: _text,
            readOnly: _listening,
            minLines: 2,
            maxLines: 6,
            maxLength: 32000,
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
                      _partial!,
                      key: const Key('word-dictation-partial'),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    )
                  : const UiText('Слушаю…'),
            ),
          ],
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
      TextButton.icon(
        onPressed: _stopping
            ? null
            : _listening
            ? _stop
            : _listen,
        icon: Icon(_listening ? Icons.stop : Icons.mic_none),
        label: UiText(_listening ? 'Завершить диктовку' : 'Начать диктовку'),
      ),
      FilledButton(
        onPressed: _listening || _text.text.trim().isEmpty
            ? null
            : () => Navigator.pop(context, (
                text: _text.text.trim(),
                language: _language,
              )),
        child: const UiText('Вставить'),
      ),
    ],
  );
}
