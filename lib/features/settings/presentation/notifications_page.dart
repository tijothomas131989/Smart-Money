import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/design_system/components/compact_components.dart';

class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(derivedNotificationsProvider);
    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const SmartMoneySecondaryAppBar(
          title: 'Notifications & Alerts',
        ),
        body: ListView(
          padding: const EdgeInsets.all(10),
          children: [
            if (items.isEmpty)
              const CompactEmptyState(
                icon: Icons.notifications_none_rounded,
                title: 'All clear right now',
                message: 'Overdue loans, unsettled shared periods, negative balances, stale valuations, and stale exchange rates appear here automatically.',
              )
            else
              CompactPanel(
                padding: EdgeInsets.zero,
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (ctx, i) {
                    final n = items[i];
                    return ListTile(
                      dense: true,
                      title: Text(
                        n.title,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        n.subtitle,
                        style: const TextStyle(fontSize: 10.5),
                      ),
                      trailing: StatusBadge.fromAudit(ctx, n.severity),
                      onTap: () => context.push(n.route),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
