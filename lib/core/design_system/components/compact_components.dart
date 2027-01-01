import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../finance/domain_models.dart';
import '../../finance/money.dart';
import '../theme/smart_money_theme.dart';

/// Official Smart Money logo rendered with 100% transparent background —
/// NEVER wrapped in white or colored container/badge anywhere in the app.
class SmartMoneyLogo extends StatelessWidget {
  const SmartMoneyLogo({super.key, this.size = 32});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/branding/smart_money_logo.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      semanticLabel: 'Smart Money logo',
    );
  }
}

/// Consistent full-page themed 3-stop gradient canvas.
class GradientScaffoldBody extends StatelessWidget {
  const GradientScaffoldBody({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(gradient: tokens.bgGradient),
      child: child,
    );
  }
}

/// Compact grouped surface panel (no oversized padding or shadow clutter).
class CompactPanel extends StatelessWidget {
  const CompactPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(10),
    this.margin,
    this.useSelectedGradient = false,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final bool useSelectedGradient;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    final radius = BorderRadius.circular(12);
    final content = Material(
      type: MaterialType.transparency,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : InkWell(
              borderRadius: radius,
              onTap: onTap,
              child: Padding(padding: padding, child: child),
            ),
    );
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: useSelectedGradient ? null : tokens.surface,
        gradient: useSelectedGradient ? tokens.selectedGradient : null,
        borderRadius: radius,
        border: Border.all(color: tokens.border, width: 0.8),
      ),
      child: content,
    );
  }
}

/// Compact section header with optional trailing action.
class CompactSectionHeader extends StatelessWidget {
  const CompactSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 10, 2, 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: tokens.textPrimary,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: tokens.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Compact single metric tile (center-aligned for fast scanning).
class SummaryMetricTile extends StatelessWidget {
  const SummaryMetricTile({
    super.key,
    required this.label,
    required this.value,
    this.subValue,
    this.valueColor,
    this.icon,
    this.onTap,
  });

  final String label;
  final String value;
  final String? subValue;
  final Color? valueColor;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    return CompactPanel(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 13, color: valueColor ?? tokens.textSecondary),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: tokens.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: valueColor ?? tokens.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          if (subValue != null) ...[
            const SizedBox(height: 2),
            Text(
              subValue!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 10, color: tokens.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}

/// Accessible status pill using color + icon + text (never color alone!).
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.color,
    required this.icon,
  });

  factory StatusBadge.fromAudit(BuildContext context, AuditStatus status) {
    final t = SmartMoneyTokens.of(context);
    return switch (status) {
      AuditStatus.pass => StatusBadge(
        label: 'PASS',
        color: t.income,
        icon: Icons.check_circle_outline,
      ),
      AuditStatus.warning => StatusBadge(
        label: 'WARN',
        color: t.warning,
        icon: Icons.warning_amber_rounded,
      ),
      AuditStatus.fail => StatusBadge(
        label: 'FAIL',
        color: t.danger,
        icon: Icons.error_outline,
      ),
      AuditStatus.unavailable => StatusBadge(
        label: 'UNVERIFIED',
        color: t.textSecondary,
        icon: Icons.help_outline,
      ),
    };
  }

  factory StatusBadge.fromFreshness(
    BuildContext context,
    RateFreshness freshness,
  ) {
    final t = SmartMoneyTokens.of(context);
    return switch (freshness) {
      RateFreshness.live => StatusBadge(
        label: 'LIVE',
        color: t.income,
        icon: Icons.wifi,
      ),
      RateFreshness.cached => StatusBadge(
        label: 'CACHED',
        color: t.transfer,
        icon: Icons.storage_rounded,
      ),
      RateFreshness.stale => StatusBadge(
        label: 'STALE',
        color: t.warning,
        icon: Icons.history,
      ),
      RateFreshness.unavailable => StatusBadge(
        label: 'UNAVAILABLE',
        color: t.danger,
        icon: Icons.cloud_off,
      ),
    };
  }

