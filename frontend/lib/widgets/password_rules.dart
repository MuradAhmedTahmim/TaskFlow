import 'package:flutter/material.dart';

import '../theme.dart';

/// One password requirement. Kept in sync with
/// backend/accounts/validators.py (+ Django's 8-character minimum).
class PasswordRule {
  const PasswordRule(this.label, this.test);
  final String label;
  final bool Function(String) test;

  static final rules = <PasswordRule>[
    PasswordRule('At least 8 characters', (p) => p.length >= 8),
    PasswordRule('At least 1 uppercase letter', (p) => p.contains(RegExp(r'[A-Z]'))),
    PasswordRule('At least 1 number', (p) => p.contains(RegExp(r'\d'))),
    PasswordRule('At least 1 special character', (p) => p.contains(RegExp(r'[^A-Za-z0-9\s]'))),
  ];

  static int metCount(String p) => rules.where((r) => r.test(p)).length;
  static bool allMet(String p) => metCount(p) == rules.length;

  /// Form validator: null when every rule passes.
  static String? validate(String? p) {
    final missing = rules.where((r) => !r.test(p ?? '')).toList();
    return missing.isEmpty ? null : 'Password does not meet all requirements';
  }
}

/// Live checklist under a password field: a strength meter plus one row per
/// rule that turns from a red cross into a green tick as it is satisfied.
/// Before the user types, rows are shown in a neutral colour.
///
/// With a [focusNode], the checklist stays hidden until the password field is
/// focused, slides open then, and stays open while the field has text.
class PasswordChecklist extends StatelessWidget {
  const PasswordChecklist({super.key, required this.controller, this.focusNode});
  final TextEditingController controller;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final node = focusNode;
    return ListenableBuilder(
      listenable: Listenable.merge([controller, ?node]),
      builder: (context, _) {
        final visible = node == null || node.hasFocus || controller.text.isNotEmpty;
        return AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: visible ? 1 : 0,
            child: visible ? _checklist(context) : const SizedBox(width: double.infinity),
          ),
        );
      },
    );
  }

  static const _levels = [
    ('Too Weak', AppColors.overdue),
    ('Weak', AppColors.overdue),
    ('Fair', AppColors.warning),
    ('Good', AppColors.inProgress),
    ('Strong', AppColors.completed),
  ];

  Widget _checklist(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final p = value.text;
        final started = p.isNotEmpty;
        final met = PasswordRule.metCount(p);
        final (label, color) = _levels[met];
        final scheme = Theme.of(context).colorScheme;

        return Padding(
          padding: const EdgeInsets.only(top: 10, left: 4, right: 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Strength meter: one segment per rule.
            Row(children: [
              for (var i = 0; i < PasswordRule.rules.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    height: 5,
                    decoration: BoxDecoration(
                      color: i < met ? color : scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 10),
              SizedBox(
                width: 56,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Text(
                    started ? label : '',
                    key: ValueKey(started ? label : ''),
                    textAlign: TextAlign.end,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 10),
            for (final rule in PasswordRule.rules) _RuleRow(rule: rule, ok: rule.test(p), started: started),
          ]),
        );
      },
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({required this.rule, required this.ok, required this.started});
  final PasswordRule rule;
  final bool ok;
  final bool started;

  @override
  Widget build(BuildContext context) {
    final neutral = Theme.of(context).colorScheme.onSurfaceVariant;
    final color = ok ? AppColors.completed : (started ? AppColors.overdue : neutral);
    final icon = ok ? Icons.check_circle_rounded : (started ? Icons.close_rounded : Icons.circle_outlined);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
          child: Icon(icon, key: ValueKey(icon), size: 17, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 220),
            style: TextStyle(fontSize: 13.5, color: color, fontWeight: ok ? FontWeight.w500 : FontWeight.normal),
            child: Text(rule.label),
          ),
        ),
      ]),
    );
  }
}

/// Small "Passwords match" / "Passwords do not match" line for confirm fields.
class PasswordMatchHint extends StatelessWidget {
  const PasswordMatchHint({super.key, required this.password, required this.confirm});
  final TextEditingController password;
  final TextEditingController confirm;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([password, confirm]),
      builder: (context, _) {
        if (confirm.text.isEmpty) return const SizedBox.shrink();
        final ok = confirm.text == password.text;
        final color = ok ? AppColors.completed : AppColors.overdue;
        return Padding(
          padding: const EdgeInsets.only(top: 8, left: 4),
          child: Row(children: [
            Icon(ok ? Icons.check_circle_rounded : Icons.close_rounded, size: 17, color: color),
            const SizedBox(width: 10),
            Text(ok ? 'Passwords match' : 'Passwords do not match', style: TextStyle(fontSize: 13.5, color: color)),
          ]),
        );
      },
    );
  }
}
