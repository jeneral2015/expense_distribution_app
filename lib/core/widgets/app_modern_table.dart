import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

// ---------------------------------------------------------------------------
// Breakpoints helper
// ---------------------------------------------------------------------------
class _Breakpoints {
  static bool isMobile(double width) => width < 600;
  static bool isTablet(double width) => width >= 600 && width < 1024;

  /// Font-size scale factor based on screen width.
  static double fontScale(double width) {
    if (isMobile(width)) return 0.88;
    if (isTablet(width)) return 0.95;
    return 1.0;
  }

  /// Cell padding based on screen width.
  static EdgeInsets colPadding(double width) {
    if (isMobile(width)) return const EdgeInsets.symmetric(horizontal: 6, vertical: 8);
    if (isTablet(width)) return const EdgeInsets.symmetric(horizontal: 8, vertical: 10);
    return const EdgeInsets.symmetric(horizontal: 12, vertical: 12);
  }
}

// ---------------------------------------------------------------------------
// AppTableColumn
// ---------------------------------------------------------------------------

/// Column definition for the unified table.
/// [width] is the *minimum* desired width; actual width will grow to fit
/// the widest content.
class AppTableColumn {
  final Widget label;

  /// Minimum width hint. Actual rendered width may be larger.
  final double width;
  final Alignment alignment;
  final EdgeInsetsGeometry padding;

  const AppTableColumn({
    required this.label,
    required this.width,
    this.alignment = Alignment.center,
    this.padding = const EdgeInsets.symmetric(horizontal: 8.0, vertical: 12.0),
  });

  /// Quick factory from plain text.
  factory AppTableColumn.text({
    required String text,
    required double width,
    Alignment alignment = Alignment.center,
    EdgeInsetsGeometry padding =
        const EdgeInsets.symmetric(horizontal: 8.0, vertical: 12.0),
    TextStyle? style,
  }) {
    return AppTableColumn(
      label: Text(
        text,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style ??
            const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 13,
              fontFamily: 'Cairo',
            ),
      ),
      width: width,
      alignment: alignment,
      padding: padding,
    );
  }
}

// ---------------------------------------------------------------------------
// AppTableRow
// ---------------------------------------------------------------------------

/// Row data for the unified table.
class AppTableRow {
  final List<Widget> cells;
  final VoidCallback? onTap;
  final bool isSelectedForEdit;
  final bool isSelectedForDeletion;
  final Color? customBackgroundColor;

  const AppTableRow({
    required this.cells,
    this.onTap,
    this.isSelectedForEdit = false,
    this.isSelectedForDeletion = false,
    this.customBackgroundColor,
  });
}

// ---------------------------------------------------------------------------
// AppModernTable
// ---------------------------------------------------------------------------

/// Unified modern table widget used across the Expenses app.
///
/// **Features**
/// - Single-line cells with ellipsis overflow.
/// - Column widths auto-fit content (measured accurately for Arabic/Latin text).
/// - Table width matches the sum of displayed column widths and is centered
///   horizontally on larger screens; scrolls horizontally when columns exceed
///   the available viewport width.
/// - Sticky header, vertical + horizontal scrolling, zebra striping.
/// - Responsive to phone / tablet / desktop screen sizes.
class AppModernTable extends StatefulWidget {
  final List<AppTableColumn> columns;
  final List<AppTableRow> rows;
  final Widget? footer;
  final double? maxHeight;
  final double? minBodyHeight;
  final double borderRadius;
  final Color? headerColor;
  final Color? cardBackgroundColor;
  final Widget? emptyWidget;
  final EdgeInsetsGeometry margin;
  final bool showBorder;

  const AppModernTable({
    super.key,
    required this.columns,
    required this.rows,
    this.footer,
    this.maxHeight = 460.0,
    this.minBodyHeight,
    this.borderRadius = 16.0,
    this.headerColor,
    this.cardBackgroundColor,
    this.emptyWidget,
    this.margin = const EdgeInsets.symmetric(horizontal: 8.0, vertical: 8.0),
    this.showBorder = true,
  });

  @override
  State<AppModernTable> createState() => _AppModernTableState();
}

class _AppModernTableState extends State<AppModernTable> {
  final ScrollController _horizontalController = ScrollController();
  final ScrollController _verticalController = ScrollController();

  @override
  void dispose() {
    _horizontalController.dispose();
    _verticalController.dispose();
    super.dispose();
  }

  // -------------------------------------------------------------------------
  // Width calculation
  // -------------------------------------------------------------------------

  /// Estimates the rendered pixel width of a widget.
  ///
  /// For [Text] widgets the width is computed with [TextPainter] and then
  /// multiplied by [_kArabicFontMultiplier] to compensate for the Cairo font
  /// being wider than the system fallback used by TextPainter.
  ///
  /// For non-Text widgets the declared column [minWidth] is returned so the
  /// column is at least as wide as the caller requested.
  static const double _kArabicFontMultiplier = 1.45;
  static const double _kMinNonTextColWidth = 56.0;

