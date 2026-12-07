import 'package:flutter/material.dart';
import '../utils/date_validation_utils.dart';
import 'gold_field.dart';

/// Read-only date input field with future-date confirmation and persistent warning.
///
/// Opens [showDatePicker] on tap. If the user selects a date strictly after
/// today, [confirmFutureDateDialog] is shown immediately; cancelling preserves
/// the previous date. While the active text represents a future date, an
/// inline warning banner is rendered beneath the field.
class FutureDateField extends StatelessWidget {
  final TextEditingController controller;
  final DateTime Function()? nowProvider;

  const FutureDateField({
    super.key,
    required this.controller,
    this.nowProvider,
  });

  DateTime _currentNow() => nowProvider?.call() ?? DateTime.now();

  Future<void> _pickDate(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final now = _currentNow();
    final firstDate = DateTime(2000);
    final lastDate = DateTime(2100);
    var initialDate = tryParseAppDate(controller.text) ?? now;
    if (initialDate.isBefore(firstDate)) initialDate = firstDate;
    if (initialDate.isAfter(lastDate)) initialDate = lastDate;

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      currentDate: now,
      firstDate: firstDate,
      lastDate: lastDate,
    );

    if (picked == null || !context.mounted) return;

    if (isFutureCalendarDate(picked, now: now)) {
      final confirmed = await confirmFutureDateDialog(context, picked);
      if (!confirmed || !context.mounted) return;
    }

    controller.text = formatAppDate(picked);
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final isFuture = isFutureDateText(value.text, now: _currentNow());
        final InputDecoration baseDecoration = goldFieldDecoration(
          isDark: isDark,
          labelText: 'التاريخ',
          labelColor: Colors.white,
          fillColor: Colors.black.withValues(alpha: 0.7),
          suffixIcon: Icon(
            Icons.calendar_today,
            color: isFuture ? Colors.amberAccent : kGoldFieldColor,
            size: 20,
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            GoldFieldShell(
              isDark: isDark,
              child: TextField(
                controller: controller,
                decoration: isFuture
                    ? baseDecoration.copyWith(
                        floatingLabelStyle: const TextStyle(
                          color: Colors.amberAccent,
                          fontFamily: 'Cairo',
                          fontWeight: FontWeight.w600,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: const BorderSide(
                            color: Colors.amberAccent,
                            width: 1.5,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: const BorderSide(
                            color: Colors.amberAccent,
                            width: 1.5,
                          ),
                        ),
                      )
                    : baseDecoration,
                style: const TextStyle(color: Colors.white),
                readOnly: true,
                onTap: () => _pickDate(context),
              ),
            ),
            if (isFuture) ...[
              const SizedBox(height: 8),
              Directionality(
                textDirection: TextDirection.rtl,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.orange[900]!.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.amberAccent, width: 1),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: Colors.amberAccent,
                        size: 20,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'تنبيه: التاريخ المختار يقع في المستقبل',
                          style: TextStyle(
                            color: Colors.white,
                            fontFamily: 'Cairo',
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
