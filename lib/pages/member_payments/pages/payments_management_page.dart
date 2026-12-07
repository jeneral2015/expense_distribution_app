import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../utils/background_scaffold.dart';
import '../../../../utils/database.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/snackbar_utils.dart';
import '../../../../core/widgets/column_visibility_button.dart';
import '../../../../core/widgets/app_modern_table.dart';
import '../../../../core/widgets/fintech_components.dart';
import '../../../../theme/app_colors.dart';
import '../data/payment_database_service.dart';
import '../models/member_payment_record.dart';
import '../models/mess_financial_balance.dart';
import 'widgets/payment_action_dialogs.dart';

class PaymentsManagementPage extends StatefulWidget {
  final DatabaseManager db;

  const PaymentsManagementPage({super.key, required this.db});

  @override
  State<PaymentsManagementPage> createState() => _PaymentsManagementPageState();
}

class _PaymentsManagementPageState extends State<PaymentsManagementPage> {
  late final PaymentDatabaseService _service;
  bool _loading = true;
  List<MemberPaymentRecord> _members = [];
  MessFinancialBalance _balance = MessFinancialBalance.empty();
  String _searchQuery = '';
  bool _onlyCarriedOver = false;
  int? _highlightedMemberId;
  Timer? _highlightTimer;

  final TextStyle textStyle =
      const TextStyle(fontSize: 13, fontFamily: 'Cairo');

  static final ButtonStyle _fullPaymentStyle = ElevatedButton.styleFrom(
    backgroundColor: Colors.green[700],
    foregroundColor: Colors.white,
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    minimumSize: const Size(0, 32),
    textStyle: const TextStyle(fontSize: 11, fontFamily: 'Cairo'),
  );

  static final ButtonStyle _partialPaymentStyle = ElevatedButton.styleFrom(
    backgroundColor: Colors.blue[700],
    foregroundColor: Colors.white,
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    minimumSize: const Size(0, 32),
    textStyle: const TextStyle(fontSize: 11, fontFamily: 'Cairo'),
  );

  static final ButtonStyle _editCarriedStyle = OutlinedButton.styleFrom(
    foregroundColor: Colors.deepPurple[800],
    side: BorderSide(color: Colors.deepPurple.shade300),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    minimumSize: const Size(0, 32),
    textStyle: const TextStyle(fontSize: 11, fontFamily: 'Cairo'),
  );

  static const Map<String, String> _tableColumns = {
    'serial': 'م',
    'rank': 'الرتبة',
    'name': 'الاسم',
    'consumption': 'استهلاك الشهر',
    'carried_over': 'المرحل',
    'total_due': 'إجمالي المطلوب',
    'paid': 'المسدد هذا الشهر',
    'actions': 'إجراءات السداد',
  };

  late Map<String, bool> _visibleColumns;

  @override
  void initState() {
    super.initState();
    _visibleColumns = Map.fromIterable(_tableColumns.keys, value: (_) => true);
    _service = PaymentDatabaseService(widget.db);
    _loadColumnSettings();
    _loadData();
  }

  Future<void> _loadColumnSettings() async {
    final saved = await widget.db.getTableColumnSettings('payments_management');
    if (saved != null && mounted) {
      setState(() {
        for (final k in _tableColumns.keys) {
          if (saved.containsKey(k)) {
            _visibleColumns[k] = saved[k]!;
          }
        }
      });
    }
  }

  void _onColumnToggled(String key, bool isVisible) {
    setState(() {
      _visibleColumns[key] = isVisible;
    });
    widget.db.saveTableColumnSettings('payments_management', _visibleColumns);
  }

  void _onSelectAllColumns() {
    setState(() {
      for (final k in _tableColumns.keys) {
        _visibleColumns[k] = true;
      }
    });
    widget.db.saveTableColumnSettings('payments_management', _visibleColumns);
  }

