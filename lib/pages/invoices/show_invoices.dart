import 'package:flutter/material.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/snackbar_utils.dart';
import '../../theme/app_colors.dart';
import '../../utils/background_scaffold.dart';
import '../../utils/database.dart';
import 'invoice_details_page.dart';

class ShowInvoicesPage extends StatefulWidget {
  final DatabaseManager db;
  final VoidCallback navigateToView;
  final String? backgroundImagePath;
  final bool isArchived;
  final int? archiveKeyId;

  const ShowInvoicesPage({
    super.key,
    required this.db,
    required this.navigateToView,
    this.backgroundImagePath,
    this.isArchived = false,
    this.archiveKeyId,
  });

  @override
  State<ShowInvoicesPage> createState() => _ShowInvoicesPageState();
}

class _ShowInvoicesPageState extends State<ShowInvoicesPage> {
  List<Map<String, dynamic>> _invoices = [];
  List<Map<String, dynamic>> _filteredInvoices = [];
  final TextEditingController _searchController = TextEditingController();
  bool _loading = true;
  bool _isSelectionMode = false;
  bool _merging = false;
  final Set<int> _selectedInvoiceIds = {};

  double get _totalSum => _filteredInvoices.fold<double>(
        0.0,
        (sum, inv) => sum + Formatters.toDouble(inv['total_amount']),
      );

  int get _totalItemsCount => _filteredInvoices.fold<int>(
        0,
        (sum, inv) => sum + (inv['items_count'] as int? ?? 0),
      );

