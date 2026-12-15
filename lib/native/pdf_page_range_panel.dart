import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';

typedef PdfPageRangeAction = ({
  String label,
  IconData icon,
  void Function(int first, int last)? onPressed,
});

class PdfPageRangePanel extends StatefulWidget {
  const PdfPageRangePanel({
    super.key,
    required this.current,
    this.initialLast,
    this.destination,
    required this.count,
    required this.actions,
  });

  final int current;
  final int? initialLast;
  final TextEditingController? destination;
  final int count;
  final List<PdfPageRangeAction> actions;

  @override
  State<PdfPageRangePanel> createState() => _PdfPageRangePanelState();
}

class _PdfPageRangePanelState extends State<PdfPageRangePanel> {
  final form = GlobalKey<FormState>();
  late final first = TextEditingController(text: '${widget.current + 1}');
  late final last = TextEditingController(
    text: '${(widget.initialLast ?? widget.current) + 1}',
  );

  @override
  void dispose() {
    first.dispose();
    last.dispose();
    super.dispose();
  }

  void apply(void Function(int first, int last) onPressed) {
    if (!form.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    onPressed(int.parse(first.text) - 1, int.parse(last.text) - 1);
  }

  Widget pageField(TextEditingController controller, String label, Key key) =>
      TextFormField(
        key: key,
        controller: controller,
        enabled: widget.actions.any((action) => action.onPressed != null),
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
          if (identical(controller, widget.destination)) {
            final limit = widget.count - (int.tryParse(last.text) ?? 1) +
                (int.tryParse(first.text) ?? 1);
            if (limit > 0 && page > limit) {
              return tr(context, 'Введите число от 1 до $limit');
            }
          }
          return null;
        },
      );

  Widget button(PdfPageRangeAction action, {required bool primary}) {
    final callback = action.onPressed;
    final onPressed = callback == null ? null : () => apply(callback);
    final icon = Icon(action.icon);
    final label = UiText(action.label);
    return primary
        ? FilledButton.icon(onPressed: onPressed, icon: icon, label: label)
        : OutlinedButton.icon(onPressed: onPressed, icon: icon, label: label);
  }

  @override
  Widget build(BuildContext context) => Form(
    key: form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pageField(
          first,
          'Первая страница диапазона',
          const Key('pdf-range-first'),
        ),
        const SizedBox(height: 8),
        pageField(
          last,
          'Последняя страница диапазона',
          const Key('pdf-range-last'),
        ),
        if (widget.destination case final destination?) ...[
          const SizedBox(height: 8),
          pageField(destination, 'Новая позиция первой страницы',
              const Key('pdf-target-page')),
        ],
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < widget.actions.length; i++)
              button(
                widget.actions[i],
                primary: i == widget.actions.length - 1,
              ),
          ],
        ),
      ],
    ),
  );
}