  void _onResetDefaultColumns() {
    setState(() {
      for (final k in _tableColumns.keys) {
        _visibleColumns[k] = true;
      }
    });
    widget.db.saveTableColumnSettings('payments_management', _visibleColumns);
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadData({bool silent = false}) async {
    if (!silent && _members.isEmpty) {
      setState(() => _loading = true);
    }
    try {
      final data = await _service.loadPaymentsPageData();
      if (mounted) {
        setState(() {
          _members = data.members;
          _balance = data.balance;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        showAppSnackBar(context, 'خطأ أثناء تحميل بيانات السداد: $e',
            isError: true);
      }
    }
  }

  /// تحديث موضعي فوري في الذاكرة لعملية سداد (كلي أو جزئي) دون إعادة تحميل الصفحة
  void _applyPaymentLocally({
    required int memberId,
    required double paidAmount,
  }) {
    if (paidAmount <= 0) return;
    setState(() {
      final idx = _members.indexWhere((m) => m.memberId == memberId);
      if (idx != -1) {
        final current = _members[idx];
        final newCarried =
            (current.carriedOver - paidAmount).clamp(0.0, double.infinity);
        final newPaid = current.totalPaidThisMonth + paidAmount;
        _members[idx] = current.copyWith(
          carriedOver: newCarried,
          totalPaidThisMonth: newPaid,
        );
      }

      // تحديث الميزان المالي: نقص المرحل يزيد النقدية المتوفرة ويزيد المتحصلات
      _balance = _balance.copyWith(
        unpaidCarriedOver: (_balance.unpaidCarriedOver - paidAmount)
            .clamp(0.0, double.infinity),
        collectedPayments: _balance.collectedPayments + paidAmount,
        availableCash: _balance.availableCash + paidAmount,
      );

      _triggerHighlight(memberId);
    });
  }

  /// تحديث موضعي فوري في الذاكرة لتعديل المرحل يدوياً
  void _applyCarriedOverEditLocally({
    required int memberId,
    required double newCarriedOver,
  }) {
    setState(() {
      final idx = _members.indexWhere((m) => m.memberId == memberId);
      if (idx != -1) {
        final current = _members[idx];
        final double diff = newCarriedOver - current.carriedOver;
        _members[idx] = current.copyWith(carriedOver: newCarriedOver);

        // زيادة المرحل تعني ديوناً لم تُحصَّل فتقل النقدية المتوفرة بنفس القيمة
        _balance = _balance.copyWith(
          unpaidCarriedOver:
              (_balance.unpaidCarriedOver + diff).clamp(0.0, double.infinity),
          availableCash: _balance.availableCash - diff,
        );
      }

      _triggerHighlight(memberId);
    });
  }

  /// تحديث موضعي فوري في الذاكرة عند التراجع عن دفعة
  void _applyRevertPaymentLocally({
    required int memberId,
    required double revertedAmount,
  }) {
    if (revertedAmount <= 0) return;
    setState(() {
      final idx = _members.indexWhere((m) => m.memberId == memberId);
      if (idx != -1) {
        final current = _members[idx];
        final newCarried = current.carriedOver + revertedAmount;
        final newPaid = (current.totalPaidThisMonth - revertedAmount)
            .clamp(0.0, double.infinity);
        _members[idx] = current.copyWith(
          carriedOver: newCarried,
          totalPaidThisMonth: newPaid,
        );
      }

      // زيادة المرحل تقلل النقدية وتقلل المتحصلات
      _balance = _balance.copyWith(
        unpaidCarriedOver: _balance.unpaidCarriedOver + revertedAmount,
        collectedPayments: (_balance.collectedPayments - revertedAmount)
            .clamp(0.0, double.infinity),
        availableCash: _balance.availableCash - revertedAmount,
      );

      _triggerHighlight(memberId);
    });
  }

  /// تحديث رصيد النقدية الافتتاحي موضعياً
  void _applyOpeningCashLocally(double newCash) {
    setState(() {
      _balance = _balance.copyWith(openingCash: newCash);
    });
  }

  /// تفعيل وميض التمييز اللوني على خلايا العضو المعدل لمدة 1.4 ثانية
  void _triggerHighlight(int memberId) {
    _highlightTimer?.cancel();
    _highlightedMemberId = memberId;
    _highlightTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) {
        setState(() {
          _highlightedMemberId = null;
        });
      }
    });
  }

