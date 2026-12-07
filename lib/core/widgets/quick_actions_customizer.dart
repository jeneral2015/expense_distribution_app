import 'package:flutter/material.dart';
import '../../services/auth_service.dart';
import '../../services/quick_actions_service.dart';
import '../../theme/app_colors.dart';

/// Opens a responsive bottom sheet (mobile) or dialog (tablet/desktop)
/// allowing the user to toggle and reorder their Home Quick Actions.
Future<void> showQuickActionsCustomizer({
  required BuildContext context,
  required QuickActionsService service,
  required AuthService auth,
}) async {
  final width = MediaQuery.sizeOf(context).width;
  if (width < 600) {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: DraggableScrollableSheet(
          initialChildSize: 0.78,
          minChildSize: 0.5,
          maxChildSize: 0.92,
          expand: false,
          builder: (context, scrollController) {
            return _CustomizerContent(
              service: service,
              auth: auth,
              scrollController: scrollController,
              isBottomSheet: true,
            );
          },
        ),
      ),
    );
  } else {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Dialog(
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520, maxHeight: 620),
            child: _CustomizerContent(
              service: service,
              auth: auth,
              isBottomSheet: false,
            ),
          ),
        ),
      ),
    );
  }
}

class _CustomizerContent extends StatefulWidget {
  final QuickActionsService service;
  final AuthService auth;
  final ScrollController? scrollController;
  final bool isBottomSheet;

  const _CustomizerContent({
    required this.service,
    required this.auth,
    this.scrollController,
    required this.isBottomSheet,
  });

  @override
  State<_CustomizerContent> createState() => _CustomizerContentState();
}

class _CustomizerContentState extends State<_CustomizerContent> {
  late List<String> _orderedIds;
  late Set<String> _enabledIds;
  late List<QuickActionItem> _permitted;

  @override
  void initState() {
    super.initState();
    _permitted = widget.service.permittedCatalog(widget.auth);
    final permittedIds = _permitted.map((e) => e.id).toSet();

    // Start with currently selected items in order, then append unselected permitted items.
    final currentSelected = widget.service.selectedIds
        .where((id) => permittedIds.contains(id))
        .toList();
    _enabledIds = currentSelected.toSet();
    _orderedIds = [
      ...currentSelected,
      ..._permitted.map((e) => e.id).where((id) => !_enabledIds.contains(id)),
    ];
  }

  void _moveUp(int index) {
    if (index <= 0) return;
    setState(() {
      final item = _orderedIds.removeAt(index);
      _orderedIds.insert(index - 1, item);
    });
  }

  void _moveDown(int index) {
    if (index >= _orderedIds.length - 1) return;
    setState(() {
      final item = _orderedIds.removeAt(index);
      _orderedIds.insert(index + 1, item);
    });
  }

  Future<void> _save() async {
    final finalIds =
        _orderedIds.where((id) => _enabledIds.contains(id)).toList();
    await widget.service.saveSelection(finalIds);
    if (mounted) Navigator.of(context).pop();
  }

  void _resetDefaults() {
    final permittedIds = _permitted.map((e) => e.id).toSet();
    final defaults = QuickActionsService.defaultIds
        .where((id) => permittedIds.contains(id))
        .toList();
    setState(() {
      _enabledIds = defaults.toSet();
      _orderedIds = [
        ...defaults,
        ..._permitted.map((e) => e.id).where((id) => !_enabledIds.contains(id)),
      ];
    });
  }

  @override
  Widget build(BuildContext context) {
    final sem = context.appColors;
    return Container(
      decoration: BoxDecoration(
        color: sem.surfaceCard,
        borderRadius: widget.isBottomSheet
            ? const BorderRadius.vertical(top: Radius.circular(24))
            : BorderRadius.circular(22),
      ),
      child: Column(
        children: [
          if (widget.isBottomSheet) ...[
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: sem.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.tune_rounded,
                    color: AppColors.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'تخصيص المهام السريعة',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: sem.textPrimary,
                          fontFamily: 'Cairo',
                        ),
                      ),
                      Text(
                        'اختر المهام الظاهرة في الرئيسية ورتب أولويتها',
                        style: TextStyle(
                          fontSize: 12,
                          color: sem.textMuted,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: sem.textMuted),
                  tooltip: 'إغلاق',
                ),
              ],
            ),
          ),
          Divider(height: 1, color: sem.border),
          Expanded(
            child: ListView.separated(
              controller: widget.scrollController,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              itemCount: _orderedIds.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final id = _orderedIds[index];
                final item = QuickActionsService.findById(id);
                if (item == null) return const SizedBox.shrink();
                final enabled = _enabledIds.contains(id);

                return Container(
                  decoration: BoxDecoration(
                    color: enabled
                        ? sem.surfaceCard
                        : sem.surfaceSubtle.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: enabled
                          ? AppColors.primary.withValues(alpha: 0.35)
                          : sem.border,
                    ),
                  ),
                  child: ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: item.color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(item.icon, color: item.color, size: 20),
                    ),
                    title: Text(
                      item.title,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: sem.textPrimary,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    subtitle: Text(
                      item.subtitle,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: sem.textMuted,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: Icon(
                            Icons.arrow_upward_rounded,
                            size: 18,
                            color: index > 0 ? sem.textMuted : sem.border,
                          ),
                          onPressed: index > 0 ? () => _moveUp(index) : null,
                          tooltip: 'تحريك لأعلى',
                          visualDensity: VisualDensity.compact,
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.arrow_downward_rounded,
                            size: 18,
                            color: index < _orderedIds.length - 1
                                ? sem.textMuted
                                : sem.border,
                          ),
                          onPressed: index < _orderedIds.length - 1
                              ? () => _moveDown(index)
                              : null,
                          tooltip: 'تحريك لأسفل',
                          visualDensity: VisualDensity.compact,
                        ),
                        Switch.adaptive(
                          value: enabled,
                          activeTrackColor: AppColors.primary,
                          onChanged: (val) {
                            setState(() {
                              if (val) {
                                _enabledIds.add(id);
                              } else {
                                _enabledIds.remove(id);
                              }
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Divider(height: 1, color: sem.border),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Row(
              children: [
                TextButton.icon(
                  onPressed: _resetDefaults,
                  icon: const Icon(Icons.restart_alt_rounded, size: 18),
                  label: const Text(
                    'استعادة الافتراضي',
                    style: TextStyle(fontFamily: 'Cairo'),
                  ),
                ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: _save,
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text(
                    'حفظ التغييرات',
                    style: TextStyle(fontFamily: 'Cairo'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
