import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/widgets/fintech_components.dart';
import '../theme/app_colors.dart';
import '../utils/background_scaffold.dart';
import '../utils/database.dart';

class ViewPage extends StatelessWidget {
  final DatabaseManager db;
  final VoidCallback navigateToMain;
  final String? backgroundImagePath;

  const ViewPage({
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
        title: 'عرض وبحث',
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
                    'استعراض السجلات والبيانات المالية',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: sem.textMuted,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  const SizedBox(height: 16),
                  HubActionCard(
                    title: 'عرض المتبقيات',
                    subtitle: 'مراجعة الأرصدة والأصناف المتبقية بالمخزون',
                    icon: Icons.account_balance_wallet_outlined,
                    color: AppColors.primary,
                    onTap: () => context.push(
                      '/show_expenses',
                      extra: {'isMiscellaneous': false},
                    ),
                  ),
                  const SizedBox(height: 12),
                  HubActionCard(
                    title: 'عرض النثريات',
                    subtitle: 'متابعة المصروفات النثرية والتالف',
                    icon: Icons.inventory_2_outlined,
                    color: AppColors.warning,
                    onTap: () => context.push(
                      '/show_expenses',
                      extra: {'isMiscellaneous': true},
                    ),
                  ),
                  const SizedBox(height: 12),
                  HubActionCard(
                    title: 'عرض بيانات المشتركين',
                    subtitle: 'قائمة المشتركين والرتب والاشتراكات',
                    icon: Icons.groups_outlined,
                    color: AppColors.success,
                    onTap: () => context.push('/show_subscribers'),
                  ),
                  const SizedBox(height: 12),
                  HubActionCard(
                    title: 'عرض الفواتير',
                    subtitle: 'استعراض فواتير الشراء وتفاصيلها',
                    icon: Icons.receipt_long_outlined,
                    color: AppColors.secondary,
                    onTap: () => context.push('/show_invoices'),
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
