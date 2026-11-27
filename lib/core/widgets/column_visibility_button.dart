import 'package:flutter/material.dart';

/// ويدجت مخصص وقابل لإعادة الاستخدام لإظهار وإخفاء أعمدة أي جدول في التطبيق
class ColumnVisibilityButton extends StatelessWidget {
  final Map<String, String> columns;
  final Map<String, bool> visibleColumns;
  final void Function(String columnKey, bool isVisible) onColumnToggled;
  final VoidCallback onSelectAll;
  final VoidCallback onResetDefaults;

  const ColumnVisibilityButton({
    super.key,
    required this.columns,
    required this.visibleColumns,
    required this.onColumnToggled,
    required this.onSelectAll,
    required this.onResetDefaults,
  });

  int get _visibleCount =>
      columns.keys.where((k) => visibleColumns[k] ?? true).length;

  void _showColumnsDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final int currentVisibleCount =
                columns.keys.where((k) => visibleColumns[k] ?? true).length;

            return Directionality(
              textDirection: TextDirection.rtl,
              child: AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                titlePadding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                title: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E4C54).withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.view_column_rounded,
                        color: Color(0xFF1E4C54),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'تخصيص أعمدة الجدول',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E4C54),
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '$currentVisibleCount / ${columns.length}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade800,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                  ],
                ),
                content: SizedBox(
                  width: 320,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            TextButton.icon(
                              onPressed: () {
                                onSelectAll();
                                setDialogState(() {});
                              },
                              icon: const Icon(Icons.select_all, size: 16),
                              label: const Text(
                                'تحديد الكل',
                                style: TextStyle(fontSize: 12, fontFamily: 'Cairo'),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () {
                                onResetDefaults();
                                setDialogState(() {});
                              },
                              icon: const Icon(Icons.refresh, size: 16),
                              label: const Text(
                                'الافتراضي',
                                style: TextStyle(fontSize: 12, fontFamily: 'Cairo'),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 340),
                        child: ListView(
                          shrinkWrap: true,
                          children: columns.entries.map((entry) {
                            final key = entry.key;
                            final title = entry.value;
                            final isChecked = visibleColumns[key] ?? true;

                            return CheckboxListTile(
                              dense: true,
                              value: isChecked,
                              activeColor: const Color(0xFF1E4C54),
                              title: Text(
                                title,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontFamily: 'Cairo',
                                  fontWeight: isChecked ? FontWeight.bold : FontWeight.normal,
                                  color: isChecked ? Colors.black87 : Colors.black54,
                                ),
                              ),
                              onChanged: (bool? newVal) {
                                if (newVal == null) return;
                                // ضمان بقاء عمود واحد على الأقل معروضاً
                                if (!newVal && currentVisibleCount <= 1) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('يجب إبقاء عمود واحد على الأقل معروضاً بالجدول!'),
                                      duration: Duration(seconds: 1),
                                    ),
                                  );
                                  return;
                                }
                                onColumnToggled(key, newVal);
                                setDialogState(() {});
                              },
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1E4C54),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                    ),
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('إغلاق', style: TextStyle(fontFamily: 'Cairo')),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFF1E4C54),
        side: BorderSide(color: Colors.grey.shade400),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        backgroundColor: Colors.white,
      ),
      onPressed: () => _showColumnsDialog(context),
      icon: const Icon(Icons.view_column_rounded, size: 18),
      label: Text(
        'الأعمدة ($_visibleCount/${columns.length})',
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          fontFamily: 'Cairo',
        ),
      ),
    );
  }
}