  @override
  void initState() {
    super.initState();
    _fetchInvoices();
    _searchController.addListener(_applyFilter);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchInvoices() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final data = await widget.db.fetchInvoices(
        isArchived: widget.isArchived,
        archiveKeyId: widget.archiveKeyId,
      );
      if (mounted) {
        setState(() {
          _invoices = data;
          _selectedInvoiceIds.removeWhere(
            (id) => !data.any((inv) => inv['invoice_id'] == id),
          );
          _applyFilter();
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        showAppSnackBar(context, 'خطأ أثناء تحميل الفواتير: $e');
      }
    }
  }

  void _applyFilter() {
    if (!mounted) return;
    final query = _searchController.text.trim().toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredInvoices = List.from(_invoices);
      } else {
        _filteredInvoices = _invoices.where((inv) {
          final numStr = (inv['invoice_number'] ?? '').toString().toLowerCase();
          final dateStr = (inv['invoice_date'] ?? '').toString().toLowerCase();
          final notes = (inv['notes'] ?? '').toString().toLowerCase();
          return numStr.contains(query) ||
              dateStr.contains(query) ||
              notes.contains(query);
        }).toList();
      }
    });
  }

  void _openInvoiceDetails(Map<String, dynamic> invoice) async {
    final invoiceId = invoice['invoice_id'] as int;
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => InvoiceDetailsPage(
          db: widget.db,
          invoiceId: invoiceId,
          isArchived: widget.isArchived,
          archiveKeyId: widget.archiveKeyId,
          backgroundImagePath: widget.backgroundImagePath,
        ),
      ),
    );

    if (!mounted) return;
    if (result == true || result == null) {
      _fetchInvoices();
    }
  }

  void _toggleSelectionMode() {
    setState(() {
      _isSelectionMode = !_isSelectionMode;
      if (!_isSelectionMode) {
        _selectedInvoiceIds.clear();
      }
    });
  }

  void _toggleInvoiceSelection(int invoiceId) {
    setState(() {
      if (_selectedInvoiceIds.contains(invoiceId)) {
        _selectedInvoiceIds.remove(invoiceId);
      } else {
        _selectedInvoiceIds.add(invoiceId);
      }
    });
  }

  Future<void> _showMergeDialog() async {
    if (_selectedInvoiceIds.length < 2) return;

    final selectedInvoices = _invoices
        .where((inv) => _selectedInvoiceIds.contains(inv['invoice_id']))
        .toList();
    if (selectedInvoices.length < 2) return;

    int? targetInvoiceId = selectedInvoices.first['invoice_id'] as int;
    final notesController = TextEditingController();

    final double mergedTotal = selectedInvoices.fold<double>(
      0.0,
      (sum, inv) => sum + Formatters.toDouble(inv['total_amount']),
    );
    final int mergedItems = selectedInvoices.fold<int>(
      0,
      (sum, inv) => sum + (inv['items_count'] as int? ?? 0),
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final sem = context.appColors;
          return Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.merge_type_rounded,
                        color: AppColors.primary),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'دمج الفواتير المحددة',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 440,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: sem.surfaceSubtle,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: sem.border),
                        ),
                        child: Text(
                          'سيتم دمج ${selectedInvoices.length} فواتير ($mergedItems صنف) بإجمالي ${Formatters.toAppString(mergedTotal)} ج.م، وإعادة ترقيم الفواتير تلقائياً.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: sem.textPrimary,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'اختر الفاتورة الهدف:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                          color: sem.textPrimary,
                          fontFamily: 'Cairo',
                        ),
                      ),
                      const SizedBox(height: 6),
                      RadioGroup<int?>(
                        groupValue: targetInvoiceId,
                        onChanged: (val) =>
                            setDialogState(() => targetInvoiceId = val),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final inv in selectedInvoices)
                              RadioListTile<int?>(
                                value: inv['invoice_id'] as int,
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  inv['invoice_number']?.toString() ??
                                      'فاتورة #${inv['invoice_id']}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13.5,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                                subtitle: Text(
                                  '${inv['items_count'] ?? 0} أصناف • ${Formatters.toAppString(Formatters.toDouble(inv['total_amount']))} ج.م',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                              ),
                            const RadioListTile<int?>(
                              value: null,
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                'إنشاء فاتورة جديدة مجمّعة',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13.5,
                                  color: AppColors.primary,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                              subtitle: Text(
                                'نقل جميع الأصناف إلى فاتورة جديدة بتاريخ اليوم',
                                style: TextStyle(
                                    fontSize: 12, fontFamily: 'Cairo'),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: notesController,
                        decoration: const InputDecoration(
                          labelText: 'ملاحظات الفاتورة المدمجة (اختياري)',
                          hintText:
                              'اتركه فارغاً لدمج الملاحظات الحالية تلقائياً',
                        ),
                        maxLines: 2,
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('إلغاء'),
                ),
                FilledButton.icon(
                  onPressed: () => Navigator.pop(ctx, true),
                  icon: const Icon(Icons.merge_type_rounded, size: 18),
                  label: const Text('تأكيد الدمج'),
                ),
              ],
            ),
          );
        },
      ),
    );

    final notesText = notesController.text;
    notesController.dispose();

    if (confirmed == true && mounted) {
      setState(() => _merging = true);
      try {
        await widget.db.mergeInvoices(
          sourceInvoiceIds: _selectedInvoiceIds.toList(),
          targetInvoiceId: targetInvoiceId,
          mergedNotes: notesText,
        );
        if (mounted) {
          setState(() {
            _merging = false;
            _isSelectionMode = false;
            _selectedInvoiceIds.clear();
          });
          showAppSnackBar(
              context, 'تم دمج الفواتير وتحديث التسلسل بنجاح');
          await _fetchInvoices();
        }
      } catch (e) {
        if (mounted) {
          setState(() => _merging = false);
          showAppSnackBar(context, 'تعذر دمج الفواتير: $e');
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final canMerge = !widget.isArchived && _invoices.length >= 2;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) return;
        if (_isSelectionMode) {
          _toggleSelectionMode();
          return;
        }
        widget.navigateToView();
      },
      child: BackgroundScaffold(
        title: widget.isArchived ? 'فواتير الفترة المؤرشفة' : 'فواتير المشتريات',
        backgroundImagePath: widget.backgroundImagePath,
        onBack: widget.navigateToView,
        actions: [
          if (canMerge)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: FilledButton.icon(
                onPressed: _merging ? null : _toggleSelectionMode,
                style: FilledButton.styleFrom(
                  backgroundColor:
                      _isSelectionMode ? AppColors.danger : AppColors.primary,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  minimumSize: const Size(0, 36),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: Icon(
                  _isSelectionMode
                      ? Icons.close_rounded
                      : Icons.merge_type_rounded,
                  size: 18,
                ),
                label: Text(
                  _isSelectionMode ? 'إلغاء التحديد' : 'دمج فواتير',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ),
        ],
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            children: [
              _buildSummaryHeader(),
              _buildSearchBar(),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _filteredInvoices.isEmpty
                        ? _buildEmptyState()
                        : _buildInvoicesList(),
              ),
              if (_isSelectionMode) _buildMergeActionBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMergeActionBar() {
    final sem = context.appColors;
    final allSelected = _filteredInvoices.isNotEmpty &&
        _filteredInvoices.every(
            (inv) => _selectedInvoiceIds.contains(inv['invoice_id']));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: sem.surfaceCard,
        border: Border(top: BorderSide(color: sem.border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            TextButton.icon(
              onPressed: () {
                setState(() {
                  if (allSelected) {
                    _selectedInvoiceIds.clear();
                  } else {
                    _selectedInvoiceIds.addAll(
                      _filteredInvoices.map((e) => e['invoice_id'] as int),
                    );
                  }
                });
              },
              icon: Icon(
                allSelected ? Icons.deselect : Icons.select_all_rounded,
                size: 18,
              ),
              label: Text(allSelected ? 'إلغاء الكل' : 'تحديد الكل'),
            ),
            const Spacer(),
            FilledButton.icon(
              onPressed: (_selectedInvoiceIds.length >= 2 && !_merging)
                  ? _showMergeDialog
                  : null,
              icon: _merging
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.merge_type_rounded, size: 18),
              label: Text('دمج (${_selectedInvoiceIds.length})'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryHeader() {
    final sem = context.appColors;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: sem.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: sem.border),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceAround,
        runAlignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 10,
        children: [
          _buildSummaryItem(
            title: 'إجمالي الفواتير',
            value: '${_filteredInvoices.length}',
            icon: Icons.receipt_long,
            color: AppColors.primary,
          ),
          _buildSummaryItem(
            title: 'إجمالي الأصناف',
            value: '$_totalItemsCount',
            icon: Icons.inventory_2_outlined,
            color: AppColors.secondary,
          ),
          _buildSummaryItem(
            title: 'إجمالي المشتريات',
            value: '${Formatters.toAppString(_totalSum)} ج.م',
            icon: Icons.monetization_on_outlined,
            color: AppColors.success,
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryItem({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    final sem = context.appColors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: TextStyle(
                color: sem.textMuted,
                fontSize: 12,
                fontFamily: 'Cairo',
              ),
            ),
            Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 15,
                fontWeight: FontWeight.bold,
                fontFamily: 'Cairo',
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSearchBar() {
    final sem = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 6.0),
      child: TextField(
        controller: _searchController,
        style: TextStyle(color: sem.textPrimary, fontFamily: 'Cairo'),
        decoration: InputDecoration(
          hintText: 'بحث برقم الفاتورة أو التاريخ...',
          hintStyle: TextStyle(color: sem.textMuted, fontFamily: 'Cairo'),
          prefixIcon: Icon(Icons.search, color: sem.textMuted),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: Icon(Icons.clear, color: sem.textMuted),
                  onPressed: () => _searchController.clear(),
                )
              : null,
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final sem = context.appColors;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.receipt_outlined, size: 64, color: sem.textMuted),
          const SizedBox(height: 12),
          Text(
            'لا توجد فواتير مشتريات مسجلة',
            style: TextStyle(
              color: sem.textMuted,
              fontSize: 18,
              fontWeight: FontWeight.bold,
              fontFamily: 'Cairo',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInvoicesList() {
    final sem = context.appColors;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
      itemCount: _filteredInvoices.length,
      itemBuilder: (context, index) {
        final inv = _filteredInvoices[index];
        final invoiceId = inv['invoice_id'] as int;
        final invoiceNumber = inv['invoice_number'] ?? 'فاتورة #$invoiceId';
        final createdAt = inv['created_at'] ?? inv['invoice_date'] ?? '';
        final totalAmount = Formatters.toDouble(inv['total_amount']);
        final itemsCount = inv['items_count'] ?? 0;
        final notes = inv['notes'] as String?;
        final isSelected = _selectedInvoiceIds.contains(invoiceId);

        return Card(
          margin: const EdgeInsets.symmetric(vertical: 6.0),
          color: sem.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: isSelected ? AppColors.primary : sem.border,
              width: isSelected ? 1.8 : 1,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: _isSelectionMode
                ? () => _toggleInvoiceSelection(invoiceId)
                : () => _openInvoiceDetails(inv),
            onLongPress: (!widget.isArchived && !_isSelectionMode)
                ? () {
                    setState(() {
                      _isSelectionMode = true;
                      _selectedInvoiceIds.add(invoiceId);
                    });
                  }
                : null,
            child: Padding(
              padding: const EdgeInsets.all(14.0),
              child: Row(
                children: [
                  if (_isSelectionMode) ...[
                    Checkbox(
                      value: isSelected,
                      onChanged: (_) => _toggleInvoiceSelection(invoiceId),
                    ),
                    const SizedBox(width: 4),
                  ],
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.receipt_long,
                      color: AppColors.primary,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Text(
                              invoiceNumber,
                              style: TextStyle(
                                color: sem.textPrimary,
                                fontSize: 15.5,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Cairo',
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.success.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${Formatters.toAppString(totalAmount)} ج.م',
                                style: TextStyle(
                                  color: sem.success,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (createdAt.isNotEmpty)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.access_time,
                                      size: 14, color: sem.textMuted),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      createdAt,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: sem.textMuted,
                                        fontSize: 12,
                                        fontFamily: 'Cairo',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.format_list_numbered,
                                    size: 14, color: sem.textMuted),
                                const SizedBox(width: 4),
                                Text(
                                  '$itemsCount أصناف',
                                  style: TextStyle(
                                    color: sem.textMuted,
                                    fontSize: 12,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        if (notes != null && notes.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            notes,
                            style: TextStyle(
                              color: sem.textMuted,
                              fontSize: 11.5,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (!_isSelectionMode) ...[
                    const SizedBox(width: 8),
                    Icon(Icons.arrow_forward_ios,
                        color: sem.textMuted, size: 16),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
