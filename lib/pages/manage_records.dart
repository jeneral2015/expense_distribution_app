import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/widgets/fintech_components.dart';
import '../theme/app_colors.dart';
import '../utils/background_scaffold.dart';
import '../utils/database.dart';
import 'reports_page/unified_drinks_report.dart';
import 'reports_page/unified_meals_report.dart';
import 'reports_page/unified_member_consumption_report.dart';

class ManageRecordsPage extends StatefulWidget {
  final DatabaseManager db;
  final VoidCallback navigateToMain;

  const ManageRecordsPage({
    super.key,
    required this.db,
    required this.navigateToMain,
  });

  @override
  State<ManageRecordsPage> createState() => _ManageRecordsPageState();
}

class _ManageRecordsPageState extends State<ManageRecordsPage> {
  void _pushPage(Widget page) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => page),
    );
  }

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
        title: 'إدارة السجلات',
        onBack: () => context.go('/main'),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20.0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'مراجعة وتعديل السجلات المسجلة',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: sem.textMuted,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  const SizedBox(height: 16),
                  HubActionCard(
                    title: 'سجلات الوجبات',
                    subtitle: 'إدارة ومراجعة سجلات الوجبات الموزعة',
                    icon: Icons.restaurant_rounded,
                    color: const Color(0xFFF97316),
                    onTap: () => _pushPage(MealsReportPage(db: widget.db)),
                  ),
                  const SizedBox(height: 12),
                  HubActionCard(
                    title: 'سجلات المشروبات',
                    subtitle: 'إدارة ومراجعة سجلات المشروبات المسجلة',
                    icon: Icons.local_cafe_rounded,
                    color: AppColors.info,
                    onTap: () => _pushPage(DrinksReportPage(db: widget.db)),
                  ),
                  const SizedBox(height: 12),
                  HubActionCard(
                    title: 'سجلات استهلاك المشتركين',
                    subtitle: 'مراجعة استهلاك كل مشترك بالتفصيل',
                    icon: Icons.person_search_rounded,
                    color: AppColors.success,
                    onTap: () => _pushPage(
                        MemberConsumptionReportPage(db: widget.db)),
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
