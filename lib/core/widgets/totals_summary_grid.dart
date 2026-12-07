import 'package:flutter/material.dart';
import '../utils/formatters.dart';

/// عنصر واحد في شبكة الإجماليات (عنوان + قيمة + لون مميّز).
class TotalsSummaryEntry {
  final String title;
  final double value;
  final MaterialColor color;

  const TotalsSummaryEntry({
    required this.title,
    required this.value,
    required this.color,
  });
}

/// كونتينر موحّد يجمع كل كروت الإجماليات في شبكة واحدة قابلة للتكيّف،
/// بنفس تصميم كرت الملخص في صفحة السداد:
/// - خلفية متدرّجة باتجاه `topRight → bottomLeft`.
/// - حدّ ذهبي (`0xFFD4AF37`) بسماكة 1.3 (شفافية 0.55 فاتح / 0.45 داكن).
/// - زوايا 20 مع ظل ذهبي (blur 16، إزاحة (0, 6)).
/// - فواصل رائسية بين كل كارت وآخر (رأسية بين الكروت داخل الصف، وأفقية بين الصفوف).
class TotalsSummaryGrid extends StatelessWidget {
  final List<TotalsSummaryEntry> entries;

  /// أقل عرض (بالبكسل) يستعمل عنده 4 أعمدة بدل عمودين.
  final double wideBreakpoint;

  /// ارتفاع الكارت الموحّد (يُستخدم أيضاً لارتفاع الفواصل الرأسية).
  final double cardHeight;

  const TotalsSummaryGrid({
    super.key,
    required this.entries,
    this.wideBreakpoint = 560,
    this.cardHeight = 64,
  });

  static const Color _gold = Color(0xFFD4AF37);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1040),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: isDark
                  ? const [Color(0xFF231E18), Color(0xFF172623)]
                  : const [
                      Color(0xFFFFFFFF),
                      Color(0xFFFFFBEB),
                      Color(0xFFF0FDF4),
                    ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _gold.withValues(alpha: isDark ? 0.45 : 0.55),
              width: 1.3,
            ),
            boxShadow: [
              BoxShadow(
                color: _gold.withValues(alpha: isDark ? 0.12 : 0.14),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= wideBreakpoint ? 4 : 2;
              final dividerColor =
                  isDark ? Colors.white.withValues(alpha: 0.22) : const Color(0x33000000);
              final gap = constraints.maxWidth >= wideBreakpoint ? 12.0 : 10.0;

              final rows = <Widget>[];
              for (var i = 0; i < entries.length; i += columns) {
                final end =
                    i + columns > entries.length ? entries.length : i + columns;
                final rowEntries = entries.sublist(i, end);
                final rowChildren = <Widget>[];
                for (var j = 0; j < rowEntries.length; j++) {
                  rowChildren.add(
                    Expanded(child: _buildCard(rowEntries[j], isDark)),
                  );
                  if (j < rowEntries.length - 1) {
                    // فاصل رأسي بين كل كارت وآخر بارتفاع الكارت نفسه.
                    rowChildren.add(
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: gap / 2),
                        child: SizedBox(
                          width: 1,
                          height: cardHeight,
                          child: ColoredBox(color: dividerColor),
                        ),
                      ),
                    );
                  }
                }
                rows.add(
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: rowChildren,
                  ),
                );
                if (i + columns < entries.length) {
                  // فاصل أفقي بين الصفوف بعرض الكونتينر كاملاً.
                  rows.add(
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Divider(height: 1, thickness: 1, color: dividerColor),
                    ),
                  );
                }
              }

              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: rows,
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildCard(TotalsSummaryEntry entry, bool isDark) {
    return Container(
      height: cardHeight,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF241F1A) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.10),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(color: entry.color.shade300),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              entry.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: isDark ? entry.color.shade200 : entry.color.shade800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${entry.value.toAppString()} ج.م',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: isDark ? entry.color.shade100 : entry.color.shade900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