  factory StatusBadge.fromSettlement(
    BuildContext context,
    SettlementStatus status,
  ) {
    final t = SmartMoneyTokens.of(context);
    return switch (status) {
      SettlementStatus.settled => StatusBadge(
        label: 'Settled',
        color: t.income,
        icon: Icons.check_circle_outline,
      ),
      SettlementStatus.partiallySettled => StatusBadge(
        label: 'Partly paid',
        color: t.warning,
        icon: Icons.timelapse,
      ),
      SettlementStatus.unpaid => StatusBadge(
        label: 'Unpaid',
        color: t.danger,
        icon: Icons.pending_outlined,
      ),
    };
  }

  final String label;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color.withValues(alpha: 0.35), width: 0.7),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Currency code chip.
class CurrencyBadge extends StatelessWidget {
  const CurrencyBadge({super.key, required this.code});
  final String code;

  @override
  Widget build(BuildContext context) {
    final t = SmartMoneyTokens.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: t.primary.withValues(alpha: t.isDark ? 0.32 : 0.10),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        code.toUpperCase(),
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          color: t.isDark ? Colors.white : t.primary,
        ),
      ),
    );
  }
}

/// Compact transaction list row with clear direction icon, amount, and date.
class TransactionListRow extends StatelessWidget {
  const TransactionListRow({
    super.key,
    required this.tx,
    this.accountLabel,
    this.categoryLabel,
    this.onTap,
  });

  final TransactionEntity tx;
  final String? accountLabel;
  final String? categoryLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    final isSettlement = tx.linkedSettlementId != null;
    final (IconData icon, Color color, String prefix) = switch (tx.type) {
      TransactionType.income => (
        isSettlement ? Icons.handshake_outlined : Icons.arrow_downward_rounded,
        isSettlement ? tokens.transfer : tokens.income,
        '+',
      ),
      TransactionType.expense => (
        Icons.arrow_upward_rounded,
        tokens.expense,
        '-',
      ),
      TransactionType.transfer => (
        Icons.swap_horiz_rounded,
        tokens.transfer,
        '',
      ),
    };
    final dateStr = DateFormat('dd MMM').format(tx.occurredAt.toLocal());
    final metaParts = <String>[
      ?categoryLabel,
      ?accountLabel,
      if (isSettlement) 'Settlement',
      if (tx.linkedBatchId != null) 'Shared',
      if (tx.isReversed) 'Reversed',
      dateStr,
    ];

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 16, color: color),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    tx.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: tokens.textPrimary,
                      decoration: tx.isReversed
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    metaParts.join(' • '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: tokens.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$prefix${tx.amount.format()}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: tx.isReversed ? tokens.textSecondary : color,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    decoration: tx.isReversed
                        ? TextDecoration.lineThrough
                        : null,
                  ),
                ),
                Text(
                  tx.amount.currencyCode,
                  style: TextStyle(fontSize: 9.5, color: tokens.textSecondary),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Concise empty state with one relevant action (no bulky illustration).
class CompactEmptyState extends StatelessWidget {
  const CompactEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    return CompactPanel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 28, color: tokens.primary.withValues(alpha: 0.85)),
          const SizedBox(height: 6),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.add, size: 16),
              label: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

/// Real error state with retry trigger.
class CompactErrorState extends StatelessWidget {
  const CompactErrorState({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    return CompactPanel(
      padding: const EdgeInsets.all(14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline_rounded, size: 26, color: tokens.danger),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: tokens.textPrimary),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 15),
              label: const Text('Try again'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Destructive / sensitive action confirmation dialog.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  bool isDestructive = false,
}) async {
  final tokens = SmartMoneyTokens.of(context);
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(
        title,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      content: Text(message, style: const TextStyle(fontSize: 13)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: isDestructive
              ? FilledButton.styleFrom(backgroundColor: tokens.danger)
              : null,
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}
