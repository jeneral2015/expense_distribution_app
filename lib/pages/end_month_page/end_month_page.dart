import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/widgets/fintech_components.dart';
import '../../theme/app_colors.dart';
import '../../utils/background_scaffold.dart';
import '../../utils/database.dart';
import 'distribute_miscellaneous.dart';
import 'clear_data.dart';
import 'finalize_month.dart';

class EndMonthPage extends StatelessWidget {
  final DatabaseManager db;
  final String? backgroundImagePath;
  final VoidCallback navigateToMain;

  const EndMonthPage({
    super.key,
    required this.db,
    this.backgroundImagePath,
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
        title: 'تقفيل الشهر',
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
                    'عمليات الإغلاق الشهري والأرشفة',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: sem.textMuted,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  const SizedBox(height: 16),
                  HubActionCard(
                    title: 'توزيع النثريات',
                    subtitle: 'توزيع رصيد النثريات المتبقي على المشتركين',
                    icon: Icons.pie_chart_outline_rounded,
                    color: AppColors.accentBlue,
                    onTap: () {
                      DistributeMiscellaneous(context, db).showConfirmation();
                    },
                  ),
                  const SizedBox(height: 12),
                  HubActionCard(
                    title: 'تقفيل الشهر',
                    subtitle: 'أرشفة الحسابات الشهرية وإصدار التقرير الختامي',
                    icon: Icons.event_available_rounded,
                    color: AppColors.success,
                    onTap: () {
                      FinalizeMonth(context, db).startProcess();
                    },
                  ),
                  const SizedBox(height: 12),
                  HubActionCard(
                    title: 'مسح البيانات',
                    subtitle: 'تنظيف البيانات المؤقتة وإعادة التهيئة',
                    icon: Icons.delete_sweep_outlined,
                    color: AppColors.danger,
                    onTap: () {
                      ClearData(context, db).showConfirmation();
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
