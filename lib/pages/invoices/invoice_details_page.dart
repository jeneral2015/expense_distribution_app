import 'package:flutter/material.dart';
import '../../utils/database.dart';
import '../../utils/background_scaffold.dart';
import '../../utils/excel_export.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/snackbar_utils.dart';
import '../../core/widgets/column_visibility_button.dart';
import '../../core/widgets/app_modern_table.dart';

class InvoiceDetailsPage extends StatefulWidget {
  final DatabaseManager db;
  final int invoiceId;
  final bool isArchived;
  final int? archiveKeyId;
  final String? backgroundImagePath;

  const InvoiceDetailsPage({
    super.key,
    required this.db,
    required this.invoiceId,
    this.isArchived = false,
    this.archiveKeyId,
    this.backgroundImagePath,
  });

  @override
  State<InvoiceDetailsPage> createState() => _InvoiceDetailsPageState();
}

class _InvoiceDetailsPageState extends State<InvoiceDetailsPage> {
  Map<String, dynamic>? _invoiceData;
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _filteredItems = [];
  final TextEditingController _searchController = TextEditingController();
  bool _loading = true;

  static const Map<String, String> _tableColumns = {
    'serial': 'مسلسل',
    'item_name': 'اسم الصنف',
    'unit': 'الوحدة',
    'quantity': 'الكمية',
    'unit_price': 'سعر الوحدة',
    'total_price': 'الإجمالي',
    'category': 'التصنيف',
    'created_at': 'وقت الإدخال',
    'actions': 'الإجراءات',
  };

  late Map<String, bool> _visibleColumns;

  @override
  void initState() {
    super.initState();
    _visibleColumns = Map.fromIterable(_tableColumns.keys, value: (_) => true);
    _loadColumnSettings();
    _fetchDetails();
    _searchController.addListener(_applyFilter);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadColumnSettings() async {
    final saved = await widget.db.getTableColumnSettings('invoice_details_cols');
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
    widget.db.saveTableColumnSettings('invoice_details_cols', _visibleColumns);
  }

  void _onSelectAllColumns() {
    setState(() {
      for (final k in _tableColumns.keys) {
        _visibleColumns[k] = true;
      }
    });
    widget.db.saveTableColumnSettings('invoice_details_cols', _visibleColumns);
  }

  void _onResetDefaultColumns() {
    setState(() {
      for (final k in _tableColumns.keys) {
        _visibleColumns[k] = true;
      }
    });
    widget.db.saveTableColumnSettings('invoice_details_cols', _visibleColumns);
  }

  Future<void> _fetchDetails() async {
    setState(() => _loading = true);
    try {
      final db = widget.db.database;
      if (db == null) return;

      final table = widget.isArchived ? 'purchase_invoices_archive' : 'purchase_invoices';
      final whereClause = widget.isArchived && widget.archiveKeyId != null
          ? 'invoice_id = ? AND archive_key_id = ?'
          : 'invoice_id = ?';
      final whereArgs = widget.isArchived && widget.archiveKeyId != null
          ? [widget.invoiceId, widget.archiveKeyId!]
          : [widget.invoiceId];

      final invRows = await db.rawQuery('SELECT * FROM $table WHERE $whereClause LIMIT 1', whereArgs);
      if (invRows.isEmpty) {
        if (mounted) {
          showAppSnackBar(context, 'لم يتم العثور على الفاتورة (قد تكون فارغة وحذفت)');
          Navigator.pop(context, true);
        }
        return;
      }

      final itemsData = await widget.db.fetchInvoiceItems(
        widget.invoiceId,
        isArchived: widget.isArchived,
        archiveKeyId: widget.archiveKeyId,
      );

      if (mounted) {
        setState(() {
          _invoiceData = invRows.first;
          _items = itemsData;
          _applyFilter();
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        showAppSnackBar(context, 'خطأ أثناء جلب تفاصيل الفاتورة: $e');
      }
    }
  }

  void _applyFilter() {
    final query = _searchController.text.trim().toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredItems = List.from(_items);
      } else {
        _filteredItems = _items.where((it) {
          final name = (it['item_name'] ?? '').toString().toLowerCase();
          final unit = (it['unit'] ?? '').toString().toLowerCase();
          return name.contains(query) || unit.contains(query);
        }).toList();
      }
    });
  }

  String _getCategoryName(Map<String, dynamic> item) {
    final isMisc = (item['is_miscellaneous'] == 1);
    final isDrink = (item['is_drink'] == 1);
    if (isMisc) return 'نثريات';
    if (isDrink) return 'مشروبات';
    return 'مخزني';
  }

