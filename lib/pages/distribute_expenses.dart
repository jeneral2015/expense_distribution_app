import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/widgets/fintech_components.dart';
import '../theme/app_colors.dart';
import '../utils/background_scaffold.dart';
import '../utils/database.dart';

class DistributeExpensesPage extends StatelessWidget {
  final DatabaseManager db;
  final VoidCallback navigateToMain;
  final String? backgroundImagePath;

  const DistributeExpensesPage({
    super.key,
    required this.db,
    required this.navigateToMain,
    this.backgroundImagePath,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.appColors;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) return;
        navigateToMain();
      },
      child: BackgroundScaffold(
        title: 'توزيع المصروفات',
        onBack: () => navigateToMain(),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20.0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'اختر نوع التوزيع المطلوب',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: sem.textMuted,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  const SizedBox(height: 16),
                  HubActionCard(
                    title: 'المشروبات',
                    subtitle: 'تسجيل وتوزيع تكلفة المشروبات على المشتركين',
                    icon: Icons.local_cafe_rounded,
                    color: AppColors.info,
                    onTap: () => context.go('/drink'),
                  ),
                  const SizedBox(height: 12),
                  HubActionCard(
                    title: 'الوجبات',
                    subtitle: 'إعداد الوجبات وتوزيع الأصناف على المشاركين',
                    icon: Icons.restaurant_rounded,
                    color: const Color(0xFFF97316),
                    onTap: () => context.go('/meal'),
                  ),
                  const SizedBox(height: 12),
                  HubActionCard(
                    title: 'إضافة نثريات',
                    subtitle: 'تحويل أصناف من المخزون إلى بند النثريات',
                    icon: Icons.inventory_2_outlined,
                    color: AppColors.warning,
                    onTap: () => context.go('/add_misc'),
                  ),
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    onPressed: () => navigateToMain(),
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
