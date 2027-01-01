import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../finance/domain_models.dart';
import '../theme/smart_money_theme.dart';
import 'compact_components.dart';

/// Reusable read-only Change History bottom sheet backed by SQLite `change_history`.
Future<void> showChangeHistorySheet(
  BuildContext context,
  WidgetRef ref, {
  required String entityType,
  required String entityId,
  required String title,
}) async {
  final res = await ref
      .read(smartMoneyRepositoryProvider)
      .getChangeHistory(entityType: entityType, entityId: entityId, limit: 50);
  if (!context.mounted) return;
  final items = res.valueOrNull ?? const <ChangeHistoryEntity>[];
  final tokens = SmartMoneyTokens.of(context);
  final pattern = ref.read(dateFormatProvider);

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(ctx).height * 0.65,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Change History — $title',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              if (res.isFailure)
                CompactErrorState(message: res.failureOrNull!.message)
              else if (items.isEmpty)
                const CompactEmptyState(
                  icon: Icons.history,
                  title: 'No recorded changes yet',
                  message: 'Creates, edits, reversals, and status changes appear here automatically.',
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (_, i) {
                      final h = items[i];
                      return ListTile(
                        dense: true,
                        leading: Icon(
                          Icons.history_rounded,
                          size: 18,
                          color: tokens.primary,
                        ),
                        title: Text(
                          h.summary,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          '${h.action.toUpperCase()} • ${DateFormat('$pattern, HH:mm').format(h.occurredAt.toLocal())}',
                          style: TextStyle(
                            fontSize: 10,
                            color: tokens.textSecondary,
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Reusable dialog collecting a mandatory audit reason for reversals.
Future<String?> showReasonDialog(
  BuildContext context, {
  required String title,
  required String description,
  String confirmLabel = 'Reverse',
}) async {
  final ctrl = TextEditingController();
  String? error;
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(description, style: const TextStyle(fontSize: 12)),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Reason *',
                errorText: error,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final r = ctrl.text.trim();
              if (r.isEmpty) {
                setState(() => error = 'Please enter a reason.');
                return;
              }
              Navigator.pop(ctx, r);
            },
            child: Text(confirmLabel),
          ),
        ],
      ),
    ),
  );
  ctrl.dispose();
  return result;
}
