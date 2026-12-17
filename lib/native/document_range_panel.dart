import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';

typedef DocumentRangeAction = ({
  String label,
  IconData icon,
  void Function(int first, int last)? onPressed,
});

class DocumentRangePanel extends StatefulWidget {
  const DocumentRangePanel({
    super.key,
    required this.current,
    this.initialLast,
    this.slides = false,
    this.move,
    this.disabled = false,
    required this.count,
    this.actions = const [],
  });

  final int current;
  final int? initialLast;
  final bool slides;
  final bool disabled;
  final void Function(int first, int last, int to)? move;
  final int count;
  final List<DocumentRangeAction> actions;

  @override
  State<DocumentRangePanel> createState() => _DocumentRangePanelState();
}

class _DocumentRangePanelState extends State<DocumentRangePanel> {
  final destination = TextEditingController();
  List<DocumentRangeAction> get actions {
    final move = widget.move;
    if (move == null) return widget.actions;
    return [
      (
        label: widget.slides ? 'Переместить слайды' : 'Переместить страницы',
        icon: Icons.swap_vert,
        onPressed: widget.disabled ? null : (int first, int last) {
          final to = int.parse(destination.text) - 1;
          if (first != to) move(first, last, to);
        },
      ),
    ];
  }

  final form = GlobalKey<FormState>();
  late final first = TextEditingController(text: '${widget.current + 1}');
  late final last = TextEditingController(
    text: '${(widget.initialLast ?? widget.current) + 1}',
  );

  @override
  void dispose() {
    destination.dispose();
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
        enabled: actions.any((action) => action.onPressed != null),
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
              widget.slides ? 'Последний слайд должен быть не раньше первого' : 'Последняя страница должна быть не раньше первой',
            );
          }
          if (identical(controller, destination)) {
            final limit = widget.count - (int.tryParse(last.text) ?? 1) +
                (int.tryParse(first.text) ?? 1);
            if (limit > 0 && page > limit) {
              return tr(context, 'Введите число от 1 до $limit');
            }
          }
          return null;
        },
      );

  Widget button(DocumentRangeAction action, {required bool primary}) {
    final callback = action.onPressed;
    final onPressed = callback == null ? null : () => apply(callback);
    final icon = Icon(action.icon);
    final label = UiText(action.label);
    return primary
        ? FilledButton.icon(onPressed: onPressed, icon: icon, label: label)
        : OutlinedButton.icon(onPressed: onPressed, icon: icon, label: label);
  }

  @override
  Widget build(BuildContext context) {
    final choices = actions;
    return Form(
      key: form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          pageField(
            first,
            widget.slides ? 'Первый слайд диапазона' : 'Первая страница диапазона',
            widget.slides ? const Key('deck-range-first') : const Key('pdf-range-first'),
          ),
          const SizedBox(height: 8),
          pageField(
            last,
            widget.slides ? 'Последний слайд диапазона' : 'Последняя страница диапазона',
            widget.slides ? const Key('deck-range-last') : const Key('pdf-range-last'),
          ),
          if (widget.move != null) ...[
            const SizedBox(height: 8),
            pageField(
              destination,
              widget.slides ? 'Новая позиция первого слайда' : 'Новая позиция первой страницы',
              widget.slides ? const Key('deck-target-slide') : const Key('pdf-target-page'),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < choices.length; i++)
                button(
                  choices[i],
                  primary: i == choices.length - 1,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
