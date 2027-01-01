import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/domain_models.dart';

class HouseholdsPage extends ConsumerWidget {
  const HouseholdsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);

    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: SmartMoneySecondaryAppBar(
          title: 'Households',
          actions: [
            IconButton(
              tooltip: 'Add household',
              icon: const Icon(
                Icons.add_home_work_outlined,
                color: Colors.white,
                size: 21,
              ),
              onPressed: () => _openHouseholdDialog(context, ref),
            ),
          ],
        ),
        body: snapAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: CompactErrorState(message: '$e'),
            ),
          ),
          data: (snap) {
            final personById = {for (final p in snap.people) p.id: p};
            return ListView(
              padding: const EdgeInsets.all(10),
              children: [
                CompactPanel(
                  padding: const EdgeInsets.all(10),
                  useSelectedGradient: true,
                  child: Row(
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        size: 18,
                        color: tokens.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Membership is separate from ownership. Adding someone to a household never grants ownership of your private accounts or loans.',
                          style: TextStyle(
                            fontSize: 11,
                            color: tokens.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                if (snap.households.isEmpty)
                  CompactEmptyState(
                    icon: Icons.home_work_outlined,
                    title: 'No households or groups yet',
                    message: 'Create a family or flatmate group to organize shared purchases and household views.',
                    actionLabel: 'Create Household',
                    onAction: () => _openHouseholdDialog(context, ref),
                  )
                else
                  for (final h in snap.households) ...[
                    _HouseholdCard(
                      household: h,
                      memberships: snap.memberships
                          .where((m) => m.householdId == h.id)
                          .toList(),
                      personById: personById,
                      allPeople: snap.people,
                      onEdit: () =>
                          _openHouseholdDialog(context, ref, existing: h),
                    ),
                    const SizedBox(height: 8),
                  ],
              ],
            );
          },
        ),
        floatingActionButton: FloatingActionButton.small(
          tooltip: 'Create household',
          onPressed: () => _openHouseholdDialog(context, ref),
          child: const Icon(Icons.add),
        ),
      ),
    );
  }

  Future<void> _openHouseholdDialog(
    BuildContext context,
    WidgetRef ref, {
    HouseholdEntity? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    String? error;
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(
            existing == null ? 'New Household / Group' : 'Edit Household',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  labelText: 'Group name *',
                  errorText: error,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Description (optional)',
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
              onPressed: saving
                  ? null
                  : () async {
                      if (nameCtrl.text.trim().isEmpty) {
                        setState(() => error = 'Name is required');
                        return;
                      }
                      setState(() => saving = true);
                      final res = await ref
                          .read(smartMoneyRepositoryProvider)
                          .saveHousehold(
                            id: existing?.id,
                            name: nameCtrl.text,
                            description: descCtrl.text,
                          );
                      if (!ctx.mounted) return;
                      res.fold(
                        onSuccess: (_) async {
                          await ref
                              .read(financialSnapshotProvider.notifier)
                              .refresh();
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                        onFailure: (f) => setState(() {
                          saving = false;
                          error = f.message;
                        }),
                      );
                    },
              child: Text(saving ? 'Saving...' : 'Save'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    descCtrl.dispose();
  }
}

class _HouseholdCard extends ConsumerWidget {
  const _HouseholdCard({
    required this.household,
    required this.memberships,
    required this.personById,
    required this.allPeople,
    required this.onEdit,
  });

  final HouseholdEntity household;
  final List<HouseholdMembershipEntity> memberships;
  final Map<String, PersonEntity> personById;
  final List<PersonEntity> allPeople;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = SmartMoneyTokens.of(context);
    final activeMembers = memberships.where((m) => m.isActive).toList();
    final pastMembers = memberships.where((m) => !m.isActive).toList();

    return CompactPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.home_work_outlined, size: 18, color: tokens.primary),
              const SizedBox(width: 7),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      household.name,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: tokens.textPrimary,
                      ),
                    ),
                    if (household.description != null)
                      Text(
                        household.description!,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: tokens.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Edit household',
                icon: const Icon(Icons.edit_outlined, size: 17),
                onPressed: onEdit,
              ),
              TextButton.icon(
                onPressed: () => _pickMember(context, ref, activeMembers),
                icon: const Icon(Icons.person_add_outlined, size: 15),
                label: const Text('Member', style: TextStyle(fontSize: 11.5)),
              ),
            ],
          ),
          const Divider(height: 10),
          if (activeMembers.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                'No active members yet.',
                style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
              ),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final m in activeMembers)
                  Chip(
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    label: Text(personById[m.personId]?.name ?? 'Unknown'),
                    onDeleted: () async {
                      final ok = await showConfirmDialog(
                        context,
                        title: 'Remove member?',
                        message: 'They will be moved to past members. All historical shared purchases and settlements stay preserved.',
                        confirmLabel: 'Remove',
                      );
                      if (ok) {
                        await ref
                            .read(smartMoneyRepositoryProvider)
                            .removeHouseholdMember(membershipId: m.id);
                        await ref
                            .read(financialSnapshotProvider.notifier)
                            .refresh();
                      }
                    },
                  ),
              ],
            ),
          if (pastMembers.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Past members (history retained): ${pastMembers.map((m) => '${personById[m.personId]?.name ?? 'Member'} (left ${DateFormat('MMM yyyy').format((m.leftAt ?? m.joinedAt).toLocal())})').join(', ')}',
              style: TextStyle(fontSize: 10, color: tokens.textSecondary),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _pickMember(
    BuildContext context,
    WidgetRef ref,
    List<HouseholdMembershipEntity> active,
  ) async {
    final activeIds = active.map((m) => m.personId).toSet();
    final available = allPeople
        .where((p) => p.isActive && !activeIds.contains(p.id))
        .toList();
    if (available.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Add a new person first or all active people are already members.',
          ),
        ),
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(12),
          children: [
            const Text(
              'Add Member',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            for (final p in available)
              ListTile(
                dense: true,
                leading: CircleAvatar(
                  radius: 13,
                  child: Text(
                    p.initials,
                    style: const TextStyle(fontSize: 9.5),
                  ),
                ),
                title: Text(p.name),
                onTap: () async {
                  await ref
                      .read(smartMoneyRepositoryProvider)
                      .addHouseholdMember(
                        householdId: household.id,
                        personId: p.id,
                      );
                  await ref.read(financialSnapshotProvider.notifier).refresh();
                  if (ctx.mounted) Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }
}
