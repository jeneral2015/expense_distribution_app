import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import 'tactile_press_wrapper.dart';

/// Compact Hero card displayed at the top of the Home Dashboard.
/// Shows remaining cash, total contributions, consumption, remaining inventory,
/// carried-over balance, subscribers count, and a 4-color stacked breakdown bar
/// with a refined golden accent.
class HeroBalanceCard extends StatelessWidget {
  final String title;
  final String primaryValue;
  final String contributionsValue;
  final String consumptionValue;
  final String remainingValue;
  final String carriedOverValue;
  final String subscribersText;
  final double consumptionAmount;
  final double remainingAmount;
  final double cashAmount;
  final double carriedOverAmount;
  final Widget? trailingBadge;

  const HeroBalanceCard({
    super.key,
    required this.title,
    required this.primaryValue,
    required this.contributionsValue,
    required this.consumptionValue,
    required this.remainingValue,
    required this.carriedOverValue,
    required this.subscribersText,
    required this.consumptionAmount,
    required this.remainingAmount,
    required this.cashAmount,
    required this.carriedOverAmount,
    this.trailingBadge,
  });

  static const Color _consumptionColor = Color(0xFFF97316); // Orange 500
  static const Color _remainingColor = Color(0xFF06B6D4); // Cyan 500
  static const Color _cashColor = Color(0xFF10B981); // Emerald 500
  static const Color _carriedColor = AppColors.danger; // Red 500
  static const Color _goldColor = Color(0xFFD4AF37); // Warm Gold

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sem = context.appColors;

    final double safeConsumption =
        consumptionAmount > 0 ? consumptionAmount : 0.0;
    final double safeRemaining = remainingAmount > 0 ? remainingAmount : 0.0;
    final double safeCash = cashAmount > 0 ? cashAmount : 0.0;
    final double safeCarried = carriedOverAmount > 0 ? carriedOverAmount : 0.0;
    final double totalPool =
        safeConsumption + safeRemaining + safeCash + safeCarried;

    final int consumptionPct =
        totalPool > 0 ? ((safeConsumption / totalPool) * 100).round() : 0;
    final int remainingPct =
        totalPool > 0 ? ((safeRemaining / totalPool) * 100).round() : 0;
    final int carriedPct =
        totalPool > 0 ? ((safeCarried / totalPool) * 100).round() : 0;
    final int cashPct = totalPool > 0
        ? (100 - consumptionPct - remainingPct - carriedPct).clamp(0, 100)
        : 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: isDark
              ? const [
                  Color(0xFF231E18), // Warm Espresso Gold
                  Color(0xFF172623), // Deep Sage
                ]
              : const [
                  Color(0xFFFFFFFF),
                  Color(0xFFFFFBEB), // Soft Warm Gold Tint
                  Color(0xFFF0FDF4), // Soft Mint
                ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _goldColor.withValues(alpha: isDark ? 0.45 : 0.55),
          width: 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: _goldColor.withValues(alpha: isDark ? 0.12 : 0.14),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Top compact row: Cash Balance + Subscribers & Sync
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: _goldColor.withValues(alpha: isDark ? 0.18 : 0.15),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: _goldColor.withValues(alpha: 0.45),
                  ),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: _goldColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: sem.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        primaryValue,
                        style: TextStyle(
                          color: isDark
                              ? Colors.white
                              : AppColors.lightTextPrimary,
                          fontSize: 23,
                          fontWeight: FontWeight.w900,
                          fontFamily: 'Cairo',
                          height: 1.15,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (trailingBadge != null) trailingBadge!,
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.groups_outlined,
                            size: 13, color: sem.textMuted),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            subscribersText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: sem.textMuted,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Compact 2x2 (mobile) or 4-column (tablet/laptop) metric tiles
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 560;
              final tiles = [
                _CompactMetricTile(
                  label: 'إجمالي المساهمات',
                  value: contributionsValue,
                  accentColor: _goldColor,
                  isDark: isDark,
                ),
                _CompactMetricTile(
                  label: 'إجمالي الاستهلاك',
                  value: consumptionValue,
                  accentColor: _consumptionColor,
                  isDark: isDark,
                ),
                _CompactMetricTile(
                  label: 'إجمالي المتبقيات',
                  value: remainingValue,
                  accentColor: _remainingColor,
                  isDark: isDark,
                ),
                _CompactMetricTile(
                  label: 'إجمالي المرحل',
                  value: carriedOverValue,
                  accentColor: const Color.fromRGBO(235, 57, 57, 1),
                  isDark: isDark,
                ),
              ];