  List<MemberPaymentRecord> get _filteredMembers {
    var result = _members;
    if (_onlyCarriedOver) {
      result = result.where((m) => m.carriedOver > 0.01).toList();
    }
    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.trim().toLowerCase();
      result = result.where((m) {
        return m.name.toLowerCase().contains(q) ||
            m.rank.toLowerCase().contains(q);
      }).toList();
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) return;
        context.go('/main');
      },
      child: BackgroundScaffold(
        title: 'سداد واشتراكات المشتركين',
        onBack: () => context.go('/main'),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: () => _loadData(silent: true),
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildSearchBarAndActions(),
                        const SizedBox(height: 14),
                        _buildMembersDataTable(),
                        const SizedBox(height: 16),
                        _buildFinancialSummaryCard(context),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  /// ملخص التوازن المالي المدمج أسفل الجدول بنفس تنسيق الرئيسية
  Widget _buildFinancialSummaryCard(BuildContext context) {
    final sem = context.appColors;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1040),
        child: HeroBalanceCard(
          title: 'صافي النقدية الموجودة',
          primaryValue: '${_balance.availableCash.toAppString()} ج.م',
          contributionsValue: '${_balance.totalContributions.toAppString()} ج.م',
          consumptionValue: '${_balance.actualConsumption.toAppString()} ج.م',
          remainingValue: '${_balance.remainingInventory.toAppString()} ج.م',
          carriedOverValue: '${_balance.unpaidCarriedOver.toAppString()} ج.م',
          subscribersText:
              'المتحصلات: ${_balance.collectedPayments.toAppString()} ج.م',
          consumptionAmount: _balance.actualConsumption,
          remainingAmount: _balance.remainingInventory,
          cashAmount: _balance.availableCash,
          carriedOverAmount: _balance.unpaidCarriedOver,
          trailingBadge: StatusBadge(
            label: _balance.isBalanced ? 'متوازن' : 'مراجعة',
            icon: _balance.isBalanced
                ? Icons.verified_outlined
                : Icons.info_outline_rounded,
            color: _balance.isBalanced ? sem.success : sem.warning,
          ),
        ),
      ),
    );
  }

  /// شريط البحث وزر رصيد أول الشهر بنفس تصميم كارت الملخص المالي أسفل الجدول
  Widget _buildSearchBarAndActions() {
    const goldColor = Color(0xFFD4AF37);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sem = context.appColors;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1040),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: _heroCardDecoration(isDark, goldColor),
          child: Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300),
                child: TextField(
                  onChanged: (val) => setState(() => _searchQuery = val),
                  decoration: InputDecoration(
                    hintText: 'بحث باسم المشترك أو الرتبة...',
                    hintStyle: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13,
                      color: sem.textMuted,
                    ),
                    prefixIcon: const Icon(
                      Icons.search,
                      size: 20,
                      color: goldColor,
                    ),
                    isDense: true,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(11)),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(11),
                      borderSide: BorderSide(
                        color: goldColor.withValues(alpha: 0.45),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(11),
                      borderSide: const BorderSide(
                        color: goldColor,
                        width: 1.4,
                      ),
                    ),
                    filled: true,
                    fillColor: isDark
                        ? Colors.white.withValues(alpha: 0.06)
                        : Colors.white.withValues(alpha: 0.75),
                  ),
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.teal[800],
                      side: BorderSide(color: Colors.teal.shade300),
                      backgroundColor: isDark
                          ? Colors.white.withValues(alpha: 0.04)
                          : Colors.white.withValues(alpha: 0.65),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                    ),
                    icon: const Icon(Icons.account_balance_wallet_outlined,
                        size: 18),
                    label: const Text('رصيد أول الشهر',
                        style: TextStyle(fontFamily: 'Cairo', fontSize: 12)),
                    onPressed: () async {
                      final newCash =
                          await PaymentActionDialogs.showOpeningCashDialog(
                        context: context,
                        currentOpeningCash: _balance.openingCash,
                        service: _service,
                      );
                      if (newCash != null) {
                        _applyOpeningCashLocally(newCash);
                      }
                    },
                  ),
                  IconButton(
                    tooltip: 'تحديث صامت',
                    icon: const Icon(Icons.refresh_rounded, color: Colors.blue),
                    onPressed: () => _loadData(silent: true),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// تنسيق موحد لكارت الزجاجي الذهبي (نفس شكل كارت الملخص المالي)
  BoxDecoration _heroCardDecoration(bool isDark, Color goldColor) {
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: isDark
            ? const [
                Color(0xFF231E18),
                Color(0xFF172623),
              ]
            : const [
                Color(0xFFFFFFFF),
                Color(0xFFFFFBEB),
                Color(0xFFF0FDF4),
              ],
      ),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: goldColor.withValues(alpha: isDark ? 0.45 : 0.55),
        width: 1.3,
      ),
      boxShadow: [
        BoxShadow(
          color: goldColor.withValues(alpha: isDark ? 0.12 : 0.14),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ],
    );
  }

  /// جدول عرض المشتركين وإجراءات السداد
  Widget _buildMembersDataTable() {
    final list = _filteredMembers;
    final bool hasActiveFilter =
        _onlyCarriedOver || _searchQuery.trim().isNotEmpty;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12.0),
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ColumnVisibilityButton(
                      columns: _tableColumns,
                      visibleColumns: _visibleColumns,
                      onColumnToggled: _onColumnToggled,
                      onSelectAll: _onSelectAllColumns,
                      onResetDefaults: _onResetDefaultColumns,
                    ),
                    FilterChip(
                      avatar: Icon(
                        _onlyCarriedOver
                            ? Icons.filter_alt
                            : Icons.filter_alt_outlined,
                        size: 16,
                        color: _onlyCarriedOver
                            ? Colors.deepOrange.shade900
                            : Colors.grey.shade700,
                      ),
                      label: Text(
                        'المبالغ المرحلة فقط',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12,
                          fontWeight: _onlyCarriedOver
                              ? FontWeight.bold
                              : FontWeight.normal,
                          color: _onlyCarriedOver
                              ? Colors.deepOrange.shade900
                              : Colors.black87,
                        ),
                      ),
                      selected: _onlyCarriedOver,
                      onSelected: (val) {
                        setState(() {
                          _onlyCarriedOver = val;
                        });
                      },
                      selectedColor: Colors.orange.shade100,
                      backgroundColor: Colors.grey.shade100,
                      checkmarkColor: Colors.deepOrange.shade900,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(
                          color: _onlyCarriedOver
                              ? Colors.deepOrange.shade300
                              : Colors.grey.shade300,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  hasActiveFilter
                      ? 'عدد المشتركين: ${list.length} من أصل ${_members.length}'
                      : 'عدد المشتركين: ${_members.length}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    fontFamily: 'Cairo',
                  ),
                ),
              ],
            ),
          ),
        ),
        if (list.isEmpty)
          Center(
            child: Card(
              elevation: 1,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              child: Padding(
                padding: const EdgeInsets.all(32.0),
                child: Text(
                  _onlyCarriedOver
                      ? 'لا يوجد مشتركين عليهم مبالغ مرحلة'
                      : 'لا يوجد مشتركين مطابقين للبحث',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ),
          )
        else
          AppModernTable(
          columns: [
            if (_visibleColumns['serial'] ?? true)
              AppTableColumn.text(text: 'م', width: 50),
            if (_visibleColumns['rank'] ?? true)
              AppTableColumn.text(text: 'الرتبة', width: 100),
            if (_visibleColumns['name'] ?? true)
              AppTableColumn.text(
                  text: 'الاسم',
                  width: 180,
                  alignment: Alignment.centerRight),
            if (_visibleColumns['consumption'] ?? true)
              AppTableColumn.text(text: 'استهلاك الشهر', width: 110),
            if (_visibleColumns['carried_over'] ?? true)
              AppTableColumn.text(text: 'المرحل', width: 110),
            if (_visibleColumns['total_due'] ?? true)
              AppTableColumn.text(text: 'إجمالي المطلوب', width: 115),
            if (_visibleColumns['paid'] ?? true)
              AppTableColumn.text(text: 'المسدد هذا الشهر', width: 110),
            if (_visibleColumns['actions'] ?? true)
              AppTableColumn.text(text: 'إجراءات السداد', width: 360),
          ],
          rows: list.asMap().entries.map((entry) {
            final idx = entry.key + 1;
            final m = entry.value;
            final isHighlighted = _highlightedMemberId == m.memberId;

            return AppTableRow(
              customBackgroundColor: isHighlighted
                  ? Colors.teal.shade100.withValues(alpha: 0.8)
                  : (m.carriedOver > 0.01
                      ? Colors.orange.shade50.withValues(alpha: 0.3)
                      : null),
              cells: [
                if (_visibleColumns['serial'] ?? true)
                  Text('$idx',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                          fontSize: 13)),
                if (_visibleColumns['rank'] ?? true)
                  Text(
                    m.rank,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      fontFamily: 'Cairo',
                    ),
                  ),
                if (_visibleColumns['name'] ?? true)
                  Text(m.name,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                          fontSize: 13)),
                if (_visibleColumns['consumption'] ?? true)
                  Text(m.currentConsumption.toAppString(),
                      style: const TextStyle(fontFamily: 'Cairo', fontSize: 13)),
                if (_visibleColumns['carried_over'] ?? true)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 350),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isHighlighted
                          ? Colors.teal.shade200
                          : (m.carriedOver > 0
                              ? Colors.orange.shade100
                              : Colors.green.shade50),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      m.carriedOver.toAppString(),
                      style: textStyle.copyWith(
                        fontWeight: FontWeight.bold,
                        color: isHighlighted
                            ? Colors.teal.shade900
                            : (m.carriedOver > 0
                                ? Colors.deepOrange.shade900
                                : Colors.green.shade800),
                      ),
                    ),
                  ),
                if (_visibleColumns['total_due'] ?? true)
                  AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 350),
                    style: textStyle.copyWith(
                      fontWeight: FontWeight.bold,
                      color: isHighlighted
                          ? Colors.teal.shade900
                          : Colors.black87,
                    ),
                    child: Text(m.totalConsumptionWithCarried.toAppString()),
                  ),
                if (_visibleColumns['paid'] ?? true)
                  AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 350),
                    style: textStyle.copyWith(
                      fontWeight:
                          isHighlighted ? FontWeight.bold : FontWeight.normal,
                      color: isHighlighted
                          ? Colors.green.shade800
                          : Colors.black87,
                    ),
                    child: Text(m.totalPaidThisMonth.toAppString()),
                  ),
                if (_visibleColumns['actions'] ?? true)
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      // زر سداد كلي
                      ElevatedButton.icon(
                        style: _fullPaymentStyle,
                        icon: const Icon(Icons.check, size: 14),
                        label: const Text('سداد كلي'),
                        onPressed: m.carriedOver <= 0
                            ? null
                            : () async {
                                final paid = await PaymentActionDialogs
                                    .showFullPaymentDialog(
                                  context: context,
                                  member: m,
                                  service: _service,
                                );
                                if (paid != null) {
                                  _applyPaymentLocally(
                                    memberId: m.memberId,
                                    paidAmount: paid,
                                  );
                                }
                              },
                      ),
                      // زر سداد جزئي
                      ElevatedButton.icon(
                        style: _partialPaymentStyle,
                        icon: const Icon(Icons.payments_outlined, size: 14),
                        label: const Text('سداد جزئي'),
                        onPressed: m.carriedOver <= 0
                            ? null
                            : () async {
                                final paid = await PaymentActionDialogs
                                    .showPartialPaymentDialog(
                                  context: context,
                                  member: m,
                                  service: _service,
                                );
                                if (paid != null) {
                                  _applyPaymentLocally(
                                    memberId: m.memberId,
                                    paidAmount: paid,
                                  );
                                }
                              },
                      ),
                      // زر تعديل المرحل
                      OutlinedButton.icon(
                        style: _editCarriedStyle,
                        icon: const Icon(Icons.edit_note, size: 14),
                        label: const Text('تعديل المرحل'),
                        onPressed: () async {
                          final newCarried = await PaymentActionDialogs
                              .showEditCarriedOverDialog(
                            context: context,
                            member: m,
                            service: _service,
                          );
                          if (newCarried != null) {
                            _applyCarriedOverEditLocally(
                              memberId: m.memberId,
                              newCarriedOver: newCarried,
                            );
                          }
                        },
                      ),
                      // زر السجل
                      IconButton(
                        icon: const Icon(Icons.history_rounded, size: 20),
                        tooltip: 'سجل المدفوعات',
                        color: Colors.grey.shade700,
                        onPressed: () async {
                          final reverted = await PaymentActionDialogs
                              .showPaymentHistoryDialog(
                            context: context,
                            member: m,
                            service: _service,
                          );
                          if (reverted != null) {
                            _applyRevertPaymentLocally(
                              memberId: m.memberId,
                              revertedAmount: reverted,
                            );
                          }
                        },
                      ),
                    ],
                  ),
              ],
            );
          }).toList(),
        ),
      ],
    );
  }
}
