import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

/// Six boxes for a one-time code. One invisible text field underneath does the
/// real typing, so paste, backspace and the phone's number keyboard all work.
class OtpInput extends StatefulWidget {
  const OtpInput({
    super.key,
    required this.controller,
    this.length = 6,
    this.enabled = true,
    this.hasError = false,
    this.onCompleted,
  });

  final TextEditingController controller;
  final int length;
  final bool enabled;
  final bool hasError;
  final ValueChanged<String>? onCompleted;

  @override
  State<OtpInput> createState() => _OtpInputState();
}

class _OtpInputState extends State<OtpInput> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    if (value.length == widget.length) widget.onCompleted?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: () => _focus.requestFocus(),
      child: Stack(children: [
        // The real input: transparent, but focusable and receives every key.
        Positioned.fill(
          child: Opacity(
            opacity: 0,
            child: TextField(
              controller: widget.controller,
              focusNode: _focus,
              enabled: widget.enabled,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(widget.length),
              ],
              showCursor: false,
              enableInteractiveSelection: false,
              onChanged: _onChanged,
              decoration: const InputDecoration(border: InputBorder.none, counterText: '', filled: false),
            ),
          ),
        ),
        IgnorePointer(
          child: ValueListenableBuilder<TextEditingValue>(
            valueListenable: widget.controller,
            builder: (context, value, _) {
              final text = value.text;
              return Row(children: [
                for (var i = 0; i < widget.length; i++) ...[
                  if (i > 0) SizedBox(width: i == widget.length ~/ 2 ? 14 : 8),
                  Expanded(child: _box(context, scheme, text, i)),
                ],
              ]);
            },
          ),
        ),
      ]),
    );
  }

  Widget _box(BuildContext context, ColorScheme scheme, String text, int i) {
    final filled = i < text.length;
    final active = _focus.hasFocus && (i == text.length || (i == widget.length - 1 && text.length == widget.length));
    final borderColor = widget.hasError
        ? AppColors.overdue
        : active
            ? scheme.primary
            : filled
                ? scheme.primary.withValues(alpha: 0.5)
                : scheme.outlineVariant;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      height: 58,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Theme.of(context).inputDecorationTheme.fillColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: active ? 2 : 1.2),
      ),
      child: filled
          ? Text(text[i], style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700))
          : active
              ? Container(width: 2, height: 24, color: scheme.primary)
              : null,
    );
  }
}
