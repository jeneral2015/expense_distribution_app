import 'package:flutter/material.dart';
import '../utils/button_utils.dart';
import '../utils/database.dart';
import '../utils/background_scaffold.dart';
import '../utils/logger.dart';
import '../services/auth_service.dart';
import '../services/subscriber_deletion_service.dart';
import '../core/constants/app_ranks.dart';
import '../core/utils/formatters.dart';
import '../core/utils/snackbar_utils.dart';
import '../core/widgets/column_visibility_button.dart';
import '../core/widgets/app_modern_table.dart';

class ShowSubscribersPage extends StatefulWidget {
  final DatabaseManager db;
  final VoidCallback navigateToView;
  final String backgroundImagePath;

  const ShowSubscribersPage({
    Key? key,
    required this.db,
    required this.navigateToView,
    required this.backgroundImagePath,
  }) : super(key: key);

  @override
  _ShowSubscribersPageState createState() => _ShowSubscribersPageState();
}

class _ShowSubscribersPageState extends State<ShowSubscribersPage>
    with WidgetsBindingObserver {
  List<Map<String, dynamic>> _rows = [];
  Map<String, dynamic>? _selectedRow;
  int? _selectedMemberId;
  Set<int> _selectedMembersForDeletion = {};
  final TextEditingController _rankController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _contributionController = TextEditingController();
  final TextEditingController _totalDueController = TextEditingController();

  static const Map<String, String> _tableColumns = {
    'serial': 'مسلسل',
    'rank': 'الرتبة',
    'name': 'الاسم',
    'contribution': 'مبلغ المساهمة',
    'total_due': 'المبلغ المستحق',
  };

  late Map<String, bool> _visibleColumns;

  @override
  void initState() {
    super.initState();
    _visibleColumns = Map.fromIterable(_tableColumns.keys, value: (_) => true);
    _loadColumnSettings();
    _initializeAndFetchData();
    WidgetsBinding.instance.addObserver(this);
  }

  Future<void> _loadColumnSettings() async {
    final saved = await widget.db.getTableColumnSettings('show_subscribers');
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
    widget.db.saveTableColumnSettings('show_subscribers', _visibleColumns);
  }

  void _onSelectAllColumns() {
    setState(() {
      for (final k in _tableColumns.keys) {
        _visibleColumns[k] = true;
      }
    });
    widget.db.saveTableColumnSettings('show_subscribers', _visibleColumns);
  }

  void _onResetDefaultColumns() {
    setState(() {
      for (final k in _tableColumns.keys) {
        _visibleColumns[k] = true;
      }
    });
    widget.db.saveTableColumnSettings('show_subscribers', _visibleColumns);
  }

  @override
  void dispose() {
    _rankController.dispose();
    _nameController.dispose();
    _contributionController.dispose();
    _totalDueController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      _fetchMembersData();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _fetchMembersData();
  }

  Future<void> _initializeAndFetchData() async {
    try {
      await widget.db.initializeDatabase();
      AppLogger.logInfo('Database initialized successfully');
      await _fetchMembersData();
    } catch (e) {
      AppLogger.logError('Error initializing database: $e');
      _showSnackBar('خطأ في تهيئة قاعدة البيانات: $e');
    }
  }

  Future<void> _fetchMembersData() async {
    try {
      if (widget.db.database == null) {
        AppLogger.logError('Database is not initialized');
        _showSnackBar('قاعدة البيانات غير مهيأة');
        return;
      }

      // استعلام SQL مع ترتيب حسب الرتبة
      final results = await widget.db.fetchAll('''
        SELECT member_id, rank, name, contribution, total_due 
        FROM members 
        ORDER BY ${AppRanks.sqlRankOrder('rank')}
      ''');

      setState(() {
        _rows = results;
      });
      AppLogger.logInfo('Fetched ${_rows.length} members');
    } catch (e) {
      AppLogger.logError('Error fetching members: $e');
      _showSnackBar('حدث خطأ أثناء جلب البيانات: $e');
    }
  }

  void _selectRowForEdit(Map<String, dynamic>? row) {
    setState(() {
      final rowId = row?['member_id'];
      if (_selectedMemberId == rowId) {
        _selectedRow = null;
        _selectedMemberId = null;
      } else {
        _selectedRow = row;
        _selectedMemberId = rowId;
        if (rowId != null) {
          _selectedMembersForDeletion.add(rowId);
        }
      }
      AppLogger.logInfo('Selected Member ID for Edit: $_selectedMemberId');
    });
  }

  void _toggleMemberForDeletion(int memberId) {
    setState(() {
      if (_selectedMembersForDeletion.contains(memberId)) {
        _selectedMembersForDeletion.remove(memberId);
        if (_selectedMemberId == memberId) {
          _selectedRow = null;
          _selectedMemberId = null;
        }
      } else {
        _selectedMembersForDeletion.add(memberId);
        _selectedRow = null;
        _selectedMemberId = null;
      }
      AppLogger.logInfo(
          'Selected Members for Deletion: $_selectedMembersForDeletion');
    });
  }

  void _editMember() {
    if (_selectedMembersForDeletion.length > 1) {
      _showSnackBar('الرجاء اختيار مشترك واحد فقط للتعديل.');
      return;
    }

    if (_selectedMembersForDeletion.length == 1) {
      final memberId = _selectedMembersForDeletion.first;
      final member = _rows.firstWhere((row) => row['member_id'] == memberId,
          orElse: () => {});
      if (member.isNotEmpty) {
        _selectRowForEdit(member);
        _openEditDialog();
        return;
      }
    }

    if (_selectedRow == null) {
      _showSnackBar('يرجى اختيار مشترك للتعديل.');
      return;
    }

    _openEditDialog();
  }

  void _openEditDialog() {
    _rankController.text = _selectedRow!['rank']?.toString() ?? '';
    _nameController.text = _selectedRow!['name']?.toString() ?? '';
    _contributionController.text =
        _selectedRow!['contribution']?.toString() ?? '0';
    _totalDueController.text = _selectedRow!['total_due']?.toString() ?? '0';

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(
          'تعديل بيانات المشترك',
          textDirection: TextDirection.rtl,
          style: TextStyle(),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _rankController,
                decoration: const InputDecoration(
                  labelText: 'الرتبة',
                  labelStyle: TextStyle(),
                  border: OutlineInputBorder(),
                ),
                textDirection: TextDirection.rtl,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'الاسم',
                  labelStyle: TextStyle(),
                  border: OutlineInputBorder(),
                ),
                textDirection: TextDirection.rtl,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _contributionController,
                decoration: const InputDecoration(
                  labelText: 'مبلغ المساهمة',
                  labelStyle: TextStyle(),
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                textDirection: TextDirection.rtl,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _totalDueController,
                decoration: InputDecoration(
                  labelText: 'المبلغ المستحق',
                  labelStyle: const TextStyle(),
                  border: const OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.grey[200],
                ),
                keyboardType: TextInputType.number,
                textDirection: TextDirection.rtl,
                readOnly: true,
                enabled: false,
              ),
            ],
          ),
        ),
        actions: [
          createButton(
            text: 'حفظ',
            onPressed: () => _saveEdit(_selectedMemberId!),
            bgColor: Colors.green[700]!,
            width: 100,
            height: 40,
          ),
          createButton(
            text: 'إلغاء',
            onPressed: () => Navigator.of(context).pop(),
            bgColor: Colors.red[700]!,
            width: 100,
            height: 40,
          ),
        ],
        actionsAlignment: MainAxisAlignment.center,
      ),
    ).then((_) {
      setState(() {});
    });
  }

  void _saveEdit(int memberId) async {
    try {
      final rank = _rankController.text.trim();
      final name = _nameController.text.trim();
      final contribution = double.tryParse(_contributionController.text) ?? 0;

      if (rank.isEmpty || name.isEmpty || contribution < 0) {
        _showSnackBar('يرجى ملء جميع الحقول بشكل صحيح.');
        return;
      }

      if (widget.db.database == null) {
        AppLogger.logError('Database is not initialized for update');
        _showSnackBar('قاعدة البيانات غير مهيأة');
        return;
      }

      await widget.db.database!.update(
        'members',
        {
          'rank': rank,
          'name': name,
          'contribution': contribution,
        },
        where: 'member_id = ?',
        whereArgs: [memberId],
      );

      _showSnackBar('تم تعديل البيانات بنجاح!');
      Navigator.of(context).pop();
      _selectedRow = null;
      _selectedMemberId = null;
      await _fetchMembersData();
    } catch (e) {
      AppLogger.logError('Error updating member: $e');
      _showSnackBar('حدث خطأ أثناء تعديل البيانات: $e');
    }
  }

  double get _totalContributions => _rows.fold<double>(
        0.0,
        (sum, row) => sum + Formatters.toDouble(row['contribution']),
      );

  Future<void> _deleteMember() async {
    if (_selectedMembersForDeletion.isEmpty && _selectedRow == null) {
      _showSnackBar('يرجى اختيار مشترك للحذف.');
      return;
    }

    final membersToDelete = _selectedMembersForDeletion.isNotEmpty
        ? Set<int>.from(_selectedMembersForDeletion)
        : {_selectedMemberId!};

    final selectedRows = _rows
        .where((r) => membersToDelete.contains(r['member_id'] as int))
        .toList();
    final double selectedContributionTotal = selectedRows.fold<double>(
      0.0,
      (sum, r) => sum + Formatters.toDouble(r['contribution']),
    );

    final String confirmationBody;
    if (membersToDelete.length == 1 && selectedRows.isNotEmpty) {
      final row = selectedRows.first;
      final displayName =
          '${row['rank']?.toString() ?? ''} ${row['name']?.toString() ?? ''}'
              .trim();
      confirmationBody =
          'هل أنت متأكد أنك تريد حذف المشترك «$displayName»؟\n\n'
          'سيتم خصم مبلغ مساهمته (${Formatters.toAppString(selectedContributionTotal)} ج.م) من إجمالي المساهمات في التطبيق.';
    } else {
      confirmationBody =
          'هل أنت متأكد أنك تريد حذف ${membersToDelete.length} مشتركين؟\n\n'
          'إجمالي المساهمات التي ستُخصم عند إتمام الحذف: ${Formatters.toAppString(selectedContributionTotal)} ج.م.';
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تأكيد الحذف'),
          content: Text(confirmationBody),
          actions: [
            createButton(
              text: 'نعم',
              onPressed: () => Navigator.of(dialogContext).pop(true),
              bgColor: Colors.green[700]!,
              width: 100,
              height: 40,
            ),
            createButton(
              text: 'لا',
              onPressed: () => Navigator.of(dialogContext).pop(false),
              bgColor: Colors.red[700]!,
              width: 100,
              height: 40,
            ),
          ],
          actionsAlignment: MainAxisAlignment.center,
        ),
      ),
    );

    if (confirmed == true && mounted) {
      await _confirmDeleteMultiple(membersToDelete);
    }
  }

  Future<void> _confirmDeleteMultiple(Set<int> memberIds) async {
    try {
      if (widget.db.database == null) {
        AppLogger.logError('Database is not initialized for deletion');
        showAppSnackBar(context, 'قاعدة البيانات غير مهيأة', isError: true);
        return;
      }

      final service = SubscriberDeletionService(widget.db);
      final result = await service.deleteMembers(memberIds);

      if (!mounted) return;

      setState(() {
        _selectedMembersForDeletion.removeAll(result.deletedIds);
        if (_selectedMemberId != null &&
            result.deletedIds.contains(_selectedMemberId)) {
          _selectedRow = null;
          _selectedMemberId = null;
        }
      });

      await _fetchMembersData();
      if (!mounted) return;

      if (!result.hasBlocked) {
        final deductedStr =
            Formatters.toAppString(result.totalDeductedContribution);
        showAppSnackBar(
          context,
          'تم حذف ${result.deletedMembers.length} مشترك بنجاح (تم خصم $deductedStr ج.م من إجمالي المساهمات).',
        );
      } else {
        await _showDeletionResultDialog(result);
      }
    } catch (e) {
      AppLogger.logError('Error deleting members: $e');
      if (mounted) {
        showAppSnackBar(context, 'حدث خطأ أثناء الحذف: $e', isError: true);
      }
    }
  }

  Future<void> _showDeletionResultDialog(
      SubscriberBatchDeletionResult result) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Icon(
                result.hasDeleted
                    ? Icons.info_outline_rounded
                    : Icons.warning_amber_rounded,
                color: result.hasDeleted ? Colors.orange[800] : Colors.red[700],
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  result.hasDeleted
                      ? 'نتيجة الحذف الجزئي'
                      : 'تعذّر حذف المشتركين المحددين',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (result.hasDeleted) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.green.shade200),
                      ),
                      child: Text(
                        'تم حذف ${result.deletedMembers.length} مشترك غير نشط بنجاح، وخصم ${Formatters.toAppString(result.totalDeductedContribution)} ج.م من إجمالي المساهمات.',
                        style: TextStyle(
                          color: Colors.green.shade900,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  const Text(
                    'المشتركون الذين تعذّر حذفهم لارتباطهم بحركات نشطة أو رصيد مرحّل:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  ...result.blockedMembers.map(
                    (b) => Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '• ${b.displayName}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.red.shade900,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'السبب: ${b.reasons.join('، ')}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'يرجى تصفية الحركات النشطة من «إدارة السجلات» أو سداد/تسوية المبلغ المرحّل من «سداد واشتراكات المشتركين» أولاً.',
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('حسناً'),
            ),
          ],
        ),
      ),
    );
  }

  void _handleBack() {
    _selectedRow = null;
    _selectedMemberId = null;
    widget.navigateToView();
  }

  void _showSnackBar(String message) {
    showAppSnackBar(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final isPortrait =
        MediaQuery.of(context).orientation == Orientation.portrait;
    final double buttonWidth = isPortrait
        ? MediaQuery.of(context).size.width * 0.5
        : MediaQuery.of(context).size.width * 0.25;
    const double buttonHeight = 60.0;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) return;
        _handleBack();
      },
      child: BackgroundScaffold(
        title: 'عرض بيانات المشتركين',
        backgroundImagePath: widget.backgroundImagePath,
        onBack: _handleBack,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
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
                      Flexible(
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          alignment: WrapAlignment.end,
                          children: [
                            Text(
                              'عدد المشتركين: ${_rows.length}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                fontFamily: 'Cairo',
                              ),
                            ),
                            Text(
                              'إجمالي المساهمات: ${Formatters.toAppString(_totalContributions)} ج.م',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                fontFamily: 'Cairo',
                                color: Colors.teal[900],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                AppModernTable(
                  columns: [
                    AppTableColumn(
                      width: 55,
                      label: Checkbox(
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                        value: _selectedMembersForDeletion.length ==
                                _rows.length &&
                            _rows.isNotEmpty,
                        activeColor: Colors.teal[800],
                        checkColor: Colors.white,
                        onChanged: (value) {
                          if (value == true) {
                            setState(() {
                              _selectedMembersForDeletion = Set.from(_rows
                                  .map((row) => row['member_id'] as int));
                              _selectedRow = null;
                              _selectedMemberId = null;
                            });
                          } else {
                            setState(() {
                              _selectedMembersForDeletion.clear();
                            });
                          }
                        },
                      ),
                    ),
                    if (_visibleColumns['serial'] ?? true)
                      AppTableColumn.text(text: 'مسلسل', width: 60),
                    if (_visibleColumns['rank'] ?? true)
                      AppTableColumn.text(text: 'الرتبة', width: 110),
                    if (_visibleColumns['name'] ?? true)
                      AppTableColumn.text(
                          text: 'الاسم',
                          width: 190,
                          alignment: Alignment.centerRight),
                    if (_visibleColumns['contribution'] ?? true)
                      AppTableColumn.text(text: 'مبلغ المساهمة', width: 130),
                    if (_visibleColumns['total_due'] ?? true)
                      AppTableColumn.text(text: 'المبلغ المستحق', width: 130),
                  ],
                  rows: _rows.asMap().entries.map((entry) {
                    final index = entry.key;
                    final row = entry.value;
                    final memberId = row['member_id'] as int;
                    final isSelectedForEdit = _selectedMemberId == memberId;
                    final isSelectedForDeletion =
                        _selectedMembersForDeletion.contains(memberId);

                    return AppTableRow(
                      isSelectedForEdit: isSelectedForEdit,
                      isSelectedForDeletion: isSelectedForDeletion,
                      onTap: () => _selectRowForEdit(row),
                      cells: [
                        Checkbox(
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                          value: isSelectedForDeletion,
                          activeColor: Colors.red[700],
                          checkColor: Colors.white,
                          onChanged: (value) {
                            _toggleMemberForDeletion(memberId);
                          },
                        ),
                        if (_visibleColumns['serial'] ?? true)
                          Text('${index + 1}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Cairo',
                                  fontSize: 13)),
                        if (_visibleColumns['rank'] ?? true)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8EFE9),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(row['rank']?.toString() ?? '',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                    fontFamily: 'Cairo')),
                          ),
                        if (_visibleColumns['name'] ?? true)
                          Text(row['name']?.toString() ?? '',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Cairo',
                                  fontSize: 13)),
                        if (_visibleColumns['contribution'] ?? true)
                          Text(
                              Formatters.toAppString(row['contribution'],
                                  decimals: 0),
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.teal[900],
                                  fontFamily: 'Cairo',
                                  fontSize: 13)),
                        if (_visibleColumns['total_due'] ?? true)
                          Text(
                              Formatters.toAppString(row['total_due'],
                                  decimals: 2),
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Cairo',
                                  fontSize: 13)),
                      ],
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (AuthService.instance.canEdit) ...[
                      createButton(
                        text: 'تعديل',
                        onPressed: _editMember,
                        bgColor: Colors.amber[700]!,
                        width: buttonWidth / 3,
                        height: buttonHeight,
                      ),
                      const SizedBox(width: 20),
                    ],
                    if (AuthService.instance.canDelete) ...[
                      createButton(
                        text: 'حذف',
                        onPressed: _deleteMember,
                        bgColor: Colors.red[700]!,
                        width: buttonWidth / 3,
                        height: buttonHeight,
                      ),
                      const SizedBox(width: 20),
                    ],
                    createButton(
                      text: 'رجوع',
                      onPressed: _handleBack,
                      bgColor: Colors.red[700]!,
                      width: buttonWidth / 3,
                      height: buttonHeight,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