  double _estimateWidth(Widget w, double minWidth, {double fontScale = 1.0}) {
    if (w is Text) {
      final effectiveSize = (w.style?.fontSize ?? 13.0) * fontScale;
      final tp = TextPainter(
        text: TextSpan(
          text: w.data ?? '',
          style: (w.style ?? const TextStyle()).copyWith(fontSize: effectiveSize),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(minWidth: 0, maxWidth: double.infinity);
      // Apply multiplier to compensate for Arabic / Cairo font metrics.
      return tp.width * _kArabicFontMultiplier;
    }
    // Non-text widget (Checkbox, Icon, RichText, etc.) – use declared minimum.
    return math.max(minWidth, _kMinNonTextColWidth);
  }

  /// Computes final column widths:
  /// Each column is sized to exactly fit its widest content (header or any cell)
  /// plus horizontal padding. Columns are NEVER stretched beyond their content —
  /// extra screen space is left as-is so the table does not look bloated.
  /// If the total exceeds available width, horizontal scroll activates.
  List<double> _computeColumnWidths(double availableWidth, double screenWidth) {
    final fontScale = _Breakpoints.fontScale(screenWidth);
    final hPad = _Breakpoints.colPadding(screenWidth).horizontal;

    // Natural content widths — each column is as wide as its widest cell.
    return List<double>.generate(widget.columns.length, (i) {
      final col = widget.columns[i];
      double maxContent = _estimateWidth(col.label, col.width, fontScale: fontScale);

      for (final row in widget.rows) {
        if (i < row.cells.length) {
          maxContent = math.max(
            maxContent,
            _estimateWidth(row.cells[i], col.width, fontScale: fontScale),
          );
        }
      }

      // At least the declared minimum, then content width + padding.
      return math.max(col.width, maxContent + hPad + 4.0);
    });
  }

  // -------------------------------------------------------------------------
  // Row color
  // -------------------------------------------------------------------------
  Color _getRowColor(
      BuildContext context, int index, AppTableRow row, AppSemanticColors sem) {
    if (row.isSelectedForEdit) return sem.editHighlightBg;
    if (row.isSelectedForDeletion) return sem.deleteHighlightBg;
    if (row.customBackgroundColor != null) return row.customBackgroundColor!;
    return index.isEven ? sem.surfaceCard : sem.tableStripeBg;
  }

  // -------------------------------------------------------------------------
  // Builders
  // -------------------------------------------------------------------------

  Widget _buildStickyHeader(
      BuildContext context, List<double> widths, double screenWidth) {
    final cellPad = _Breakpoints.colPadding(screenWidth);
    final fontSize = 13.0 * _Breakpoints.fontScale(screenWidth);
    final sem = context.appColors;

    return Container(
      decoration: BoxDecoration(
        color: widget.headerColor ?? sem.tableHeaderBg,
        border: const Border(
          bottom: BorderSide(color: Color(0x20000000), width: 1.5),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: widget.columns.asMap().entries.map((e) {
          final idx = e.key;
          final col = e.value;
          final w = idx < widths.length ? widths[idx] : col.width;

          // Rebuild Text labels to enforce font-scale + single-line.
          Widget labelWidget = col.label;
          if (labelWidget is Text) {
            labelWidget = Text(
              labelWidget.data ?? '',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: (labelWidget.style ?? const TextStyle()).copyWith(
                fontSize: fontSize,
              ),
            );
          }

          return SizedBox(
            width: w,
            child: Container(
              padding: cellPad,
              // Always center header content.
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                border: Border(
                  left: BorderSide(color: Colors.white24, width: 1.0),
                ),
              ),
              child: labelWidget,
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildTableBody(BuildContext context, List<double> widths,
      double? maxHeight, double screenWidth) {
    final sem = context.appColors;
    if (widget.rows.isEmpty) {
      final double defaultEmptyHeight = widget.minBodyHeight ?? 140.0;
      final double emptyHeight =
          (maxHeight != null && maxHeight < defaultEmptyHeight)
              ? maxHeight
              : defaultEmptyHeight;
      return Container(
        height: emptyHeight,
        alignment: Alignment.center,
        color: sem.surfaceCard,
        child: widget.emptyWidget ??
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.inbox_outlined, color: sem.textMuted, size: 28),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'لا توجد بيانات لعرضها',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: sem.textMuted),
                    ),
                  ),
                ],
              ),
            ),
      );
    }

    final cellPad = _Breakpoints.colPadding(screenWidth);
    final fontSize = 13.0 * _Breakpoints.fontScale(screenWidth);

    final rowsColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: List.generate(widget.rows.length, (index) {
        final row = widget.rows[index];
        final rowColor = _getRowColor(context, index, row, sem);

        return Material(
          color: rowColor,
          child: InkWell(
            onTap: row.onTap,
            hoverColor: AppColors.primary.withValues(alpha: 0.06),
            splashColor: AppColors.primary.withValues(alpha: 0.12),
            child: Container(
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: sem.border, width: 1.0),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(row.cells.length, (cellIdx) {
                  final w = cellIdx < widths.length ? widths[cellIdx] : 100.0;

                  // Rebuild Text cells to enforce font-scale + single-line.
                  Widget cellWidget = row.cells[cellIdx];
                  if (cellWidget is Text) {
                    cellWidget = Text(
                      cellWidget.data ?? '',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: (cellWidget.style ?? const TextStyle()).copyWith(
                        fontSize: fontSize,
                      ),
                    );
                  }

                  return SizedBox(
                    width: w,
                      child: Container(
                        padding: cellPad,
                        // All cells center their content.
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          border: Border(
                            left: BorderSide(
                                color: sem.border.withValues(alpha: 0.6),
                                width: 0.8),
                          ),
                        ),
                        child: cellWidget,
                      ),
                  );
                }),
              ),
            ),
          ),
        );
      }),
    );

    if (maxHeight != null) {
      final double minH = widget.minBodyHeight != null
          ? (widget.minBodyHeight! > maxHeight ? maxHeight : widget.minBodyHeight!)
          : 0.0;
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight, minHeight: minH),
        child: Scrollbar(
          controller: _verticalController,
          thumbVisibility: true,
          child: SingleChildScrollView(
            controller: _verticalController,
            scrollDirection: Axis.vertical,
            physics: const ClampingScrollPhysics(),
            child: rowsColumn,
          ),
        ),
      );
    }
    return rowsColumn;
  }

  Widget _buildFooter(BuildContext context) {
    final sem = context.appColors;
    return Container(
      decoration: BoxDecoration(
        color: sem.surfaceSubtle,
        border: Border(top: BorderSide(color: sem.border, width: 1.5)),
      ),
      child: widget.footer!,
    );
  }

  // -------------------------------------------------------------------------
  // Build
  // -------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    return Center(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double borderStroke = widget.showBorder ? 2.4 : 0.0;
          // Available inner width (subtract margin + border stroke).
          final double availableWidth = ((constraints.maxWidth.isFinite
                      ? constraints.maxWidth
                      : screenWidth) -
                  widget.margin.horizontal -
                  borderStroke)
              .clamp(0.0, double.infinity);

          // Compute responsive column widths.
          final widths = _computeColumnWidths(availableWidth, screenWidth);
          final double tableWidth = widths.fold(0.0, (s, w) => s + w);
          final double effectiveWidth = math.min(tableWidth, availableWidth);
          final double containerWidth = effectiveWidth + borderStroke;

          // Compute available body height to prevent overflow.
          double? effectiveBodyMaxHeight = widget.maxHeight;
          if (constraints.maxHeight.isFinite) {
            final double innerH = constraints.maxHeight -
                widget.margin.vertical -
                (widget.showBorder ? 4.0 : 0.0);
            const double headerH = 56.0;
            final double footerH = widget.footer != null ? 52.0 : 0.0;
            const double buffer = 16.0;
            final double available = innerH - headerH - footerH - buffer;
            effectiveBodyMaxHeight = (available > 40.0)
                ? (effectiveBodyMaxHeight == null ||
                        effectiveBodyMaxHeight > available
                    ? available
                    : effectiveBodyMaxHeight)
                : (available > 0 ? available : 0.0);
          }

          final sem = context.appColors;
          return Align(
            alignment: Alignment.center,
            child: Container(
              width: containerWidth,
              margin: widget.margin,
              decoration: BoxDecoration(
                color: widget.cardBackgroundColor ?? sem.surfaceCard,
                borderRadius: BorderRadius.circular(widget.borderRadius),
                border: widget.showBorder
                    ? Border.all(color: sem.border, width: 1.2)
                    : null,
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 14,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Scrollbar(
                controller: _horizontalController,
                thumbVisibility: false,
                child: SingleChildScrollView(
                  controller: _horizontalController,
                  scrollDirection: Axis.horizontal,
                  physics: tableWidth <= availableWidth
                      ? const NeverScrollableScrollPhysics()
                      : const ClampingScrollPhysics(),
                  child: SizedBox(
                    width: tableWidth,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildStickyHeader(context, widths, screenWidth),
                        _buildTableBody(context, widths,
                            effectiveBodyMaxHeight, screenWidth),
                        if (widget.footer != null) _buildFooter(context),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
