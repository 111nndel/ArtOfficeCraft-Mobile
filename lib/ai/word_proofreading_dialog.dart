import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import 'local_proofreader.dart';

class WordProofreadingDialog extends StatefulWidget {
  const WordProofreadingDialog({
    super.key,
    required this.source,
    required this.proofreader,
    this.before = '',
    this.after = '',
  });

  final String source;
  final LocalProofreader proofreader;
  final String before, after;

  @override
  State<WordProofreadingDialog> createState() => _WordProofreadingDialogState();
}

class _WordProofreadingDialogState extends State<WordProofreadingDialog> {
  bool? _installed;
  String? _status, _error, _result;
  double? _progress;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _run(String status, Future<void> Function() action) async {
    setState(() {
      _status = status;
      _error = null;
      _progress = null;
    });
    try {
      await action();
    } on FormatException {
      if (mounted) {
        setState(
          () => _error =
              'Правка неполная или меняет числа. Выберите другой фрагмент.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Не удалось подготовить вычитку. Проверьте свободное место и повторите.',
        );
      }
    } finally {
      if (mounted) setState(() => _status = null);
    }
  }

  Future<void> _prepare() => _run('Проверяем модель…', () async {
    final ready = await widget.proofreader.installed();
    if (mounted) setState(() => _installed = ready);
  });

  Future<void> _install() => _run('Загружаем модель…', () async {
    await widget.proofreader.install((fraction) {
      if (!mounted) return;
      final rounded = fraction == null ? null : (fraction * 100).floor() / 100;
      if (rounded != _progress) setState(() => _progress = rounded);
    });
    if (mounted) setState(() => _installed = true);
  });

  Future<void> _proofread() => _run('Вычитываем текст…', () async {
    final revised = await widget.proofreader.proofread(
      widget.source,
      before: widget.before,
      after: widget.after,
    );
    if (mounted) setState(() => _result = revised);
  });

  Future<void> _remove() => _run('Удаляем модель…', () async {
    await widget.proofreader.remove();
    if (mounted) {
      setState(() {
        _installed = false;
        _result = null;
      });
    }
  });

  @override
  void dispose() {
    widget.proofreader.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final status = _status;
    final labels = Theme.of(context).textTheme.labelLarge;
    final proposed = result != null && result != widget.source;
    return AlertDialog(
      scrollable: true,
      title: const UiText('Офлайн-вычитка'),
      content: SizedBox(
        width: 440,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_installed == false) ...[
              const UiText('Модель Qwen 3.5 · 1,31 ГБ'),
              const SizedBox(height: 8),
              const UiText(
                'После загрузки вычитка работает без интернета. Текст обрабатывается на телефоне.',
              ),
            ],
            if (_installed == true) ...[
              UiText('Исходный текст', style: labels),
              const SizedBox(height: 4),
              SelectableText(widget.source),
              if (result != null) ...[
                const SizedBox(height: 16),
                if (proposed) ...[
                  UiText('Предложенная правка', style: labels),
                  const SizedBox(height: 4),
                  SelectableText(result),
                ] else
                  const UiText('Модель не предложила исправлений.'),
              ],
            ],
            if (status != null) ...[
              const SizedBox(height: 16),
              UiText(status),
              const SizedBox(height: 8),
              LinearProgressIndicator(value: _progress),
            ],
            if (_error case final String error) ...[
              const SizedBox(height: 12),
              UiText(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            if (_installed == true && result == null && status == null)
              TextButton(
                onPressed: _remove,
                child: const UiText('Удалить модель'),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: UiText(status == null ? 'Закрыть' : 'Отмена'),
        ),
        if (status == null && _installed == null)
          FilledButton(onPressed: _prepare, child: const UiText('Повторить')),
        if (status == null && _installed == false)
          FilledButton(
            onPressed: _install,
            child: const UiText('Загрузить модель'),
          ),
        if (status == null && _installed == true && result == null)
          FilledButton(
            onPressed: _proofread,
            child: const UiText('Проверить текст'),
          ),
        if (proposed)
          FilledButton(
            onPressed: () => Navigator.of(context).pop(result),
            child: const UiText('Применить'),
          ),
      ],
    );
  }
}
