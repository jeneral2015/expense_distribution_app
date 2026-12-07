import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

/// اللون الذهبي الموحّد لحدود حقول الإدخال
const Color kGoldFieldColor = Color(0xFFD4AF37);

/// ظل ذهبي خفيف خلف حقل الإدخال (نفس قيم الظل المستخدمة في الكروت الذهبية)
class GoldFieldShell extends StatelessWidget {
  final Widget child;
  final bool isDark;

  const GoldFieldShell({
    super.key,
    required this.child,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: kGoldFieldColor.withValues(alpha: isDark ? 0.12 : 0.14),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// تنسيق موحد لحقول الإدخال: حدود ذهبية بسماكة 1.3 وزوايا دائرية 20
///
/// [hasValue] عند وجود نص/اختيار داخل الحقل يعود لون الحدود إلى لونه
/// الافتراضي القديم (حدود الثيم)، ويبقى الذهبي للحقول الفارغة فقط.
InputDecoration goldFieldDecoration({
  required bool isDark,
  bool hasValue = false,
  String? labelText,
  Color? labelColor,
  String? hintText,
  Color? hintColor,
  String? helperText,
  TextStyle? helperStyle,
  String? suffixText,
  TextStyle? suffixStyle,
  Widget? prefixIcon,
  Widget? suffixIcon,
  Color? fillColor,
  EdgeInsetsGeometry? contentPadding,
  bool isDense = false,
  bool alignLabelWithHint = false,
}) {
  final Color goldBorderColor =
      kGoldFieldColor.withValues(alpha: isDark ? 0.45 : 0.55);
  // ألوان الحدود الافتراضية القديمة من ثيم التطبيق
  final Color defaultBorderColor =
      isDark ? AppColors.darkBorder : AppColors.lightBorder;
  final Color focusColor = isDark ? AppColors.primaryLight : AppColors.primary;

  final Color enabledColor = hasValue ? defaultBorderColor : goldBorderColor;
  final Color focusedColor = hasValue ? focusColor : kGoldFieldColor;

  OutlineInputBorder border({Color? color}) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: BorderSide(color: color ?? enabledColor, width: 1.3),
      );

  return InputDecoration(
    labelText: labelText,
    labelStyle: labelColor == null
        ? null
        : TextStyle(color: labelColor, fontFamily: 'Cairo'),
    floatingLabelStyle: const TextStyle(
      color: kGoldFieldColor,
      fontFamily: 'Cairo',
      fontWeight: FontWeight.w600,
    ),
    alignLabelWithHint: alignLabelWithHint,
    hintText: hintText,
    hintStyle: hintColor == null
        ? null
        : TextStyle(color: hintColor, fontFamily: 'Cairo'),
    helperText: helperText,
    helperStyle: helperStyle,
    suffixText: suffixText,
    suffixStyle: suffixStyle,
    prefixIcon: prefixIcon,
    suffixIcon: suffixIcon,
    isDense: isDense,
    contentPadding: contentPadding,
    filled: true,
    fillColor: fillColor ?? (isDark ? const Color(0xCC000000) : Colors.white),
    border: border(),
    enabledBorder: border(),
    focusedBorder: border(color: focusedColor),
    errorBorder: border(color: Colors.red.shade400),
    focusedErrorBorder: border(color: Colors.red.shade400),
    disabledBorder: border(),
  );
}
