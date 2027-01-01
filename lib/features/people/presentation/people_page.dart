import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/domain_models.dart';

class PeoplePage extends ConsumerStatefulWidget {
  const PeoplePage({super.key});

  @override
  ConsumerState<PeoplePage> createState() => _PeoplePageState();
}

class _PeoplePageState extends ConsumerState<PeoplePage> {
  String _search = '';
  bool _showArchived = false;

  @override
  Widget build(BuildContext context) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);

    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: SmartMoneySecondaryAppBar(
          title: 'People',
          actions: [
            IconButton(
              tooltip: _showArchived ? 'Hide inactive' : 'Show inactive',
              icon: Icon(
                _showArchived
                    ? Icons.visibility_rounded
                    : Icons.visibility_off_outlined,
                color: Colors.white,
                size: 20,
              ),
              onPressed: () => setState(() => _showArchived = !_showArchived),
            ),
            IconButton(
              tooltip: 'Add person',
              icon: const Icon(
                Icons.person_add_alt_1_rounded,
                color: Colors.white,
                size: 21,
              ),
              onPressed: () => _openPersonDialog(context),
            ),
          ],
        ),
        body: snapAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: CompactErrorState(
                message: '$e',
                onRetry: () =>
                    ref.read(financialSnapshotProvider.notifier).refresh(),
              ),
            ),
          ),
          data: (snap) {
            final sharedMap = ref.watch(sharedBalancesByPeriodProvider);
            final list = snap.people.where((p) {
              if (!_showArchived && !p.isActive) return false;
              if (_search.isNotEmpty &&
                  !p.name.toLowerCase().contains(_search.toLowerCase())) {
                return false;
              }
              return true;
            }).toList();

            return ListView(
              padding: const EdgeInsets.all(10),
              children: [
                TextField(
                  decoration: const InputDecoration(
                    hintText: 'Search saved people...',
                    prefixIcon: Icon(Icons.search, size: 18),
                  ),
                  onChanged: (v) => setState(() => _search = v.trim()),
                ),
                const SizedBox(height: 8),
                if (list.isEmpty)
                  CompactEmptyState(
                    icon: Icons.people_outline,
                    title: 'No people saved yet',
                    message: 'Save yourself, family members or flatmates once to reuse them across accounts and shared purchases.',
                    actionLabel: 'Add Person',
                    onAction: () => _openPersonDialog(context),
                  )
                else
                  CompactPanel(
                    padding: EdgeInsets.zero,
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const Divider(),
                      itemBuilder: (ctx, i) {
                        final p = list[i];
                        final ownedAccounts = snap.accounts
                            .where((a) => a.ownerPersonIds.contains(p.id))
                            .length;
                        var periodsCount = 0;
                        for (final rows in sharedMap.values) {
                          if (rows.any((r) => r.personId == p.id)) {
                            periodsCount++;
                          }
                        }
                        return ListTile(
                          dense: true,
                          leading: CircleAvatar(
                            radius: 17,
                            backgroundColor: tokens.primary.withValues(
                              alpha: tokens.isDark ? 0.4 : 0.14,
                            ),
                            child: Text(
                              p.initials,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: tokens.isDark
                                    ? Colors.white
                                    : tokens.primary,
                              ),
                            ),
                          ),
                          title: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  p.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (p.isSelf) ...[
                                const SizedBox(width: 6),
                                StatusBadge(
                                  label: 'You',
                                  color: tokens.primary,
                                  icon: Icons.verified_user_outlined,
                                ),
                              ],
                              if (!p.isActive) ...[
                                const SizedBox(width: 6),
                                StatusBadge(
                                  label: 'Inactive',
                                  color: tokens.textSecondary,
                                  icon: Icons.archive_outlined,
                                ),
                              ],
                            ],
                          ),
                          subtitle: Text(
                            [
                              '$ownedAccounts owned acct(s)',
                              if (periodsCount > 0)
                                '$periodsCount shared period(s)',
                              if (p.phone != null) p.phone!,
                            ].join(' • '),
                            style: TextStyle(
                              fontSize: 10.5,
                              color: tokens.textSecondary,
                            ),
                          ),
                          trailing: PopupMenuButton<String>(
                            iconSize: 18,
                            onSelected: (act) async {
                              if (act == 'edit') {
                                _openPersonDialog(context, existing: p);
                              } else if (act == 'toggle') {
                                final ok = await showConfirmDialog(
                                  context,
                                  title: p.isActive
                                      ? 'Deactivate ${p.name}?'
                                      : 'Reactivate ${p.name}?',
                                  message: p.isActive
                                      ? 'Historical shared purchases and settlements for ${p.name} remain preserved.'
                                      : '${p.name} will be selectable again.',
                                  confirmLabel: p.isActive
                                      ? 'Deactivate'
                                      : 'Reactivate',
                                );
                                if (ok) {
                                  await ref
                                      .read(smartMoneyRepositoryProvider)
                                      .setPersonActive(p.id, !p.isActive);
                                  await ref
                                      .read(financialSnapshotProvider.notifier)
                                      .refresh();
                                }
                              }
                            },
                            itemBuilder: (_) => [
                              const PopupMenuItem(
                                value: 'edit',
                                child: Text('Edit'),
                              ),
                              PopupMenuItem(
                                value: 'toggle',
                                child: Text(
                                  p.isActive ? 'Deactivate' : 'Reactivate',
                                ),
                              ),
                            ],
                          ),
                          onTap: () => _openPersonDialog(context, existing: p),
                        );
                      },
                    ),
                  ),
              ],
            );
          },
        ),
        floatingActionButton: FloatingActionButton.small(
          tooltip: 'Add Person',
          onPressed: () => _openPersonDialog(context),
          child: const Icon(Icons.add),
        ),
      ),
    );
  }

  Future<void> _openPersonDialog(
    BuildContext context, {
    PersonEntity? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final emailCtrl = TextEditingController(text: existing?.email ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    var isSelf = existing?.isSelf ?? false;
    var saving = false;
    String? error;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(
            existing == null ? 'Add Person' : 'Edit Person',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: 'Full name *',
                    errorText: error,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Phone (optional)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email (optional)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Notes (optional)',
                  ),
                ),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: isSelf,
                  onChanged: (v) => setModalState(() => isSelf = v ?? false),
                  title: const Text(
                    'This is me (primary profile)',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ),
              ],
            ),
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
                        setModalState(() => error = 'Name is required');
                        return;
                      }
                      setModalState(() {
                        saving = true;
                        error = null;
                      });
                      final res = await ref
                          .read(smartMoneyRepositoryProvider)
                          .savePerson(
                            id: existing?.id,
                            name: nameCtrl.text,
                            phone: phoneCtrl.text,
                            email: emailCtrl.text,
                            notes: notesCtrl.text,
                            isSelf: isSelf,
                            isActive: existing?.isActive ?? true,
                          );
                      if (!ctx.mounted) return;
                      res.fold(
                        onSuccess: (_) async {
                          await ref
                              .read(financialSnapshotProvider.notifier)
                              .refresh();
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                        onFailure: (f) => setModalState(() {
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
    phoneCtrl.dispose();
    emailCtrl.dispose();
    notesCtrl.dispose();
  }
}
