import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';

class PdfRotationPanel extends StatefulWidget {
  const PdfRotationPanel({
    super.key,
    required this.current,
    required this.count,
    required this.onRotate,
  });

  final int current;
  final int count;
  final void Function(int first, int last, bool clockwise)? onRotate;

  @override
  State<PdfRotationPanel> createState() => _PdfRotationPanelState();
}

class _PdfRotationPanelState extends State<PdfRotationPanel> {
  final form = GlobalKey<FormState>();
  late final first = TextEditingController(text: '${widget.current + 1}');
  late final last = TextEditingController(text: '${widget.current + 1}');

  @override
  void dispose() {
    first.dispose();
    last.dispose();
    super.dispose();
  }

  void rotate(bool clockwise) {
    if (!form.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    widget.onRotate?.call(
      int.parse(first.text) - 1,
      int.parse(last.text) - 1,
      clockwise,
    );
  }

  Widget pageField(TextEditingController controller, String label, Key key) =>
      TextFormField(
        key: key,
        controller: controller,
        enabled: widget.onRotate != null,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(5),
        ],
        decoration: InputDecoration(
          labelText: tr(context, label),
          helperText: '1–${widget.count}',
          errorMaxLines: 3,
        ),
        validator: (text) {
          final page = int.tryParse(text ?? '');
          if (page == null || page < 1 || page > widget.count) {
            return tr(context, 'Введите число от 1 до ${widget.count}');
          }
          if (identical(controller, last) &&
              page < (int.tryParse(first.text) ?? 0)) {
            return tr(
              context,
              'Последняя страница должна быть не раньше первой',
            );
          }
          return null;
        },
      );

  @override
  Widget build(BuildContext context) => Form(
    key: form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pageField(
          first,
          'Первая страница диапазона',
          const Key('pdf-rotation-first'),
        ),
        const SizedBox(height: 8),
        pageField(
          last,
          'Последняя страница диапазона',
          const Key('pdf-rotation-last'),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: widget.onRotate == null ? null : () => rotate(false),
              icon: const Icon(Icons.rotate_left),
              label: const UiText('Повернуть влево'),
            ),
            FilledButton.icon(
              onPressed: widget.onRotate == null ? null : () => rotate(true),
              icon: const Icon(Icons.rotate_right),
              label: const UiText('Повернуть вправо'),
            ),
          ],
        ),
      ],
    ),
  );
}
