import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/domain_models.dart';

class CategoriesPage extends ConsumerStatefulWidget {
  const CategoriesPage({super.key});

  @override
  ConsumerState<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends ConsumerState<CategoriesPage> {
  CategoryKind _kindFilter = CategoryKind.expense;

  @override
  Widget build(BuildContext context) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);

    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: SmartMoneySecondaryAppBar(
          title: 'Categories',
          actions: [
            IconButton(
              tooltip: 'Add category',
              icon: const Icon(Icons.add_rounded, color: Colors.white),
              onPressed: () => _openCategoryDialog(context),
            ),
          ],
        ),
        body: snapAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: CompactErrorState(message: '$e')),
          data: (snap) {
            final cats = snap.categories
                .where((c) => c.kind == _kindFilter)
                .toList();
            return ListView(
              padding: const EdgeInsets.all(10),
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final k in CategoryKind.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(k.label),
                            selected: _kindFilter == k,
                            onSelected: (_) => setState(() => _kindFilter = k),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                CompactPanel(
                  padding: EdgeInsets.zero,
                  child: cats.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            'No ${_kindFilter.label.toLowerCase()} categories yet.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: tokens.textSecondary,
                            ),
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: cats.length,
                          separatorBuilder: (_, _) => const Divider(),
                          itemBuilder: (ctx, i) {
                            final c = cats[i];
                            return ListTile(
                              dense: true,
                              leading: Icon(
                                c.isArchived
                                    ? Icons.archive_outlined
                                    : Icons.label_outline_rounded,
                                size: 19,
                                color: c.isArchived
                                    ? tokens.textSecondary
                                    : tokens.primary,
                              ),
                              title: Text(
                                c.name,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  decoration: c.isArchived
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              subtitle: Text(
                                c.isSystem
                                    ? 'Standard category'
                                    : 'Custom category',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: tokens.textSecondary,
                                ),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Rename',
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      size: 18,
                                    ),
                                    onPressed: () => _openCategoryDialog(
                                      context,
                                      existing: c,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: c.isArchived
                                        ? 'Restore'
                                        : 'Archive',
                                    icon: Icon(
                                      c.isArchived
                                          ? Icons.unarchive_outlined
                                          : Icons.archive_outlined,
                                      size: 18,
                                    ),
                                    onPressed: () async {
                                      await ref
                                          .read(smartMoneyRepositoryProvider)
                                          .setCategoryArchived(
                                            c.id,
                                            !c.isArchived,
                                          );
                                      await ref
                                          .read(
                                            financialSnapshotProvider.notifier,
                                          )
                                          .refresh();
                                    },
                                  ),
                                ],
                              ),
                              onTap: () =>
                                  _openCategoryDialog(context, existing: c),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
        floatingActionButton: FloatingActionButton.small(
          tooltip: 'Add category',
          onPressed: () => _openCategoryDialog(context),
          child: const Icon(Icons.add),
        ),
      ),
    );
  }

  Future<void> _openCategoryDialog(
    BuildContext context, {
    CategoryEntity? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    var selectedKind = existing?.kind ?? _kindFilter;
    String? error;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(
            existing == null ? 'New Category' : 'Edit Category',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  labelText: 'Category name *',
                  errorText: error,
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<CategoryKind>(
                initialValue: selectedKind,
                decoration: const InputDecoration(labelText: 'Kind'),
                items: CategoryKind.values
                    .map(
                      (k) => DropdownMenuItem(value: k, child: Text(k.label)),
                    )
                    .toList(),
                onChanged: (v) =>
                    setState(() => selectedKind = v ?? selectedKind),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) {
                  setState(() => error = 'Name is required');
                  return;
                }
                final res = await ref
                    .read(smartMoneyRepositoryProvider)
                    .saveCategory(
                      id: existing?.id,
                      name: nameCtrl.text,
                      kind: selectedKind,
                      iconKey: existing?.iconKey ?? 'category',
                    );
                if (!ctx.mounted) return;
                res.fold(
                  onSuccess: (_) async {
                    await ref
                        .read(financialSnapshotProvider.notifier)
                        .refresh();
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  onFailure: (f) => setState(() => error = f.message),
                );
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
  }
}