  Color _getCategoryColor(Map<String, dynamic> item) {
    final isMisc = (item['is_miscellaneous'] == 1);
    final isDrink = (item['is_drink'] == 1);
    if (isMisc) return Colors.orangeAccent;
    if (isDrink) return Colors.lightBlueAccent;
    return Colors.greenAccent;
  }

  Future<void> _exportToExcel() async {
    if (_items.isEmpty) {
      showAppSnackBar(context, 'لا توجد بنود لتصديرها');
      return;
    }

    final invoiceNum = _invoiceData?['invoice_number'] ?? 'فاتورة #${widget.invoiceId}';
    final title = 'تفاصيل_$invoiceNum';

    final columns = [
      'مسلسل',
      'اسم الصنف',
      'الوحدة',
      'الكمية',
      'سعر الوحدة',
      'الإجمالي',
      'التصنيف',
      'تاريخ ووقت الإدخال',
    ];

    final rows = _items.asMap().entries.map((entry) {
      final idx = entry.key + 1;
      final it = entry.value;
      return [
        idx.toString(),
        (it['item_name'] ?? '').toString(),
        (it['unit'] ?? '').toString(),
        Formatters.toAppString(Formatters.toDouble(it['quantity'])),
        Formatters.toAppString(Formatters.toDouble(it['unit_price'])),
        Formatters.toAppString(Formatters.toDouble(it['total_price'])),
        _getCategoryName(it),
        (it['created_at'] ?? '').toString(),
      ];
    }).toList();

    final extraInfo = {
      'رقم الفاتورة': invoiceNum.toString(),
      'تاريخ الفاتورة': _invoiceData?['invoice_date']?.toString() ?? '',
      'توقيت الإنشاء': _invoiceData?['created_at']?.toString() ?? '',
      'إجمالي الفاتورة':
          '${Formatters.toAppString(Formatters.toDouble(_invoiceData?['total_amount']))} ج.م',
      'عدد البنود': '${_items.length}',
    };

    await exportReportToExcel(
      context: context,
      reportTitle: title,
      columns: columns,
      rows: rows,
      extraInfo: extraInfo,
    );
  }

