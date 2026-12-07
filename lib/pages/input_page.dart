import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/widgets/fintech_components.dart';
import '../theme/app_colors.dart';
import '../utils/background_scaffold.dart';
import '../utils/database.dart';

class InputPage extends StatelessWidget {
  final DatabaseManager db;
  final VoidCallback? navigateToMain;
  final String? backgroundImagePath;

  const InputPage({
    super.key,
    required this.db,
    this.navigateToMain,
    this.backgroundImagePath,
  });

  void _onBack(BuildContext context) {
    if (navigateToMain != null) {
      navigateToMain!();
    } else {
      context.go('/main');
    }
  }

  @override
  Widget build(BuildContext context) {
    final sem = context.appColors;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) return;
        _onBack(context);
      },
      child: BackgroundScaffold(
        title: 'إدخال البيانات',
        onBack: () => _onBack(context),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20.0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'اختر نوع البيانات المراد إدخالها',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: sem.textMuted,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  const SizedBox(height: 16),
                  HubActionCard(
                    title: 'إدخال بيانات المشتركين',
                    subtitle: 'إضافة مشترك جديد أو تعديل الاشتراكات',
                    icon: Icons.person_add_alt_1_rounded,
                    color: AppColors.primary,
                    onTap: () => context.go('/input_subscribers'),
                  ),
                  const SizedBox(height: 12),
                  HubActionCard(
                    title: 'إدخال المشتروات',
                    subtitle: 'تسجيل فواتير وأصناف المشتريات الجديدة',
                    icon: Icons.add_shopping_cart_rounded,
                    color: AppColors.success,
                    onTap: () => context.go('/input_purchases'),
                  ),
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    onPressed: () => _onBack(context),
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    label: const Text('رجوع للرئيسية'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