              if (isWide) {
                return Row(
                  children: [
                    for (int i = 0; i < tiles.length; i++) ...[
                      Expanded(child: tiles[i]),
                      if (i < tiles.length - 1) const SizedBox(width: 8),
                    ],
                  ],
                );
              }
              return Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: tiles[0]),
                      const SizedBox(width: 8),
                      Expanded(child: tiles[1]),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(child: tiles[2]),
                      const SizedBox(width: 8),
                      Expanded(child: tiles[3]),
                    ],
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          // 4-Color Stacked Financial Breakdown Bar
          _StackedBreakdownBar(
            consumption: safeConsumption,
            remaining: safeRemaining,
            cash: safeCash,
            carriedOver: safeCarried,
            isDark: isDark,
          ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              _LegendDot(
                color: _consumptionColor,
                label: 'الاستهلاك ($consumptionPct%)',
                textColor: sem.textMuted,
              ),
              _LegendDot(
                color: _remainingColor,
                label: 'المتبقيات ($remainingPct%)',
                textColor: sem.textMuted,
              ),
              _LegendDot(
                color: _cashColor,
                label: 'النقدي ($cashPct%)',
                textColor: sem.textMuted,
              ),
              _LegendDot(
                color: _carriedColor,
                label: 'المرحل ($carriedPct%)',
                textColor: sem.textMuted,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CompactMetricTile extends StatelessWidget {
  final String label;
  final String value;
  final Color accentColor;
  final bool isDark;

  const _CompactMetricTile({
    required this.label,
    required this.value,
    required this.accentColor,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.white.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: accentColor.withValues(alpha: isDark ? 0.30 : 0.28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: accentColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: sem.textMuted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              value,
              style: TextStyle(
                color: sem.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.bold,
                fontFamily: 'Cairo',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StackedBreakdownBar extends StatelessWidget {
  final double consumption;
  final double remaining;
  final double cash;
  final double carriedOver;
  final bool isDark;

  const _StackedBreakdownBar({
    required this.consumption,
    required this.remaining,
    required this.cash,
    required this.carriedOver,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final total = consumption + remaining + cash + carriedOver;
    final trackColor =
        isDark ? Colors.white.withValues(alpha: 0.1) : const Color(0xFFE7E2D8);

    if (total <= 0) {
      return Container(
        height: 8,
        width: double.infinity,
        decoration: BoxDecoration(
          color: trackColor,
          borderRadius: BorderRadius.circular(8),
        ),
      );
    }

    final int flexConsumption = consumption > 0
        ? ((consumption / total) * 1000).round().clamp(1, 1000)
        : 0;
    final int flexRemaining =
        remaining > 0 ? ((remaining / total) * 1000).round().clamp(1, 1000) : 0;
    final int flexCash =
        cash > 0 ? ((cash / total) * 1000).round().clamp(1, 1000) : 0;
    final int flexCarried = carriedOver > 0
        ? ((carriedOver / total) * 1000).round().clamp(1, 1000)
        : 0;

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 8,
        color: trackColor,
        child: Row(
          children: [
            if (flexConsumption > 0)
              Expanded(
                flex: flexConsumption,
                child: Container(color: HeroBalanceCard._consumptionColor),
              ),
            if (flexRemaining > 0)
              Expanded(
                flex: flexRemaining,
                child: Container(color: HeroBalanceCard._remainingColor),
              ),
            if (flexCash > 0)
              Expanded(
                flex: flexCash,
                child: Container(color: HeroBalanceCard._cashColor),
              ),
            if (flexCarried > 0)
              Expanded(
                flex: flexCarried,
                child: Container(color: HeroBalanceCard._carriedColor),
              ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  final Color textColor;

  const _LegendDot({
    required this.color,
    required this.label,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            color: textColor,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            fontFamily: 'Cairo',
          ),
        ),
      ],
    );
  }
}

/// Clean Fintech quick-action card/tile used on the Home Dashboard.
class QuickActionTile extends StatefulWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const QuickActionTile({
    super.key,
    required this.title,
    this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  State<QuickActionTile> createState() => _QuickActionTileState();
}

class _QuickActionTileState extends State<QuickActionTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final sem = context.appColors;
    return TactilePressWrapper(
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          transform: Matrix4.translationValues(0.0, _hovered ? -2.0 : 0.0, 0.0),
          decoration: BoxDecoration(
            color: sem.surfaceCard,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color:
                  _hovered ? widget.color.withValues(alpha: 0.65) : sem.border,
              width: _hovered ? 1.5 : 1,
            ),
            boxShadow: _hovered
                ? [
                    BoxShadow(
                      color: widget.color.withValues(alpha: 0.12),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : const [],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              onTap: widget.onTap,
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: widget.color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(widget.icon, color: widget.color, size: 22),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: sem.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    if (widget.subtitle != null &&
                        widget.subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        widget.subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: sem.textMuted,
                          fontSize: 11,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Clean navigation card for secondary hub pages (replacing legacy emoji buttons).
class HubActionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const HubActionCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.appColors;
    return TactilePressWrapper(
      child: Material(
        color: sem.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: sem.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: color, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: sem.textPrimary,
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: sem.textMuted,
                          fontSize: 12.5,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.arrow_forward_ios_rounded,
                    size: 16, color: sem.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Small pill badge for cloud sync or status indicators.
class StatusBadge extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;

  const StatusBadge({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                fontFamily: 'Cairo',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
