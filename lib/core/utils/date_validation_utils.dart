import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

/// Standard date format used across meal and drink registration forms.
const String appDateFormat = 'yyyy-MM-dd';

/// Formats [date] using [appDateFormat] (`yyyy-MM-dd`).
String formatAppDate(DateTime date) => DateFormat(appDateFormat).format(date);

/// Safely parses a `yyyy-MM-dd` string, returning `null` if invalid or empty.
DateTime? tryParseAppDate(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return null;
  try {
    return DateFormat(appDateFormat).parseStrict(trimmed);
  } catch (_) {
    return null;
  }
}

/// Returns `true` when the calendar day of [date] is strictly after today's
/// calendar day (`[now]` defaults to `DateTime.now()`).
bool isFutureCalendarDate(DateTime date, {DateTime? now}) {
  final reference = DateUtils.dateOnly(now ?? DateTime.now());
  return DateUtils.dateOnly(date).isAfter(reference);
}

/// Returns `true` if [text] parses to a valid date strictly after today.
bool isFutureDateText(String text, {DateTime? now}) {
  final parsed = tryParseAppDate(text);
  if (parsed == null) return false;
  return isFutureCalendarDate(parsed, now: now);
}

/// Prompts the user to confirm selecting or proceeding with a future [date].
///
/// Returns `true` if the user explicitly confirms, or `false` if cancelled.
Future<bool> confirmFutureDateDialog(
  BuildContext context,
  DateTime date, {
  bool isProceeding = false,
}) async {
  final formattedDate = formatAppDate(date);
  final actionPrompt = isProceeding
      ? 'هل أنت متأكد من رغبتك في المتابعة باستخدام هذا التاريخ المستقبلي؟'
      : 'هل أنت متأكد من اختيار هذا التاريخ المستقبلي؟';

  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: Colors.orange[800],
                size: 28,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'تحذير: تاريخ في المستقبل',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            'التاريخ المختار ($formattedDate) يقع في المستقبل.\n$actionPrompt',
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontSize: 15,
              height: 1.5,
            ),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              style: TextButton.styleFrom(
                foregroundColor: Colors.red[700],
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              ),
              child: const Text(
                'إلغاء',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange[800],
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'تأكيد',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ),
          ],
        ),
      );
    },
  );

  return result ?? false;
}
