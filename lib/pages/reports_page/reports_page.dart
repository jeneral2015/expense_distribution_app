import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/widgets/fintech_components.dart';
import '../../theme/app_colors.dart';
import '../../utils/background_scaffold.dart';
import 'current_reports/current_reports.dart';
import 'archived_reports/archived_reports.dart';

class ReportsPage extends StatelessWidget {
  final String? backgroundImagePath;
  final dynamic db;
  final VoidCallback navigateToMain;

  const ReportsPage({
    super.key,
    this.backgroundImagePath,
    required this.db,
    required this.navigateToMain,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.appColors;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) return;
        context.go('/main');
      },
      child: BackgroundScaffold(
        title: 'التقارير',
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
                    'استعراض وتصدير التقارير المالية',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: sem.textMuted,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  const SizedBox(height: 16),
                  HubActionCard(
                    title: 'الشهر الحالي',
                    subtitle: 'تقارير الاستهلاك والوجبات والمشروبات للشهر الجاري',
                    icon: Icons.calendar_today_rounded,
                    color: AppColors.primary,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => CurrentReportsPage(db: db),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  HubActionCard(
                    title: 'الأشهر السابقة (الأرشيف)',
                    subtitle: 'مراجعة وتصدير تقارير الأشهر المغلقة السابقة',
                    icon: Icons.archive_outlined,
                    color: AppColors.secondary,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => ArchivedReportsPage(db: db),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    onPressed: () => context.go('/main'),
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
