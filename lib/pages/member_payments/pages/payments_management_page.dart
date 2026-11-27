import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../utils/background_scaffold.dart';
import '../../../../utils/button_utils.dart';
import '../../../../utils/database.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/snackbar_utils.dart';
import '../../../../core/widgets/column_visibility_button.dart';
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
    if (_searchQuery.trim().isEmpty) return _members;
    final q = _searchQuery.trim().toLowerCase();
    return _members.where((m) {
      return m.name.toLowerCase().contains(q) ||
          m.rank.toLowerCase().contains(q);
    }).toList();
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
                        _buildTopCardsGrid(),
                        const SizedBox(height: 16),
                        _buildSearchBarAndActions(),
                        const SizedBox(height: 16),
                        _buildMembersDataTable(),
                        const SizedBox(height: 32),
                        Center(
                          child: createButton(
                            text: 'رجوع للرئيسية',
                            onPressed: () => context.go('/main'),
                            bgColor: Colors.red[700]!,
                            icon: Icons.arrow_back,
                            iconColor: Colors.white,
                            width: 220,
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  /// ملخص البطاقات المنفصلة بالأرقام
  Widget _buildTopCardsGrid() {
    return Wrap(
      spacing: 12,
      runSpacing: 10,
      alignment: WrapAlignment.center,
      children: [
        _buildMetricBox(
          title: 'إجمالي المرحل غير المسدد',
          value: _balance.unpaidCarriedOver,
          color: Colors.deepOrange,
          icon: Icons.pending_actions_rounded,
        ),
        _buildMetricBox(
          title: 'المتحصلات النقدية (هذا الشهر)',
          value: _balance.collectedPayments,
          color: Colors.green,
          icon: Icons.payments_rounded,
        ),
        _buildMetricBox(
          title: 'استهلاك الشهر الحالي',
          value: _balance.actualConsumption,
          color: Colors.indigo,
          icon: Icons.restaurant_rounded,
        ),
        _buildMetricBox(
          title: 'المخزون المتبقي بالمخزن',
          value: _balance.remainingInventory,
          color: Colors.purple,
          icon: Icons.inventory_2_rounded,
        ),
        _buildMetricBox(
          title: 'صافي النقدية الموجودة',
          value: _balance.availableCash,
          color: _balance.availableCash < 0 ? Colors.red : Colors.teal,
          icon: Icons.account_balance_wallet_rounded,
        ),
        _buildMetricBox(
          title: 'إجمالي المساهمات التأسيسية',
          value: _balance.totalContributions,
          color: Colors.blueGrey,
          icon: Icons.account_balance_rounded,
        ),
      ],
    );
  }

  Widget _buildMetricBox({
    required String title,
    required double value,
    required MaterialColor color,
    required IconData icon,
  }) {
    return Container(
      constraints: const BoxConstraints(minWidth: 160),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.shade200, width: 1.5),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2)),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: color.shade800),
              const SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: color.shade900,
                  fontFamily: 'Cairo',
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${value.toAppString()} ج.م',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: color.shade900,
              fontFamily: 'Cairo',
            ),
          ),
        ],
      ),
    );
  }

  /// شريط البحث وزر رصيد أول الشهر
  Widget _buildSearchBarAndActions() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Wrap(
          spacing: 12,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            SizedBox(
              width: 300,
              child: TextField(
                onChanged: (val) => setState(() => _searchQuery = val),
                decoration: InputDecoration(
                  hintText: 'بحث باسم المشترك أو الرتبة...',
                  prefixIcon: const Icon(Icons.search),
                  isDense: true,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                  filled: true,
                  fillColor: Colors.grey.shade50,
                ),
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.teal[800],
                    side: BorderSide(color: Colors.teal.shade300),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
                const SizedBox(width: 8),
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
    );
  }

  /// جدول عرض المشتركين وإجراءات السداد
  Widget _buildMembersDataTable() {
    final list = _filteredMembers;
    if (list.isEmpty) {
      return const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(32.0),
            child: Text(
              'لا يوجد مشتركين مطابقين للبحث',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ColumnVisibilityButton(
                columns: _tableColumns,
                visibleColumns: _visibleColumns,
                onColumnToggled: _onColumnToggled,
                onSelectAll: _onSelectAllColumns,
                onResetDefaults: _onResetDefaultColumns,
              ),
              Text(
                'عدد المشتركين: ${list.length}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  fontFamily: 'Cairo',
                ),
              ),
            ],
          ),
        ),
        Center(
          child: Card(
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            clipBehavior: Clip.antiAlias,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor: WidgetStateProperty.all(const Color(0xFF1E4C54)),
                headingTextStyle: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Cairo',
                  fontSize: 13,
                ),
                columnSpacing: 16,
                horizontalMargin: 16,
                columns: [
                  if (_visibleColumns['serial'] ?? true)
                    const DataColumn(label: Text('م')),
                  if (_visibleColumns['rank'] ?? true)
                    const DataColumn(label: Text('الرتبة')),
                  if (_visibleColumns['name'] ?? true)
                    const DataColumn(label: Text('الاسم')),
                  if (_visibleColumns['consumption'] ?? true)
                    const DataColumn(label: Text('استهلاك الشهر')),
                  if (_visibleColumns['carried_over'] ?? true)
                    const DataColumn(label: Text('المرحل')),
                  if (_visibleColumns['total_due'] ?? true)
                    const DataColumn(label: Text('إجمالي المطلوب')),
                  if (_visibleColumns['paid'] ?? true)
                    const DataColumn(label: Text('المسدد هذا الشهر')),
                  if (_visibleColumns['actions'] ?? true)
                    const DataColumn(label: Text('إجراءات السداد')),
                ],
                rows: list.asMap().entries.map((entry) {
                  final idx = entry.key + 1;
                  final m = entry.value;
                  final isHighlighted = _highlightedMemberId == m.memberId;

                  return DataRow(
                    color: WidgetStateProperty.resolveWith<Color?>((states) {
                      if (isHighlighted) {
                        return Colors.teal.shade100.withValues(alpha: 0.8);
                      }
                      if (m.carriedOver > 0.01) {
                        return Colors.orange.shade50.withValues(alpha: 0.3);
                      }
                      return null;
                    }),
                    cells: [
                      if (_visibleColumns['serial'] ?? true)
                        DataCell(Center(child: Text('$idx', style: textStyle))),
                      if (_visibleColumns['rank'] ?? true)
                        DataCell(Text(m.rank, style: textStyle)),
                      if (_visibleColumns['name'] ?? true)
                        DataCell(Text(m.name,
                            style: textStyle.copyWith(fontWeight: FontWeight.bold))),
                      if (_visibleColumns['consumption'] ?? true)
                        DataCell(Text(m.currentConsumption.toAppString(),
                            style: textStyle)),
                      if (_visibleColumns['carried_over'] ?? true)
                        DataCell(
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
                        ),
                      if (_visibleColumns['total_due'] ?? true)
                        DataCell(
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
                        ),
                      if (_visibleColumns['paid'] ?? true)
                        DataCell(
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
                        ),
                      if (_visibleColumns['actions'] ?? true)
                        DataCell(
                          Row(
                      mainAxisSize: MainAxisSize.min,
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
                        const SizedBox(width: 6),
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
                        const SizedBox(width: 6),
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
                        const SizedBox(width: 4),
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
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    ),
      ],
    );
  }
}
