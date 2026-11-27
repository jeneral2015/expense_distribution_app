import 'package:flutter/material.dart';
import '../../utils/database.dart';
import '../../utils/background_scaffold.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/snackbar_utils.dart';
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
    setState(() => _loading = true);
    try {
      final data = await widget.db.fetchInvoices(
        isArchived: widget.isArchived,
        archiveKeyId: widget.archiveKeyId,
      );
      if (mounted) {
        setState(() {
          _invoices = data;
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

    if (result == true || result == null) {
      _fetchInvoices();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) return;
        widget.navigateToView();
      },
      child: BackgroundScaffold(
        title: widget.isArchived ? 'فواتير الفترة المؤرشفة' : 'فواتير المشتريات',
        backgroundImagePath: widget.backgroundImagePath,
        onBack: widget.navigateToView,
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryHeader() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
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
            color: Colors.amberAccent,
          ),
          _buildSummaryItem(
            title: 'إجمالي الأصناف',
            value: '$_totalItemsCount',
            icon: Icons.inventory_2_outlined,
            color: Colors.lightBlueAccent,
          ),
          _buildSummaryItem(
            title: 'إجمالي المشتريات',
            value: '${Formatters.toAppString(_totalSum)} ج.م',
            icon: Icons.monetization_on_outlined,
            color: Colors.greenAccent,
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
              style: const TextStyle(
                color: Colors.white70,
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 6.0),
      child: TextField(
        controller: _searchController,
        style: const TextStyle(color: Colors.white, fontFamily: 'Cairo'),
        decoration: InputDecoration(
          hintText: 'بحث برقم الفاتورة أو التاريخ...',
          hintStyle: const TextStyle(color: Colors.white54, fontFamily: 'Cairo'),
          prefixIcon: const Icon(Icons.search, color: Colors.white70),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear, color: Colors.white70),
                  onPressed: () => _searchController.clear(),
                )
              : null,
          filled: true,
          fillColor: Colors.black.withValues(alpha: 0.55),
          contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.greenAccent, width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.receipt_outlined, size: 64, color: Colors.white.withValues(alpha: 0.4)),
          const SizedBox(height: 12),
          const Text(
            'لا توجد فواتير مشتريات مسجلة',
            style: TextStyle(
              color: Colors.white70,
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
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
      itemCount: _filteredInvoices.length,
      itemBuilder: (context, index) {
        final inv = _filteredInvoices[index];
        final invoiceNumber = inv['invoice_number'] ?? 'فاتورة #${inv['invoice_id']}';
        final createdAt = inv['created_at'] ?? inv['invoice_date'] ?? '';
        final totalAmount = Formatters.toDouble(inv['total_amount']);
        final itemsCount = inv['items_count'] ?? 0;
        final notes = inv['notes'] as String?;

        return Card(
          margin: const EdgeInsets.symmetric(vertical: 6.0),
          elevation: 3,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          color: Colors.black.withValues(alpha: 0.72),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _openInvoiceDetails(inv),
            child: Padding(
              padding: const EdgeInsets.all(14.0),
              child: Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: Colors.green[700]!.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.greenAccent.withValues(alpha: 0.3)),
                    ),
                    child: const Icon(
                      Icons.receipt_long,
                      color: Colors.greenAccent,
                      size: 28,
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
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Cairo',
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.green[700]!,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${Formatters.toAppString(totalAmount)} ج.م',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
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
                                  const Icon(Icons.access_time, size: 14, color: Colors.white60),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      createdAt,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white70,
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
                                const Icon(Icons.format_list_numbered, size: 14, color: Colors.white60),
                                const SizedBox(width: 4),
                                Text(
                                  '$itemsCount أصناف',
                                  style: const TextStyle(
                                    color: Colors.white70,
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
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 11,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward_ios, color: Colors.white38, size: 16),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