  Future<void> _showMoveItemDialog(Map<String, dynamic> item) async {
    if (widget.isArchived) {
      showAppSnackBar(context, 'لا يمكن نقل الأصناف في الفترات المؤرشفة');
      return;
    }

    final allInvoices = await widget.db.fetchInvoices();
    final otherInvoices = allInvoices.where((inv) => inv['invoice_id'] != widget.invoiceId).toList();

    int moveOption = 0; // 0 = Existing, 1 = New
    int? selectedTargetId = otherInvoices.isNotEmpty ? otherInvoices.first['invoice_id'] as int : null;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: AlertDialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                title: Text(
                  'نقل الصنف: ${item['item_name']}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Cairo', fontSize: 18),
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'الكمية: ${Formatters.toAppString(Formatters.toDouble(item['quantity']))} ${item['unit'] ?? ''} - الإجمالي: ${Formatters.toAppString(Formatters.toDouble(item['total_price']))} ج.م',
                        style: TextStyle(fontSize: 13, color: Colors.grey.shade700, fontFamily: 'Cairo'),
                      ),
                      const SizedBox(height: 16),
                      RadioListTile<int>(
                        value: 0,
                        groupValue: moveOption,
                        title: const Text('نقل إلى فاتورة موجودة', style: TextStyle(fontFamily: 'Cairo')),
                        onChanged: (val) {
                          setDialogState(() => moveOption = val ?? 0);
                        },
                      ),
                      if (moveOption == 0) ...[
                        if (otherInvoices.isEmpty)
                          const Padding(
                            padding: EdgeInsets.only(right: 32.0, bottom: 8.0),
                            child: Text(
                              'لا توجد فواتير أخرى حالياً، يرجى اختيار إنشاء فاتورة جديدة.',
                              style: TextStyle(color: Colors.red, fontSize: 12, fontFamily: 'Cairo'),
                            ),
                          )
                        else
                          Padding(
                            padding: const EdgeInsets.only(right: 32.0, bottom: 8.0),
                            child: DropdownButtonFormField<int>(
                              value: selectedTargetId,
                              isExpanded: true,
                              items: otherInvoices.map((inv) {
                                final numStr = inv['invoice_number'] ?? '#${inv['invoice_id']}';
                                final dateStr = inv['invoice_date'] ?? '';
                                final total = Formatters.toAppString(Formatters.toDouble(inv['total_amount']));
                                return DropdownMenuItem<int>(
                                  value: inv['invoice_id'] as int,
                                  child: Text(
                                    '$numStr ($dateStr) - $total ج.م',
                                    style: const TextStyle(fontSize: 13, fontFamily: 'Cairo'),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) {
                                setDialogState(() => selectedTargetId = val);
                              },
                              decoration: const InputDecoration(
                                labelText: 'اختر الفاتورة المستهدفة',
                                border: OutlineInputBorder(),
                                contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              ),
                            ),
                          ),
                      ],
                      RadioListTile<int>(
                        value: 1,
                        groupValue: moveOption,
                        title: const Text('إنشاء فاتورة جديدة ونقل الصنف إليها', style: TextStyle(fontFamily: 'Cairo')),
                        onChanged: (val) {
                          setDialogState(() => moveOption = val ?? 1);
                        },
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'ملاحظة: إذا كانت هذه الفاتورة الحالية تحتوي على هذا الصنف فقط، فسيتم حذفها تلقائياً بعد النقل.',
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade600, fontFamily: 'Cairo'),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green[700],
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      if (moveOption == 0 && (selectedTargetId == null || otherInvoices.isEmpty)) {
                        return;
                      }
                      Navigator.pop(ctx, true);
                    },
                    child: const Text('تأكيد النقل', style: TextStyle(fontFamily: 'Cairo')),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (confirmed != true) return;

    try {
      final itemId = item['invoice_item_id'] as int;
      if (moveOption == 0 && selectedTargetId != null) {
        await widget.db.moveInvoiceItem(
          invoiceItemId: itemId,
          targetInvoiceId: selectedTargetId!,
        );
        showAppSnackBar(context, 'تم نقل الصنف بنجاح!');
      } else if (moveOption == 1) {
        await widget.db.createInvoiceFromItem(invoiceItemId: itemId);
        showAppSnackBar(context, 'تم إنشاء فاتورة جديدة ونقل الصنف إليها بنجاح!');
      }

      await _fetchDetails();
    } catch (e) {
      showAppSnackBar(context, 'حدث خطأ أثناء نقل الصنف: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final invoiceNumber = _invoiceData?['invoice_number'] ?? 'فاتورة #${widget.invoiceId}';

    return BackgroundScaffold(
      title: invoiceNumber,
      backgroundImagePath: widget.backgroundImagePath,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  _buildInvoiceHeaderCard(),
                  _buildControlsRow(),
                  Expanded(
                    child: _filteredItems.isEmpty
                        ? const Center(
                            child: Text(
                              'لا توجد بنود مطابقة في الفاتورة',
                              style: TextStyle(color: Colors.white70, fontSize: 16, fontFamily: 'Cairo'),
                            ),
                          )
                        : _buildItemsTable(),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildInvoiceHeaderCard() {
    final invoiceNumber = _invoiceData?['invoice_number'] ?? 'فاتورة #${widget.invoiceId}';
    final createdAt = _invoiceData?['created_at'] ?? _invoiceData?['invoice_date'] ?? '';
    final totalAmount = Formatters.toDouble(_invoiceData?['total_amount']);
    final itemsCount = _items.length;
    final notes = _invoiceData?['notes'] as String?;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                invoiceNumber,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Cairo',
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.green[700]!,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.3),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  '${Formatters.toAppString(totalAmount)} ج.م',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.access_time_rounded, size: 16, color: Colors.amberAccent),
                  const SizedBox(width: 6),
                  Text(
                    'تاريخ ووقت التحرير: $createdAt',
                    style: const TextStyle(color: Colors.white70, fontSize: 13, fontFamily: 'Cairo'),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.inventory_2_outlined, size: 16, color: Colors.lightBlueAccent),
                  const SizedBox(width: 6),
                  Text(
                    'عدد الأصناف: $itemsCount',
                    style: const TextStyle(color: Colors.white70, fontSize: 13, fontFamily: 'Cairo'),
                  ),
                ],
              ),
            ],
          ),
          if (notes != null && notes.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'ملاحظات: $notes',
              style: const TextStyle(color: Colors.white54, fontSize: 12, fontFamily: 'Cairo'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildControlsRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchController,
              style: const TextStyle(color: Colors.white, fontFamily: 'Cairo'),
              decoration: InputDecoration(
                hintText: 'بحث في أصناف الفاتورة...',
                hintStyle: const TextStyle(color: Colors.white54, fontFamily: 'Cairo'),
                prefixIcon: const Icon(Icons.search, color: Colors.white70, size: 20),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, color: Colors.white70, size: 18),
                        onPressed: () => _searchController.clear(),
                      )
                    : null,
                filled: true,
                fillColor: Colors.black.withValues(alpha: 0.55),
                contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Colors.greenAccent),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          ColumnVisibilityButton(
            columns: _tableColumns,
            visibleColumns: _visibleColumns,
            onColumnToggled: _onColumnToggled,
            onSelectAll: _onSelectAllColumns,
            onResetDefaults: _onResetDefaultColumns,
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            style: IconButton.styleFrom(
              backgroundColor: Colors.blue[700],
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            tooltip: 'تصدير إلى Excel',
            icon: const Icon(Icons.download, color: Colors.white, size: 20),
            onPressed: _exportToExcel,
          ),
        ],
      ),
    );
  }

  Widget _buildItemsTable() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
      child: AppModernTable(
        margin: EdgeInsets.zero,
        columns: [
          if (_visibleColumns['serial'] ?? true)
            AppTableColumn.text(text: 'مسلسل', width: 55),
          if (_visibleColumns['item_name'] ?? true)
            AppTableColumn.text(
                text: 'اسم الصنف',
                width: 180,
                alignment: Alignment.centerRight),
          if (_visibleColumns['unit'] ?? true)
            AppTableColumn.text(text: 'الوحدة', width: 80),
          if (_visibleColumns['quantity'] ?? true)
            AppTableColumn.text(text: 'الكمية', width: 90),
          if (_visibleColumns['unit_price'] ?? true)
            AppTableColumn.text(text: 'سعر الوحدة', width: 100),
          if (_visibleColumns['total_price'] ?? true)
            AppTableColumn.text(text: 'الإجمالي', width: 115),
          if (_visibleColumns['category'] ?? true)
            AppTableColumn.text(text: 'التصنيف', width: 110),
          if (_visibleColumns['created_at'] ?? true)
            AppTableColumn.text(text: 'وقت الإدخال', width: 130),
          if (_visibleColumns['actions'] ?? true)
            AppTableColumn.text(text: 'الإجراءات', width: 90),
        ],
        rows: _filteredItems.asMap().entries.map((entry) {
          final idx = entry.key + 1;
          final it = entry.value;
          final qty = Formatters.toDouble(it['quantity']);
          final unitPrice = Formatters.toDouble(it['unit_price']);
          final total = Formatters.toDouble(it['total_price']);
          final category = _getCategoryName(it);
          final categoryColor = _getCategoryColor(it);
          final createdAt = (it['created_at'] ?? '').toString();

          return AppTableRow(
            cells: [
              if (_visibleColumns['serial'] ?? true)
                Text('$idx',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                        fontSize: 13)),
              if (_visibleColumns['item_name'] ?? true)
                Text(
                  it['item_name'] ?? '',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                      fontSize: 13),
                ),
              if (_visibleColumns['unit'] ?? true)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.blueGrey.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(it['unit'] ?? '-',
                      style: const TextStyle(fontSize: 12, fontFamily: 'Cairo')),
                ),
              if (_visibleColumns['quantity'] ?? true)
                Text(Formatters.toAppString(qty),
                    style: const TextStyle(fontFamily: 'Cairo', fontSize: 13)),
              if (_visibleColumns['unit_price'] ?? true)
                Text(Formatters.toAppString(unitPrice),
                    style: const TextStyle(fontFamily: 'Cairo', fontSize: 13)),
              if (_visibleColumns['total_price'] ?? true)
                Text(
                  '${Formatters.toAppString(total)} ج.م',
                  style: TextStyle(
                      color: Colors.teal[800],
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                      fontSize: 13),
                ),
              if (_visibleColumns['category'] ?? true)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: categoryColor.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                        color: categoryColor.withOpacity(0.4)),
                  ),
                  child: Text(
                    category,
                    style: TextStyle(
                        color: categoryColor,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo'),
                  ),
                ),
              if (_visibleColumns['created_at'] ?? true)
                Text(
                  createdAt,
                  style: const TextStyle(fontSize: 12, fontFamily: 'Cairo'),
                ),
              if (_visibleColumns['actions'] ?? true)
                widget.isArchived
                    ? const Text('-')
                    : IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: const Icon(Icons.drive_file_move_outlined,
                            color: Colors.orange, size: 20),
                        tooltip: 'نقل إلى فاتورة أخرى',
                        onPressed: () => _showMoveItemDialog(it),
                      ),
            ],
          );
        }).toList(),
      ),
    );
  }
}
